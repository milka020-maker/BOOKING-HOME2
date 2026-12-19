-- Booking Home: OptoGo-only grocery quotes and private Booking Home support requests.
-- Apply after 202612180001_grocery_notifications_turnover.sql.

alter table public.reservation_grocery_orders
  add column if not exists procurement_cost bigint check(procurement_cost is null or procurement_cost>=0),
  add column if not exists price_source text,
  add column if not exists source_checked_at timestamptz,
  add column if not exists source_verified boolean not null default false,
  add column if not exists customer_quote_total bigint check(customer_quote_total is null or customer_quote_total>=0),
  add column if not exists quote_status text not null default 'not_sent'
    check(quote_status in ('not_sent','pending_guest','accepted','declined','expired'));

comment on column public.reservation_grocery_orders.procurement_cost is
  'Private OptoGo acquisition total in UZS. Never expose through guest-facing views or RPC responses.';
comment on column public.reservation_grocery_orders.customer_quote_total is
  'Final customer amount including the 30 percent markup and any disclosed service fee.';

-- Contact details belong to Booking Home, never to an individual apartment owner.
alter table public.platform_settings
  add column if not exists support_phone text not null default '',
  add column if not exists support_whatsapp_url text not null default '',
  add column if not exists support_telegram_url text not null default '';

create or replace function public.get_booking_home_support_contact()
returns jsonb language sql stable security definer set search_path=public
as $$
  select jsonb_build_object(
    'phone',coalesce(support_phone,''),
    'whatsapp_url',coalesce(support_whatsapp_url,''),
    'telegram_url',coalesce(support_telegram_url,'')
  ) from public.platform_settings where id=true;
$$;
revoke all on function public.get_booking_home_support_contact() from public;
grant execute on function public.get_booking_home_support_contact() to anon,authenticated;

create or replace function public.admin_set_booking_home_support_contact(
  p_phone text,p_whatsapp_url text default '',p_telegram_url text default ''
) returns void language plpgsql security definer set search_path=public
as $$
begin
  if not public.is_current_user_admin() then raise exception 'Admin access required'; end if;
  if length(coalesce(p_phone,''))>40 or length(coalesce(p_whatsapp_url,''))>300 or length(coalesce(p_telegram_url,''))>300 then
    raise exception 'Support contact value is too long';
  end if;
  update public.platform_settings set support_phone=trim(coalesce(p_phone,'')),
    support_whatsapp_url=trim(coalesce(p_whatsapp_url,'')),
    support_telegram_url=trim(coalesce(p_telegram_url,'')),updated_at=now()
  where id=true;
end;
$$;
revoke all on function public.admin_set_booking_home_support_contact(text,text,text) from public;
grant execute on function public.admin_set_booking_home_support_contact(text,text,text) to authenticated;

create table if not exists public.grocery_support_requests (
  id uuid primary key default gen_random_uuid(),
  reservation_id uuid not null references public.reservations(id) on delete cascade,
  apartment_id uuid not null references public.apartments(id) on delete cascade,
  guest_id uuid not null references public.profiles(id) on delete cascade,
  owner_id uuid not null references public.profiles(id) on delete cascade,
  product_name text not null check(length(trim(product_name)) between 1 and 120),
  details text not null default '' check(length(details)<=1000),
  quantity text not null default '1' check(length(quantity)<=40),
  status text not null default 'new'
    check(status in ('new','sent_to_owner','owner_replied','resolved','cancelled')),
  owner_reply text not null default '' check(length(owner_reply)<=1000),
  support_note text not null default '' check(length(support_note)<=1000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists grocery_support_requests_owner_status_idx
  on public.grocery_support_requests(owner_id,status,created_at desc);
alter table public.grocery_support_requests enable row level security;
drop policy if exists "participants read grocery support requests" on public.grocery_support_requests;
create policy "participants read grocery support requests" on public.grocery_support_requests
for select to authenticated using(guest_id=auth.uid() or owner_id=auth.uid() or public.is_current_user_admin());

create or replace function public.create_grocery_support_request(
  p_reservation_id uuid,p_product_name text,p_quantity text default '1',p_details text default ''
) returns uuid language plpgsql security definer set search_path=public
as $$
declare v_uid uuid:=auth.uid(); v_res public.reservations%rowtype; v_owner uuid; v_id uuid;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if length(trim(coalesce(p_product_name,''))) not between 1 and 120 or length(coalesce(p_details,''))>1000 or length(coalesce(p_quantity,''))>40 then
    raise exception 'Проверьте название, количество и описание товара';
  end if;
  select * into v_res from public.reservations where id=p_reservation_id and guest_id=v_uid for update;
  if not found or v_res.status not in ('requested','confirmed') then raise exception 'Запрос недоступен для этого бронирования'; end if;
  select owner_id into v_owner from public.apartments where id=v_res.apartment_id;
  insert into public.grocery_support_requests(reservation_id,apartment_id,guest_id,owner_id,product_name,quantity,details)
  values(p_reservation_id,v_res.apartment_id,v_uid,v_owner,trim(p_product_name),coalesce(nullif(trim(p_quantity),''),'1'),trim(coalesce(p_details,'')))
  returning id into v_id;
  perform public.enqueue_owner_notification(v_owner,p_reservation_id,'grocery:missing:'||v_id::text,
    'Гость ищет товар вне каталога','Запрос на товар: '||trim(p_product_name)||'. Ответьте через приложение, не передавая личный номер гостю.',
    now(),jsonb_build_object('type','grocery_missing_item','request_id',v_id,'reservation_id',p_reservation_id));
  return v_id;
end;
$$;
revoke all on function public.create_grocery_support_request(uuid,text,text,text) from public;
grant execute on function public.create_grocery_support_request(uuid,text,text,text) to authenticated;

create or replace function public.owner_reply_grocery_support_request(p_request_id uuid,p_reply text)
returns void language plpgsql security definer set search_path=public
as $$
declare v_req public.grocery_support_requests%rowtype;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  select * into v_req from public.grocery_support_requests where id=p_request_id for update;
  if not found or (v_req.owner_id<>auth.uid() and not public.is_current_user_admin()) then raise exception 'Request not found'; end if;
  if length(trim(coalesce(p_reply,''))) not between 1 and 1000 then raise exception 'Добавьте ответ';
  end if;
  update public.grocery_support_requests set owner_reply=trim(p_reply),status='owner_replied',updated_at=now() where id=p_request_id;
end;
$$;
revoke all on function public.owner_reply_grocery_support_request(uuid,text) from public;
grant execute on function public.owner_reply_grocery_support_request(uuid,text) to authenticated;

-- Owner enters the checked OptoGo acquisition total. The server calculates the 30% markup.
-- No live OptoGo API is implied: the source must be checked and confirmed by an operator.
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
  update public.reservation_grocery_orders set
    procurement_cost=p_optogo_cost_total,price_source='OptoGo',source_checked_at=p_source_checked_at,
    source_verified=true,approved_products_total=v_retail,service_fee=p_service_fee,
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
declare v_uid uuid:=auth.uid(); v_order public.reservation_grocery_orders%rowtype;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  select * into v_order from public.reservation_grocery_orders where id=p_order_id for update;
  if not found or v_order.guest_id<>v_uid then raise exception 'Заказ не найден'; end if;
  if v_order.quote_status<>'pending_guest' or v_order.source_verified is not true or v_order.customer_quote_total is null then
    raise exception 'Нет актуального предложения для подтверждения';
  end if;
  if v_order.source_checked_at<now()-interval '24 hours' then
    update public.reservation_grocery_orders set quote_status='expired',updated_at=now() where id=p_order_id;
    raise exception 'Цена устарела. Запросите новый расчёт';
  end if;
  if p_accept then
    update public.reservation_grocery_orders set quote_status='accepted',status='accepted',updated_at=now() where id=p_order_id;
    update public.reservations set
      services_total=services_total+v_order.customer_quote_total,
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

-- Prevent direct table writes from clients; quote and support changes must go through checked RPCs.
revoke insert,update,delete on public.grocery_support_requests from anon,authenticated;
revoke update on public.reservation_grocery_orders from anon,authenticated;

-- Guest-safe projection: procurement cost, OptoGo source metadata and margin never leave the database.
create or replace function public.guest_list_grocery_orders()
returns table(
  id uuid,reservation_id uuid,items jsonb,customer_quote_total bigint,
  quote_status text,status text,deadline timestamptz,owner_note text,created_at timestamptz
) language sql stable security definer set search_path=public
as $$
  select g.id,g.reservation_id,g.items,g.customer_quote_total,g.quote_status,g.status,
         g.deadline,g.owner_note,g.created_at
  from public.reservation_grocery_orders g
  where g.guest_id=auth.uid()
  order by g.created_at desc;
$$;
revoke all on function public.guest_list_grocery_orders() from public;
grant execute on function public.guest_list_grocery_orders() to authenticated;

revoke execute on function public.owner_update_grocery_order(uuid,text,bigint,bigint,text) from authenticated;
create or replace function public.owner_advance_grocery_order(p_order_id uuid,p_status text)
returns void language plpgsql security definer set search_path=public
as $$
declare v_order public.reservation_grocery_orders%rowtype;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  select * into v_order from public.reservation_grocery_orders where id=p_order_id for update;
  if not found or v_order.owner_id<>auth.uid() then raise exception 'Заказ не найден'; end if;
  if v_order.quote_status<>'accepted' then raise exception 'Сначала дождитесь согласия гостя с итоговой ценой'; end if;
  if p_status not in ('preparing','ready') then raise exception 'Недопустимый статус'; end if;
  if (p_status='preparing' and v_order.status<>'accepted') or (p_status='ready' and v_order.status<>'preparing') then
    raise exception 'Недопустимый переход статуса';
  end if;
  update public.reservation_grocery_orders set status=p_status,updated_at=now() where id=p_order_id;
  perform public.enqueue_owner_notification(v_order.guest_id,v_order.reservation_id,
    'grocery:progress:'||p_order_id::text||':'||p_status,
    'Обновление заказа продуктов',
    case p_status when 'preparing' then 'Владелец начал собирать подтверждённые продукты.' else 'Продукты подготовлены к вашему приезду.' end,
    now(),jsonb_build_object('type','grocery_status','grocery_order_id',p_order_id,'status',p_status));
end;
$$;
revoke all on function public.owner_advance_grocery_order(uuid,text) from public;
grant execute on function public.owner_advance_grocery_order(uuid,text) to authenticated;
