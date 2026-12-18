-- Booking Home: shared backend foundation (Supabase/PostgreSQL)
-- Demo mode uses real shared data, but real payment processing stays disabled.
-- Apply this migration only in the dedicated Booking Home Supabase project.

create extension if not exists pgcrypto;

create type public.account_role as enum ('guest', 'owner', 'admin');
create type public.reservation_status as enum (
  'requested', 'confirmed', 'preparing', 'ready_for_arrival',
  'checked_in', 'checked_out', 'cancelled', 'declined'
);
create type public.task_status as enum ('pending', 'in_progress', 'done', 'blocked');

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  role public.account_role not null default 'guest',
  display_name text not null default '',
  phone text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.apartments (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id),
  title text not null,
  city text not null,
  address text,
  description text not null default '',
  currency text not null default 'UZS',
  nightly_price bigint not null check (nightly_price >= 0),
  max_guests integer not null default 2 check (max_guests > 0),
  active boolean not null default false,
  demo_listing boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.service_catalog (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid references public.profiles(id),
  name text not null,
  description text not null default '',
  price bigint not null default 0 check (price >= 0),
  currency text not null default 'UZS',
  enabled boolean not null default true,
  requires_owner_approval boolean not null default false,
  created_at timestamptz not null default now()
);

create table public.reservations (
  id uuid primary key default gen_random_uuid(),
  apartment_id uuid not null references public.apartments(id),
  guest_id uuid not null references public.profiles(id),
  check_in timestamptz not null,
  check_out timestamptz not null,
  guest_count integer not null default 1 check (guest_count > 0),
  status public.reservation_status not null default 'requested',
  currency text not null default 'UZS',
  accommodation_total bigint not null check (accommodation_total >= 0),
  services_total bigint not null default 0 check (services_total >= 0),
  total bigint not null check (total >= 0),
  guest_note text not null default '',
  owner_note text not null default '',
  demo_booking boolean not null default true,
  payment_status text not null default 'demo_unpaid'
    check (payment_status in ('demo_unpaid', 'not_required', 'pending', 'paid', 'refunded', 'failed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (check_out > check_in)
);

create table public.reservation_services (
  id uuid primary key default gen_random_uuid(),
  reservation_id uuid not null references public.reservations(id) on delete cascade,
  service_id uuid references public.service_catalog(id),
  service_name text not null,
  quantity integer not null default 1 check (quantity > 0),
  unit_price bigint not null check (unit_price >= 0),
  guest_details text not null default '',
  approval_status text not null default 'requested'
    check (approval_status in ('requested', 'approved', 'declined', 'completed')),
  created_at timestamptz not null default now()
);

create table public.reservation_tasks (
  id uuid primary key default gen_random_uuid(),
  reservation_id uuid not null references public.reservations(id) on delete cascade,
  owner_id uuid not null references public.profiles(id),
  title text not null,
  details text not null default '',
  due_at timestamptz,
  status public.task_status not null default 'pending',
  completed_at timestamptz,
  created_at timestamptz not null default now()
);

create table public.reservation_events (
  id uuid primary key default gen_random_uuid(),
  reservation_id uuid not null references public.reservations(id) on delete cascade,
  actor_id uuid references public.profiles(id),
  event_type text not null,
  message text not null default '',
  created_at timestamptz not null default now()
);

create index apartments_owner_idx on public.apartments(owner_id);
create index apartments_city_active_idx on public.apartments(city, active);
create index reservations_guest_idx on public.reservations(guest_id, created_at desc);
create index reservations_apartment_dates_idx on public.reservations(apartment_id, check_in, check_out);
create index reservation_tasks_owner_status_idx on public.reservation_tasks(owner_id, status, due_at);
create index reservation_events_reservation_idx on public.reservation_events(reservation_id, created_at);

alter table public.profiles enable row level security;
alter table public.apartments enable row level security;
alter table public.service_catalog enable row level security;
alter table public.reservations enable row level security;
alter table public.reservation_services enable row level security;
alter table public.reservation_tasks enable row level security;
alter table public.reservation_events enable row level security;

-- Profiles: users can read/update only their own profile. Role is assigned by trusted admin workflow.
create policy "profile read own" on public.profiles for select to authenticated using (id = auth.uid());
create policy "profile update own" on public.profiles for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

-- Active demo/public listings are readable; owners manage their own listings.
create policy "read active apartments" on public.apartments for select to anon, authenticated using (active = true or owner_id = auth.uid());
create policy "owner insert apartment" on public.apartments for insert to authenticated with check (owner_id = auth.uid());
create policy "owner update apartment" on public.apartments for update to authenticated using (owner_id = auth.uid()) with check (owner_id = auth.uid());
create policy "owner delete apartment" on public.apartments for delete to authenticated using (owner_id = auth.uid());

create policy "read enabled services" on public.service_catalog for select to anon, authenticated using (enabled = true or owner_id = auth.uid());
create policy "owner create services" on public.service_catalog for insert to authenticated with check (owner_id = auth.uid());
create policy "owner update services" on public.service_catalog for update to authenticated using (owner_id = auth.uid()) with check (owner_id = auth.uid());
create policy "owner delete services" on public.service_catalog for delete to authenticated using (owner_id = auth.uid());

-- Guests see/create their reservations. Owners see reservations for apartments they own.
create policy "guest or owner reads reservations" on public.reservations for select to authenticated
using (guest_id = auth.uid() or exists (
  select 1 from public.apartments a where a.id = apartment_id and a.owner_id = auth.uid()
));
create policy "guest creates reservation" on public.reservations for insert to authenticated
with check (guest_id = auth.uid() and demo_booking = true and payment_status = 'demo_unpaid');
create policy "guest or owner updates reservation" on public.reservations for update to authenticated
using (guest_id = auth.uid() or exists (
  select 1 from public.apartments a where a.id = apartment_id and a.owner_id = auth.uid()
))
with check (guest_id = auth.uid() or exists (
  select 1 from public.apartments a where a.id = apartment_id and a.owner_id = auth.uid()
));

create policy "reservation service read guest owner" on public.reservation_services for select to authenticated
using (exists (
  select 1 from public.reservations r join public.apartments a on a.id = r.apartment_id
  where r.id = reservation_id and (r.guest_id = auth.uid() or a.owner_id = auth.uid())
));
create policy "guest add reservation service" on public.reservation_services for insert to authenticated
with check (exists (
  select 1 from public.reservations r where r.id = reservation_id and r.guest_id = auth.uid()
));

create policy "owner reads tasks" on public.reservation_tasks for select to authenticated using (owner_id = auth.uid());
create policy "owner manages tasks" on public.reservation_tasks for all to authenticated
using (owner_id = auth.uid()) with check (owner_id = auth.uid());

create policy "guest owner read events" on public.reservation_events for select to authenticated
using (exists (
  select 1 from public.reservations r join public.apartments a on a.id = r.apartment_id
  where r.id = reservation_id and (r.guest_id = auth.uid() or a.owner_id = auth.uid())
));
create policy "authenticated add event" on public.reservation_events for insert to authenticated
with check (actor_id = auth.uid() and exists (
  select 1 from public.reservations r join public.apartments a on a.id = r.apartment_id
  where r.id = reservation_id and (r.guest_id = auth.uid() or a.owner_id = auth.uid())
));

-- Realtime updates for the owner/guest demo flow.
alter publication supabase_realtime add table public.reservations;
alter publication supabase_realtime add table public.reservation_services;
alter publication supabase_realtime add table public.reservation_tasks;
alter publication supabase_realtime add table public.reservation_events;

-- IMPORTANT NEXT HARDENING STEP:
-- Enforce non-overlapping active reservations with a PostgreSQL exclusion constraint
-- (requires btree_gist and a daterange/tstzrange generated column), and move all
-- status/price transitions to trusted RPC functions before any public launch.
-- Do not enable real payments or collect identity documents in demo mode.
