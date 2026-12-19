-- Booking Home: expire overdue unpaid reservations with auditable owner events.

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
      and status = 'requested'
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
