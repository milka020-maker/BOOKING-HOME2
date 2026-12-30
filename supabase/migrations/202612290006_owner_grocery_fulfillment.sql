-- BOOKING HOME PREMIUM — owner fulfillment lifecycle for paid product orders.
-- Procurement costs/source evidence stay owner-only; guests continue to receive only the agent's customer total.

begin;

alter table public.reservation_grocery_orders
  add column if not exists fulfillment_status text not null default 'pending'
  check (fulfillment_status in ('pending','purchasing','purchased','delivered','unavailable'));

create index if not exists reservation_grocery_orders_fulfillment_idx
  on public.reservation_grocery_orders(fulfillment_status, updated_at desc);

-- Recreate the owner projection with a separate fulfillment state.
drop function if exists public.owner_list_grocery_orders();

create function public.owner_list_grocery_orders()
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
  created_at timestamptz,
  fulfillment_status text
)
language sql
stable
security definer
set search_path = public
as $function$
  select g.id,g.reservation_id,g.guest_id,g.items,g.supplier_subtotal,
         g.markup_percent,g.customer_quote_total,g.quote_status,g.status,
         g.deadline,g.created_at,g.fulfillment_status
  from public.reservation_grocery_orders g
  join public.reservations r on r.id=g.reservation_id
  join public.apartments a on a.id=r.apartment_id
  where a.owner_id=auth.uid()
    and r.payment_status='paid'
    and r.status in ('confirmed','preparing','ready_for_arrival','checked_in','checked_out')
  order by g.created_at desc;
$function$;

revoke all on function public.owner_list_grocery_orders() from public, anon;
grant execute on function public.owner_list_grocery_orders() to authenticated;

create or replace function public.owner_update_grocery_fulfillment(
  p_order_id uuid,
  p_fulfillment_status text,
  p_owner_note text default null
)
returns void
language plpgsql
security definer
set search_path = public
as $function$
declare
  v_uid uuid := auth.uid();
  v_order public.reservation_grocery_orders%rowtype;
  v_res public.reservations%rowtype;
  v_previous text;
  v_message text;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  if p_fulfillment_status is null
     or p_fulfillment_status not in ('purchasing','purchased','delivered','unavailable') then
    raise exception 'Unsupported product fulfillment status';
  end if;

  select g.* into v_order
    from public.reservation_grocery_orders g
    join public.reservations r on r.id=g.reservation_id
    join public.apartments a on a.id=r.apartment_id
   where g.id=p_order_id
     and a.owner_id=v_uid
   for update of g;

  if not found then
    raise exception 'Product order not found or access denied';
  end if;

  select r.* into v_res
    from public.reservations r
   where r.id=v_order.reservation_id
   for update;

  if v_res.payment_status <> 'paid'
     or v_res.status not in ('confirmed','preparing','ready_for_arrival','checked_in','checked_out') then
    raise exception 'Product fulfillment is available only for paid active reservations';
  end if;

  v_previous := v_order.fulfillment_status;

  if not (
    (v_previous='pending' and p_fulfillment_status in ('purchasing','unavailable'))
    or (v_previous='purchasing' and p_fulfillment_status in ('purchased','unavailable'))
    or (v_previous='purchased' and p_fulfillment_status='delivered')
    or (v_previous='unavailable' and p_fulfillment_status='purchasing')
  ) then
    raise exception 'Invalid product fulfillment transition: % -> %', v_previous, p_fulfillment_status;
  end if;

  update public.reservation_grocery_orders
     set fulfillment_status=p_fulfillment_status,
         updated_at=now()
   where id=p_order_id;

  v_message := case p_fulfillment_status
    when 'purchasing' then 'Владелец начал закупку продуктов.'
    when 'purchased' then 'Закупка продуктов завершена.'
    when 'delivered' then 'Продукты переданы гостю.'
    when 'unavailable' then 'Владелец отметил отсутствие товара или невозможность закупки.'
    else 'Изменён статус исполнения заказа продуктов.'
  end;

  if nullif(trim(coalesce(p_owner_note,'')), '') is not null then
    v_message := v_message || ' Примечание: ' || left(trim(p_owner_note),500);
  end if;

  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
  values(v_order.reservation_id,v_uid,'grocery_fulfillment_'||p_fulfillment_status,v_message);
end;
$function$;

revoke all on function public.owner_update_grocery_fulfillment(uuid,text,text) from public, anon;
grant execute on function public.owner_update_grocery_fulfillment(uuid,text,text) to authenticated;

comment on column public.reservation_grocery_orders.fulfillment_status is
  'Owner-only fulfillment lifecycle for product requests attached to paid reservations.';
comment on function public.owner_update_grocery_fulfillment(uuid,text,text) is
  'Owner-scoped state transition for product procurement after verified booking payment; every change is journaled.';

commit;
