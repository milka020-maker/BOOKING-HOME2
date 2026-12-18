-- Booking Home: grocery requests, owner notification queue, turnover tasks and listing amenities.
-- Apply after 202612170005_weather_forecast_cache.sql.

alter table public.apartments
  add column if not exists amenities text[] not null default '{}';
comment on column public.apartments.amenities is
  'Owner-managed listing features shown to guests; owner edits remain subject to moderation.';

-- The existing payout ledger calculates commission on reservations.total.
-- Set the explicitly requested 30% rate where no administrator value exists.
update public.platform_settings set commission_bps=3000,updated_at=now()
where id=true;
comment on column public.platform_settings.commission_bps is
  'Platform commission in basis points. Current payout calculation applies it to reservation.total.';

create table if not exists public.reservation_grocery_orders (
  id uuid primary key default gen_random_uuid(),
  reservation_id uuid not null references public.reservations(id) on delete cascade,
  apartment_id uuid not null references public.apartments(id) on delete cascade,
  guest_id uuid not null references public.profiles(id),
  owner_id uuid not null references public.profiles(id),
  items jsonb not null check(jsonb_typeof(items)='array' and jsonb_array_length(items) between 1 and 30),
  requested_budget bigint check(requested_budget is null or requested_budget>=0),
  estimated_products_total bigint not null default 0 check(estimated_products_total>=0),
  approved_products_total bigint check(approved_products_total is null or approved_products_total>=0),
  service_fee bigint not null default 0 check(service_fee>=0),
  deadline timestamptz,
  status text not null default 'requested'
    check(status in ('requested','accepted','preparing','ready','declined','cancelled')),
  owner_note text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists grocery_orders_owner_status_idx
  on public.reservation_grocery_orders(owner_id,status,deadline);
create index if not exists grocery_orders_reservation_idx
  on public.reservation_grocery_orders(reservation_id,created_at desc);
alter table public.reservation_grocery_orders enable row level security;
drop policy if exists "participants read grocery orders" on public.reservation_grocery_orders;
create policy "participants read grocery orders" on public.reservation_grocery_orders
for select to authenticated using(guest_id=auth.uid() or owner_id=auth.uid());

create table if not exists public.owner_notification_queue (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  reservation_id uuid references public.reservations(id) on delete cascade,
  event_key text not null,
  title text not null,
  body text not null,
  payload jsonb not null default '{}'::jsonb,
  due_at timestamptz not null default now(),
  delivered_at timestamptz,
  acknowledged_at timestamptz,
  attempts integer not null default 0,
  created_at timestamptz not null default now(),
  unique(owner_id,event_key)
);
create index if not exists owner_notification_due_idx
  on public.owner_notification_queue(owner_id,due_at,acknowledged_at);
alter table public.owner_notification_queue enable row level security;
drop policy if exists "owners read own notifications" on public.owner_notification_queue;
create policy "owners read own notifications" on public.owner_notification_queue
for select to authenticated using(owner_id=auth.uid() or exists(
  select 1 from public.reservations r where r.id=reservation_id and r.guest_id=auth.uid()
));
drop policy if exists "owners acknowledge own notifications" on public.owner_notification_queue;
create policy "owners acknowledge own notifications" on public.owner_notification_queue
for update to authenticated using(owner_id=auth.uid()) with check(owner_id=auth.uid());

create or replace function public.enqueue_owner_notification(
  p_owner_id uuid,p_reservation_id uuid,p_event_key text,p_title text,p_body text,
  p_due_at timestamptz default now(),p_payload jsonb default '{}'::jsonb
) returns void
language plpgsql security definer set search_path=public
as $$
begin
  insert into public.owner_notification_queue(owner_id,reservation_id,event_key,title,body,due_at,payload)
  values(p_owner_id,p_reservation_id,p_event_key,p_title,p_body,coalesce(p_due_at,now()),coalesce(p_payload,'{}'::jsonb))
  on conflict(owner_id,event_key) do nothing;
end;
$$;
revoke all on function public.enqueue_owner_notification(uuid,uuid,text,text,text,timestamptz,jsonb) from public;

create or replace function public.booking_owner_notifications()
returns trigger language plpgsql security definer set search_path=public
as $$
declare v_owner uuid; v_title text; v_city text;
begin
  select a.owner_id,a.title,a.city into v_owner,v_title,v_city
  from public.apartments a where a.id=new.apartment_id;
  if tg_op='INSERT' then
    perform public.enqueue_owner_notification(v_owner,new.id,'booking:new:'||new.id::text,
      'Новое бронирование',
      'Новая заявка: '||v_title||', '||v_city||'. Заезд: '||to_char(new.check_in at time zone 'Asia/Tashkent','DD.MM.YYYY HH24:MI')||'. Выезд: '||to_char(new.check_out at time zone 'Asia/Tashkent','DD.MM.YYYY HH24:MI')||'. Гостей: '||new.guest_count,
      now(),jsonb_build_object('type','booking_new','reservation_id',new.id));
    perform public.enqueue_owner_notification(v_owner,new.id,'booking:reminder24:'||new.id::text,
      'Напоминание о заезде через сутки','Подготовьте квартиру и проверьте дополнительные услуги: '||v_title,
      new.check_in-interval '24 hours',jsonb_build_object('type','arrival_reminder','reservation_id',new.id));
    perform public.enqueue_owner_notification(v_owner,new.id,'booking:reminder3:'||new.id::text,
      'Скоро заезд','До заезда около трёх часов. Проверьте готовность квартиры: '||v_title,
      new.check_in-interval '3 hours',jsonb_build_object('type','arrival_urgent','reservation_id',new.id));
    perform public.enqueue_owner_notification(v_owner,new.id,'booking:checkout2:'||new.id::text,
      'Скоро выезд гостя','Подготовьте уборку и смену белья после выезда: '||v_title,
      new.check_out-interval '2 hours',jsonb_build_object('type','checkout_reminder','reservation_id',new.id));
    perform public.enqueue_owner_notification(v_owner,new.id,'booking:checkout:'||new.id::text,
      'Время выезда','Проверьте выезд гостя и начните уборку квартиры: '||v_title,
      new.check_out,jsonb_build_object('type','checkout_due','reservation_id',new.id));
  elsif tg_op='UPDATE' and (old.status is distinct from new.status or old.check_in is distinct from new.check_in or old.check_out is distinct from new.check_out) then
    perform public.enqueue_owner_notification(v_owner,new.id,'booking:update:'||new.id::text||':'||extract(epoch from new.updated_at)::bigint::text,
      'Изменение бронирования','Статус или даты бронирования изменились: '||v_title||'. Новый статус: '||new.status::text,
      now(),jsonb_build_object('type','booking_changed','reservation_id',new.id,'status',new.status));
    if new.status in ('cancelled','declined') then
      update public.owner_notification_queue set acknowledged_at=now()
      where reservation_id=new.id and (event_key like 'booking:reminder%' or event_key like 'booking:checkout%');
    elsif old.check_in is distinct from new.check_in or old.check_out is distinct from new.check_out then
      update public.owner_notification_queue set due_at=new.check_in-interval '24 hours',acknowledged_at=null,delivered_at=null
      where reservation_id=new.id and event_key='booking:reminder24:'||new.id::text;
      update public.owner_notification_queue set due_at=new.check_in-interval '3 hours',acknowledged_at=null,delivered_at=null
      where reservation_id=new.id and event_key='booking:reminder3:'||new.id::text;
      update public.owner_notification_queue set due_at=new.check_out-interval '2 hours',acknowledged_at=null,delivered_at=null
      where reservation_id=new.id and event_key='booking:checkout2:'||new.id::text;
      update public.owner_notification_queue set due_at=new.check_out,acknowledged_at=null,delivered_at=null
      where reservation_id=new.id and event_key='booking:checkout:'||new.id::text;
    end if;
    if new.status='checked_out' and old.status is distinct from new.status then
      insert into public.reservation_tasks(reservation_id,owner_id,title,details,due_at,status)
      values
       (new.id,v_owner,'Уборка квартиры','Убрать все помещения после выезда гостя.',now(),'pending'),
       (new.id,v_owner,'Смена белья и полотенец','Заменить постельное бельё и полотенца.',now(),'pending'),
       (new.id,v_owner,'Проверка квартиры','Проверить сантехнику, бытовую технику и комплектность.',now(),'pending'),
       (new.id,v_owner,'Пополнение запасов','Проверить расходники и заказанные продукты.',now(),'pending');
      perform public.enqueue_owner_notification(v_owner,new.id,'turnover:clean:'||new.id::text,
        'Начать подготовку квартиры','Гость отмечен как выехавший. Уборка, смена белья, проверка техники и пополнение запасов: '||v_title,
        now(),jsonb_build_object('type','turnover_task','reservation_id',new.id));
    end if;
  end if;
  return new;
end;
$$;
drop trigger if exists booking_owner_notifications_trigger on public.reservations;
create trigger booking_owner_notifications_trigger
after insert or update of status,check_in,check_out on public.reservations
for each row execute function public.booking_owner_notifications();

create or replace function public.create_grocery_order(
  p_reservation_id uuid,p_items jsonb,p_deadline timestamptz default null,p_budget bigint default null
) returns uuid
language plpgsql security definer set search_path=public
as $$
declare
  v_uid uuid:=auth.uid(); v_res public.reservations%rowtype; v_owner uuid;
  v_total bigint; v_id uuid; v_count integer;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if p_items is null or jsonb_typeof(p_items)<>'array' then
    raise exception 'Список продуктов должен быть массивом';
  end if;
  if jsonb_array_length(p_items)<1 or jsonb_array_length(p_items)>30 then
    raise exception 'Добавьте от 1 до 30 товаров';
  end if;
  if p_budget is not null and p_budget<0 then raise exception 'Некорректный бюджет'; end if;
  if p_deadline is not null and p_deadline<now() then raise exception 'Срок подготовки уже прошёл'; end if;
  if exists(select 1 from jsonb_array_elements(p_items) x where
    length(trim(coalesce(x.value->>'name','')))=0 or length(x.value->>'name')>120 or
    coalesce((x.value->>'quantity')::numeric,0)<=0 or coalesce((x.value->>'quantity')::numeric,0)>100 or
    coalesce((x.value->>'estimated_unit_price')::numeric,0)<0) then
    raise exception 'Проверьте названия, количество и ориентировочные цены товаров';
  end if;
  select * into v_res from public.reservations where id=p_reservation_id for update;
  if not found or v_res.guest_id<>v_uid or v_res.status not in ('requested','confirmed') then
    raise exception 'Заказ продуктов недоступен для этого бронирования';
  end if;
  select owner_id into v_owner from public.apartments where id=v_res.apartment_id;
  select coalesce(sum(round((x.value->>'quantity')::numeric*coalesce((x.value->>'estimated_unit_price')::numeric,0))),0)::bigint,
         count(*) into v_total,v_count
  from jsonb_array_elements(p_items) x;
  insert into public.reservation_grocery_orders(reservation_id,apartment_id,guest_id,owner_id,items,requested_budget,estimated_products_total,deadline)
  values(p_reservation_id,v_res.apartment_id,v_uid,v_owner,p_items,p_budget,v_total,p_deadline)
  returning id into v_id;
  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
  values(p_reservation_id,v_uid,'grocery_requested','Гость запросил подготовку продуктов ('||v_count||' позиций)');
  perform public.enqueue_owner_notification(v_owner,p_reservation_id,'grocery:new:'||v_id::text,
    'Заказ продуктов к бронированию',
    'Новый список продуктов ('||v_count||' позиций). Ориентировочная стоимость: '||v_total||' '||v_res.currency||'. Проверьте количество и срок подготовки.',
    now(),jsonb_build_object('type','grocery_order','grocery_order_id',v_id,'reservation_id',p_reservation_id,'items',p_items,'deadline',p_deadline));
  return v_id;
end;
$$;
revoke all on function public.create_grocery_order(uuid,jsonb,timestamptz,bigint) from public;
grant execute on function public.create_grocery_order(uuid,jsonb,timestamptz,bigint) to authenticated;

create or replace function public.owner_update_grocery_order(
  p_order_id uuid,p_status text,p_approved_products_total bigint default null,
  p_service_fee bigint default 0,p_owner_note text default ''
) returns void
language plpgsql security definer set search_path=public
as $$
declare v_uid uuid:=auth.uid(); v_order public.reservation_grocery_orders%rowtype;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  select * into v_order from public.reservation_grocery_orders where id=p_order_id for update;
  if not found or v_order.owner_id<>v_uid then raise exception 'Заказ не найден'; end if;
  if p_status not in ('accepted','preparing','ready','declined') then raise exception 'Недопустимый статус заказа'; end if;
  if p_service_fee<0 or (p_approved_products_total is not null and p_approved_products_total<0) then raise exception 'Некорректная стоимость'; end if;
  if length(coalesce(p_owner_note,''))>1000 then raise exception 'Комментарий слишком длинный'; end if;
  update public.reservation_grocery_orders set status=p_status,
    approved_products_total=coalesce(p_approved_products_total,approved_products_total),
    service_fee=p_service_fee,owner_note=coalesce(p_owner_note,''),updated_at=now()
  where id=p_order_id;
  perform public.enqueue_owner_notification(v_order.guest_id,v_order.reservation_id,
    'grocery:guest-update:'||p_order_id::text||':'||p_status,
    'Обновление заказа продуктов',
    case p_status when 'accepted' then 'Владелец принял заказ продуктов.' when 'preparing' then 'Владелец начал собирать продукты.' when 'ready' then 'Продукты подготовлены к вашему приезду.' else 'Владелец не может выполнить заказ продуктов.' end,
    now(),jsonb_build_object('type','grocery_status','grocery_order_id',p_order_id,'status',p_status,
      'products_total',p_approved_products_total,'service_fee',p_service_fee,'owner_note',p_owner_note));
end;
$$;
revoke all on function public.owner_update_grocery_order(uuid,text,bigint,bigint,text) from public;
grant execute on function public.owner_update_grocery_order(uuid,text,bigint,bigint,text) to authenticated;

create or replace function public.acknowledge_owner_notification(p_notification_id uuid)
returns void language plpgsql security definer set search_path=public
as $$
begin
  update public.owner_notification_queue set acknowledged_at=now()
  where id=p_notification_id and owner_id=auth.uid() and acknowledged_at is null;
  if not found then raise exception 'Notification not found or already acknowledged'; end if;
end;
$$;
revoke all on function public.acknowledge_owner_notification(uuid) from public;
grant execute on function public.acknowledge_owner_notification(uuid) to authenticated;

-- Reminders are queued at booking creation. Acknowledge them in the Owner app to stop repeats.
-- The scheduler creates turnover tasks only after the owner confirms checkout in the booking status.
-- A real push provider must be configured before closed-app push delivery can be enabled.

-- Public photo bucket. Objects are stored under {owner_id}/{apartment_id}/...
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('apartment-photos','apartment-photos',true,10485760,array['image/jpeg','image/png','image/webp'])
on conflict(id) do update set public=true,file_size_limit=10485760,allowed_mime_types=array['image/jpeg','image/png','image/webp'];

drop policy if exists "owners upload own apartment photos" on storage.objects;
create policy "owners upload own apartment photos" on storage.objects
for insert to authenticated with check(
  bucket_id='apartment-photos' and (storage.foldername(name))[1]=auth.uid()::text
);
drop policy if exists "owners update own apartment photos" on storage.objects;
create policy "owners update own apartment photos" on storage.objects
for update to authenticated using(
  bucket_id='apartment-photos' and (storage.foldername(name))[1]=auth.uid()::text
) with check(
  bucket_id='apartment-photos' and (storage.foldername(name))[1]=auth.uid()::text
);
drop policy if exists "owners delete own apartment photos" on storage.objects;
create policy "owners delete own apartment photos" on storage.objects
for delete to authenticated using(
  bucket_id='apartment-photos' and (storage.foldername(name))[1]=auth.uid()::text
);
drop policy if exists "public read apartment photos" on storage.objects;
create policy "public read apartment photos" on storage.objects
for select to anon,authenticated using(bucket_id='apartment-photos');

-- The Owner app can fetch due items when opened. Closed-app push delivery requires a configured push provider.
alter publication supabase_realtime add table public.owner_notification_queue;
alter publication supabase_realtime add table public.reservation_grocery_orders;

create or replace function public.reservation_service_owner_notification()
returns trigger language plpgsql security definer set search_path=public
as $$
declare v_owner uuid; v_currency text;
begin
  select a.owner_id,r.currency into v_owner,v_currency
  from public.reservations r join public.apartments a on a.id=r.apartment_id
  where r.id=new.reservation_id;
  perform public.enqueue_owner_notification(v_owner,new.reservation_id,'service:new:'||new.id::text,
    'Заказ дополнительной услуги',
    'Гость заказал услугу: '||new.service_name||', количество: '||new.quantity||'. Детали: '||coalesce(new.guest_details,'не указаны')||'.',
    now(),jsonb_build_object('type','service_order','reservation_id',new.reservation_id,'service_name',new.service_name,'quantity',new.quantity,'guest_details',new.guest_details));
  return new;
end;
$$;
drop trigger if exists reservation_service_owner_notification_trigger on public.reservation_services;
create trigger reservation_service_owner_notification_trigger
after insert on public.reservation_services
for each row execute function public.reservation_service_owner_notification();

-- Repeat unacknowledged owner reminders in the app inbox every 45 minutes.
create extension if not exists pg_cron;
select cron.unschedule('booking-home-repeat-owner-reminders')
where exists(select 1 from cron.job where jobname='booking-home-repeat-owner-reminders');
select cron.schedule('booking-home-repeat-owner-reminders','*/45 * * * *',
  $$update public.owner_notification_queue
    set due_at=now(),attempts=attempts+1
    where acknowledged_at is null and due_at<=now()-interval '45 minutes' and attempts<8;$$
);

-- Listing edits are submitted for moderation. Owners cannot directly publish listings or self-approve.
alter table public.apartments
  add column if not exists review_status text not null default 'draft'
  check(review_status in ('draft','pending_review','approved','rejected'));
update public.apartments set review_status='approved' where active=true and review_status='draft';

create or replace function public.enforce_listing_moderation()
returns trigger language plpgsql set search_path=public
as $$
begin
  if coalesce(auth.role(),'')='service_role' or public.is_current_user_admin() then
    if new.active then new.review_status:='approved'; end if;
    return new;
  end if;
  if new.active then raise exception 'Объявление должно пройти модерацию перед публикацией'; end if;
  if new.review_status='approved' then raise exception 'Владелец не может самостоятельно одобрить объявление'; end if;
  return new;
end;
$$;
drop trigger if exists enforce_listing_moderation_trigger on public.apartments;
create trigger enforce_listing_moderation_trigger
before insert or update of active,review_status on public.apartments
for each row execute function public.enforce_listing_moderation();
