-- Booking Home: owner reservation workflow and grocery quote RPCs.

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
  if v_owner is null then raise exception 'Authentication required'; end if;

  select r.status, a.owner_id
    into v_current, v_apartment_owner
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

revoke all on function public.owner_update_reservation_status(uuid,public.reservation_status,text) from public;
grant execute on function public.owner_update_reservation_status(uuid,public.reservation_status,text) to authenticated;

create or replace function public.guest_create_grocery_order(
  p_reservation_id uuid,
  p_items jsonb,
  p_deadline timestamptz default null
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_guest uuid := auth.uid();
  v_owner uuid;
  v_order_id uuid;
begin
  if v_guest is null then raise exception 'Authentication required'; end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array'
     or jsonb_array_length(p_items) = 0
     or jsonb_array_length(p_items) > 100 then
    raise exception 'Invalid grocery item list';
  end if;

  select a.owner_id into v_owner
  from public.reservations r
  join public.apartments a on a.id = r.apartment_id
  where r.id = p_reservation_id and r.guest_id = v_guest
    and r.status not in ('cancelled', 'declined', 'checked_out');

  if v_owner is null then raise exception 'Reservation not found'; end if;

  insert into public.reservation_grocery_orders(
    reservation_id, guest_id, owner_id, provider, items, deadline
  )
  values (
    p_reservation_id, v_guest, v_owner, 'optogo', p_items, p_deadline
  )
  returning id into v_order_id;

  insert into public.reservation_events(reservation_id, actor_id, event_type, message)
  values (p_reservation_id, v_guest, 'grocery_order_requested',
          'Гость отправил список продуктов на согласование');

  insert into public.owner_notifications(owner_id, reservation_id, notification_type, title, body)
  values (v_owner, p_reservation_id, 'grocery_order', 'Новый заказ продуктов',
          'Гость отправил список продуктов на согласование');

  return v_order_id;
end;
$$;

revoke all on function public.guest_create_grocery_order(uuid,jsonb,timestamptz) from public;
grant execute on function public.guest_create_grocery_order(uuid,jsonb,timestamptz) to authenticated;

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
  if v_owner is null then raise exception 'Authentication required'; end if;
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

revoke all on function public.owner_quote_grocery_order(uuid,bigint,text) from public;
grant execute on function public.owner_quote_grocery_order(uuid,bigint,text) to authenticated;

create or replace function public.guest_decide_grocery_quote(
  p_order_id uuid,
  p_accept boolean
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_guest uuid := auth.uid();
  v_reservation_id uuid;
begin
  if v_guest is null then raise exception 'Authentication required'; end if;

  update public.reservation_grocery_orders
  set quote_status = case when p_accept then 'accepted' else 'declined' end,
      updated_at = now()
  where id = p_order_id and guest_id = v_guest and quote_status = 'quoted'
    and customer_quote_total is not null
  returning reservation_id into v_reservation_id;

  if v_reservation_id is null then raise exception 'Quote not found or already processed'; end if;

  insert into public.reservation_events(reservation_id, actor_id, event_type, message)
  values (v_reservation_id, v_guest,
          case when p_accept then 'grocery_quote_accepted' else 'grocery_quote_declined' end,
          case when p_accept then 'Гость принял предложение по продуктам' else 'Гость отклонил предложение по продуктам' end);
end;
$$;

revoke all on function public.guest_decide_grocery_quote(uuid,boolean) from public;
grant execute on function public.guest_decide_grocery_quote(uuid,boolean) to authenticated;
