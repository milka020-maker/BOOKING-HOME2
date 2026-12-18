-- Booking Home: structured guest wishes (driver and guide) with individually selectable quotes.
create table if not exists public.reservation_wish_requests (
  id uuid primary key default gen_random_uuid(),
  reservation_id uuid not null references public.reservations(id) on delete cascade,
  apartment_id uuid not null references public.apartments(id) on delete cascade,
  guest_id uuid not null references public.profiles(id) on delete cascade,
  owner_id uuid not null references public.profiles(id) on delete cascade,
  category text not null check(category in ('driver_transfer','driver_city','guide')),
  details jsonb not null default '{}'::jsonb,
  quoted_price bigint check(quoted_price is null or quoted_price>=0),
  currency text not null default 'UZS',
  status text not null default 'requested' check(status in ('requested','quoted','accepted','declined')),
  selected boolean not null default false,
  quoted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists reservation_wish_owner_idx on public.reservation_wish_requests(owner_id,status,created_at desc);
create index if not exists reservation_wish_guest_idx on public.reservation_wish_requests(guest_id,reservation_id,created_at);
alter table public.reservation_wish_requests enable row level security;
drop policy if exists "participants read reservation wishes" on public.reservation_wish_requests;
create policy "participants read reservation wishes" on public.reservation_wish_requests
for select to authenticated using(guest_id=auth.uid() or owner_id=auth.uid() or public.is_current_user_admin());
revoke all on public.reservation_wish_requests from anon,authenticated;

create or replace function public.guest_create_wish_requests(p_reservation_id uuid,p_requests jsonb)
returns setof uuid language plpgsql security definer set search_path=public
as $$
declare v_uid uuid:=auth.uid(); v_res public.reservations%rowtype; v_owner uuid; v_item jsonb; v_id uuid; v_count integer:=0; v_category text;
begin
 if v_uid is null then raise exception 'Authentication required'; end if;
 if jsonb_typeof(p_requests)<>'array' or jsonb_array_length(p_requests)<1 or jsonb_array_length(p_requests)>10 then raise exception 'Добавьте запросы услуг'; end if;
 select * into v_res from public.reservations where id=p_reservation_id for update;
 if not found or v_res.guest_id<>v_uid or v_res.status not in ('requested','confirmed') then raise exception 'Бронирование недоступно'; end if;
 select owner_id into v_owner from public.apartments where id=v_res.apartment_id;
 for v_item in select value from jsonb_array_elements(p_requests) loop
   v_category:=v_item->>'category';
   if v_category not in ('driver_transfer','driver_city','guide') then raise exception 'Неизвестная категория желания'; end if;
   if jsonb_typeof(coalesce(v_item->'details','{}'::jsonb))<>'object' then raise exception 'Некорректные детали запроса'; end if;
   if length(v_item::text)>4000 then raise exception 'Слишком много данных в запросе'; end if;
   insert into public.reservation_wish_requests(reservation_id,apartment_id,guest_id,owner_id,category,details)
   values(p_reservation_id,v_res.apartment_id,v_uid,v_owner,v_category,coalesce(v_item->'details','{}'::jsonb))
   returning id into v_id;
   return next v_id;
   v_count:=v_count+1;
 end loop;
 perform public.enqueue_owner_notification(v_owner,p_reservation_id,'wishes:new:'||p_reservation_id::text||':'||extract(epoch from now())::bigint::text,
   'Новые пожелания гостя','Гость запросил услуги водителя или гида. Укажите стоимость каждой услуги.',
   now(),jsonb_build_object('type','guest_wishes','reservation_id',p_reservation_id,'count',v_count));
end;
$$;
revoke all on function public.guest_create_wish_requests(uuid,jsonb) from public;
grant execute on function public.guest_create_wish_requests(uuid,jsonb) to authenticated;

create or replace function public.owner_quote_wish_request(p_request_id uuid,p_price bigint)
returns void language plpgsql security definer set search_path=public
as $$
declare v_uid uuid:=auth.uid(); v_req public.reservation_wish_requests%rowtype;
begin
 if v_uid is null or p_price is null or p_price<0 then raise exception 'Укажите корректную цену'; end if;
 select * into v_req from public.reservation_wish_requests where id=p_request_id for update;
 if not found or v_req.owner_id<>v_uid then raise exception 'Запрос не найден'; end if;
 if not exists(select 1 from public.reservations r where r.id=v_req.reservation_id and r.status in ('requested','confirmed') and coalesce(r.payment_status,'pending')<>'paid') then raise exception 'Бронирование уже закрыто для изменения услуг'; end if;
 if v_req.status not in ('requested','quoted') then raise exception 'Нельзя изменить цену на этом этапе'; end if;
 update public.reservation_wish_requests set quoted_price=p_price,status='quoted',selected=false,quoted_at=now(),updated_at=now() where id=p_request_id;
end;
$$;
revoke all on function public.owner_quote_wish_request(uuid,bigint) from public;
grant execute on function public.owner_quote_wish_request(uuid,bigint) to authenticated;

create or replace function public.guest_select_wish_request(p_request_id uuid,p_selected boolean)
returns void language plpgsql security definer set search_path=public
as $$
declare v_uid uuid:=auth.uid(); v_req public.reservation_wish_requests%rowtype; v_delta bigint;
begin
 if v_uid is null then raise exception 'Authentication required'; end if;
 select * into v_req from public.reservation_wish_requests where id=p_request_id for update;
 if not found or v_req.guest_id<>v_uid then raise exception 'Запрос не найден'; end if;
 if not exists(select 1 from public.reservations r where r.id=v_req.reservation_id and r.guest_id=v_uid and r.status in ('requested','confirmed') and coalesce(r.payment_status,'pending')<>'paid') then raise exception 'Бронирование уже закрыто для изменения услуг'; end if;
 if v_req.status not in ('quoted','accepted') or v_req.quoted_price is null then raise exception 'Цена ещё не предложена владельцем'; end if;
 if p_selected and v_req.status='quoted' then
   update public.reservation_wish_requests set selected=true,status='accepted',updated_at=now() where id=p_request_id;
   v_delta:=v_req.quoted_price;
 elsif not p_selected and v_req.status='accepted' then
   update public.reservation_wish_requests set selected=false,status='quoted',updated_at=now() where id=p_request_id;
   v_delta:=-v_req.quoted_price;
 else return;
 end if;
 update public.reservations set services_total=greatest(0,coalesce(services_total,0)+v_delta),
   total=greatest(0,coalesce(total,0)+v_delta),updated_at=now()
 where id=v_req.reservation_id and guest_id=v_uid;
 insert into public.reservation_events(reservation_id,actor_id,event_type,message)
 values(v_req.reservation_id,v_uid,case when p_selected then 'wish_accepted' else 'wish_removed' end,
   case when p_selected then 'Гость добавил услугу в итог бронирования' else 'Гость убрал услугу из итоговой суммы' end);
end;
$$;
revoke all on function public.guest_select_wish_request(uuid,boolean) from public;
grant execute on function public.guest_select_wish_request(uuid,boolean) to authenticated;

create or replace function public.guest_list_wish_requests(p_reservation_id uuid)
returns table(id uuid,category text,details jsonb,quoted_price bigint,currency text,status text,selected boolean,quoted_at timestamptz)
language plpgsql stable security definer set search_path=public
as $$
begin
 if not exists(select 1 from public.reservations r where r.id=p_reservation_id and r.guest_id=auth.uid()) then raise exception 'Бронирование не найдено'; end if;
 return query select w.id,w.category,w.details,w.quoted_price,w.currency,w.status,w.selected,w.quoted_at
 from public.reservation_wish_requests w where w.reservation_id=p_reservation_id order by w.created_at;
end;
$$;
revoke all on function public.guest_list_wish_requests(uuid) from public;
grant execute on function public.guest_list_wish_requests(uuid) to authenticated;

create or replace function public.owner_list_wish_requests()
returns table(id uuid,reservation_id uuid,category text,details jsonb,quoted_price bigint,currency text,status text,created_at timestamptz,apartment_title text,check_in timestamptz,check_out timestamptz,guest_count integer)
language plpgsql stable security definer set search_path=public
as $$
begin
 return query select w.id,w.reservation_id,w.category,w.details,w.quoted_price,w.currency,w.status,w.created_at,a.title,r.check_in,r.check_out,r.guest_count
 from public.reservation_wish_requests w join public.apartments a on a.id=w.apartment_id join public.reservations r on r.id=w.reservation_id
 where w.owner_id=auth.uid() order by w.created_at desc limit 100;
end;
$$;
revoke all on function public.owner_list_wish_requests() from public;
grant execute on function public.owner_list_wish_requests() to authenticated;
