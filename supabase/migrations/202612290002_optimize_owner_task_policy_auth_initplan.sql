-- Avoid per-row auth.uid() evaluation in the owner task visibility policy.
DO $migration$
DECLARE
  policy_row record;
  statement_sql text;
BEGIN
  SELECT schemaname, tablename, policyname, qual, with_check
  INTO policy_row
  FROM pg_policies
  WHERE schemaname = 'public'
    AND tablename = 'reservation_tasks'
    AND policyname = 'owner role reads tasks for paid bookings';

  IF FOUND THEN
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
  END IF;
END;
$migration$;
