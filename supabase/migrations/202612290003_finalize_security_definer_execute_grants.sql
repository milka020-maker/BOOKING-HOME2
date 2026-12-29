-- Apply least-privilege EXECUTE grants after all current public SECURITY DEFINER
-- functions have been created. Authenticated RPC grants are preserved; anonymous
-- access is retained only for the read-only availability calendar endpoint.
DO $migration$
DECLARE
  function_row record;
BEGIN
  FOR function_row IN
    SELECT p.oid::regprocedure AS signature
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.prosecdef
      AND p.proname NOT IN (
        'guest_list_apartment_unavailable_periods',
        'handle_new_user_profile'
      )
  LOOP
    EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon', function_row.signature);
  END LOOP;

  IF to_regprocedure('public.handle_new_user_profile()') IS NOT NULL THEN
    EXECUTE 'REVOKE ALL ON FUNCTION public.handle_new_user_profile() FROM PUBLIC, anon, authenticated';
  END IF;

  IF to_regprocedure('public.rls_auto_enable()') IS NOT NULL THEN
    EXECUTE 'REVOKE ALL ON FUNCTION public.rls_auto_enable() FROM PUBLIC, anon, authenticated';
  END IF;

  IF to_regprocedure('public.guest_list_apartment_unavailable_periods(uuid,date,date)') IS NOT NULL THEN
    EXECUTE 'REVOKE ALL ON FUNCTION public.guest_list_apartment_unavailable_periods(uuid,date,date) FROM PUBLIC, anon, authenticated';
    EXECUTE 'GRANT EXECUTE ON FUNCTION public.guest_list_apartment_unavailable_periods(uuid,date,date) TO anon, authenticated';
  END IF;

  IF to_regprocedure('public.guest_can_review_apartment(uuid)') IS NOT NULL THEN
    EXECUTE 'GRANT EXECUTE ON FUNCTION public.guest_can_review_apartment(uuid) TO authenticated';
  END IF;
END;
$migration$;
