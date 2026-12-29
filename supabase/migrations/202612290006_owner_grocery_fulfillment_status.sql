-- BOOKING HOME PREMIUM: owner-side fulfillment progress for paid grocery/product orders.
-- This is separate from the guest quote/payment state: owner does not approve bookings or negotiate prices.

alter table public.reservation_grocery_orders
  add column if not exists fulfillment_status text not null default 'pending'
    check (fulfillment_status in ('pending', 'preparing', 'completed')),
  add column if not exists fulfillment_updated_at timestamptz not null default now();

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
  fulfillment_status text,
  fulfillment_updated_at timestamptz
)
language sql stable security definer set search_path=public as $$
  select g.id,g.reservation_id,g.guest_id,g.items,g.supplier_subtotal,g.markup_percent,
         g.customer_quote_total,g.quote_status,g.status,g.deadline,g.created_at,
         g.fulfillment_status,g.fulfillment_updated_at
  from public.reservation_grocery_orders g
  join public.reservations r on r.id=g.reservation_id
  join public.apartments a on a.id=r.apartment_id
  where a.owner_id=(select auth.uid())
    and r.payment_status='paid'
    and exists (select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin'))
  order by g.created_at desc;
$$;
revoke all on function public.owner_list_grocery_orders() from public, anon;
grant execute on function public.owner_list_grocery_orders() to authenticated;

create or replace function public.owner_update_grocery_fulfillment_status(
  p_order_id uuid,
  p_status text
)
returns text
language plpgsql security definer set search_path=public as $$
declare
  v_uid uuid := auth.uid();
  v_reservation_id uuid;
  v_apartment_owner uuid;
  v_payment_status text;
  v_old_status text;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if p_status is null or p_status not in ('pending','preparing','completed') then
    raise exception 'Invalid fulfillment status';
  end if;

  select g.reservation_id, a.owner_id, r.payment_status, g.fulfillment_status
    into v_reservation_id, v_apartment_owner, v_payment_status, v_old_status
  from public.reservation_grocery_orders g
  join public.reservations r on r.id=g.reservation_id
  join public.apartments a on a.id=r.apartment_id
  where g.id=p_order_id
  for update of g;

  if not found or v_apartment_owner <> v_uid or v_payment_status <> 'paid' then
    raise exception 'Paid owner order not found or access denied';
  end if;
  if not exists (
    select 1 from public.profiles p
    where p.id=v_uid and p.role in ('owner','admin')
  ) then
    raise exception 'Owner role required';
  end if;

  if v_old_status = p_status then
    return p_status;
  end if;
  if not (
    (v_old_status = 'pending' and p_status = 'preparing') or
    (v_old_status = 'preparing' and p_status = 'completed')
  ) then
    raise exception 'Invalid fulfillment status transition: % -> %', v_old_status, p_status;
  end if;

  update public.reservation_grocery_orders
    set fulfillment_status=p_status, fulfillment_updated_at=now(), updated_at=now()
    where id=p_order_id;

  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
    values(v_reservation_id,v_uid,'grocery_fulfillment_status_changed',
      format('Статус выполнения заказа продуктов: %s → %s',v_old_status,p_status));
  return p_status;
end;
$$;
revoke all on function public.owner_update_grocery_fulfillment_status(uuid,text) from public, anon;
grant execute on function public.owner_update_grocery_fulfillment_status(uuid,text) to authenticated;
