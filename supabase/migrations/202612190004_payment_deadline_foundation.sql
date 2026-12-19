-- Booking Home: payment deadline and provider-neutral payment ledger.
-- Real gateway credentials and callbacks are configured only after provider onboarding.

alter table public.reservations
  add column if not exists payment_due_at timestamptz;

create table if not exists public.payment_attempts (
  id uuid primary key default gen_random_uuid(),
  reservation_id uuid not null references public.reservations(id) on delete cascade,
  guest_id uuid not null references public.profiles(id),
  provider text not null check (provider in ('click', 'payme')),
  provider_transaction_id text,
  idempotency_key text not null unique,
  amount bigint not null check (amount > 0),
  currency text not null default 'UZS',
  status text not null default 'created'
    check (status in ('created', 'pending', 'succeeded', 'failed', 'cancelled', 'refunded')),
  provider_payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (provider, provider_transaction_id)
);

create index if not exists payment_attempts_reservation_idx
  on public.payment_attempts(reservation_id, created_at desc);
create index if not exists payment_attempts_guest_idx
  on public.payment_attempts(guest_id, created_at desc);

alter table public.payment_attempts enable row level security;
drop policy if exists "guest reads own payment attempts" on public.payment_attempts;
create policy "guest reads own payment attempts"
  on public.payment_attempts for select to authenticated
  using (guest_id = auth.uid());

-- Every new reservation has the agreed 15-minute payment window.
create or replace function public.guest_create_reservation(
  p_apartment_id uuid,
  p_check_in timestamptz,
  p_check_out timestamptz,
  p_guest_count integer,
  p_guest_note text default ''
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_guest uuid := auth.uid();
  v_apartment public.apartments%rowtype;
  v_nights integer;
  v_total bigint;
  v_reservation_id uuid;
begin
  if v_guest is null then raise exception 'Authentication required'; end if;
  if p_check_in is null or p_check_out is null or p_check_out <= p_check_in then
    raise exception 'Invalid reservation dates';
  end if;
  if p_check_in <= now() then raise exception 'Check-in must be in the future'; end if;
  if p_guest_count is null or p_guest_count < 1 then raise exception 'Invalid guest count'; end if;

  select * into v_apartment
  from public.apartments
  where id = p_apartment_id and active = true
  for share;

  if not found then raise exception 'Apartment is unavailable'; end if;
  if p_guest_count > v_apartment.max_guests then raise exception 'Guest count exceeds apartment capacity'; end if;

  v_nights := p_check_out::date - p_check_in::date;
  if v_nights < 1 then raise exception 'Reservation must include at least one night'; end if;
  v_total := v_apartment.nightly_price * v_nights;

  insert into public.reservations(
    apartment_id, guest_id, check_in, check_out, guest_count,
    currency, accommodation_total, services_total, total, guest_note,
    demo_booking, payment_status, payment_due_at
  )
  values (
    v_apartment.id, v_guest, p_check_in, p_check_out, p_guest_count,
    v_apartment.currency, v_total, 0, v_total, coalesce(p_guest_note, ''),
    false, 'pending', now() + interval '15 minutes'
  )
  returning id into v_reservation_id;

  insert into public.reservation_events(reservation_id, actor_id, event_type, message)
  values (v_reservation_id, v_guest, 'reservation_requested', 'Гость отправил запрос на бронирование');

  insert into public.owner_notifications(owner_id, reservation_id, notification_type, title, body)
  values (v_apartment.owner_id, v_reservation_id, 'new_reservation', 'Новая заявка', 'Поступила новая заявка на бронирование');

  return v_reservation_id;
end;
$$;

revoke all on function public.guest_create_reservation(uuid,timestamptz,timestamptz,integer,text) from public;
grant execute on function public.guest_create_reservation(uuid,timestamptz,timestamptz,integer,text) to authenticated;

-- Invoked later by a trusted scheduler/Edge Function. It is not callable by guests.
create or replace function public.expire_unpaid_reservations()
returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_count integer;
begin
  update public.reservations
  set status = 'cancelled',
      payment_status = 'failed',
      updated_at = now()
  where payment_status = 'pending'
    and payment_due_at is not null
    and payment_due_at <= now()
    and status = 'requested';

  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

revoke all on function public.expire_unpaid_reservations() from public, anon, authenticated;
grant execute on function public.expire_unpaid_reservations() to service_role;
