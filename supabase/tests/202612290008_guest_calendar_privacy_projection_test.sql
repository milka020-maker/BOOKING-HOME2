-- Preflight assertions for 202612290008_guest_calendar_privacy_projection.sql
-- Run against an isolated Supabase-compatible database after applying migrations.
do $$
declare
  v_def text;
begin
  select pg_get_functiondef(
    'public.guest_list_apartment_unavailable_periods(uuid,date,date)'::regprocedure
  ) into v_def;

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
