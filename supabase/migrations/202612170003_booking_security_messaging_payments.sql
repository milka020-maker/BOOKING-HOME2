-- Booking Home production hardening: shared identity, booking locks, messaging and payment ledger.
-- Apply only to the dedicated Booking Home Supabase project after the existing foundation migration.
create extension if not exists btree_gist;


-- Owner-only listing/service management. The app's separate Owner binary is not a
-- security boundary: database role checks are authoritative.
drop policy if exists "owner insert apartment" on public.apartments;
drop policy if exists "owner update apartment" on public.apartments;
drop policy if exists "owner delete apartment" on public.apartments;
create policy "verified owner insert apartment" on public.apartments for insert to authenticated
with check (owner_id = auth.uid() and exists (
  select 1 from public.profiles p where p.id = auth.uid() and p.role in ('owner','admin')
));
create policy "verified owner update apartment" on public.apartments for update to authenticated
using (owner_id = auth.uid() and exists (
  select 1 from public.profiles p where p.id = auth.uid() and p.role in ('owner','admin')
))
with check (owner_id = auth.uid() and exists (
  select 1 from public.profiles p where p.id = auth.uid() and p.role in ('owner','admin')
));
create policy "verified owner delete apartment" on public.apartments for delete to authenticated
using (owner_id = auth.uid() and exists (
  select 1 from public.profiles p where p.id = auth.uid() and p.role in ('owner','admin')
));

drop policy if exists "owner create services" on public.service_catalog;
drop policy if exists "owner update services" on public.service_catalog;
drop policy if exists "owner delete services" on public.service_catalog;
create policy "verified owner create services" on public.service_catalog for insert to authenticated
with check (owner_id = auth.uid() and exists (
  select 1 from public.profiles p where p.id = auth.uid() and p.role in ('owner','admin')
));
create policy "verified owner update services" on public.service_catalog for update to authenticated
using (owner_id = auth.uid() and exists (
  select 1 from public.profiles p where p.id = auth.uid() and p.role in ('owner','admin')
))
with check (owner_id = auth.uid() and exists (
  select 1 from public.profiles p where p.id = auth.uid() and p.role in ('owner','admin')
));
create policy "verified owner delete services" on public.service_catalog for delete to authenticated
using (owner_id = auth.uid() and exists (
  select 1 from public.profiles p where p.id = auth.uid() and p.role in ('owner','admin')
));

-- A newly registered account is always a guest. Owner/admin privileges are granted only
-- by a trusted operator using the Supabase service role, never from client metadata.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, role, display_name, phone)
  values (
    new.id,
    'guest',
    coalesce(new.raw_user_meta_data ->> 'display_name', ''),
    nullif(new.raw_user_meta_data ->> 'phone', '')
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created_booking_home on auth.users;
create trigger on_auth_user_created_booking_home
after insert on auth.users
for each row execute function public.handle_new_user();

create or replace function public.protect_profile_privileges()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.role is distinct from old.role and coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'Only trusted administrators may change account roles';
  end if;
  if new.id is distinct from old.id then
    raise exception 'Profile identity cannot be changed';
  end if;
  new.updated_at := now();
  return new;
end;
$$;
drop trigger if exists protect_profile_privileges on public.profiles;
create trigger protect_profile_privileges
before update on public.profiles
for each row execute function public.protect_profile_privileges();

-- Enforce server-side booking exclusivity. A stay occupies [check_in, check_out):
-- same-day checkout/check-in is allowed; overlapping stays are not.
alter table public.reservations
  add constraint reservations_no_overlapping_active_stays
  exclude using gist (
    apartment_id with =,
    tstzrange(check_in, check_out, '[)') with &&
  )
  where (demo_booking = false and status in ('requested', 'confirmed', 'preparing', 'ready_for_arrival', 'checked_in'));

-- Stop direct client inserts and broad guest/owner updates. All money/status transitions
-- go through the security-definer RPCs below.
drop policy if exists "guest creates reservation" on public.reservations;
drop policy if exists "guest or owner updates reservation" on public.reservations;
drop policy if exists "guest add reservation service" on public.reservation_services;
drop policy if exists "authenticated add event" on public.reservation_events;

create table if not exists public.reservation_messages (
  id uuid primary key default gen_random_uuid(),
  reservation_id uuid not null references public.reservations(id) on delete cascade,
  sender_id uuid not null references public.profiles(id),
  body text not null check (char_length(body) between 1 and 4000),
  created_at timestamptz not null default now(),
  read_at timestamptz
);
create index if not exists reservation_messages_thread_idx
  on public.reservation_messages(reservation_id, created_at);
alter table public.reservation_messages enable row level security;
create policy "participants read messages" on public.reservation_messages
for select to authenticated using (
  sender_id = auth.uid() or exists (
    select 1 from public.reservations r
    join public.apartments a on a.id = r.apartment_id
    where r.id = reservation_id and (r.guest_id = auth.uid() or a.owner_id = auth.uid())
  )
);
create policy "participants send messages" on public.reservation_messages
for insert to authenticated with check (
  sender_id = auth.uid() and exists (
    select 1 from public.reservations r
    join public.apartments a on a.id = r.apartment_id
    where r.id = reservation_id and (r.guest_id = auth.uid() or a.owner_id = auth.uid())
  )
);

-- Keep provider references and payment state only. Never store PAN, CVV, PIN or bank passwords.
create table if not exists public.payment_transactions (
  id uuid primary key default gen_random_uuid(),
  reservation_id uuid not null references public.reservations(id) on delete restrict,
  guest_id uuid not null references public.profiles(id),
  provider text not null,
  provider_payment_id text,
  amount bigint not null check (amount > 0),
  currency text not null default 'UZS',
  status text not null default 'created'
    check (status in ('created','pending','requires_action','paid','failed','cancelled','refunded','partially_refunded')),
  idempotency_key text not null unique,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists payment_transactions_reservation_idx
  on public.payment_transactions(reservation_id, created_at desc);
alter table public.payment_transactions enable row level security;
create policy "participants read payment status" on public.payment_transactions
for select to authenticated using (
  guest_id = auth.uid() or exists (
    select 1 from public.reservations r
    join public.apartments a on a.id = r.apartment_id
    where r.id = reservation_id and a.owner_id = auth.uid()
  )
);
-- No client insert/update/delete policies: trusted payment-provider webhooks/service role only.

-- Booking creation computes the price on the server, verifies dates/guest count/availability,
-- and snapshots the price so later listing edits cannot rewrite an existing booking.
create or replace function public.create_booking(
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
  v_total bigint;
  v_id uuid;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if not exists (select 1 from public.profiles p where p.id = v_uid and p.role in ('guest','admin')) then
    raise exception 'Guest account required';
  end if;
  if p_check_in is null or p_check_out is null or p_check_out <= p_check_in then
    raise exception 'Invalid stay dates';
  end if;
  if p_check_in < date_trunc('day', now()) then raise exception 'Check-in date is in the past'; end if;
  if p_guest_count is null or p_guest_count < 1 then raise exception 'Invalid guest count'; end if;
  if length(coalesce(p_guest_note, '')) > 2000 then raise exception 'Guest note is too long'; end if;

  select * into v_apartment from public.apartments
  where id = p_apartment_id and active = true and demo_listing = false
  for share;
  if not found then raise exception 'Listing is unavailable'; end if;
  if v_apartment.owner_id = v_uid then raise exception 'Owners cannot book their own listing'; end if;
  if p_guest_count > v_apartment.max_guests then raise exception 'Guest count exceeds listing capacity'; end if;

  select coalesce(sum(coalesce(o.nightly_price,v_apartment.nightly_price)),0)
    into v_total
  from generate_series(
    (p_check_in at time zone 'Asia/Tashkent')::date,
    (p_check_out at time zone 'Asia/Tashkent')::date - 1,
    interval '1 day'
  ) as stay_day
  left join public.apartment_rate_overrides o
    on o.apartment_id=v_apartment.id and o.stay_date=stay_day::date;
  insert into public.reservations (
    apartment_id, guest_id, check_in, check_out, guest_count, status,
    currency, accommodation_total, services_total, total, guest_note,
    demo_booking, payment_status
  ) values (
    p_apartment_id, v_uid, p_check_in, p_check_out, p_guest_count, 'requested',
    v_apartment.currency, v_total, 0, v_total, coalesce(p_guest_note, ''),
    false, 'pending'
  ) returning id into v_id;

  insert into public.reservation_events(reservation_id, actor_id, event_type, message)
  values (v_id, v_uid, 'booking_requested', 'Гость отправил запрос на бронирование');
  return v_id;
exception
  when exclusion_violation then
    raise exception 'Selected dates are no longer available';
end;
$$;
revoke all on function public.create_booking(uuid,timestamptz,timestamptz,integer,text) from public;
grant execute on function public.create_booking(uuid,timestamptz,timestamptz,integer,text) to authenticated;

-- Only the listing owner can accept/decline/progress a reservation. Guest cancellation
-- is limited to requested/confirmed reservations. Every transition is recorded.
create or replace function public.update_booking_status(p_reservation_id uuid, p_new_status public.reservation_status, p_note text default '')
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_res public.reservations%rowtype;
  v_owner uuid;
  v_allowed boolean := false;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  select r.* into v_res
  from public.reservations r
  where r.id = p_reservation_id for update;
  if not found then raise exception 'Booking not found'; end if;
  select a.owner_id into v_owner from public.apartments a where a.id = v_res.apartment_id;

  if v_uid = v_owner and exists (select 1 from public.profiles p where p.id = v_uid and p.role in ('owner','admin')) then
    v_allowed := (v_res.status = 'requested' and p_new_status in ('confirmed','declined'))
      or (v_res.status = 'confirmed' and p_new_status in ('preparing','cancelled'))
      or (v_res.status = 'preparing' and p_new_status in ('ready_for_arrival','cancelled'))
      or (v_res.status = 'ready_for_arrival' and p_new_status in ('checked_in','cancelled'))
      or (v_res.status = 'checked_in' and p_new_status = 'checked_out');
  elsif v_uid = v_res.guest_id then
    v_allowed := p_new_status = 'cancelled' and v_res.status in ('requested','confirmed');
  end if;

  if not v_allowed then raise exception 'This account cannot make the requested status transition'; end if;
  if length(coalesce(p_note,'')) > 1000 then raise exception 'Note is too long'; end if;

  update public.reservations set status = p_new_status, owner_note =
    case when v_uid = v_owner then coalesce(p_note, '') else owner_note end,
    updated_at = now()
  where id = p_reservation_id;

  insert into public.reservation_events(reservation_id, actor_id, event_type, message)
  values (p_reservation_id, v_uid, 'status_' || p_new_status::text, coalesce(nullif(p_note,''), p_new_status::text));
end;
$$;
revoke all on function public.update_booking_status(uuid,public.reservation_status,text) from public;
grant execute on function public.update_booking_status(uuid,public.reservation_status,text) to authenticated;

-- Read-only participant helper for the two separate apps and realtime subscriptions.
create or replace function public.is_reservation_participant(p_reservation_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.reservations r
    join public.apartments a on a.id = r.apartment_id
    where r.id = p_reservation_id and (r.guest_id = auth.uid() or a.owner_id = auth.uid())
  );
$$;
revoke all on function public.is_reservation_participant(uuid) from public;
grant execute on function public.is_reservation_participant(uuid) to authenticated;

-- Realtime is shared by Guest and Owner apps; messages never become public.
alter publication supabase_realtime add table public.reservation_messages;
alter publication supabase_realtime add table public.payment_transactions;

comment on table public.payment_transactions is
  'Payment ledger only. Store provider IDs/status/amount; never store card or bank credentials.';
comment on table public.reservation_messages is
  'Private guest-owner conversation scoped to one reservation.';
