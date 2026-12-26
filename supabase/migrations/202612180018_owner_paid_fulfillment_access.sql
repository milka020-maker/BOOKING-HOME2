-- BOOKING HOME PREMIUM: enforce paid-and-confirmed owner visibility server-side.
-- Source only until the complete migration chain and live remote history are reviewed.
-- This does not apply to any Supabase database automatically.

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
    and r.payment_status='paid'
    and r.status in ('confirmed','preparing','ready_for_arrival','checked_in','checked_out')
  order by g.created_at desc;
$$;

revoke all on function public.owner_list_grocery_orders() from public;
grant execute on function public.owner_list_grocery_orders() to authenticated;

create or replace function public.owner_list_shopping_agent_runs()
returns table(
  id uuid,
  reservation_id uuid,
  guest_id uuid,
  request_items jsonb,
  status text,
  supplier_subtotal bigint,
  customer_estimate_total bigint,
  currency text,
  confidence numeric,
  source_summary jsonb,
  agent_notes text,
  created_at timestamptz,
  completed_at timestamptz
)
language sql
stable
security definer
set search_path=public
as $$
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

-- Legacy pre-payment owner quote / guest accept-reject APIs contradict the final
-- confirmed-and-paid flow. Keep their migration history, but make the old RPCs inert
-- until they are removed in a separately reviewed migration.
revoke execute on function public.owner_quote_grocery_order(uuid,bigint,integer) from authenticated;
revoke execute on function public.owner_decline_grocery_order(uuid) from authenticated;
revoke execute on function public.guest_respond_grocery_quote(uuid,boolean) from authenticated;

comment on function public.owner_list_grocery_orders() is
  'Owner fulfillment view: only fully paid and confirmed reservations; supplier cost and margin are owner-only.';
comment on function public.owner_list_shopping_agent_runs() is
  'Owner shopping-agent source evidence is visible only for fully paid and confirmed reservations.';
