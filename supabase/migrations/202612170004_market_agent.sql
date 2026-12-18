-- Booking Home: Market Agent, Booking.com Demand API, owner calendar/rates, moderation, Payme refunds and payout accounting.\n-- Final schema validation checkpoint.
-- Apply after 202612170003_booking_security_messaging_payments.sql.
alter table public.apartments add column if not exists image_urls text[] not null default '{}';

create table if not exists public.market_competitor_sources (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  city text not null,
  label text not null,
  source_url text not null,
  source_kind text not null default 'public_listing'
    check (source_kind in ('public_listing','official_partner_api')),
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (source_url ~ '^https://')
);
create index if not exists market_competitor_sources_owner_city_idx
  on public.market_competitor_sources(owner_id, city, active);

alter table public.market_price_observations
  add column if not exists source_id uuid references public.market_competitor_sources(id) on delete set null,
  add column if not exists property_key text,
  add column if not exists property_type text,
  add column if not exists room_type text,
  add column if not exists breakfast_included boolean,
  add column if not exists cancellation_policy text,
  add column if not exists taxes_included boolean;

create table if not exists public.market_agent_runs (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid references public.profiles(id) on delete cascade,
  city text not null,
  status text not null check (status in ('running','completed','partial','failed')),
  sources_checked integer not null default 0,
  prices_found integer not null default 0,
  errors jsonb not null default '[]'::jsonb,
  started_at timestamptz not null default now(),
  finished_at timestamptz
);
create index if not exists market_agent_runs_owner_idx
  on public.market_agent_runs(owner_id, started_at desc);

create table if not exists public.market_price_recommendations (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  apartment_id uuid not null references public.apartments(id) on delete cascade,
  city text not null,
  check_in date not null,
  check_out date not null,
  guests integer not null check (guests > 0),
  currency text not null,
  owner_nightly_price numeric(14,2) not null,
  market_median numeric(14,2),
  market_min numeric(14,2),
  market_max numeric(14,2),
  sample_count integer not null default 0,
  recommendation text not null check (recommendation in ('increase','hold','decrease','insufficient_data')),
  rationale text not null,
  status text not null default 'pending' check (status in ('pending','accepted','dismissed')),
  created_at timestamptz not null default now()
);
create index if not exists market_recommendations_owner_idx
  on public.market_price_recommendations(owner_id, created_at desc);

alter table public.market_competitor_sources enable row level security;
alter table public.market_agent_runs enable row level security;
alter table public.market_price_recommendations enable row level security;

create policy "owners manage own competitor sources" on public.market_competitor_sources
for all to authenticated
using (owner_id = auth.uid() and exists (
  select 1 from public.profiles p where p.id = auth.uid() and p.role in ('owner','admin')
))
with check (owner_id = auth.uid() and exists (
  select 1 from public.profiles p where p.id = auth.uid() and p.role in ('owner','admin')
));

create policy "owners read own market runs" on public.market_agent_runs
for select to authenticated
using (owner_id = auth.uid() and exists (
  select 1 from public.profiles p where p.id = auth.uid() and p.role in ('owner','admin')
));

create policy "owners read own market recommendations" on public.market_price_recommendations
for select to authenticated
using (owner_id = auth.uid() and exists (
  select 1 from public.profiles p where p.id = auth.uid() and p.role in ('owner','admin')
));

-- Expose only occupied date ranges, never guest identity or booking details.
create table if not exists public.apartment_availability_blocks (
  id uuid primary key default gen_random_uuid(),
  apartment_id uuid not null references public.apartments(id) on delete cascade,
  owner_id uuid not null references public.profiles(id) on delete cascade,
  start_date date not null,
  end_date date not null,
  reason text not null default '',
  created_at timestamptz not null default now(),
  check (end_date > start_date),
  unique(apartment_id,start_date,end_date)
);
create index if not exists apartment_blocks_dates_idx on public.apartment_availability_blocks(apartment_id,start_date,end_date);
alter table public.apartment_availability_blocks enable row level security;
create policy "owners read own availability blocks" on public.apartment_availability_blocks
for select to authenticated using(owner_id=auth.uid());

create table if not exists public.apartment_rate_overrides (
  id uuid primary key default gen_random_uuid(),
  apartment_id uuid not null references public.apartments(id) on delete cascade,
  owner_id uuid not null references public.profiles(id) on delete cascade,
  stay_date date not null,
  nightly_price bigint not null check(nightly_price>0),
  created_at timestamptz not null default now(),
  unique(apartment_id,stay_date)
);
create index if not exists apartment_rate_dates_idx on public.apartment_rate_overrides(apartment_id,stay_date);
alter table public.apartment_rate_overrides enable row level security;
create policy "owners read own rate overrides" on public.apartment_rate_overrides
for select to authenticated using(owner_id=auth.uid());

create or replace function public.get_apartment_busy_dates(
  p_apartment_id uuid,
  p_start timestamptz,
  p_end timestamptz
) returns table(check_in timestamptz,check_out timestamptz)
language sql
stable
security definer
set search_path = public
as $$
  select r.check_in,r.check_out
  from public.reservations r
  join public.apartments a on a.id=r.apartment_id
  where r.apartment_id=p_apartment_id
    and (a.active=true or a.owner_id=auth.uid())
    and r.demo_booking=false
    and r.status in ('requested','confirmed','preparing','ready_for_arrival','checked_in')
    and r.check_in < p_end and r.check_out > p_start
  union all
  select (b.start_date::timestamp at time zone 'Asia/Tashkent'),
         (b.end_date::timestamp at time zone 'Asia/Tashkent')
  from public.apartment_availability_blocks b
  join public.apartments a on a.id=b.apartment_id
  where b.apartment_id=p_apartment_id
    and (a.active=true or a.owner_id=auth.uid())
    and b.start_date < (p_end at time zone 'Asia/Tashkent')::date
    and b.end_date > (p_start at time zone 'Asia/Tashkent')::date
  order by 1;
$$;
revoke all on function public.get_apartment_busy_dates(uuid,timestamptz,timestamptz) from public;
grant execute on function public.get_apartment_busy_dates(uuid,timestamptz,timestamptz) to anon,authenticated;

create or replace function public.set_availability_block(
  p_apartment_id uuid,p_start date,p_end date,p_blocked boolean,p_reason text default ''
) returns void
language plpgsql
security definer
set search_path=public
as $$
declare v_uid uuid:=auth.uid();
begin
  if v_uid is null or not exists(select 1 from public.apartments a join public.profiles p on p.id=a.owner_id where a.id=p_apartment_id and a.owner_id=v_uid and p.role in ('owner','admin')) then
    raise exception 'Verified apartment owner required';
  end if;
  if p_start is null or p_end is null or p_end<=p_start then raise exception 'Invalid date range'; end if;
  if length(coalesce(p_reason,''))>300 then raise exception 'Reason is too long'; end if;
  if p_blocked then
    insert into public.apartment_availability_blocks(apartment_id,owner_id,start_date,end_date,reason)
    values(p_apartment_id,v_uid,p_start,p_end,coalesce(p_reason,''))
    on conflict(apartment_id,start_date,end_date) do update set reason=excluded.reason;
  else
    delete from public.apartment_availability_blocks
    where apartment_id=p_apartment_id and owner_id=v_uid and start_date=p_start and end_date=p_end;
  end if;
end;
$$;
revoke all on function public.set_availability_block(uuid,date,date,boolean,text) from public;
grant execute on function public.set_availability_block(uuid,date,date,boolean,text) to authenticated;

create or replace function public.set_apartment_rate(
  p_apartment_id uuid,p_stay_date date,p_nightly_price bigint
) returns void
language plpgsql
security definer
set search_path=public
as $$
declare v_uid uuid:=auth.uid();
begin
  if v_uid is null or not exists(select 1 from public.apartments a join public.profiles p on p.id=a.owner_id where a.id=p_apartment_id and a.owner_id=v_uid and p.role in ('owner','admin')) then
    raise exception 'Verified apartment owner required';
  end if;
  if p_stay_date is null then raise exception 'Stay date is required'; end if;
  if p_nightly_price is null then
    delete from public.apartment_rate_overrides where apartment_id=p_apartment_id and owner_id=v_uid and stay_date=p_stay_date;
  elsif p_nightly_price>0 then
    insert into public.apartment_rate_overrides(apartment_id,owner_id,stay_date,nightly_price)
    values(p_apartment_id,v_uid,p_stay_date,p_nightly_price)
    on conflict(apartment_id,stay_date) do update set nightly_price=excluded.nightly_price;
  else raise exception 'Nightly price must be positive'; end if;
end;
$$;
revoke all on function public.set_apartment_rate(uuid,date,bigint) from public;
grant execute on function public.set_apartment_rate(uuid,date,bigint) to authenticated;

create or replace function public.analyze_market_price(
  p_apartment_id uuid,
  p_check_in date,
  p_check_out date,
  p_guests integer
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_apartment public.apartments%rowtype;
  v_count integer;
  v_median numeric;
  v_min numeric;
  v_max numeric;
  v_recommendation text;
  v_rationale text;
  v_id uuid;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if p_check_in is null or p_check_out is null or p_check_out <= p_check_in then
    raise exception 'Invalid comparison dates';
  end if;
  if p_guests is null or p_guests < 1 then raise exception 'Invalid guest count'; end if;

  select * into v_apartment from public.apartments
  where id = p_apartment_id and owner_id = v_uid;
  if not found then raise exception 'Apartment not found or not owned by this account'; end if;
  if not exists (select 1 from public.profiles p where p.id = v_uid and p.role in ('owner','admin')) then
    raise exception 'Verified owner account required';
  end if;

  select count(distinct source_url),
         percentile_cont(0.5) within group (order by nightly_price),
         min(nightly_price), max(nightly_price)
    into v_count, v_median, v_min, v_max
  from public.market_price_observations
  where city = v_apartment.city
    and check_in = p_check_in and check_out = p_check_out
    and guests = p_guests
    and currency = v_apartment.currency
    and nightly_price is not null and nightly_price > 0;

  if coalesce(v_count, 0) < 3 then
    v_recommendation := 'insufficient_data';
    v_rationale := 'Недостаточно сопоставимых подтверждённых предложений. Нужно минимум три независимых источника с теми же датами, числом гостей и валютой.';
  elsif v_apartment.nightly_price < v_median * 0.92 then
    v_recommendation := 'increase';
    v_rationale := 'Текущая цена более чем на 8% ниже медианы сопоставимых публичных предложений. Рассмотрите повышение; решение остаётся за владельцем.';
  elsif v_apartment.nightly_price > v_median * 1.08 then
    v_recommendation := 'decrease';
    v_rationale := 'Текущая цена более чем на 8% выше медианы сопоставимых публичных предложений. Рассмотрите снижение; решение остаётся за владельцем.';
  else
    v_recommendation := 'hold';
    v_rationale := 'Текущая цена находится в пределах 8% от медианы сопоставимых публичных предложений. Рекомендуется сохранить цену.';
  end if;

  insert into public.market_price_recommendations(
    owner_id, apartment_id, city, check_in, check_out, guests, currency,
    owner_nightly_price, market_median, market_min, market_max, sample_count,
    recommendation, rationale
  ) values (
    v_uid, v_apartment.id, v_apartment.city, p_check_in, p_check_out, p_guests,
    v_apartment.currency, v_apartment.nightly_price, v_median, v_min, v_max,
    coalesce(v_count,0), v_recommendation, v_rationale
  ) returning id into v_id;

  return jsonb_build_object(
    'id', v_id, 'recommendation', v_recommendation, 'rationale', v_rationale,
    'sample_count', coalesce(v_count,0), 'market_median', v_median,
    'market_min', v_min, 'market_max', v_max,
    'owner_nightly_price', v_apartment.nightly_price, 'currency', v_apartment.currency,
    'check_in', p_check_in, 'check_out', p_check_out, 'guests', p_guests
  );
end;
$$;
revoke all on function public.analyze_market_price(uuid,date,date,integer) from public;
grant execute on function public.analyze_market_price(uuid,date,date,integer) to authenticated;

create or replace function public.set_market_recommendation_status(
  p_recommendation_id uuid,
  p_status text
) returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if p_status not in ('accepted','dismissed') then raise exception 'Invalid recommendation status'; end if;
  update public.market_price_recommendations
    set status = p_status
    where id = p_recommendation_id and owner_id = auth.uid();
  if not found then raise exception 'Recommendation not found'; end if;
end;
$$;
revoke all on function public.set_market_recommendation_status(uuid,text) from public;
grant execute on function public.set_market_recommendation_status(uuid,text) to authenticated;

-- Guest-selected paid services are priced from the owner's active catalog on the server.
create or replace function public.add_reservation_service(
  p_reservation_id uuid,
  p_service_id uuid,
  p_quantity integer default 1,
  p_guest_details text default ''
) returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_res public.reservations%rowtype;
  v_service public.service_catalog%rowtype;
  v_owner uuid;
  v_id uuid;
  v_amount bigint;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if p_quantity is null or p_quantity < 1 or p_quantity > 20 then raise exception 'Invalid service quantity'; end if;
  if length(coalesce(p_guest_details,'')) > 1000 then raise exception 'Service details are too long'; end if;
  select * into v_res from public.reservations where id=p_reservation_id for update;
  if not found or v_res.guest_id <> v_uid then raise exception 'Reservation not found'; end if;
  if v_res.status not in ('requested','confirmed') then raise exception 'Services can no longer be added to this reservation'; end if;
  select owner_id into v_owner from public.apartments where id=v_res.apartment_id;
  select * into v_service from public.service_catalog
    where id=p_service_id and enabled=true and (owner_id=v_owner or owner_id is null);
  if not found then raise exception 'Service is unavailable'; end if;
  v_amount := v_service.price * p_quantity;
  insert into public.reservation_services(reservation_id,service_id,service_name,quantity,unit_price,guest_details,approval_status)
  values(p_reservation_id,p_service_id,v_service.name,p_quantity,v_service.price,coalesce(p_guest_details,''),'requested')
  returning id into v_id;
  update public.reservations
    set services_total=services_total+v_amount,total=total+v_amount,updated_at=now()
    where id=p_reservation_id;
  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
  values(p_reservation_id,v_uid,'service_requested','Гость добавил услугу: '||v_service.name);
  return v_id;
end;
$$;
revoke all on function public.add_reservation_service(uuid,uuid,integer,text) from public;
grant execute on function public.add_reservation_service(uuid,uuid,integer,text) to authenticated;

-- Daily scheduling is configured after storing project_url and market_agent_cron_secret in Supabase Vault.
-- See supabase/cron/market-agent-daily.sql. No secrets are committed to this repository.

-- Payme checkout ledger is updated only by the verified server callback.
create unique index if not exists one_pending_payme_per_reservation
  on public.payment_transactions(reservation_id)
  where provider='payme' and status in ('created','pending');

create or replace function public.apply_payme_payment_status(
  p_payment_transaction_id uuid,
  p_provider_payment_id text,
  p_status text,
  p_amount_tiyin bigint
) returns void
language plpgsql
security definer
set search_path=public
as $$
declare
  v_payment public.payment_transactions%rowtype;
  v_res public.reservations%rowtype;
  v_new_status text;
begin
  if coalesce(auth.role(),'') <> 'service_role' then raise exception 'Service role required'; end if;
  select * into v_payment from public.payment_transactions
    where id=p_payment_transaction_id and provider='payme' for update;
  if not found then raise exception 'Payment transaction not found'; end if;
  select * into v_res from public.reservations where id=v_payment.reservation_id for update;
  if not found then raise exception 'Reservation not found'; end if;
  if v_payment.currency <> 'UZS' or p_amount_tiyin <> v_payment.amount * 100 then
    raise exception 'Payment amount mismatch';
  end if;
  if p_status not in ('approved','declined','expired','reversed') then
    raise exception 'Unsupported Payme status';
  end if;
  if v_payment.status='refunded' then return; end if;
  if v_payment.status='paid' and p_status<>'reversed' then return; end if;

  v_new_status := case p_status
    when 'approved' then 'paid'
    when 'reversed' then 'refunded'
    else 'failed'
  end;
  update public.payment_transactions
    set provider_payment_id=coalesce(p_provider_payment_id,provider_payment_id),
        status=v_new_status,updated_at=now()
    where id=p_payment_transaction_id;
  update public.reservations
    set payment_status=case v_new_status when 'paid' then 'paid' when 'refunded' then 'refunded' else 'failed' end,
        updated_at=now()
    where id=v_res.id;
  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
  values(v_res.id,null,'payment_'||v_new_status,'Payme payment status: '||p_status);
end;
$$;
revoke all on function public.apply_payme_payment_status(uuid,text,text,bigint) from public;
grant execute on function public.apply_payme_payment_status(uuid,text,text,bigint) to service_role;

alter table public.apartments add column if not exists archived boolean not null default false;
drop policy if exists "read active apartments" on public.apartments;
create policy "read active apartments" on public.apartments
for select to anon,authenticated using ((active=true and archived=false) or owner_id=auth.uid());

drop policy if exists "owner reads tasks" on public.reservation_tasks;
drop policy if exists "owner manages tasks" on public.reservation_tasks;
create policy "verified owners read tasks" on public.reservation_tasks
for select to authenticated using (
  owner_id=auth.uid() and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
  and exists(select 1 from public.reservations r join public.apartments a on a.id=r.apartment_id where r.id=reservation_id and a.owner_id=auth.uid())
);
create policy "verified owners manage tasks" on public.reservation_tasks
for all to authenticated
using (
  owner_id=auth.uid() and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
  and exists(select 1 from public.reservations r join public.apartments a on a.id=r.apartment_id where r.id=reservation_id and a.owner_id=auth.uid())
)
with check (
  owner_id=auth.uid() and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
  and exists(select 1 from public.reservations r join public.apartments a on a.id=r.apartment_id where r.id=reservation_id and a.owner_id=auth.uid())
);

-- Administration and listing moderation. Admin privileges are never self-assignable.
create or replace function public.is_current_user_admin()
returns boolean
language sql
stable
security definer
set search_path=public
as $$
  select exists(select 1 from public.profiles p where p.id=auth.uid() and p.role='admin');
$$;
revoke all on function public.is_current_user_admin() from public;
grant execute on function public.is_current_user_admin() to authenticated;

create or replace function public.protect_profile_privileges()
returns trigger
language plpgsql
set search_path=public
as $$
begin
  if new.role is distinct from old.role
     and coalesce(auth.role(),'') <> 'service_role'
     and not public.is_current_user_admin() then
    raise exception 'Only trusted administrators may change account roles';
  end if;
  if new.id is distinct from old.id then raise exception 'Profile identity cannot be changed'; end if;
  new.updated_at:=now();
  return new;
end;
$$;

create or replace function public.admin_list_profiles()
returns table(id uuid,role public.account_role,display_name text,phone text,created_at timestamptz)
language plpgsql
security definer
set search_path=public
as $$
begin
  if not public.is_current_user_admin() then raise exception 'Administrator access required'; end if;
  return query select p.id,p.role,p.display_name,p.phone,p.created_at from public.profiles p order by p.created_at desc;
end;
$$;
revoke all on function public.admin_list_profiles() from public;
grant execute on function public.admin_list_profiles() to authenticated;

create or replace function public.admin_set_user_role(p_user_id uuid,p_role public.account_role)
returns void
language plpgsql
security definer
set search_path=public
as $$
begin
  if not public.is_current_user_admin() then raise exception 'Administrator access required'; end if;
  if p_role not in ('guest','owner') then raise exception 'Only guest and owner roles can be assigned here'; end if;
  update public.profiles set role=p_role where id=p_user_id;
  if not found then raise exception 'User not found'; end if;
end;
$$;
revoke all on function public.admin_set_user_role(uuid,public.account_role) from public;
grant execute on function public.admin_set_user_role(uuid,public.account_role) to authenticated;

create or replace function public.admin_list_apartments()
returns table(id uuid,owner_id uuid,title text,city text,nightly_price bigint,currency text,active boolean,demo_listing boolean,created_at timestamptz)
language plpgsql
security definer
set search_path=public
as $$
begin
  if not public.is_current_user_admin() then raise exception 'Administrator access required'; end if;
  return query select a.id,a.owner_id,a.title,a.city,a.nightly_price,a.currency,a.active,a.demo_listing,a.created_at
    from public.apartments a order by a.created_at desc;
end;
$$;
revoke all on function public.admin_list_apartments() from public;
grant execute on function public.admin_list_apartments() to authenticated;

create or replace function public.admin_set_listing_active(p_apartment_id uuid,p_active boolean)
returns void
language plpgsql
security definer
set search_path=public
as $$
begin
  if not public.is_current_user_admin() then raise exception 'Administrator access required'; end if;
  update public.apartments set active=p_active,updated_at=now() where id=p_apartment_id and archived=false;
  if not found then raise exception 'Apartment not found'; end if;
end;
$$;
revoke all on function public.admin_set_listing_active(uuid,boolean) from public;
grant execute on function public.admin_set_listing_active(uuid,boolean) to authenticated;

create table if not exists public.listing_reports(
  id uuid primary key default gen_random_uuid(),
  apartment_id uuid not null references public.apartments(id) on delete cascade,
  reporter_id uuid not null references public.profiles(id),
  reason text not null check(char_length(reason) between 5 and 1000),
  status text not null default 'open' check(status in ('open','reviewing','resolved','rejected')),
  created_at timestamptz not null default now(),
  resolved_at timestamptz
);
create index if not exists listing_reports_status_idx on public.listing_reports(status,created_at desc);
alter table public.listing_reports enable row level security;
create policy "reporter reads own listing reports" on public.listing_reports
for select to authenticated using(reporter_id=auth.uid());
create policy "admin reads all listing reports" on public.listing_reports
for select to authenticated using(public.is_current_user_admin());

create or replace function public.submit_listing_report(p_apartment_id uuid,p_reason text)
returns uuid
language plpgsql
security definer
set search_path=public
as $$
declare v_id uuid;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if length(trim(coalesce(p_reason,'')))<5 or length(p_reason)>1000 then raise exception 'Report reason must contain 5 to 1000 characters'; end if;
  insert into public.listing_reports(apartment_id,reporter_id,reason)
  values(p_apartment_id,auth.uid(),trim(p_reason)) returning id into v_id;
  return v_id;
end;
$$;
revoke all on function public.submit_listing_report(uuid,text) from public;
grant execute on function public.submit_listing_report(uuid,text) to authenticated;

create or replace function public.admin_resolve_listing_report(p_report_id uuid,p_status text)
returns void
language plpgsql
security definer
set search_path=public
as $$
begin
  if not public.is_current_user_admin() then raise exception 'Administrator access required'; end if;
  if p_status not in ('reviewing','resolved','rejected') then raise exception 'Invalid report status'; end if;
  update public.listing_reports set status=p_status,resolved_at=case when p_status in ('resolved','rejected') then now() else null end where id=p_report_id;
  if not found then raise exception 'Report not found'; end if;
end;
$$;
revoke all on function public.admin_resolve_listing_report(uuid,text) from public;
grant execute on function public.admin_resolve_listing_report(uuid,text) to authenticated;

create or replace function public.admin_list_reports()
returns table(id uuid,apartment_id uuid,reporter_id uuid,title text,reason text,status text,created_at timestamptz)
language plpgsql
security definer
set search_path=public
as $$
begin
  if not public.is_current_user_admin() then raise exception 'Administrator access required'; end if;
  return query select r.id,r.apartment_id,r.reporter_id,a.title,r.reason,r.status,r.created_at
    from public.listing_reports r join public.apartments a on a.id=r.apartment_id
    order by r.created_at desc;
end;
$$;
revoke all on function public.admin_list_reports() from public;
grant execute on function public.admin_list_reports() to authenticated;

-- Owner payout accounting. Actual bank transfer remains an operator/provider action.
create table if not exists public.platform_settings(
  id boolean primary key default true check(id),
  commission_bps integer check(commission_bps between 0 and 10000),
  updated_at timestamptz not null default now()
);
insert into public.platform_settings(id,commission_bps) values(true,null) on conflict(id) do nothing;

create table if not exists public.owner_payouts(
  id uuid primary key default gen_random_uuid(),
  reservation_id uuid not null unique references public.reservations(id) on delete restrict,
  owner_id uuid not null references public.profiles(id),
  gross_amount bigint not null check(gross_amount>0),
  commission_amount bigint not null check(commission_amount>=0),
  net_amount bigint not null check(net_amount>0),
  currency text not null default 'UZS',
  status text not null default 'requested' check(status in ('requested','approved','paid','failed')),
  payout_reference text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  paid_at timestamptz
);
create index if not exists owner_payouts_owner_idx on public.owner_payouts(owner_id,created_at desc);
alter table public.owner_payouts enable row level security;
create policy "owners read own payouts" on public.owner_payouts
for select to authenticated using(owner_id=auth.uid());

create or replace function public.admin_get_platform_commission()
returns integer
language plpgsql
security definer
set search_path=public
as $$
declare v_bps integer;
begin
  if not public.is_current_user_admin() then raise exception 'Administrator access required'; end if;
  select commission_bps into v_bps from public.platform_settings where id=true;
  return v_bps;
end;
$$;
revoke all on function public.admin_get_platform_commission() from public;
grant execute on function public.admin_get_platform_commission() to authenticated;

create or replace function public.admin_set_platform_commission(p_commission_bps integer)
returns void
language plpgsql
security definer
set search_path=public
as $$
begin
  if not public.is_current_user_admin() then raise exception 'Administrator access required'; end if;
  if p_commission_bps is null or p_commission_bps<0 or p_commission_bps>10000 then raise exception 'Commission must be between 0 and 10000 basis points'; end if;
  update public.platform_settings set commission_bps=p_commission_bps,updated_at=now() where id=true;
end;
$$;
revoke all on function public.admin_set_platform_commission(integer) from public;
grant execute on function public.admin_set_platform_commission(integer) to authenticated;

create or replace function public.owner_request_payout(p_reservation_id uuid)
returns uuid
language plpgsql
security definer
set search_path=public
as $$
declare
  v_uid uuid:=auth.uid();
  v_res public.reservations%rowtype;
  v_owner uuid;
  v_bps integer;
  v_commission bigint;
  v_net bigint;
  v_id uuid;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  select * into v_res from public.reservations where id=p_reservation_id for update;
  if not found then raise exception 'Reservation not found'; end if;
  select owner_id into v_owner from public.apartments where id=v_res.apartment_id;
  if v_owner<>v_uid or not exists(select 1 from public.profiles p where p.id=v_uid and p.role in ('owner','admin')) then
    raise exception 'Verified apartment owner required';
  end if;
  if v_res.status<>'checked_out' or v_res.payment_status<>'paid' then
    raise exception 'Payout is available only after completed and paid stays';
  end if;
  select commission_bps into v_bps from public.platform_settings where id=true;
  if v_bps is null then raise exception 'Platform commission must be configured by an administrator first'; end if;
  v_commission:=round(v_res.total::numeric*v_bps/10000)::bigint;
  v_net:=v_res.total-v_commission;
  if v_net<=0 then raise exception 'Net payout must be positive'; end if;
  insert into public.owner_payouts(reservation_id,owner_id,gross_amount,commission_amount,net_amount,currency)
  values(v_res.id,v_uid,v_res.total,v_commission,v_net,v_res.currency)
  returning id into v_id;
  return v_id;
end;
$$;
revoke all on function public.owner_request_payout(uuid) from public;
grant execute on function public.owner_request_payout(uuid) to authenticated;

create or replace function public.admin_list_payouts()
returns table(id uuid,reservation_id uuid,owner_id uuid,gross_amount bigint,commission_amount bigint,net_amount bigint,currency text,status text,payout_reference text,created_at timestamptz)
language plpgsql
security definer
set search_path=public
as $$
begin
  if not public.is_current_user_admin() then raise exception 'Administrator access required'; end if;
  return query select p.id,p.reservation_id,p.owner_id,p.gross_amount,p.commission_amount,p.net_amount,p.currency,p.status,p.payout_reference,p.created_at
    from public.owner_payouts p order by p.created_at desc;
end;
$$;
revoke all on function public.admin_list_payouts() from public;
grant execute on function public.admin_list_payouts() to authenticated;

create or replace function public.admin_update_payout(p_payout_id uuid,p_status text,p_reference text default '')
returns void
language plpgsql
security definer
set search_path=public
as $$
begin
  if not public.is_current_user_admin() then raise exception 'Administrator access required'; end if;
  if p_status not in ('approved','paid','failed') then raise exception 'Invalid payout status'; end if;
  if p_status='paid' and length(trim(coalesce(p_reference,'')))<3 then raise exception 'Transfer reference is required before marking paid'; end if;
  update public.owner_payouts set status=p_status,payout_reference=case when p_reference='' then payout_reference else p_reference end,
    paid_at=case when p_status='paid' then now() else paid_at end,updated_at=now()
    where id=p_payout_id;
  if not found then raise exception 'Payout not found'; end if;
end;
$$;
revoke all on function public.admin_update_payout(uuid,text,text) from public;
grant execute on function public.admin_update_payout(uuid,text,text) to authenticated;

create or replace function public.admin_list_payments()
returns table(id uuid,reservation_id uuid,guest_id uuid,provider text,provider_payment_id text,amount bigint,currency text,status text,created_at timestamptz)
language plpgsql
security definer
set search_path=public
as $$
begin
  if not public.is_current_user_admin() then raise exception 'Administrator access required'; end if;
  return query select t.id,t.reservation_id,t.guest_id,t.provider,t.provider_payment_id,t.amount,t.currency,t.status,t.created_at
    from public.payment_transactions t order by t.created_at desc;
end;
$$;
revoke all on function public.admin_list_payments() from public;
grant execute on function public.admin_list_payments() to authenticated;
