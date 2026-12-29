-- Preflight assertions for 202612290008_guest_calendar_privacy_projection.sql
-- Run against an isolated Supabase-compatible database after applying migrations.
do $$
declare
  v_def text;
  v_security_definer boolean;
  v_config text[];
begin
  select pg_get_functiondef(p.oid), p.prosecdef, p.proconfig
    into v_def, v_security_definer, v_config
  from pg_proc p
  where p.oid = 'public.guest_list_apartment_unavailable_periods(uuid,date,date)'::regprocedure;

  if v_security_definer is not true then
    raise exception 'Calendar security regression: SECURITY DEFINER behavior changed';
  end if;
  if not ('search_path=pg_catalog, public' = any(coalesce(v_config, array[]::text[]))) then
    raise exception 'Calendar security regression: hardened search_path is missing';
  end if;
  if v_def not ilike '%range_agg%' then
    raise exception 'Calendar privacy regression: occupied periods are not merged';
  end if;
  if v_def not ilike '%cannot exceed 366 days%' then
    raise exception 'Calendar privacy regression: public range limit is missing';
  end if;
  if has_function_privilege('anon',
      'public.guest_list_apartment_unavailable_periods(uuid,date,date)'::regprocedure,
      'EXECUTE') is not true then
    raise exception 'Guest calendar regression: anon access was removed';
  end if;
  if has_function_privilege('authenticated',
      'public.guest_list_apartment_unavailable_periods(uuid,date,date)'::regprocedure,
      'EXECUTE') is not true then
    raise exception 'Guest calendar regression: authenticated access was removed';
  end if;
  if exists (
    select 1
    from pg_proc p,
         lateral aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) acl
    where p.oid = 'public.guest_list_apartment_unavailable_periods(uuid,date,date)'::regprocedure
      and acl.grantee = 0
      and acl.privilege_type = 'EXECUTE'
  ) then
    raise exception 'Calendar security regression: PUBLIC execute remains granted';
  end if;
end;
$$;

-- Verify PostgreSQL range_agg merges overlapping and adjacent occupied periods.
do $$
declare
  v_count integer;
  v_lower date;
  v_upper date;
begin
  with source_ranges(period) as (
    values
      (daterange(date '2026-01-01', date '2026-01-03', '[)')),
      (daterange(date '2026-01-02', date '2026-01-05', '[)')),
      (daterange(date '2026-01-05', date '2026-01-06', '[)'))
  ),
  merged_ranges as (
    select unnest(range_agg(period)) as period
    from source_ranges
  )
  select count(*), min(lower(period)), max(upper(period))
    into v_count, v_lower, v_upper
  from merged_ranges;

  if v_count <> 1 or v_lower <> date '2026-01-01' or v_upper <> date '2026-01-06' then
    raise exception 'Range merge regression: expected one merged interval [2026-01-01, 2026-01-06)';
  end if;
end;
$$;

-- Input validation tests: both calls must raise the expected exception.
do $$
begin
  begin
    perform * from public.guest_list_apartment_unavailable_periods(
      '00000000-0000-0000-0000-000000000001'::uuid,
      date '2026-01-10',
      date '2026-01-01'
    );
    raise exception 'Expected reversed date range to be rejected';
  exception when others then
    if sqlerrm = 'Expected reversed date range to be rejected' then raise; end if;
    if sqlerrm <> 'Invalid availability date range' then raise; end if;
  end;

  begin
    perform * from public.guest_list_apartment_unavailable_periods(
      '00000000-0000-0000-0000-000000000001'::uuid,
      date '2026-01-01',
      date '2027-01-03'
    );
    raise exception 'Expected overlong date range to be rejected';
  exception when others then
    if sqlerrm = 'Expected overlong date range to be rejected' then raise; end if;
    if sqlerrm <> 'Availability range cannot exceed 366 days' then raise; end if;
  end;
end;
$$;
