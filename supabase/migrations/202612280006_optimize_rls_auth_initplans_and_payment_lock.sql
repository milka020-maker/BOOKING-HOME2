-- Evaluate auth.uid() once per statement instead of once per candidate row in RLS policies.
DO $migration$
DECLARE
  policy_row record;
  statement_sql text;
BEGIN
  FOR policy_row IN
    SELECT schemaname, tablename, policyname, qual, with_check
    FROM pg_policies
    WHERE schemaname = 'public'
      AND (
        coalesce(qual, '') LIKE '%auth.uid()%'
        OR coalesce(with_check, '') LIKE '%auth.uid()%'
      )
  LOOP
    statement_sql := format(
      'ALTER POLICY %I ON %I.%I',
      policy_row.policyname,
      policy_row.schemaname,
      policy_row.tablename
    );
    IF policy_row.qual IS NOT NULL THEN
      statement_sql := statement_sql || format(
        ' USING (%s)',
        replace(policy_row.qual, 'auth.uid()', '(select auth.uid())')
      );
    END IF;
    IF policy_row.with_check IS NOT NULL THEN
      statement_sql := statement_sql || format(
        ' WITH CHECK (%s)',
        replace(policy_row.with_check, 'auth.uid()', '(select auth.uid())')
      );
    END IF;
    EXECUTE statement_sql;
  END LOOP;
END;
$migration$;

-- At most one uncompleted provider attempt may reserve a booking at a time.
CREATE UNIQUE INDEX IF NOT EXISTS booking_payment_attempts_one_pending_per_reservation
  ON public.booking_payment_attempts(reservation_id)
  WHERE state = 1;
