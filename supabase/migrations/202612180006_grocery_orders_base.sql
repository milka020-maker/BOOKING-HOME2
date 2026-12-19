-- Booking Home: grocery order base schema.
-- This migration MUST run before 202612180007_guest_cart_selection.sql,
-- which alters this table and exposes guest-safe order data.

create table if not exists public.reservation_grocery_orders (
  id uuid primary key default gen_random_uuid(),
  reservation_id uuid not null references public.reservations(id) on delete cascade,
  guest_id uuid not null references public.profiles(id),
  owner_id uuid not null references public.profiles(id),
  provider text not null default 'optogo'
    check (provider in ('optogo', 'owner_manual')),
  provider_reference text,
  items jsonb not null default '[]'::jsonb
    check (jsonb_typeof(items) = 'array'),
  currency text not null default 'UZS',
  base_total bigint check (base_total is null or base_total >= 0),
  markup_percent numeric(5,2) not null default 30.00
    check (markup_percent = 30.00),
  customer_quote_total bigint
    check (customer_quote_total is null or customer_quote_total >= 0),
  quote_status text not null default 'requested'
    check (quote_status in ('requested', 'quoted', 'accepted', 'declined', 'expired')),
  status text not null default 'requested'
    check (status in ('requested', 'processing', 'ready', 'delivered', 'cancelled')),
  deadline timestamptz,
  owner_note text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (customer_quote_total is null or base_total is not null)
);

create index if not exists grocery_orders_guest_created_idx
  on public.reservation_grocery_orders(guest_id, created_at desc);
create index if not exists grocery_orders_owner_status_idx
  on public.reservation_grocery_orders(owner_id, quote_status, created_at desc);
create index if not exists grocery_orders_reservation_idx
  on public.reservation_grocery_orders(reservation_id);

alter table public.reservation_grocery_orders enable row level security;

drop policy if exists "guest owner read grocery orders" on public.reservation_grocery_orders;
create policy "guest owner read grocery orders"
  on public.reservation_grocery_orders
  for select to authenticated
  using (guest_id = auth.uid() or owner_id = auth.uid());

-- No direct client INSERT/UPDATE/DELETE policies are intentionally created.
-- Mutations must go through validated SECURITY DEFINER RPCs in a later migration.
