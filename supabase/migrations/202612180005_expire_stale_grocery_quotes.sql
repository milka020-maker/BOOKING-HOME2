-- Expire a stale quote without rolling back the status update.
create or replace function public.guest_decide_grocery_quote(p_order_id uuid,p_accept boolean)
returns void language plpgsql security definer set search_path=public
as $$
declare v_uid uuid:=auth.uid(); v_order public.reservation_grocery_orders%rowtype; v_source_ok boolean; v_checked timestamptz;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  select * into v_order from public.reservation_grocery_orders where id=p_order_id for update;
  if not found or v_order.guest_id<>v_uid then raise exception 'Заказ не найден'; end if;
  select source_verified,source_checked_at into v_source_ok,v_checked
  from public.reservation_grocery_procurement where grocery_order_id=p_order_id;
  if v_order.quote_status<>'pending_guest' or v_source_ok is not true or v_checked is null or v_order.customer_quote_total is null then
    raise exception 'Нет актуального предложения для подтверждения';
  end if;
  if v_checked<now()-interval '24 hours' then
    update public.reservation_grocery_orders set quote_status='expired',updated_at=now() where id=p_order_id;
    return;
  end if;
  if p_accept then
    update public.reservation_grocery_orders set quote_status='accepted',status='accepted',updated_at=now() where id=p_order_id;
    update public.reservations set services_total=services_total+v_order.customer_quote_total,
      total=total+v_order.customer_quote_total,updated_at=now()
    where id=v_order.reservation_id and guest_id=v_uid;
    insert into public.reservation_events(reservation_id,actor_id,event_type,message)
    values(v_order.reservation_id,v_uid,'grocery_quote_accepted','Гость подтвердил итоговую стоимость заказа продуктов');
  else
    update public.reservation_grocery_orders set quote_status='declined',status='cancelled',updated_at=now() where id=p_order_id;
    insert into public.reservation_events(reservation_id,actor_id,event_type,message)
    values(v_order.reservation_id,v_uid,'grocery_quote_declined','Гость отклонил предложение по продуктам');
  end if;
end;
$$;
revoke all on function public.guest_decide_grocery_quote(uuid,boolean) from public;
grant execute on function public.guest_decide_grocery_quote(uuid,boolean) to authenticated;
