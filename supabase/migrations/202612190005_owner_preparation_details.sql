-- Enrich owner booking and 24-hour arrival reminders with the guest identity
-- and the actual preparation list. Rebuilds the message whenever an add-on changes.
-- This does not send a push by itself; it updates the in-app notification queue.

create or replace function public.refresh_owner_booking_prep_notifications(p_reservation_id uuid)
returns void
language plpgsql
security definer
set search_path=public
as $$
declare
  v_res public.reservations%rowtype;
  v_owner uuid;
  v_guest_name text;
  v_apartment text;
  v_products text;
  v_services text;
  v_wishes text;
  v_summary text;
  v_payload jsonb;
begin
  select r.* into v_res
  from public.reservations r
  where r.id=p_reservation_id;
  if not found then return; end if;

  select a.owner_id,a.title into v_owner,v_apartment
  from public.apartments a where a.id=v_res.apartment_id;
  select nullif(btrim(p.display_name),'') into v_guest_name
  from public.profiles p where p.id=v_res.guest_id;
  v_guest_name:=coalesce(v_guest_name,'Гость');

  select string_agg(
    coalesce(x.value->>'name','Товар')||' × '||coalesce(x.value->>'quantity','1'),
    ', ' order by x.ordinality
  ) into v_products
  from public.reservation_grocery_orders go
  cross join lateral jsonb_array_elements(go.items) with ordinality as x(value,ordinality)
  where go.reservation_id=p_reservation_id
    and go.status not in ('declined');

  select string_agg(
    rs.service_name||' × '||rs.quantity||
    case when nullif(btrim(rs.guest_details),'') is null then '' else ' ('||rs.guest_details||')' end,
    ', ' order by rs.created_at
  ) into v_services
  from public.reservation_services rs
  where rs.reservation_id=p_reservation_id
    and rs.approval_status<>'declined';

  select string_agg(
    case w.category
      when 'driver_transfer' then 'Трансфер'
      when 'driver_city' then 'Водитель по городу'
      when 'guide' then 'Гид'
      else 'Дополнительная услуга'
    end||': '||w.details::text||
    case when w.status='quoted' then ' (цена ожидает решения гостя)'
         when w.status='accepted' then ' (согласовано)'
         when w.status='declined' then ' (отклонено)'
         else ' (ожидает предложения владельца)' end,
    E'\n' order by w.created_at
  ) into v_wishes
  from public.reservation_wish_requests w
  where w.reservation_id=p_reservation_id
    and w.status<>'declined';

  v_summary:='Гость: '||v_guest_name||
    '. Квартира: '||coalesce(v_apartment,'')||
    '. Заезд: '||to_char(v_res.check_in at time zone 'Asia/Tashkent','DD.MM.YYYY HH24:MI')||
    '. Выезд: '||to_char(v_res.check_out at time zone 'Asia/Tashkent','DD.MM.YYYY HH24:MI')||
    '. Гостей: '||v_res.guest_count||
    '. Продукты: '||coalesce(v_products,'не заказаны')||
    '. Доп. услуги: '||coalesce(v_services,'нет')||
    '. Трансфер и гид: '||coalesce(v_wishes,'не заказаны');

  v_payload:=jsonb_build_object(
    'type','arrival_preparation',
    'reservation_id',p_reservation_id,
    'guest_name',v_guest_name,
    'apartment_title',v_apartment,
    'check_in',v_res.check_in,
    'check_out',v_res.check_out,
    'guest_count',v_res.guest_count,
    'products',coalesce((
      select jsonb_agg(x.value order by x.ordinality)
      from public.reservation_grocery_orders go
      cross join lateral jsonb_array_elements(go.items) with ordinality as x(value,ordinality)
      where go.reservation_id=p_reservation_id and go.status<>'declined'
    ),'[]'::jsonb),
    'catalog_services',coalesce((
      select jsonb_agg(jsonb_build_object(
        'name',rs.service_name,'quantity',rs.quantity,'details',rs.guest_details,
        'status',rs.approval_status
      ) order by rs.created_at)
      from public.reservation_services rs
      where rs.reservation_id=p_reservation_id and rs.approval_status<>'declined'
    ),'[]'::jsonb),
    'wishes',coalesce((
      select jsonb_agg(jsonb_build_object(
        'category',w.category,'details',w.details,'status',w.status,
        'quoted_price',w.quoted_price,'selected',w.selected
      ) order by w.created_at)
      from public.reservation_wish_requests w
      where w.reservation_id=p_reservation_id and w.status<>'declined'
    ),'[]'::jsonb)
  );

  update public.owner_notification_queue
  set body='Подготовка к заезду. '||v_summary,
      payload=coalesce(payload,'{}'::jsonb)||v_payload
  where owner_id=v_owner and reservation_id=p_reservation_id
    and event_key in (
      'booking:new:'||p_reservation_id::text,
      'booking:reminder24:'||p_reservation_id::text,
      'booking:reminder3:'||p_reservation_id::text
    );
end;
$$;

revoke all on function public.refresh_owner_booking_prep_notifications(uuid) from public,anon,authenticated;

create or replace function public.refresh_owner_prep_from_addon()
returns trigger
language plpgsql
security definer
set search_path=public
as $$
begin
  perform public.refresh_owner_booking_prep_notifications(
    case when tg_op='DELETE' then old.reservation_id else new.reservation_id end
  );
  if tg_op='DELETE' then return old; end if;
  return new;
end;
$$;
revoke all on function public.refresh_owner_prep_from_addon() from public,anon,authenticated;

drop trigger if exists refresh_owner_prep_from_grocery_trigger on public.reservation_grocery_orders;
create trigger refresh_owner_prep_from_grocery_trigger
after insert or update or delete on public.reservation_grocery_orders
for each row execute function public.refresh_owner_prep_from_addon();

drop trigger if exists refresh_owner_prep_from_service_trigger on public.reservation_services;
create trigger refresh_owner_prep_from_service_trigger
after insert or update or delete on public.reservation_services
for each row execute function public.refresh_owner_prep_from_addon();

drop trigger if exists refresh_owner_prep_from_wish_trigger on public.reservation_wish_requests;
create trigger refresh_owner_prep_from_wish_trigger
after insert or update or delete on public.reservation_wish_requests
for each row execute function public.refresh_owner_prep_from_addon();

-- Backfill reminders already queued for reservations that have add-on requests.
do $$
declare v_id uuid;
begin
  for v_id in
    select distinct q.reservation_id
    from public.owner_notification_queue q
    where q.reservation_id is not null
      and q.event_key like 'booking:%'
  loop
    perform public.refresh_owner_booking_prep_notifications(v_id);
  end loop;
end;
$$;
