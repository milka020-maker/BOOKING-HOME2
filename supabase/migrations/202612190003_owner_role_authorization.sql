-- Booking Home: enforce owner role at every owner-facing database boundary.

create or replace function public.has_booking_home_owner_role(p_user_id uuid default auth.uid())
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1 from public.profiles
    where id = p_user_id and role in ('owner', 'admin')
  );
$$;

revoke all on function public.has_booking_home_owner_role(uuid) from public;
grant execute on function public.has_booking_home_owner_role(uuid) to authenticated;

-- A guest cannot create an apartment and thereby gain owner capabilities.
drop policy if exists "owner insert apartment" on public.apartments;
drop policy if exists "owner update apartment" on public.apartments;
drop policy if exists "owner delete apartment" on public.apartments;
create policy "owner insert apartment"
  on public.apartments for insert to authenticated
  with check (owner_id = auth.uid() and public.has_booking_home_owner_role(auth.uid()));
create policy "owner update apartment"
  on public.apartments for update to authenticated
  using (owner_id = auth.uid() and public.has_booking_home_owner_role(auth.uid()))
  with check (owner_id = auth.uid() and public.has_booking_home_owner_role(auth.uid()));
create policy "owner delete apartment"
  on public.apartments for delete to authenticated
  using (owner_id = auth.uid() and public.has_booking_home_owner_role(auth.uid()));

drop policy if exists "owner create services" on public.service_catalog;
drop policy if exists "owner update services" on public.service_catalog;
drop policy if exists "owner delete services" on public.service_catalog;
create policy "owner create services"
  on public.service_catalog for insert to authenticated
  with check (owner_id = auth.uid() and public.has_booking_home_owner_role(auth.uid()));
create policy "owner update services"
  on public.service_catalog for update to authenticated
  using (owner_id = auth.uid() and public.has_booking_home_owner_role(auth.uid()))
  with check (owner_id = auth.uid() and public.has_booking_home_owner_role(auth.uid()));
create policy "owner delete services"
  on public.service_catalog for delete to authenticated
  using (owner_id = auth.uid() and public.has_booking_home_owner_role(auth.uid()));

drop policy if exists "owner manages tasks" on public.reservation_tasks;
create policy "owner manages tasks"
  on public.reservation_tasks for all to authenticated
  using (owner_id = auth.uid() and public.has_booking_home_owner_role(auth.uid()))
  with check (owner_id = auth.uid() and public.has_booking_home_owner_role(auth.uid()));

-- Harden RPCs too: SECURITY DEFINER bypasses table RLS, so role checks belong in each RPC.
create or replace function public.owner_update_reservation_status(
  p_reservation_id uuid,
  p_new_status public.reservation_status,
  p_owner_note text default null
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_owner uuid := auth.uid();
  v_current public.reservation_status;
  v_apartment_owner uuid;
begin
  if v_owner is null or not public.has_booking_home_owner_role(v_owner) then
    raise exception 'Owner access required';
  end if;

  select r.status, a.owner_id into v_current, v_apartment_owner
  from public.reservations r
  join public.apartments a on a.id = r.apartment_id
  where r.id = p_reservation_id
  for update of r;

  if v_apartment_owner is null or v_apartment_owner <> v_owner then
    raise exception 'Reservation not found';
  end if;

  if not (
    (v_current = 'requested' and p_new_status in ('confirmed', 'declined')) or
    (v_current = 'confirmed' and p_new_status in ('preparing', 'ready_for_arrival', 'declined')) or
    (v_current = 'preparing' and p_new_status = 'ready_for_arrival') or
    (v_current = 'ready_for_arrival' and p_new_status = 'checked_in') or
    (v_current = 'checked_in' and p_new_status = 'checked_out')
  ) then
    raise exception 'Invalid reservation status transition';
  end if;

  update public.reservations
  set status = p_new_status,
      owner_note = coalesce(p_owner_note, owner_note),
      updated_at = now()
  where id = p_reservation_id;

  insert into public.reservation_events(reservation_id, actor_id, event_type, message)
  values (p_reservation_id, v_owner, 'reservation_status_changed',
          'Владелец изменил статус бронирования: ' || p_new_status::text);
end;
$$;

create or replace function public.owner_decide_reservation_service(
  p_service_request_id uuid,
  p_approved boolean
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_owner uuid := auth.uid();
  v_reservation_id uuid;
  v_apartment_owner uuid;
begin
  if v_owner is null or not public.has_booking_home_owner_role(v_owner) then
    raise exception 'Owner access required';
  end if;

  select rs.reservation_id, a.owner_id into v_reservation_id, v_apartment_owner
  from public.reservation_services rs
  join public.reservations r on r.id = rs.reservation_id
  join public.apartments a on a.id = r.apartment_id
  where rs.id = p_service_request_id
  for update of rs;

  if v_reservation_id is null or v_apartment_owner <> v_owner then
    raise exception 'Service request not found';
  end if;

  update public.reservation_services
  set approval_status = case when p_approved then 'approved' else 'declined' end
  where id = p_service_request_id and approval_status = 'requested';

  if not found then raise exception 'Service request has already been processed'; end if;

  update public.reservations r
  set services_total =
      coalesce((select sum(rs.unit_price * rs.quantity)
                from public.reservation_services rs
                where rs.reservation_id = r.id and rs.approval_status = 'approved'), 0)
      + coalesce((select sum(go.customer_quote_total)
                  from public.reservation_grocery_orders go
                  where go.reservation_id = r.id and go.included_in_booking = true
                    and go.quote_status = 'accepted'), 0),
      updated_at = now()
  where r.id = v_reservation_id;

  update public.reservations
  set total = accommodation_total + services_total, updated_at = now()
  where id = v_reservation_id;

  insert into public.reservation_events(reservation_id, actor_id, event_type, message)
  values (v_reservation_id, v_owner,
    case when p_approved then 'service_approved' else 'service_declined' end,
    case when p_approved then 'Владелец подтвердил услугу' else 'Владелец отклонил услугу' end);
end;
$$;

create or replace function public.owner_quote_grocery_order(
  p_order_id uuid,
  p_base_total bigint,
  p_owner_note text default ''
)
returns bigint
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_owner uuid := auth.uid();
  v_quote bigint;
  v_reservation_id uuid;
begin
  if v_owner is null or not public.has_booking_home_owner_role(v_owner) then
    raise exception 'Owner access required';
  end if;
  if p_base_total is null or p_base_total < 0 then raise exception 'Invalid base total'; end if;

  v_quote := round(p_base_total * 1.30)::bigint;

  update public.reservation_grocery_orders
  set base_total = p_base_total,
      markup_percent = 30.00,
      customer_quote_total = v_quote,
      quote_status = 'quoted',
      owner_note = coalesce(p_owner_note, ''),
      updated_at = now()
  where id = p_order_id and owner_id = v_owner and quote_status in ('requested', 'quoted')
  returning reservation_id into v_reservation_id;

  if v_reservation_id is null then raise exception 'Grocery order not found or already processed'; end if;
  return v_quote;
end;
$$;

create or replace function public.owner_mark_notification_read(p_notification_id uuid)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null or not public.has_booking_home_owner_role(auth.uid()) then
    raise exception 'Owner access required';
  end if;
  update public.owner_notifications
  set read_at = coalesce(read_at, now())
  where id = p_notification_id and owner_id = auth.uid();
  if not found then raise exception 'Notification not found'; end if;
end;
$$;
