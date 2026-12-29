-- BOOKING HOME PREMIUM: bind the agent's 30% product estimate to one exact guest order.
-- Update the order quote and reservation total atomically; no client can execute this RPC.
begin;

create or replace function public.apply_shopping_estimate_to_booking_order(
  p_reservation_id uuid,
  p_guest_id uuid,
  p_grocery_order_id uuid,
  p_supplier_subtotal bigint,
  p_product_total bigint
) returns bigint
language plpgsql
security definer
set search_path=public
as $$
declare
  v_res public.reservations%rowtype;
  v_order public.reservation_grocery_orders%rowtype;
  v_products_total bigint;
  v_booking_total bigint;
begin
  if auth.uid() is not null then
    raise exception 'Only trusted server may apply product estimates';
  end if;
  if p_supplier_subtotal is null or p_supplier_subtotal < 0
     or p_product_total is null or p_product_total < 0 then
    raise exception 'Invalid product estimate';
  end if;
  if p_product_total <> ceil(p_supplier_subtotal * 1.30)::bigint then
    raise exception 'Customer product total must include exactly 30 percent markup';
  end if;

  select * into v_res
  from public.reservations
  where id=p_reservation_id and guest_id=p_guest_id
  for update;
  if not found then raise exception 'Reservation not found'; end if;
  if v_res.payment_status in ('paid','refunded')
     or v_res.status in ('cancelled','declined','checked_out') then
    raise exception 'Reservation is no longer editable';
  end if;

  select * into v_order
  from public.reservation_grocery_orders
  where id=p_grocery_order_id
    and reservation_id=p_reservation_id
    and guest_id=p_guest_id
  for update;
  if not found then raise exception 'Product order not found or access denied'; end if;

  update public.reservation_grocery_orders
  set supplier_subtotal=p_supplier_subtotal,
      markup_percent=30.00,
      customer_quote_total=p_product_total,
      quote_status='requested',
      status='requested',
      updated_at=now()
  where id=p_grocery_order_id;

  select coalesce(sum(customer_quote_total),0)::bigint
  into v_products_total
  from public.reservation_grocery_orders
  where reservation_id=p_reservation_id
    and guest_id=p_guest_id
    and status not in ('declined','cancelled','expired')
    and customer_quote_total is not null;

  v_booking_total:=v_res.accommodation_total+v_res.services_total+v_products_total;
  update public.reservations
  set product_total=v_products_total,
      total=v_booking_total,
      updated_at=now()
  where id=p_reservation_id;

  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
  values(p_reservation_id,p_guest_id,'shopping_estimate_applied',
    'Ориентировочная стоимость конкретного заказа продуктов пересчитана с наценкой 30% и добавлена к бронированию');

  return v_booking_total;
end;
$$;

revoke all on function public.apply_shopping_estimate_to_booking_order(uuid,uuid,uuid,bigint,bigint)
  from public,anon,authenticated;
grant execute on function public.apply_shopping_estimate_to_booking_order(uuid,uuid,uuid,bigint,bigint)
  to service_role;

commit;
