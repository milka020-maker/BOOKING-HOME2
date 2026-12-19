create table if not exists public.weather_forecast_cache (
  lat numeric(8,4) not null,
  lon numeric(8,4) not null,
  payload jsonb not null,
  fetched_at timestamptz not null,
  updated_at timestamptz not null default now(),
  primary key (lat, lon)
);
alter table public.weather_forecast_cache enable row level security;
revoke all on public.weather_forecast_cache from anon, authenticated;
grant select, insert, update, delete on public.weather_forecast_cache to service_role;
create index if not exists weather_forecast_cache_fetched_at_idx
  on public.weather_forecast_cache (fetched_at);
