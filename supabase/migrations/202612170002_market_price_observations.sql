-- Public competitor price observations for Booking Home owner analytics.
create table if not exists public.market_price_observations (
  id uuid primary key default gen_random_uuid(),
  city text not null,
  source_url text not null,
  source_name text not null default '',
  check_in date not null,
  check_out date not null,
  guests integer not null default 2 check (guests > 0),
  listed_price numeric(14,2) not null check (listed_price > 0),
  nightly_price numeric(14,2),
  stay_estimate numeric(14,2),
  currency text not null default 'UZS',
  price_basis text not null,
  observed_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  check (check_out > check_in)
);
create index if not exists market_price_city_dates_idx
  on public.market_price_observations(city, check_in, check_out, observed_at desc);
create index if not exists market_price_source_idx
  on public.market_price_observations(source_url, observed_at desc);
alter table public.market_price_observations enable row level security;
create policy "public read competitor price observations"
  on public.market_price_observations for select to anon, authenticated using (true);
-- Inserts are performed only by the trusted Edge Function using the service role key.
