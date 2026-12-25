-- Secure guest product requests and owner quotes.
-- Supplier subtotal and markup remain inaccessible to guest roles.

create or replace function public.guest_create_grocery_order(
  p_reservation_id uuid,
  p_items jsonb
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_res public.reservations%rowtype;
  v_items jsonb;
  v_id uuid;
  v_count integer;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array' then
    raise exception 'Product items must be an array';
  end if;
  v_count := jsonb_array_length(p_items);
  if v_count < 1 or v_count > 30 then
    raise exception 'A product request must contain 1 to 30 items';
  end if;
  if exists (
    select 1 from jsonb_array_elements(p_items) as e(item)
    where jsonb_typeof(e.item) <> 'object'
      or nullif(trim(e.item->>'name'), '') is null
      or char_length(trim(e.item->>'name')) > 120
      or case
        when coalesce(e.item->>'quantity', '') ~ '^[0-9]+
  ) then
    raise exception 'Each product requires a name and quantity from 1 to 99';
  end if;

  select * into v_res
  from public.reservations
  where id = p_reservation_id and guest_id = v_uid
  for update;
  if not found then raise exception 'Reservation not found or access denied'; end if;
  if v_res.payment_status in ('paid','refunded')
     or v_res.status in ('cancelled','declined','checked_out') then
    raise exception 'Products cannot be requested for this reservation state';
  end if;

  select jsonb_agg(jsonb_build_object(
    'name', trim(e.item->>'name'),
    'quantity', (e.item->>'quantity')::integer
  ))
  into v_items
  from jsonb_array_elements(p_items) as e(item);

  insert into public.reservation_grocery_orders(
    reservation_id, guest_id, items, status, quote_status
  ) values (
    p_reservation_id, v_uid, v_items, 'requested', 'requested'
  ) returning id into v_id;

  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
  values(p_reservation_id,v_uid,'grocery_order_requested','Гость отправил список продуктов на согласование');

  return v_id;
end;
$$;

revoke all on function public.guest_create_grocery_order(uuid,jsonb) from public;
grant execute on function public.guest_create_grocery_order(uuid,jsonb) to authenticated;

create or replace function public.owner_list_grocery_orders()
returns table(
  id uuid,
  reservation_id uuid,
  guest_id uuid,
  items jsonb,
  supplier_subtotal bigint,
  markup_percent numeric,
  customer_quote_total bigint,
  quote_status text,
  status text,
  deadline timestamptz,
  created_at timestamptz
)
language sql
stable
security definer
set search_path = public
as $$
  select g.id,g.reservation_id,g.guest_id,g.items,g.supplier_subtotal,
         g.markup_percent,g.customer_quote_total,g.quote_status,g.status,
         g.deadline,g.created_at
  from public.reservation_grocery_orders g
  join public.reservations r on r.id=g.reservation_id
  join public.apartments a on a.id=r.apartment_id
  where a.owner_id=auth.uid()
  order by g.created_at desc;
$$;

revoke all on function public.owner_list_grocery_orders() from public;
grant execute on function public.owner_list_grocery_orders() to authenticated;

create or replace function public.owner_quote_grocery_order(
  p_order_id uuid,
  p_supplier_subtotal bigint,
  p_valid_minutes integer default 30
)
returns bigint
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_order public.reservation_grocery_orders%rowtype;
  v_res public.reservations%rowtype;
  v_total bigint;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if p_supplier_subtotal is null or p_supplier_subtotal < 0 then
    raise exception 'Supplier subtotal must be zero or greater';
  end if;

  select g.* into v_order
  from public.reservation_grocery_orders g
  join public.reservations r on r.id=g.reservation_id
  join public.apartments a on a.id=r.apartment_id
  where g.id=p_order_id and a.owner_id=v_uid
  for update of g;
  if not found then raise exception 'Product request not found or access denied'; end if;

  select * into v_res from public.reservations
  where id=v_order.reservation_id for update;
  if v_res.payment_status in ('paid','refunded')
     or v_res.status in ('cancelled','declined','checked_out') then
    raise exception 'A product quote cannot be changed for this reservation state';
  end if;
  if v_order.quote_status not in ('requested','quoted') then
    raise exception 'This product request can no longer be quoted';
  end if;

  v_total := ceil(p_supplier_subtotal * 1.30)::bigint;
  update public.reservation_grocery_orders
  set supplier_subtotal=p_supplier_subtotal,
      markup_percent=30.00,
      customer_quote_total=v_total,
      quote_status='quoted',
      status='quoted',
      deadline=now()+make_interval(mins=>greatest(5,least(1440,p_valid_minutes))),
      updated_at=now()
  where id=p_order_id;

  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
  values(v_order.reservation_id,v_uid,'grocery_quote_created','Владелец отправил предложение по продуктам');
  return v_total;
end;
$$;

revoke all on function public.owner_quote_grocery_order(uuid,bigint,integer) from public;
grant execute on function public.owner_quote_grocery_order(uuid,bigint,integer) to authenticated;

create or replace function public.owner_decline_grocery_order(p_order_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_reservation_id uuid;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  update public.reservation_grocery_orders g
  set quote_status='declined', status='declined', updated_at=now()
  from public.reservations r
  join public.apartments a on a.id=r.apartment_id
  where g.id=p_order_id and g.reservation_id=r.id and a.owner_id=v_uid
    and g.quote_status in ('requested','quoted')
    and r.payment_status not in ('paid','refunded')
    and r.status not in ('cancelled','declined','checked_out')
  returning g.reservation_id into v_reservation_id;
  if not found then raise exception 'Product request not found or cannot be declined'; end if;
  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
  values(v_reservation_id,v_uid,'grocery_order_declined','Владелец отклонил запрос продуктов');
end;
$$;

revoke all on function public.owner_decline_grocery_order(uuid) from public;
grant execute on function public.owner_decline_grocery_order(uuid) to authenticated;

create or replace function public.guest_respond_grocery_quote(
  p_order_id uuid,
  p_accept boolean
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_order public.reservation_grocery_orders%rowtype;
  v_res public.reservations%rowtype;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  select * into v_order from public.reservation_grocery_orders
  where id=p_order_id and guest_id=v_uid for update;
  if not found or v_order.quote_status<>'quoted' then
    raise exception 'Product quote not found or already processed';
  end if;
  if v_order.deadline is null or v_order.deadline<=now() then
    update public.reservation_grocery_orders
    set quote_status='expired',status='expired',updated_at=now()
    where id=p_order_id;
    return;
  end if;
  select * into v_res from public.reservations
  where id=v_order.reservation_id and guest_id=v_uid for update;
  if not found or v_res.payment_status in ('paid','refunded')
     or v_res.status in ('cancelled','declined','checked_out') then
    raise exception 'The reservation cannot accept this product quote';
  end if;
  update public.reservation_grocery_orders
  set quote_status=case when p_accept then 'accepted' else 'declined' end,
      status=case when p_accept then 'accepted' else 'declined' end,
      updated_at=now()
  where id=p_order_id;
  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
  values(v_order.reservation_id,v_uid,
    case when p_accept then 'grocery_quote_accepted' else 'grocery_quote_rejected' end,
    case when p_accept then 'Гость принял предложение по продуктам' else 'Гость отклонил предложение по продуктам' end);
end;
$$;

revoke all on function public.guest_respond_grocery_quote(uuid,boolean) from public;
grant execute on function public.guest_respond_grocery_quote(uuid,boolean) to authenticated;

comment on function public.owner_quote_grocery_order(uuid,bigint,integer) is
  'Applies the fixed 30 percent markup server-side and returns only the customer-facing total to the guest.';

          then (e.item->>'quantity')::integer < 1 or (e.item->>'quantity')::integer > 99
        else true
      end
  ) then
    raise exception 'Each product requires a name and quantity from 1 to 99';
  end if;

  select * into v_res
  from public.reservations
  where id = p_reservation_id and guest_id = v_uid
  for update;
  if not found then raise exception 'Reservation not found or access denied'; end if;
  if v_res.payment_status in ('paid','refunded')
     or v_res.status in ('cancelled','declined','checked_out') then
    raise exception 'Products cannot be requested for this reservation state';
  end if;

  select jsonb_agg(jsonb_build_object(
    'name', trim(e.item->>'name'),
    'quantity', (e.item->>'quantity')::integer
  ))
  into v_items
  from jsonb_array_elements(p_items) as e(item);

  insert into public.reservation_grocery_orders(
    reservation_id, guest_id, items, status, quote_status
  ) values (
    p_reservation_id, v_uid, v_items, 'requested', 'requested'
  ) returning id into v_id;

  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
  values(p_reservation_id,v_uid,'grocery_order_requested','Гость отправил список продуктов на согласование');

  return v_id;
end;
$$;

revoke all on function public.guest_create_grocery_order(uuid,jsonb) from public;
grant execute on function public.guest_create_grocery_order(uuid,jsonb) to authenticated;

create or replace function public.owner_list_grocery_orders()
returns table(
  id uuid,
  reservation_id uuid,
  guest_id uuid,
  items jsonb,
  supplier_subtotal bigint,
  markup_percent numeric,
  customer_quote_total bigint,
  quote_status text,
  status text,
  deadline timestamptz,
  created_at timestamptz
)
language sql
stable
security definer
set search_path = public
as $$
  select g.id,g.reservation_id,g.guest_id,g.items,g.supplier_subtotal,
         g.markup_percent,g.customer_quote_total,g.quote_status,g.status,
         g.deadline,g.created_at
  from public.reservation_grocery_orders g
  join public.reservations r on r.id=g.reservation_id
  join public.apartments a on a.id=r.apartment_id
  where a.owner_id=auth.uid()
  order by g.created_at desc;
$$;

revoke all on function public.owner_list_grocery_orders() from public;
grant execute on function public.owner_list_grocery_orders() to authenticated;

create or replace function public.owner_quote_grocery_order(
  p_order_id uuid,
  p_supplier_subtotal bigint,
  p_valid_minutes integer default 30
)
returns bigint
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_order public.reservation_grocery_orders%rowtype;
  v_res public.reservations%rowtype;
  v_total bigint;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if p_supplier_subtotal is null or p_supplier_subtotal < 0 then
    raise exception 'Supplier subtotal must be zero or greater';
  end if;

  select g.* into v_order
  from public.reservation_grocery_orders g
  join public.reservations r on r.id=g.reservation_id
  join public.apartments a on a.id=r.apartment_id
  where g.id=p_order_id and a.owner_id=v_uid
  for update of g;
  if not found then raise exception 'Product request not found or access denied'; end if;

  select * into v_res from public.reservations
  where id=v_order.reservation_id for update;
  if v_res.payment_status in ('paid','refunded')
     or v_res.status in ('cancelled','declined','checked_out') then
    raise exception 'A product quote cannot be changed for this reservation state';
  end if;
  if v_order.quote_status not in ('requested','quoted') then
    raise exception 'This product request can no longer be quoted';
  end if;

  v_total := ceil(p_supplier_subtotal * 1.30)::bigint;
  update public.reservation_grocery_orders
  set supplier_subtotal=p_supplier_subtotal,
      markup_percent=30.00,
      customer_quote_total=v_total,
      quote_status='quoted',
      status='quoted',
      deadline=now()+make_interval(mins=>greatest(5,least(1440,p_valid_minutes))),
      updated_at=now()
  where id=p_order_id;

  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
  values(v_order.reservation_id,v_uid,'grocery_quote_created','Владелец отправил предложение по продуктам');
  return v_total;
end;
$$;

revoke all on function public.owner_quote_grocery_order(uuid,bigint,integer) from public;
grant execute on function public.owner_quote_grocery_order(uuid,bigint,integer) to authenticated;

create or replace function public.owner_decline_grocery_order(p_order_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_reservation_id uuid;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  update public.reservation_grocery_orders g
  set quote_status='declined', status='declined', updated_at=now()
  from public.reservations r
  join public.apartments a on a.id=r.apartment_id
  where g.id=p_order_id and g.reservation_id=r.id and a.owner_id=v_uid
    and g.quote_status in ('requested','quoted')
    and r.payment_status not in ('paid','refunded')
    and r.status not in ('cancelled','declined','checked_out')
  returning g.reservation_id into v_reservation_id;
  if not found then raise exception 'Product request not found or cannot be declined'; end if;
  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
  values(v_reservation_id,v_uid,'grocery_order_declined','Владелец отклонил запрос продуктов');
end;
$$;

revoke all on function public.owner_decline_grocery_order(uuid) from public;
grant execute on function public.owner_decline_grocery_order(uuid) to authenticated;

create or replace function public.guest_respond_grocery_quote(
  p_order_id uuid,
  p_accept boolean
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_order public.reservation_grocery_orders%rowtype;
  v_res public.reservations%rowtype;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  select * into v_order from public.reservation_grocery_orders
  where id=p_order_id and guest_id=v_uid for update;
  if not found or v_order.quote_status<>'quoted' then
    raise exception 'Product quote not found or already processed';
  end if;
  if v_order.deadline is null or v_order.deadline<=now() then
    update public.reservation_grocery_orders
    set quote_status='expired',status='expired',updated_at=now()
    where id=p_order_id;
    return;
  end if;
  select * into v_res from public.reservations
  where id=v_order.reservation_id and guest_id=v_uid for update;
  if not found or v_res.payment_status in ('paid','refunded')
     or v_res.status in ('cancelled','declined','checked_out') then
    raise exception 'The reservation cannot accept this product quote';
  end if;
  update public.reservation_grocery_orders
  set quote_status=case when p_accept then 'accepted' else 'declined' end,
      status=case when p_accept then 'accepted' else 'declined' end,
      updated_at=now()
  where id=p_order_id;
  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
  values(v_order.reservation_id,v_uid,
    case when p_accept then 'grocery_quote_accepted' else 'grocery_quote_rejected' end,
    case when p_accept then 'Гость принял предложение по продуктам' else 'Гость отклонил предложение по продуктам' end);
end;
$$;

revoke all on function public.guest_respond_grocery_quote(uuid,boolean) from public;
grant execute on function public.guest_respond_grocery_quote(uuid,boolean) to authenticated;

comment on function public.owner_quote_grocery_order(uuid,bigint,integer) is
  'Applies the fixed 30 percent markup server-side and returns only the customer-facing total to the guest.';
