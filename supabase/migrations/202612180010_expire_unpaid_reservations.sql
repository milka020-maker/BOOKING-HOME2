-- Booking Home: server-side expiry for unpaid reservation requests.
-- The function is intended to be invoked by a trusted scheduled Edge Function.
-- It is not callable by anon/authenticated clients.

create or replace function public.expire_unpaid_reservations()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_expired_count integer := 0;
begin
  update public.reservations
  set status = 'cancelled',
      updated_at = now()
  where payment_status = 'demo_unpaid'
    and status in ('requested', 'confirmed')
    and payment_deadline_at is not null
    and payment_deadline_at <= now();

  get diagnostics v_expired_count = row_count;
  return v_expired_count;
end;
$$;

revoke all on function public.expire_unpaid_reservations() from public, anon, authenticated;
grant execute on function public.expire_unpaid_reservations() to service_role;

comment on function public.expire_unpaid_reservations() is
  'Cancels requested/confirmed demo-unpaid reservations after their 15-minute payment deadline. Invoke only from a trusted scheduled server function.';
