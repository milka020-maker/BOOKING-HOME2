-- Item-level OptoGo checks. Guest sees match flags and one final total only.
alter table public.reservation_grocery_procurement
  add column if not exists item_costs jsonb not null default '[]'::jsonb;

create or replace function public.owner_submit_grocery_quote_items(
 p_order_id uuid,p_products jsonb,p_source_checked_at timestamptz,
 p_service_fee bigint default 0,p_owner_note text default ''
) returns void language plpgsql security definer set search_path=public
as $$
declare
 v_uid uuid:=auth.uid(); v_order public.reservation_grocery_orders%rowtype;
 v_item jsonb; v_original jsonb; v_index integer:=0; v_count integer;
 v_cost numeric:=0; v_retail bigint; v_quote bigint; v_guest_items jsonb:='[]'::jsonb;
begin
 if v_uid is null then raise exception 'Authentication required'; end if;
 select * into v_order from public.reservation_grocery_orders where id=p_order_id for update;
 if not found or v_order.owner_id<>v_uid then raise exception 'Заказ не найден'; end if;
 if not exists(select 1 from public.reservations r where r.id=v_order.reservation_id and r.status in ('requested','confirmed') and coalesce(r.payment_status,'pending')<>'paid') then raise exception 'Бронирование уже закрыто для изменения заказа'; end if;
 if v_order.status not in ('requested','accepted') then raise exception 'Нельзя изменить цену на этом этапе'; end if;
 if jsonb_typeof(p_products)<>'array' or jsonb_array_length(p_products)<1 or jsonb_array_length(p_products)>30 then raise exception 'Проверьте список товаров'; end if;
 if p_service_fee<0 or p_source_checked_at is null or p_source_checked_at>now() or p_source_checked_at<now()-interval '24 hours' then raise exception 'Проверьте актуальность цен OptoGo'; end if;
 if length(coalesce(p_owner_note,''))>1000 then raise exception 'Комментарий слишком длинный'; end if;
 select count(*) into v_count from jsonb_array_elements(v_order.items);
 if jsonb_array_length(p_products)<>v_count then raise exception 'Количество позиций не совпадает с заказом гостя'; end if;
 for v_item in select value from jsonb_array_elements(p_products) loop
   v_original:=v_order.items->v_index;
   if trim(coalesce(v_item->>'name',''))<>trim(coalesce(v_original->>'name','')) or
      coalesce((v_item->>'quantity')::numeric,0)<>coalesce((v_original->>'quantity')::numeric,0) then
     raise exception 'Название или количество товара изменилось. Обновите расчёт';
   end if;
   if coalesce((v_item->>'matched')::boolean,false) then
     if coalesce((v_item->>'unit_price')::numeric,0)<=0 then raise exception 'Для найденного товара укажите цену OptoGo'; end if;
     v_cost:=v_cost+(v_item->>'unit_price')::numeric*(v_item->>'quantity')::numeric;
     v_guest_items:=v_guest_items||jsonb_build_array(jsonb_build_object('name',v_item->>'name','quantity',v_item->'quantity','matched',true));
   else
     v_guest_items:=v_guest_items||jsonb_build_array(jsonb_build_object('name',v_item->>'name','quantity',v_item->'quantity','matched',false));
   end if;
   v_index:=v_index+1;
 end loop;
 if v_cost<=0 then
   update public.reservation_grocery_orders set items=v_guest_items,customer_quote_total=null,quote_status='not_sent',updated_at=now() where id=p_order_id;
   return;
 end if;
 v_retail:=round(v_cost*1.30)::bigint;
 v_quote:=v_retail+p_service_fee;
 insert into public.reservation_grocery_procurement(
   grocery_order_id,owner_id,procurement_cost,price_source,source_checked_at,source_verified,
   customer_products_total,service_fee,owner_note,item_costs,updated_at
 ) values(p_order_id,v_uid,round(v_cost)::bigint,'OptoGo',p_source_checked_at,true,v_retail,p_service_fee,coalesce(p_owner_note,''),p_products,now())
 on conflict(grocery_order_id) do update set procurement_cost=excluded.procurement_cost,price_source='OptoGo',
   source_checked_at=excluded.source_checked_at,source_verified=true,customer_products_total=excluded.customer_products_total,
   service_fee=excluded.service_fee,owner_note=excluded.owner_note,item_costs=excluded.item_costs,updated_at=now();
 update public.reservation_grocery_orders set items=v_guest_items,customer_quote_total=v_quote,
   quote_status='pending_guest',status='requested',included_in_booking=false,updated_at=now() where id=p_order_id;
end;
$$;
revoke all on function public.owner_submit_grocery_quote_items(uuid,jsonb,timestamptz,bigint,text) from public;
grant execute on function public.owner_submit_grocery_quote_items(uuid,jsonb,timestamptz,bigint,text) to authenticated;

-- Remove the previous aggregate-only owner quote path; all new quotes must be item-checked.
drop function if exists public.owner_submit_grocery_quote(uuid,bigint,timestamptz,bigint,text);
