-- Keep supplier procurement data out of the guest-readable reservation table.
create table if not exists public.reservation_grocery_procurement (
  grocery_order_id uuid primary key references public.reservation_grocery_orders(id) on delete cascade,
  owner_id uuid not null references public.profiles(id) on delete cascade,
  procurement_cost bigint not null check(procurement_cost>=0),
  price_source text not null check(price_source='OptoGo'),
  source_checked_at timestamptz not null,
  source_verified boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.reservation_grocery_procurement enable row level security;
drop policy if exists "owners read own grocery procurement" on public.reservation_grocery_procurement;
create policy "owners read own grocery procurement" on public.reservation_grocery_procurement
for select to authenticated using(owner_id=auth.uid() or public.is_current_user_admin());
revoke all on public.reservation_grocery_procurement from anon,authenticated;

-- Remove internal fields from the participant-readable order table.
alter table public.reservation_grocery_orders
  drop column if exists procurement_cost,
  drop column if exists price_source,
  drop column if exists source_checked_at,
  drop column if exists source_verified;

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
  if p_source_checked_at<now()-interval '24 hours' then raise exception 'Цена OptoGo устарела. Проверьте её заново';
  end if;
  if length(coalesce(p_owner_note,''))>1000 then raise exception 'Комментарий слишком длинный'; end if;
  v_retail:=round(p_optogo_cost_total*1.30)::bigint;
  v_quote:=v_retail+p_service_fee;
  insert into public.reservation_grocery_procurement(grocery_order_id,owner_id,procurement_cost,price_source,source_checked_at,source_verified,updated_at)
  values(p_order_id,v_uid,p_optogo_cost_total,'OptoGo',p_source_checked_at,true,now())
  on conflict(grocery_order_id) do update set procurement_cost=excluded.procurement_cost,
    price_source='OptoGo',source_checked_at=excluded.source_checked_at,source_verified=true,updated_at=now();
  update public.reservation_grocery_orders set approved_products_total=v_retail,service_fee=p_service_fee,
    customer_quote_total=v_quote,quote_status='pending_guest',status='requested',
    owner_note=coalesce(p_owner_note,''),updated_at=now()
  where id=p_order_id;
  perform public.enqueue_owner_notification(v_order.guest_id,v_order.reservation_id,
    'grocery:quote:'||p_order_id::text||':'||extract(epoch from now())::bigint::text,
    'Готов расчёт продуктов','В приложении доступна итоговая стоимость заказа продуктов. Проверьте предложение и подтвердите его.',
    now(),jsonb_build_object('type','grocery_quote','grocery_order_id',p_order_id));
end;
$$;
revoke all on function public.owner_submit_grocery_quote(uuid,bigint,timestamptz,bigint,text) from public;
grant execute on function public.owner_submit_grocery_quote(uuid,bigint,timestamptz,bigint,text) to authenticated;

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
    raise exception 'Цена устарела. Запросите новый расчёт';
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

-- Never trust guest-supplied prices; the initial request stores only names and quantities.
create or replace function public.create_grocery_order(
  p_reservation_id uuid,p_items jsonb,p_deadline timestamptz default null,p_budget bigint default null
) returns uuid language plpgsql security definer set search_path=public
as $$
declare v_uid uuid:=auth.uid(); v_res public.reservations%rowtype; v_owner uuid; v_id uuid; v_count integer;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if p_items is null or jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items)<1 or jsonb_array_length(p_items)>30 then
    raise exception 'Добавьте от 1 до 30 товаров';
  end if;
  if p_budget is not null and p_budget<0 then raise exception 'Некорректный бюджет'; end if;
  if p_deadline is not null and p_deadline<now() then raise exception 'Срок подготовки уже прошёл'; end if;
  if exists(select 1 from jsonb_array_elements(p_items) x where
    length(trim(coalesce(x.value->>'name','')))=0 or length(x.value->>'name')>120 or
    coalesce((x.value->>'quantity')::numeric,0)<=0 or coalesce((x.value->>'quantity')::numeric,0)>100) then
    raise exception 'Проверьте названия и количество товаров';
  end if;
  select * into v_res from public.reservations where id=p_reservation_id for update;
  if not found or v_res.guest_id<>v_uid or v_res.status not in ('requested','confirmed') then
    raise exception 'Заказ продуктов недоступен для этого бронирования';
  end if;
  select owner_id into v_owner from public.apartments where id=v_res.apartment_id;
  select count(*) into v_count from jsonb_array_elements(p_items);
  insert into public.reservation_grocery_orders(reservation_id,apartment_id,guest_id,owner_id,items,requested_budget,estimated_products_total,deadline)
  values(p_reservation_id,v_res.apartment_id,v_uid,v_owner,p_items,p_budget,0,p_deadline)
  returning id into v_id;
  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
  values(p_reservation_id,v_uid,'grocery_requested','Гость запросил подготовку продуктов ('||v_count||' позиций)');
  perform public.enqueue_owner_notification(v_owner,p_reservation_id,'grocery:new:'||v_id::text,
    'Заказ продуктов к бронированию','Новый список продуктов ('||v_count||' позиций). Проверьте наличие и актуальные цены в OptoGo.',
    now(),jsonb_build_object('type','grocery_order','grocery_order_id',v_id,'reservation_id',p_reservation_id,'items',p_items,'deadline',p_deadline));
  return v_id;
end;
$$;
revoke all on function public.create_grocery_order(uuid,jsonb,timestamptz,bigint) from public;
grant execute on function public.create_grocery_order(uuid,jsonb,timestamptz,bigint) to authenticated;

-- The customer-facing RPC intentionally returns no internal procurement fields.
drop function if exists public.guest_list_grocery_orders();
create function public.guest_list_grocery_orders()
returns table(id uuid,reservation_id uuid,items jsonb,customer_quote_total bigint,quote_status text,status text,deadline timestamptz,created_at timestamptz)
language sql stable security definer set search_path=public
as $$
  select g.id,g.reservation_id,g.items,g.customer_quote_total,g.quote_status,g.status,g.deadline,g.created_at
  from public.reservation_grocery_orders g where g.guest_id=auth.uid() order by g.created_at desc;
$$;
revoke all on function public.guest_list_grocery_orders() from public;
grant execute on function public.guest_list_grocery_orders() to authenticated;
