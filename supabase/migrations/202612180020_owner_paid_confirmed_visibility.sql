-- BOOKING HOME PREMIUM: owner visibility requires paid AND confirmed booking state.
-- Additive source migration; do not apply remotely until migration replay and live history review.

drop policy if exists "guest reads own and owner reads paid bookings" on public.reservations;
create policy "guest reads own and owner reads paid confirmed bookings" on public.reservations
  for select to authenticated using (
    guest_id=auth.uid() or (
      payment_status='paid'
      and status in ('confirmed','preparing','ready_for_arrival','checked_in','checked_out')
      and exists(select 1 from public.apartments a where a.id=apartment_id and a.owner_id=auth.uid())
    )
  );

drop policy if exists "guest reads own services and owner reads paid booking services" on public.reservation_services;
create policy "guest reads own services and owner reads paid confirmed booking services" on public.reservation_services
  for select to authenticated using (
    exists(select 1 from public.reservations r join public.apartments a on a.id=r.apartment_id
      where r.id=reservation_id and (r.guest_id=auth.uid() or (
        r.payment_status='paid'
        and r.status in ('confirmed','preparing','ready_for_arrival','checked_in','checked_out')
        and a.owner_id=auth.uid()
      )))
  );

create or replace function public.owner_list_grocery_orders()
returns table(
  id uuid,reservation_id uuid,guest_id uuid,items jsonb,supplier_subtotal bigint,
  markup_percent numeric,customer_quote_total bigint,quote_status text,status text,deadline timestamptz,created_at timestamptz
)
language sql stable security definer set search_path=public as $$
  select g.id,g.reservation_id,g.guest_id,g.items,g.supplier_subtotal,g.markup_percent,
         g.customer_quote_total,g.quote_status,g.status,g.deadline,g.created_at
  from public.reservation_grocery_orders g
  join public.reservations r on r.id=g.reservation_id
  join public.apartments a on a.id=r.apartment_id
  where a.owner_id=auth.uid()
    and r.payment_status='paid'
    and r.status in ('confirmed','preparing','ready_for_arrival','checked_in','checked_out')
  order by g.created_at desc;
$$;
revoke all on function public.owner_list_grocery_orders() from public;
grant execute on function public.owner_list_grocery_orders() to authenticated;

create or replace function public.owner_list_shopping_agent_runs()
returns table(
  id uuid,reservation_id uuid,guest_id uuid,request_items jsonb,status text,supplier_subtotal bigint,
  customer_estimate_total bigint,currency text,confidence numeric,source_summary jsonb,agent_notes text,created_at timestamptz,completed_at timestamptz
)
language sql stable security definer set search_path=public as $$
  select g.id,g.reservation_id,g.guest_id,g.request_items,g.status,g.supplier_subtotal,
         g.customer_estimate_total,g.currency,g.confidence,g.source_summary,g.agent_notes,g.created_at,g.completed_at
  from public.shopping_agent_runs g
  join public.reservations r on r.id=g.reservation_id
  join public.apartments a on a.id=r.apartment_id
  where a.owner_id=auth.uid()
    and r.payment_status='paid'
    and r.status in ('confirmed','preparing','ready_for_arrival','checked_in','checked_out')
  order by g.created_at desc limit 200;
$$;
revoke all on function public.owner_list_shopping_agent_runs() from public;
grant execute on function public.owner_list_shopping_agent_runs() to authenticated;
