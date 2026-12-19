-- Run in Supabase SQL Editor after all migrations have been applied.
-- This is a fail-fast schema/security contract check, not a substitute for live RLS tests.

do $$
declare
  v_table text;
begin
  foreach v_table in array array[
    'profiles',
    'apartments',
    'reservations',
    'reservation_services',
    'reservation_grocery_orders',
    'reviews',
    'diagnostic_events',
    'owner_notifications',
    'payment_attempts',
    'apartment_photos',
    'reservation_conversations',
    'reservation_messages'
  ] loop
    if to_regclass('public.' || v_table) is null then
      raise exception 'Missing required table: public.%', v_table;
    end if;

    if not exists (
      select 1
      from pg_class c
      join pg_namespace n on n.oid = c.relnamespace
      where n.nspname = 'public'
        and c.relname = v_table
        and c.relrowsecurity = true
    ) then
      raise exception 'RLS is not enabled on public.%', v_table;
    end if;
  end loop;

  if exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'reservations'
      and cmd in ('INSERT', 'UPDATE', 'ALL')
  ) then
    raise exception 'Unsafe direct write policy found on reservations';
  end if;

  if exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'reservation_services'
      and cmd in ('INSERT', 'UPDATE', 'ALL')
  ) then
    raise exception 'Unsafe direct write policy found on reservation_services';
  end if;

  if exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'reservation_grocery_orders'
      and cmd in ('INSERT', 'UPDATE', 'DELETE', 'ALL')
  ) then
    raise exception 'Unsafe direct write policy found on reservation_grocery_orders';
  end if;

  if not exists (
    select 1 from pg_constraint
    where conname = 'reservations_no_overlapping_active'
      and contype = 'x'
  ) then
    raise exception 'Reservation overlap exclusion constraint is missing';
  end if;

  if not exists (
    select 1 from pg_trigger
    where tgname = 'profiles_prevent_role_escalation'
      and not tgisinternal
  ) then
    raise exception 'Profile role protection trigger is missing';
  end if;

  if to_regprocedure('public.guest_create_reservation(uuid,timestamp with time zone,timestamp with time zone,integer,text)') is null then
    raise exception 'Guest reservation RPC is missing';
  end if;
  if to_regprocedure('public.owner_update_reservation_status(uuid,public.reservation_status,text)') is null then
    raise exception 'Owner reservation status RPC is missing';
  end if;
  if to_regprocedure('public.admin_set_profile_role(uuid,public.account_role)') is null then
    raise exception 'Admin role assignment RPC is missing';
  end if;
  if to_regprocedure('public.expire_unpaid_reservations()') is null then
    raise exception 'Payment expiry RPC is missing';
  end if;

  if not exists (
    select 1 from storage.buckets where id = 'apartment-photos' and public = true
  ) then
    raise exception 'Apartment photo storage bucket is missing or not public';
  end if;

  if not exists (
    select 1 from information_schema.columns
    where table_schema = 'public'
      and table_name = 'reservations'
      and column_name = 'payment_due_at'
  ) then
    raise exception '15-minute payment deadline column is missing';
  end if;
end;
$$;

select 'Booking Home backend schema contract: PASS' as result;
