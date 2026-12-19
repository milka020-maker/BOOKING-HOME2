-- Authoritative server-side quote across accommodation, selected catalog services,
-- accepted OptoGo grocery quotes, and owner-quoted driver/guide wishes.
-- Guests see only customer-facing line items and total; procurement stays private.

create table if not exists public.reservation_final_quotes (
  id uuid primary key default gen_random_uuid(),
  reservation_id uuid not null references public.reservations(id) on delete cascade,
  guest_id uuid not null references public.profiles(id) on delete cascade,
  owner_id uuid not null references public.profiles(id) on delete cascade,
  currency text not null default 'UZS' check(currency='UZS'),
  accommodation_total bigint not null check(accommodation_total>=0),
  services_total bigint not null check(services_total>=0),
  total bigint not null check(total>=0),
  customer_line_items jsonb not null default '[]'::jsonb,
  status text not null default 'pending_confirmation'
    check(status in ('pending_confirmation','confirmed','expired','cancelled')),
  created_at timestamptz not null default now(),
  confirmed_at timestamptz
);
create index if not exists reservation_final_quotes_guest_idx
  on public.reservation_final_quotes(guest_id,reservation_id,created_at desc);
alter table public.reservation_final_quotes enable row level security;
drop policy if exists "participants read final quotes" on public.reservation_final_quotes;
create policy "participants read final quotes" on public.reservation_final_quotes
for select to authenticated using(
  guest_id=auth.uid() or owner_id=auth.uid() or public.is_current_user_admin()
);
revoke insert,update,delete on public.reservation_final_quotes from anon,authenticated;

-- Internal calculation is server-owned. It intentionally never reads or returns
-- private OptoGo procurement costs, supplier item prices, or margin components.
create or replace function public.calculate_reservation_customer_quote(p_reservation_id uuid)
returns jsonb language plpgsql stable security definer set search_path=public
as $$
declare
  v_res public.reservations%rowtype;
  v_owner uuid;
  v_catalog bigint:=0;
  v_grocery bigint:=0;
  v_wishes bigint:=0;
  v_pending integer:=0;
  v_total bigint;
  v_lines jsonb;
begin
  select * into v_res from public.reservations where id=p_reservation_id;
  if not found then raise exception 'Бронирование не найдено'; end if;
  select owner_id into v_owner from public.apartments where id=v_res.apartment_id;

  select coalesce(sum(rs.unit_price*rs.quantity),0)::bigint
    into v_catalog
  from public.reservation_services rs
  where rs.reservation_id=p_reservation_id and rs.approval_status in ('approved','completed');

  select coalesce(sum(go.customer_quote_total),0)::bigint
    into v_grocery
  from public.reservation_grocery_orders go
  where go.reservation_id=p_reservation_id
    and go.quote_status='accepted'
    and go.included_in_booking=true
    and go.customer_quote_total is not null;

  select coalesce(sum(w.quoted_price),0)::bigint
    into v_wishes
  from public.reservation_wish_requests w
  where w.reservation_id=p_reservation_id
    and w.status='accepted' and w.selected=true and w.quoted_price is not null;

  select
    (select count(*) from public.reservation_services rs
      where rs.reservation_id=p_reservation_id
        and rs.approval_status not in ('approved','declined','completed'))
    +
    (select count(*) from public.reservation_grocery_orders go
      where go.reservation_id=p_reservation_id
        and go.quote_status not in ('accepted','declined','expired'))
    +
    (select count(*) from public.reservation_wish_requests w
      where w.reservation_id=p_reservation_id
        and w.status not in ('accepted','declined'))
    into v_pending;

  v_total:=v_res.accommodation_total+v_catalog+v_grocery+v_wishes;

  select jsonb_build_array(jsonb_build_object(
    'type','accommodation','label','Проживание','amount',v_res.accommodation_total,'currency','UZS'
  ))
  || coalesce((
    select jsonb_agg(jsonb_build_object(
      'type','catalog_service','label',rs.service_name,'quantity',rs.quantity,
      'amount',rs.unit_price*rs.quantity,'currency','UZS'
    ) order by rs.created_at)
    from public.reservation_services rs
    where rs.reservation_id=p_reservation_id and rs.approval_status in ('approved','completed')
  ),'[]'::jsonb)
  || coalesce((
    select jsonb_agg(jsonb_build_object(
      'type','grocery','label','Заказ продуктов','items',go.items,
      'amount',go.customer_quote_total,'currency','UZS'
    ) order by go.created_at)
    from public.reservation_grocery_orders go
    where go.reservation_id=p_reservation_id and go.quote_status='accepted'
      and go.included_in_booking=true and go.customer_quote_total is not null
  ),'[]'::jsonb)
  || coalesce((
    select jsonb_agg(jsonb_build_object(
      'type','owner_service','label',case w.category
        when 'driver_transfer' then 'Трансфер / водитель'
        when 'driver_city' then 'Автомобиль с водителем'
        when 'guide' then 'Услуги гида'
        else 'Дополнительная услуга' end,
      'details',w.details,'amount',w.quoted_price,'currency',w.currency
    ) order by w.created_at)
    from public.reservation_wish_requests w
    where w.reservation_id=p_reservation_id and w.status='accepted'
      and w.selected=true and w.quoted_price is not null
  ),'[]'::jsonb)
  into v_lines;

  return jsonb_build_object(
    'reservation_id',v_res.id,'currency','UZS',
    'accommodation_total',v_res.accommodation_total,
    'services_total',v_catalog+v_grocery+v_wishes,
    'total',v_total,'pending_items',v_pending,'ready_for_payment',v_pending=0,
    'line_items',v_lines
  );
end;
$$;
revoke all on function public.calculate_reservation_customer_quote(uuid) from public,anon,authenticated;
grant execute on function public.calculate_reservation_customer_quote(uuid) to service_role;

create or replace function public.guest_get_final_order_quote(p_reservation_id uuid)
returns jsonb language plpgsql security definer set search_path=public
as $$
declare
  v_uid uuid:=auth.uid();
  v_res public.reservations%rowtype;
  v_owner uuid;
  v_quote jsonb;
  v_quote_id uuid;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  select * into v_res from public.reservations
    where id=p_reservation_id and guest_id=v_uid for update;
  if not found or v_res.status not in ('requested','confirmed') or coalesce(v_res.payment_status,'pending')='paid' then
    raise exception 'Бронирование недоступно для пересчёта';
  end if;
  select owner_id into v_owner from public.apartments where id=v_res.apartment_id;
  v_quote:=public.calculate_reservation_customer_quote(p_reservation_id);
  update public.reservation_final_quotes
    set status='expired'
    where reservation_id=p_reservation_id and guest_id=v_uid
      and status='pending_confirmation';
  insert into public.reservation_final_quotes(
    reservation_id,guest_id,owner_id,currency,accommodation_total,services_total,total,customer_line_items
  ) values(
    p_reservation_id,v_uid,v_owner,'UZS',
    (v_quote->>'accommodation_total')::bigint,
    (v_quote->>'services_total')::bigint,
    (v_quote->>'total')::bigint,
    v_quote->'line_items'
  ) returning id into v_quote_id;
  return v_quote||jsonb_build_object('quote_id',v_quote_id,'status','pending_confirmation');
end;
$$;
revoke all on function public.guest_get_final_order_quote(uuid) from public,anon;
grant execute on function public.guest_get_final_order_quote(uuid) to authenticated;

create or replace function public.guest_confirm_final_order_quote(p_quote_id uuid)
returns jsonb language plpgsql security definer set search_path=public
as $$
declare
  v_uid uuid:=auth.uid();
  v_saved public.reservation_final_quotes%rowtype;
  v_current jsonb;
  v_services bigint;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  select * into v_saved from public.reservation_final_quotes
    where id=p_quote_id and guest_id=v_uid for update;
  if not found or v_saved.status<>'pending_confirmation' then
    raise exception 'Итог уже подтверждён или больше недействителен';
  end if;
  perform 1 from public.reservations
    where id=v_saved.reservation_id and guest_id=v_uid
      and status in ('requested','confirmed')
      and coalesce(payment_status,'pending')<>'paid' for update;
  if not found then raise exception 'Бронирование закрыто для подтверждения суммы'; end if;

  v_current:=public.calculate_reservation_customer_quote(v_saved.reservation_id);
  if coalesce((v_current->>'pending_items')::integer,0)>0 then
    update public.reservation_final_quotes set status='expired' where id=p_quote_id;
    raise exception 'Есть пожелания без согласованной цены или решения. Дождитесь ответов и запросите итог заново';
  end if;
  if (v_current->>'total')::bigint<>v_saved.total
     or v_current->'line_items'<>v_saved.customer_line_items then
    update public.reservation_final_quotes set status='expired'
      where id=p_quote_id;
    raise exception 'Состав или цена заказа изменились. Запросите новый итог и подтвердите его заново';
  end if;
  v_services:=(v_current->>'services_total')::bigint;
  update public.reservations set total=(v_current->>'total')::bigint,
    services_total=v_services,updated_at=now()
  where id=v_saved.reservation_id and guest_id=v_uid;
  update public.reservation_final_quotes set status='confirmed',confirmed_at=now()
    where id=p_quote_id;
  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
  values(v_saved.reservation_id,v_uid,'final_order_quote_confirmed',
    'Гость подтвердил единый итог проживания и выбранных услуг перед оплатой');
  return v_current||jsonb_build_object('quote_id',p_quote_id,'status','confirmed');
end;
$$;
revoke all on function public.guest_confirm_final_order_quote(uuid) from public,anon;
grant execute on function public.guest_confirm_final_order_quote(uuid) to authenticated;

-- Guest must be able to explicitly decline a quoted wish so the unified quote
-- can proceed only after every requested paid add-on is accepted or declined.
create or replace function public.guest_decide_wish_quote(p_request_id uuid,p_accept boolean)
returns void language plpgsql security definer set search_path=public
as $$
declare
  v_uid uuid:=auth.uid();
  v_req public.reservation_wish_requests%rowtype;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  select * into v_req from public.reservation_wish_requests
    where id=p_request_id for update;
  if not found or v_req.guest_id<>v_uid then raise exception 'Запрос не найден'; end if;
  if v_req.status<>'quoted' or v_req.quoted_price is null then
    raise exception 'Нет предложения владельца для решения';
  end if;
  if not exists(select 1 from public.reservations r
    where r.id=v_req.reservation_id and r.guest_id=v_uid
      and r.status in ('requested','confirmed')
      and coalesce(r.payment_status,'pending')<>'paid') then
    raise exception 'Бронирование уже закрыто для изменения услуг';
  end if;
  if p_accept then
    perform public.guest_select_wish_request(p_request_id,true);
  else
    update public.reservation_wish_requests set status='declined',selected=false,updated_at=now()
      where id=p_request_id;
    insert into public.reservation_events(reservation_id,actor_id,event_type,message)
    values(v_req.reservation_id,v_uid,'wish_quote_declined','Гость отклонил предложенную цену дополнительной услуги');
  end if;
end;
$$;
revoke all on function public.guest_decide_wish_quote(uuid,boolean) from public,anon;
grant execute on function public.guest_decide_wish_quote(uuid,boolean) to authenticated;


