-- BOOKING HOME PREMIUM: supplier-shopping agent and owner market monitoring.
-- Source configuration and live observations are server-only; guests see only final quotes.
create table if not exists public.shopping_agent_runs (
  id uuid primary key default gen_random_uuid(),
  reservation_id uuid not null references public.reservations(id) on delete cascade,
  guest_id uuid not null references auth.users(id) on delete cascade,
  request_items jsonb not null check (jsonb_typeof(request_items) = 'array'),
  status text not null default 'queued' check (status in ('queued','running','estimated','partial','unavailable','failed')),
  supplier_subtotal bigint,
  customer_estimate_total bigint,
  currency text not null default 'UZS',
  confidence numeric(5,2) not null default 0 check (confidence between 0 and 100),
  source_summary jsonb not null default '[]'::jsonb,
  agent_notes text,
  created_at timestamptz not null default now(),
  completed_at timestamptz
);
create index if not exists shopping_agent_runs_reservation_created_idx
  on public.shopping_agent_runs(reservation_id, created_at desc);
alter table public.shopping_agent_runs enable row level security;
revoke all on public.shopping_agent_runs from anon, authenticated;
grant all on public.shopping_agent_runs to service_role;

create table if not exists public.market_listing_sources (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  source_name text not null check (char_length(source_name) between 2 and 100),
  listing_url text not null check (listing_url like 'https://%'),
  apartment_id uuid references public.apartments(id) on delete set null,
  enabled boolean not null default true,
  created_at timestamptz not null default now(),
  unique(owner_id, listing_url)
);
alter table public.market_listing_sources enable row level security;
create policy market_sources_owner_read on public.market_listing_sources
  for select to authenticated using (owner_id = (select auth.uid()));
create policy market_sources_owner_insert on public.market_listing_sources
  for insert to authenticated with check (owner_id = (select auth.uid()));
create policy market_sources_owner_update on public.market_listing_sources
  for update to authenticated using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));
create policy market_sources_owner_delete on public.market_listing_sources
  for delete to authenticated using (owner_id = (select auth.uid()));

-- Migration 002 created an older city/date observation table with the same name.
-- Preserve that legacy table and create the owner-scoped agent observation schema below.
do $
begin
  if to_regclass('public.market_price_observations') is not null
     and exists (select 1 from information_schema.columns where table_schema='public' and table_name='market_price_observations' and column_name='city')
     and not exists (select 1 from information_schema.columns where table_schema='public' and table_name='market_price_observations' and column_name='source_id') then
    alter table public.market_price_observations rename to market_price_observations_legacy;
  end if;
end $;

create table if not exists public.market_price_observations (
  id uuid primary key default gen_random_uuid(),
  source_id uuid not null references public.market_listing_sources(id) on delete cascade,
  owner_id uuid not null references auth.users(id) on delete cascade,
  listing_title text not null,
  observed_price bigint,
  currency text not null default 'UZS',
  price_period text not null default 'night' check (price_period in ('night','week','month','unknown')),
  location_text text,
  guest_capacity integer,
  source_url text not null,
  evidence_text text,
  confidence numeric(5,2) not null default 0 check (confidence between 0 and 100),
  observation_status text not null default 'observed' check (observation_status in ('observed','price_missing','blocked','parse_error')),
  observed_at timestamptz not null default now()
);
create index if not exists market_observations_owner_time_idx
  on public.market_price_observations(owner_id, observed_at desc);
alter table public.market_price_observations enable row level security;
create policy market_observations_owner_read on public.market_price_observations
  for select to authenticated using (owner_id = (select auth.uid()));
revoke insert, update, delete on public.market_price_observations from anon, authenticated;
grant all on public.market_price_observations to service_role;

create or replace function public.owner_add_market_listing_source(
  p_source_name text, p_listing_url text, p_apartment_id uuid default null
) returns uuid language plpgsql security definer set search_path=public as $$
declare v_uid uuid := auth.uid(); v_id uuid;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if length(trim(p_source_name)) < 2 or p_listing_url !~ '^https://'
     or length(p_listing_url) > 2000 then raise exception 'Invalid source name or HTTPS listing URL'; end if;
  if p_apartment_id is not null and not exists (
    select 1 from public.apartments where id=p_apartment_id and owner_id=v_uid
  ) then raise exception 'Apartment ownership check failed'; end if;
  insert into public.market_listing_sources(owner_id,source_name,listing_url,apartment_id)
  values(v_uid,trim(p_source_name),trim(p_listing_url),p_apartment_id)
  on conflict(owner_id,listing_url) do update set source_name=excluded.source_name, apartment_id=excluded.apartment_id
  returning id into v_id;
  return v_id;
end; $$;
revoke all on function public.owner_add_market_listing_source(text,text,uuid) from public;
grant execute on function public.owner_add_market_listing_source(text,text,uuid) to authenticated;

create or replace function public.owner_list_market_observations()
returns table(id uuid, source_id uuid, source_name text, listing_title text, observed_price bigint,
 currency text, price_period text, location_text text, guest_capacity integer, source_url text,
 evidence_text text, confidence numeric, observation_status text, observed_at timestamptz)
language sql stable security definer set search_path=public as $$
 select o.id,o.source_id,s.source_name,o.listing_title,o.observed_price,o.currency,o.price_period,
        o.location_text,o.guest_capacity,o.source_url,o.evidence_text,o.confidence,o.observation_status,o.observed_at
 from public.market_price_observations o join public.market_listing_sources s on s.id=o.source_id
 where o.owner_id=auth.uid() and s.owner_id=auth.uid()
 order by o.observed_at desc limit 500;
$$;
revoke all on function public.owner_list_market_observations() from public;
grant execute on function public.owner_list_market_observations() to authenticated;

create or replace function public.owner_list_market_sources()
returns table(id uuid,source_name text,listing_url text,apartment_id uuid,enabled boolean,created_at timestamptz)
language sql stable security definer set search_path=public as $$
 select id,source_name,listing_url,apartment_id,enabled,created_at
 from public.market_listing_sources where owner_id=auth.uid() order by created_at desc;
$$;
revoke all on function public.owner_list_market_sources() from public;
grant execute on function public.owner_list_market_sources() to authenticated;

create or replace function public.guest_list_shopping_agent_runs()
returns table(id uuid,reservation_id uuid,request_items jsonb,status text,customer_estimate_total bigint,
 currency text,confidence numeric,agent_notes text,created_at timestamptz,completed_at timestamptz)
language sql stable security definer set search_path=public as $$
 select id,reservation_id,request_items,status,customer_estimate_total,currency,confidence,agent_notes,created_at,completed_at
 from public.shopping_agent_runs where guest_id=auth.uid()
 order by created_at desc limit 100;
$$;
revoke all on function public.guest_list_shopping_agent_runs() from public;
grant execute on function public.guest_list_shopping_agent_runs() to authenticated;

create or replace function public.owner_list_shopping_agent_runs()
returns table(id uuid,reservation_id uuid,guest_id uuid,request_items jsonb,status text,supplier_subtotal bigint,
 customer_estimate_total bigint,currency text,confidence numeric,source_summary jsonb,agent_notes text,created_at timestamptz,completed_at timestamptz)
language sql stable security definer set search_path=public as $$
 select g.id,g.reservation_id,g.guest_id,g.request_items,g.status,g.supplier_subtotal,
        g.customer_estimate_total,g.currency,g.confidence,g.source_summary,g.agent_notes,g.created_at,g.completed_at
 from public.shopping_agent_runs g join public.reservations r on r.id=g.reservation_id
 join public.apartments a on a.id=r.apartment_id where a.owner_id=auth.uid()
 order by g.created_at desc limit 200;
$$;
revoke all on function public.owner_list_shopping_agent_runs() from public;
grant execute on function public.owner_list_shopping_agent_runs() to authenticated;
