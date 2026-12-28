-- Expire both demo-unpaid and real pending payment reservations at their deadline.
CREATE OR REPLACE FUNCTION public.expire_unpaid_reservations()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $function$
DECLARE
  v_expired_count integer := 0;
BEGIN
  UPDATE public.reservations
  SET status = 'cancelled',
      updated_at = now()
  WHERE payment_status IN ('demo_unpaid', 'pending')
    AND status IN ('requested', 'confirmed')
    AND payment_deadline_at IS NOT NULL
    AND payment_deadline_at <= now();

  GET DIAGNOSTICS v_expired_count = ROW_COUNT;
  RETURN v_expired_count;
END;
$function$;

REVOKE ALL ON FUNCTION public.expire_unpaid_reservations() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.expire_unpaid_reservations() TO service_role;
