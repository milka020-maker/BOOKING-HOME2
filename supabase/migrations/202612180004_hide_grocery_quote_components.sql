-- Hide quote components and owner-only notes from the guest-readable order row.
alter table public.reservation_grocery_procurement
  add column if not exists customer_products_total bigint not null default 0 check(customer_products_total>=0),
  add column if not exists service_fee bigint not null default 0 check(service_fee>=0),
  add column if not exists owner_note text not null default '';

alter table public.reservation_grocery_orders
  drop column if exists approved_products_total,
  drop column if exists service_fee,
  drop column if exists owner_note;

drop function if exists public.owner_update_grocery_order(uuid,text,bigint,bigint,text);

create or replace function public.owner_submit_grocery_quote(
  p_order_id uuid,p_optogo_cost_total bigint,p_source_checked_at timestamptz,
  p_service_fee bigint default 0,p_owner_note text default ''
) returns void language plpgsql security definer set search_path=public
as $$
declare v_uid uuid:=auth.uid(); v_order public.reservation_grocery_orders%rowtype; v_retail bigint; v_quote bigint;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  select * into v_order from public.reservation_grocery_orders where id=p_order_id for update;
  if not found or v_order.owner_id<>v_uid then raise exception 'Заказ не найден'; end if;
  if v_order.status not in ('requested','accepted') then raise exception 'Нельзя изменить цену на этом этапе'; end if;
  if p_optogo_cost_total<0 or p_service_fee<0 or p_source_checked_at is null or p_source_checked_at>now() then
    raise exception 'Укажите проверенную цену OptoGo и дату проверки';
  end if;
  if p_source_checked_at<now()-interval '24 hours' then raise exception 'Цена OptoGo устарела. Проверьте её заново'; end if;
  if length(coalesce(p_owner_note,''))>1000 then raise exception 'Комментарий слишком длинный'; end if;
  v_retail:=round(p_optogo_cost_total*1.30)::bigint;
  v_quote:=v_retail+p_service_fee;
  insert into public.reservation_grocery_procurement(
    grocery_order_id,owner_id,procurement_cost,price_source,source_checked_at,source_verified,
    customer_products_total,service_fee,owner_note,updated_at
  ) values(p_order_id,v_uid,p_optogo_cost_total,'OptoGo',p_source_checked_at,true,v_retail,p_service_fee,coalesce(p_owner_note,''),now())
  on conflict(grocery_order_id) do update set
    procurement_cost=excluded.procurement_cost,price_source='OptoGo',source_checked_at=excluded.source_checked_at,
    source_verified=true,customer_products_total=excluded.customer_products_total,
    service_fee=excluded.service_fee,owner_note=excluded.owner_note,updated_at=now();
  update public.reservation_grocery_orders set customer_quote_total=v_quote,
    quote_status='pending_guest',status='requested',updated_at=now() where id=p_order_id;
  perform public.enqueue_owner_notification(v_order.guest_id,v_order.reservation_id,
    'grocery:quote:'||p_order_id::text||':'||extract(epoch from now())::bigint::text,
    'Готов расчёт продуктов','В приложении доступна итоговая стоимость заказа продуктов. Проверьте предложение и подтвердите его.',
    now(),jsonb_build_object('type','grocery_quote','grocery_order_id',p_order_id));
end;
$$;
revoke all on function public.owner_submit_grocery_quote(uuid,bigint,timestamptz,bigint,text) from public;
grant execute on function public.owner_submit_grocery_quote(uuid,bigint,timestamptz,bigint,text) to authenticated;
