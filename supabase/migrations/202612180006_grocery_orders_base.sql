-- Prerequisite schema for 202612180007_guest_cart_selection.sql.
-- Keep this migration timestamp immediately before the guest-cart migration.
-- Procurement and supplier data are server-only; guests use the safe RPC projection.

create table if not exists public.reservation_grocery_orders (
  id uuid primary key default gen_random_uuid(),
  reservation_id uuid not null references public.reservations(id) on delete cascade,
  guest_id uuid not null references public.profiles(id) on delete cascade,
  items jsonb not null default '[]'::jsonb
    check (jsonb_typeof(items) = 'array'),
  status text not null default 'requested'
    check (status in ('requested', 'quoted', 'accepted', 'declined', 'cancelled', 'expired')),
  quote_status text not null default 'requested'
    check (quote_status in ('requested', 'quoted', 'accepted', 'declined', 'expired')),
  supplier_subtotal bigint
    check (supplier_subtotal is null or supplier_subtotal >= 0),
  markup_percent numeric(5,2) not null default 30.00
    check (markup_percent >= 0),
  customer_quote_total bigint
    check (customer_quote_total is null or customer_quote_total >= 0),
  deadline timestamptz,
  included_in_booking boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (
    quote_status <> 'accepted'
    or customer_quote_total is not null
  )
);

create index if not exists reservation_grocery_orders_guest_created_idx
  on public.reservation_grocery_orders(guest_id, created_at desc);
create index if not exists reservation_grocery_orders_reservation_idx
  on public.reservation_grocery_orders(reservation_id);

alter table public.reservation_grocery_orders enable row level security;

-- No direct client table access: supplier costs and markup are private.
revoke all on table public.reservation_grocery_orders from anon, authenticated;
grant all on table public.reservation_grocery_orders to service_role;

comment on table public.reservation_grocery_orders is
  'Private product procurement and quote records. Guest reads are exposed only through guest_list_grocery_orders().';
comment on column public.reservation_grocery_orders.supplier_subtotal is
  'Private supplier-side amount; never include in guest-facing projections.';
comment on column public.reservation_grocery_orders.markup_percent is
  'Server-side markup policy. The guest receives customer_quote_total only.';
