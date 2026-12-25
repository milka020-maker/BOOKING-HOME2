-- Booking Home backend hardening: prevent role escalation, forged prices and date overlaps.
-- Apply only after reviewing existing data for conflicts in the dedicated project.

create extension if not exists btree_gist;

-- A profile owner may edit personal fields, never their authorization role.
revoke update on table public.profiles from authenticated;
grant update (display_name, phone) on table public.profiles to authenticated;

-- Create a least-privilege guest profile automatically after Supabase Auth signup.
create or replace function public.handle_new_user_profile()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles(id, role, display_name)
  values (
    new.id,
    'guest',
    coalesce(new.raw_user_meta_data ->> 'display_name', '')
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

revoke all on function public.handle_new_user_profile() from public;
drop trigger if exists booking_home_auth_user_profile on auth.users;
create trigger booking_home_auth_user_profile
  after insert on auth.users
  for each row execute function public.handle_new_user_profile();

-- A guest or owner must not directly rewrite reservation status, price, payment or dates.
-- All reservation creation and owner status changes go through the checked RPCs below.
drop policy if exists "guest creates reservation" on public.reservations;
drop policy if exists "guest or owner updates reservation" on public.reservations;
revoke insert, update, delete on table public.reservations from anon, authenticated;

-- Clients must not forge reservation event history or submit arbitrary service prices/statuses.
-- Future service additions must use a server-side quote/selection RPC.
drop policy if exists "authenticated add event" on public.reservation_events;
revoke insert, update, delete on table public.reservation_events from anon, authenticated;

-- A task must belong to a reservation for an apartment owned by the acting owner.
drop policy if exists "owner reads tasks" on public.reservation_tasks;
drop policy if exists "owner manages tasks" on public.reservation_tasks;
create policy "owner reads tasks for owned apartments"
  on public.reservation_tasks for select to authenticated
  using (
    owner_id = auth.uid()
    and exists (
      select 1
      from public.reservations r
      join public.apartments a on a.id = r.apartment_id
      where r.id = reservation_id and a.owner_id = auth.uid()
    )
  );
create policy "owner manages tasks for owned apartments"
  on public.reservation_tasks for all to authenticated
  using (
    owner_id = auth.uid()
    and exists (
      select 1
      from public.reservations r
      join public.apartments a on a.id = r.apartment_id
      where r.id = reservation_id and a.owner_id = auth.uid()
    )
  )
  with check (
    owner_id = auth.uid()
    and exists (
      select 1
      from public.reservations r
      join public.apartments a on a.id = r.apartment_id
      where r.id = reservation_id and a.owner_id = auth.uid()
    )
  );

drop policy if exists "guest add reservation service" on public.reservation_services;
revoke insert, update, delete on table public.reservation_services from anon, authenticated;

-- Enforce non-overlapping active stays at the database level, including concurrent requests.
-- Cancelled and declined reservations do not occupy inventory.
alter table public.reservations
  add constraint reservations_no_active_date_overlap
  exclude using gist (
    apartment_id with =,
    tstzrange(check_in, check_out, '[)') with &&
  )
  where (status not in ('cancelled', 'declined'));

create or replace function public.guest_create_reservation(
  p_apartment_id uuid,
  p_check_in timestamptz,
  p_check_out timestamptz,
  p_guest_count integer,
  p_guest_note text default ''
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_apartment public.apartments%rowtype;
  v_nights integer;
  v_total bigint;
  v_reservation_id uuid;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if p_check_in is null or p_check_out is null or p_check_out <= p_check_in then
    raise exception 'Invalid reservation dates';
  end if;
  if p_check_in < now() then raise exception 'Check-in must be in the future'; end if;
  if p_guest_count is null or p_guest_count < 1 then raise exception 'Invalid guest count'; end if;

  select * into v_apartment
  from public.apartments
  where id = p_apartment_id and active = true
  for share;

  if not found then raise exception 'Apartment is unavailable'; end if;
  if p_guest_count > v_apartment.max_guests then raise exception 'Guest limit exceeded'; end if;

  v_nights := greatest(1, ceil(extract(epoch from (p_check_out - p_check_in)) / 86400.0)::integer);
  v_total := v_apartment.nightly_price * v_nights;

  insert into public.reservations (
    apartment_id, guest_id, check_in, check_out, guest_count,
    status, currency, accommodation_total, services_total, total,
    guest_note, demo_booking, payment_status
  ) values (
    v_apartment.id, v_uid, p_check_in, p_check_out, p_guest_count,
    'requested', v_apartment.currency, v_total, 0, v_total,
    coalesce(p_guest_note, ''), true, 'demo_unpaid'
  )
  returning id into v_reservation_id;

  insert into public.reservation_events(reservation_id, actor_id, event_type, message)
  values(v_reservation_id, v_uid, 'reservation_requested', 'Гость отправил запрос на бронирование');

  return v_reservation_id;
exception
  when exclusion_violation then
    raise exception 'Selected dates are no longer available';
end;
$$;

revoke all on function public.guest_create_reservation(uuid,timestamptz,timestamptz,integer,text) from public;
grant execute on function public.guest_create_reservation(uuid,timestamptz,timestamptz,integer,text) to authenticated;

create or replace function public.owner_update_reservation_status(
  p_reservation_id uuid,
  p_status public.reservation_status,
  p_owner_note text default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if p_status not in ('confirmed','preparing','ready_for_arrival','checked_in','checked_out','cancelled','declined') then
    raise exception 'Status transition is not allowed';
  end if;

  update public.reservations r
  set status = p_status,
      owner_note = coalesce(p_owner_note, r.owner_note),
      updated_at = now()
  where r.id = p_reservation_id
    and exists (
      select 1 from public.apartments a
      where a.id = r.apartment_id and a.owner_id = v_uid
    )
    and (
      (r.status = 'requested' and p_status in ('confirmed','declined','cancelled'))
      or (r.status = 'confirmed' and p_status in ('preparing','cancelled'))
      or (r.status = 'preparing' and p_status in ('ready_for_arrival','cancelled'))
      or (r.status = 'ready_for_arrival' and p_status in ('checked_in','cancelled'))
      or (r.status = 'checked_in' and p_status = 'checked_out')
    );

  if not found then raise exception 'Reservation not found or access denied'; end if;

  insert into public.reservation_events(reservation_id, actor_id, event_type, message)
  values(p_reservation_id, v_uid, 'owner_status_changed', 'Владелец изменил статус бронирования на ' || p_status::text);
end;
$$;

revoke all on function public.owner_update_reservation_status(uuid,public.reservation_status,text) from public;
grant execute on function public.owner_update_reservation_status(uuid,public.reservation_status,text) to authenticated;

comment on constraint reservations_no_active_date_overlap on public.reservations is
  'Prevents concurrent active reservations for the same apartment and overlapping half-open stay ranges.';
