-- Booking Home: server-side expiry for unpaid reservation requests.
-- The function is intended to be invoked by a trusted scheduled Edge Function.
-- It is not callable by anon/authenticated clients.

-- The payment deadline is part of the reservation contract and must exist
-- before later calendar/expiry migrations reference it.
alter table public.reservations
  add column if not exists payment_deadline_at timestamptz;

-- Backfill existing unpaid requests using their original creation time.
update public.reservations
set payment_deadline_at = created_at + interval '15 minutes'
where payment_status = 'demo_unpaid'
  and payment_deadline_at is null;

create or replace function public.set_booking_payment_deadline()
returns trigger
language plpgsql
set search_path = public
as $booking_home$
begin
  if new.payment_status = 'demo_unpaid' and new.payment_deadline_at is null then
    new.payment_deadline_at := coalesce(new.created_at, now()) + interval '15 minutes';
  end if;
  return new;
end;
$booking_home$;
drop trigger if exists booking_payment_deadline on public.reservations;
create trigger booking_payment_deadline
before insert or update of payment_status on public.reservations
for each row execute function public.set_booking_payment_deadline();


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
