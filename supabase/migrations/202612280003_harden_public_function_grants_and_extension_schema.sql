-- Harden SECURITY DEFINER RPC exposure without assuming Supabase event-trigger helpers exist.
-- Keep the public availability calendar RPC intentionally callable by guests.
DO $migration$
DECLARE
  function_row record;
BEGIN
  IF to_regprocedure('public.rls_auto_enable()') IS NOT NULL THEN
    EXECUTE 'REVOKE ALL ON FUNCTION public.rls_auto_enable() FROM PUBLIC, anon, authenticated';
  END IF;

  FOR function_row IN
    SELECT p.oid::regprocedure AS signature
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.prosecdef
      AND p.proname <> 'guest_list_apartment_unavailable_periods'
      AND p.proname <> 'handle_new_user_profile'
  LOOP
    EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon', function_row.signature);
  END LOOP;

  -- Trigger function: callable only by the trigger mechanism, not by API roles.
  IF to_regprocedure('public.handle_new_user_profile()') IS NOT NULL THEN
    EXECUTE 'REVOKE ALL ON FUNCTION public.handle_new_user_profile() FROM PUBLIC, anon, authenticated';
  END IF;

  -- Explicitly scope the one intentionally public, read-only calendar RPC.
  IF to_regprocedure('public.guest_list_apartment_unavailable_periods(uuid,date,date)') IS NOT NULL THEN
    EXECUTE 'REVOKE ALL ON FUNCTION public.guest_list_apartment_unavailable_periods(uuid,date,date) FROM PUBLIC, anon, authenticated';
    EXECUTE 'GRANT EXECUTE ON FUNCTION public.guest_list_apartment_unavailable_periods(uuid,date,date) TO anon, authenticated';
  END IF;

  -- Review eligibility is meaningful only for signed-in guests.
  IF to_regprocedure('public.guest_can_review_apartment(uuid)') IS NOT NULL THEN
    EXECUTE 'GRANT EXECUTE ON FUNCTION public.guest_can_review_apartment(uuid) TO authenticated';
  END IF;
END;
$migration$;

-- Keep the GiST operator classes outside the exposed public API schema.
DO $migration$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM pg_extension e
    JOIN pg_namespace n ON n.oid = e.extnamespace
    WHERE e.extname = 'btree_gist'
      AND n.nspname <> 'extensions'
  ) THEN
    ALTER EXTENSION btree_gist SET SCHEMA extensions;
  END IF;
END;
$migration$;
