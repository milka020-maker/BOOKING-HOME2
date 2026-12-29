-- BOOKING HOME PREMIUM — server-side reservation limits, Tashkent date rules, and least privilege
-- Safe forward migration. Review and apply only to the intended project.
begin;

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
  v_check_in_date date;
  v_check_out_date date;
  v_nights integer;
  v_total bigint;
  v_unpaid_count integer;
  v_reservation_id uuid;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  if p_check_in is null or p_check_out is null or p_check_out <= p_check_in then
    raise exception 'Invalid reservation dates';
  end if;

  -- Booking calendar and same-day rules are based on Tashkent calendar dates.
  -- Check-in today is allowed at any time; only yesterday or earlier is rejected.
  v_check_in_date := (p_check_in at time zone 'Asia/Tashkent')::date;
  v_check_out_date := (p_check_out at time zone 'Asia/Tashkent')::date;

  if v_check_in_date < (now() at time zone 'Asia/Tashkent')::date then
    raise exception 'Check-in date is in the past';
  end if;
  if v_check_out_date <= v_check_in_date then
    raise exception 'Check-out must be after check-in date';
  end if;

  v_nights := v_check_out_date - v_check_in_date;
  if v_nights > 30 then
    raise exception 'Maximum booking duration is 30 nights';
  end if;

  if p_guest_count is null or p_guest_count < 1 then
    raise exception 'Invalid guest count';
  end if;

  -- Serialize per guest to prevent concurrent requests bypassing the unpaid cap.
  perform pg_advisory_xact_lock(hashtextextended(v_uid::text, 0));

  select count(*)::integer into v_unpaid_count
  from public.reservations r
  where r.guest_id = v_uid
    and r.payment_status in ('demo_unpaid', 'pending')
    and r.status not in ('cancelled', 'declined', 'checked_out')
    and (r.payment_deadline_at is null or r.payment_deadline_at > now());

  if v_unpaid_count >= 2 then
    raise exception 'Maximum 2 simultaneous unpaid reservations allowed';
  end if;

  -- SHARE lock coordinates with owner calendar-blocking RPCs.
  select * into v_apartment
  from public.apartments
  where id = p_apartment_id and active = true
  for share;

  if not found then
    raise exception 'Apartment is unavailable';
  end if;
  if p_guest_count > v_apartment.max_guests then
    raise exception 'Guest limit exceeded';
  end if;

  if exists (
    select 1 from public.apartment_blocked_dates d
    where d.apartment_id = p_apartment_id
      and d.start_date < v_check_out_date
      and d.end_date > v_check_in_date
  ) then
    raise exception 'Selected dates are closed by the owner';
  end if;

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
  values (
    v_reservation_id, v_uid, 'reservation_requested',
    'Гость отправил запрос на бронирование'
  );

  return v_reservation_id;
exception
  when exclusion_violation then
    raise exception 'Selected dates are no longer available';
end;
$$;

revoke all on function public.guest_create_reservation(uuid,timestamptz,timestamptz,integer,text) from public, anon;
grant execute on function public.guest_create_reservation(uuid,timestamptz,timestamptz,integer,text) to authenticated;

-- Remove TRUNCATE, which bypasses row-level policies, from client and service roles.
revoke truncate on all tables in schema public from anon, authenticated, service_role;

-- Collapse legacy overlapping reservation_tasks policies to one paid-booking owner policy.
drop policy if exists "owner reads tasks" on public.reservation_tasks;
drop policy if exists "owner manages tasks" on public.reservation_tasks;
drop policy if exists "owner reads tasks for owned apartments" on public.reservation_tasks;
drop policy if exists "owner manages tasks for owned apartments" on public.reservation_tasks;
drop policy if exists "owner role reads tasks for owned apartments" on public.reservation_tasks;
drop policy if exists "owner role manages tasks for owned apartments" on public.reservation_tasks;
drop policy if exists "owner role reads tasks for paid bookings" on public.reservation_tasks;

create policy "owner role reads tasks for paid bookings"
  on public.reservation_tasks for select to authenticated
  using (
    owner_id = auth.uid()
    and exists (
      select 1 from public.profiles p
      where p.id = auth.uid() and p.role in ('owner', 'admin')
    )
    and exists (
      select 1
      from public.reservations r
      join public.apartments a on a.id = r.apartment_id
      where r.id = reservation_tasks.reservation_id
        and a.owner_id = auth.uid()
        and r.payment_status = 'paid'
        and r.status in ('confirmed', 'preparing', 'ready_for_arrival', 'checked_in', 'checked_out')
    )
  );

commit;
