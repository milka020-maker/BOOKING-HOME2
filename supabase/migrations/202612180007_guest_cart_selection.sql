-- Let the guest include or remove an already accepted shop basket before payment.
alter table public.reservation_grocery_orders
  add column if not exists included_in_booking boolean not null default false;
update public.reservation_grocery_orders
set included_in_booking=true
where quote_status='accepted' and customer_quote_total is not null;

create or replace function public.guest_select_grocery_quote(p_order_id uuid,p_selected boolean)
returns void language plpgsql security definer set search_path=public
as $$
declare v_uid uuid:=auth.uid(); v_order public.reservation_grocery_orders%rowtype; v_reservation public.reservations%rowtype; v_delta bigint;
begin
 if v_uid is null then raise exception 'Authentication required'; end if;
 select * into v_order from public.reservation_grocery_orders where id=p_order_id for update;
 if not found or v_order.guest_id<>v_uid then raise exception 'Заказ не найден'; end if;
 if v_order.quote_status<>'accepted' or v_order.customer_quote_total is null then raise exception 'Сначала подтвердите предложение по продуктам'; end if;
 select * into v_reservation
 from public.reservations
 where id=v_order.reservation_id and guest_id=v_uid
 for update;
 if not found then raise exception 'Бронирование не найдено'; end if;
 if v_reservation.payment_status in ('paid','refunded')
    or v_reservation.status in ('cancelled','declined','checked_out') then
   raise exception 'Нельзя изменять состав оплаченного или завершённого бронирования';
 end if;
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

-- Include only the selection flag in the guest-safe order projection.
drop function if exists public.guest_list_grocery_orders();
create function public.guest_list_grocery_orders()
returns table(id uuid,reservation_id uuid,items jsonb,customer_quote_total bigint,quote_status text,status text,deadline timestamptz,created_at timestamptz,included_in_booking boolean)
language sql stable security definer set search_path=public
as $$
 select g.id,g.reservation_id,g.items,g.customer_quote_total,g.quote_status,g.status,g.deadline,g.created_at,g.included_in_booking
 from public.reservation_grocery_orders g where g.guest_id=auth.uid() order by g.created_at desc;
$$;
revoke all on function public.guest_list_grocery_orders() from public;
grant execute on function public.guest_list_grocery_orders() to authenticated;
