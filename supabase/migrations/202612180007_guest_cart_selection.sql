-- Let the guest include or remove an already accepted shop basket before payment.
alter table public.reservation_grocery_orders
  add column if not exists included_in_booking boolean not null default false;
update public.reservation_grocery_orders
set included_in_booking=true
where quote_status='accepted' and customer_quote_total is not null;

create or replace function public.guest_select_grocery_quote(p_order_id uuid,p_selected boolean)
returns void language plpgsql security definer set search_path=public
as $$
declare v_uid uuid:=auth.uid(); v_order public.reservation_grocery_orders%rowtype; v_delta bigint;
begin
 if v_uid is null then raise exception 'Authentication required'; end if;
 select * into v_order from public.reservation_grocery_orders where id=p_order_id for update;
 if not found or v_order.guest_id<>v_uid then raise exception 'Заказ не найден'; end if;
 if not exists(select 1 from public.reservations r where r.id=v_order.reservation_id and r.guest_id=v_uid and r.status in ('requested','confirmed') and coalesce(r.payment_status,'pending')<>'paid') then raise exception 'Бронирование уже закрыто для изменения заказа'; end if;
 if v_order.quote_status<>'accepted' or v_order.customer_quote_total is null then raise exception 'Сначала подтвердите предложение по продуктам'; end if;
 if p_selected=v_order.included_in_booking then return; end if;
 v_delta:=case when p_selected then v_order.customer_quote_total else -v_order.customer_quote_total end;
 update public.reservation_grocery_orders set included_in_booking=p_selected,updated_at=now() where id=p_order_id;
 update public.reservations set services_total=greatest(0,coalesce(services_total,0)+v_delta),
   total=greatest(0,coalesce(total,0)+v_delta),updated_at=now()
 where id=v_order.reservation_id and guest_id=v_uid;
 insert into public.reservation_events(reservation_id,actor_id,event_type,message)
 values(v_order.reservation_id,v_uid,case when p_selected then 'grocery_added_to_booking' else 'grocery_removed_from_booking' end,
   case when p_selected then 'Гость добавил заказ продуктов в итог бронирования' else 'Гость убрал заказ продуктов из итоговой суммы' end);
end;
$$;
revoke all on function public.guest_select_grocery_quote(uuid,boolean) from public;
grant execute on function public.guest_select_grocery_quote(uuid,boolean) to authenticated;

create or replace function public.guest_decide_grocery_quote(p_order_id uuid,p_accept boolean)
returns void language plpgsql security definer set search_path=public
as $$
declare v_uid uuid:=auth.uid(); v_order public.reservation_grocery_orders%rowtype; v_source_ok boolean; v_checked timestamptz;
begin
 if v_uid is null then raise exception 'Authentication required'; end if;
 select * into v_order from public.reservation_grocery_orders where id=p_order_id for update;
 if not found or v_order.guest_id<>v_uid then raise exception 'Заказ не найден'; end if;
 if not exists(select 1 from public.reservations r where r.id=v_order.reservation_id and r.guest_id=v_uid and r.status in ('requested','confirmed') and coalesce(r.payment_status,'pending')<>'paid') then raise exception 'Бронирование уже закрыто для изменения заказа'; end if;
 select source_verified,source_checked_at into v_source_ok,v_checked from public.reservation_grocery_procurement where grocery_order_id=p_order_id;
 if v_order.quote_status<>'pending_guest' or v_source_ok is not true or v_checked is null or v_order.customer_quote_total is null then raise exception 'Нет актуального предложения для подтверждения'; end if;
 if v_checked<now()-interval '24 hours' then update public.reservation_grocery_orders set quote_status='expired',updated_at=now() where id=p_order_id; return; end if;
 if p_accept then
   update public.reservation_grocery_orders set quote_status='accepted',status='accepted',included_in_booking=true,updated_at=now() where id=p_order_id;
   update public.reservations set services_total=coalesce(services_total,0)+v_order.customer_quote_total,total=coalesce(total,0)+v_order.customer_quote_total,updated_at=now() where id=v_order.reservation_id and guest_id=v_uid;
   insert into public.reservation_events(reservation_id,actor_id,event_type,message) values(v_order.reservation_id,v_uid,'grocery_quote_accepted','Гость подтвердил итоговую стоимость заказа продуктов');
 else
   update public.reservation_grocery_orders set quote_status='declined',status='cancelled',included_in_booking=false,updated_at=now() where id=p_order_id;
   insert into public.reservation_events(reservation_id,actor_id,event_type,message) values(v_order.reservation_id,v_uid,'grocery_quote_declined','Гость отклонил предложение по продуктам');
 end if;
end;
$$;
revoke all on function public.guest_decide_grocery_quote(uuid,boolean) from public;
grant execute on function public.guest_decide_grocery_quote(uuid,boolean) to authenticated;
