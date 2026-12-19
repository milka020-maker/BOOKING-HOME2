-- Booking Home: do not advance a reservation into preparation/check-in before payment.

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
  v_payment_status text;
  v_apartment_owner uuid;
begin
  if v_owner is null or not public.has_booking_home_owner_role(v_owner) then
    raise exception 'Owner access required';
  end if;

  select r.status, r.payment_status, a.owner_id
    into v_current, v_payment_status, v_apartment_owner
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

  if p_new_status in ('preparing', 'ready_for_arrival', 'checked_in', 'checked_out')
     and v_payment_status <> 'paid' then
    raise exception 'Payment must be completed before preparation or check-in';
  end if;

  if p_new_status = 'declined' and v_payment_status = 'paid' then
    raise exception 'Paid reservation requires a refund workflow before decline';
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

-- The 15-minute deadline applies even if the owner has confirmed the request.
create or replace function public.expire_unpaid_reservations()
returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_expired_ids uuid[];
  v_count integer;
begin
  with expired as (
    update public.reservations
    set status = 'cancelled',
        payment_status = 'failed',
        updated_at = now()
    where payment_status = 'pending'
      and payment_due_at is not null
      and payment_due_at <= now()
      and status in ('requested', 'confirmed', 'preparing', 'ready_for_arrival')
    returning id
  )
  select coalesce(array_agg(id), array[]::uuid[])
  into v_expired_ids
  from expired;

  v_count := coalesce(cardinality(v_expired_ids), 0);

  if v_count > 0 then
    update public.payment_attempts
    set status = 'failed', updated_at = now()
    where reservation_id = any(v_expired_ids)
      and status in ('created', 'pending');

    insert into public.reservation_events(reservation_id, actor_id, event_type, message)
    select id, null, 'payment_expired', 'Срок оплаты 15 минут истёк; заявка отменена'
    from public.reservations
    where id = any(v_expired_ids);

    insert into public.owner_notifications(owner_id, reservation_id, notification_type, title, body)
    select a.owner_id, r.id, 'payment_expired', 'Заявка отменена',
           'Срок оплаты гостем истёк; даты снова доступны'
    from public.reservations r
    join public.apartments a on a.id = r.apartment_id
    where r.id = any(v_expired_ids);
  end if;

  return v_count;
end;
$$;

revoke all on function public.expire_unpaid_reservations() from public, anon, authenticated;
grant execute on function public.expire_unpaid_reservations() to service_role;
