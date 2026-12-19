-- Booking Home: server-side security, booking integrity and operational records.
-- Apply only after the base schema and grocery-order migrations.

create extension if not exists btree_gist;

-- A profile's role is assigned only by trusted server/admin operations.
create or replace function public.prevent_client_role_escalation()
returns trigger
language plpgsql
security invoker
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is not null and new.role is distinct from old.role then
    raise exception 'Profile role can only be changed by a trusted administrator';
  end if;
  return new;
end;
$$;

drop trigger if exists profiles_prevent_role_escalation on public.profiles;
create trigger profiles_prevent_role_escalation
before update of role on public.profiles
for each row execute function public.prevent_client_role_escalation();

-- Create a guest profile at sign-up. Role metadata supplied by the client is ignored.
create or replace function public.create_guest_profile_for_new_user()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  insert into public.profiles(id, role, display_name)
  values (
    new.id,
    'guest',
    coalesce(nullif(trim(new.raw_user_meta_data ->> 'display_name'), ''), '')
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created_booking_home on auth.users;
create trigger on_auth_user_created_booking_home
after insert on auth.users
for each row execute function public.create_guest_profile_for_new_user();

-- Prevent overlapping non-cancelled reservations at the database level.
alter table public.reservations
  drop constraint if exists reservations_no_overlapping_active;
alter table public.reservations
  add constraint reservations_no_overlapping_active
  exclude using gist (
    apartment_id with =,
    tstzrange(check_in, check_out, '[)') with &&
  )
  where (status not in ('cancelled', 'declined'));

-- Replace broad client mutations with narrow, validated server operations.
drop policy if exists "guest creates reservation" on public.reservations;
drop policy if exists "guest or owner updates reservation" on public.reservations;
drop policy if exists "guest add reservation service" on public.reservation_services;
drop policy if exists "authenticated add event" on public.reservation_events;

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

  v_nights := (p_check_out::date - p_check_in::date);
  if v_nights < 1 then raise exception 'Reservation must include at least one night'; end if;
  v_total := v_apartment.nightly_price * v_nights;

  insert into public.reservations(
    apartment_id, guest_id, check_in, check_out, guest_count,
    currency, accommodation_total, services_total, total, guest_note,
    demo_booking, payment_status
  )
  values (
    v_apartment.id, v_guest, p_check_in, p_check_out, p_guest_count,
    v_apartment.currency, v_total, 0, v_total, coalesce(p_guest_note, ''),
    false, 'pending'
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

create or replace function public.guest_request_service(
  p_reservation_id uuid,
  p_service_id uuid,
  p_quantity integer default 1,
  p_guest_details text default ''
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_guest uuid := auth.uid();
  v_owner uuid;
  v_service public.service_catalog%rowtype;
  v_service_request_id uuid;
begin
  if v_guest is null then raise exception 'Authentication required'; end if;
  if p_quantity is null or p_quantity < 1 or p_quantity > 50 then raise exception 'Invalid service quantity'; end if;

  select a.owner_id into v_owner
  from public.reservations r
  join public.apartments a on a.id = r.apartment_id
  where r.id = p_reservation_id and r.guest_id = v_guest
    and r.status not in ('cancelled', 'declined', 'checked_out');

  if v_owner is null then raise exception 'Reservation not found or service request is not allowed'; end if;

  select * into v_service
  from public.service_catalog
  where id = p_service_id and enabled = true
    and (owner_id is null or owner_id = v_owner);

  if not found then raise exception 'Service is unavailable'; end if;

  insert into public.reservation_services(
    reservation_id, service_id, service_name, quantity, unit_price, guest_details, approval_status
  )
  values (
    p_reservation_id, v_service.id, v_service.name, p_quantity,
    v_service.price, coalesce(p_guest_details, ''), 'requested'
  )
  returning id into v_service_request_id;

  insert into public.reservation_events(reservation_id, actor_id, event_type, message)
  values (p_reservation_id, v_guest, 'service_requested', 'Гость запросил дополнительную услугу');

  insert into public.owner_notifications(owner_id, reservation_id, notification_type, title, body)
  values (v_owner, p_reservation_id, 'service_approval', 'Нужна проверка услуги', 'Гость запросил дополнительную услугу');

  return v_service_request_id;
end;
$$;

revoke all on function public.guest_request_service(uuid,uuid,integer,text) from public;
grant execute on function public.guest_request_service(uuid,uuid,integer,text) to authenticated;

create or replace function public.owner_decide_reservation_service(
  p_service_request_id uuid,
  p_approved boolean
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_owner uuid := auth.uid();
  v_reservation_id uuid;
  v_apartment_owner uuid;
begin
  if v_owner is null then raise exception 'Authentication required'; end if;

  select rs.reservation_id, a.owner_id
    into v_reservation_id, v_apartment_owner
  from public.reservation_services rs
  join public.reservations r on r.id = rs.reservation_id
  join public.apartments a on a.id = r.apartment_id
  where rs.id = p_service_request_id
  for update of rs;

  if v_reservation_id is null or v_apartment_owner <> v_owner then
    raise exception 'Service request not found';
  end if;

  update public.reservation_services
  set approval_status = case when p_approved then 'approved' else 'declined' end
  where id = p_service_request_id and approval_status = 'requested';

  if not found then raise exception 'Service request has already been processed'; end if;

  update public.reservations r
  set services_total =
      coalesce((select sum(rs.unit_price * rs.quantity)
                from public.reservation_services rs
                where rs.reservation_id = r.id and rs.approval_status = 'approved'), 0)
      + coalesce((select sum(go.customer_quote_total)
                  from public.reservation_grocery_orders go
                  where go.reservation_id = r.id and go.included_in_booking = true
                    and go.quote_status = 'accepted'), 0),
      updated_at = now()
  where r.id = v_reservation_id;

  update public.reservations
  set total = accommodation_total + services_total, updated_at = now()
  where id = v_reservation_id;

  insert into public.reservation_events(reservation_id, actor_id, event_type, message)
  values (v_reservation_id, v_owner,
    case when p_approved then 'service_approved' else 'service_declined' end,
    case when p_approved then 'Владелец подтвердил услугу' else 'Владелец отклонил услугу' end);
end;
$$;

revoke all on function public.owner_decide_reservation_service(uuid,boolean) from public;
grant execute on function public.owner_decide_reservation_service(uuid,boolean) to authenticated;

-- Reviews are tied to a completed stay and cannot be forged as another guest.
create table if not exists public.reviews (
  id uuid primary key default gen_random_uuid(),
  reservation_id uuid not null unique references public.reservations(id) on delete cascade,
  apartment_id uuid not null references public.apartments(id),
  guest_id uuid not null references public.profiles(id),
  rating smallint not null check (rating between 1 and 5),
  comment text not null default '' check (char_length(comment) <= 3000),
  published boolean not null default true,
  created_at timestamptz not null default now()
);

create index if not exists reviews_apartment_published_idx
  on public.reviews(apartment_id, created_at desc) where published = true;

alter table public.reviews enable row level security;
drop policy if exists "public read published reviews" on public.reviews;
create policy "public read published reviews"
  on public.reviews for select to anon, authenticated using (published = true);

create or replace function public.guest_submit_review(
  p_reservation_id uuid,
  p_rating integer,
  p_comment text default ''
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_guest uuid := auth.uid();
  v_apartment_id uuid;
  v_review_id uuid;
begin
  if v_guest is null then raise exception 'Authentication required'; end if;
  if p_rating is null or p_rating < 1 or p_rating > 5 then raise exception 'Rating must be between 1 and 5'; end if;
  if char_length(coalesce(p_comment, '')) > 3000 then raise exception 'Review is too long'; end if;

  select apartment_id into v_apartment_id
  from public.reservations
  where id = p_reservation_id and guest_id = v_guest and status = 'checked_out';

  if v_apartment_id is null then raise exception 'Only guests with a completed stay can review'; end if;

  insert into public.reviews(reservation_id, apartment_id, guest_id, rating, comment)
  values (p_reservation_id, v_apartment_id, v_guest, p_rating, coalesce(p_comment, ''))
  returning id into v_review_id;

  return v_review_id;
end;
$$;

revoke all on function public.guest_submit_review(uuid,integer,text) from public;
grant execute on function public.guest_submit_review(uuid,integer,text) to authenticated;

-- Append-only diagnostics. Payloads are bounded to avoid accidental large uploads.
create table if not exists public.diagnostic_events (
  id bigint generated always as identity primary key,
  user_id uuid references public.profiles(id) on delete set null,
  session_id uuid,
  event_name text not null check (char_length(event_name) between 1 and 120),
  event_type text not null check (event_type in ('action', 'navigation', 'validation', 'network', 'backend', 'exception', 'lifecycle')),
  screen_name text not null default '',
  outcome text not null default 'recorded'
    check (outcome in ('started', 'succeeded', 'failed', 'cancelled', 'abandoned', 'recorded')),
  error_code text,
  error_message text,
  event_data jsonb not null default '{}'::jsonb,
  device_context jsonb not null default '{}'::jsonb,
  occurred_at timestamptz not null,
  received_at timestamptz not null default now(),
  check (pg_column_size(event_data) <= 16384),
  check (pg_column_size(device_context) <= 8192)
);

create index if not exists diagnostic_events_user_time_idx
  on public.diagnostic_events(user_id, occurred_at desc);
create index if not exists diagnostic_events_session_time_idx
  on public.diagnostic_events(session_id, occurred_at desc);
create index if not exists diagnostic_events_failure_idx
  on public.diagnostic_events(outcome, received_at desc)
  where outcome = 'failed';

alter table public.diagnostic_events enable row level security;
drop policy if exists "users insert own diagnostics" on public.diagnostic_events;
create policy "users insert own diagnostics"
  on public.diagnostic_events for insert to authenticated
  with check (user_id = auth.uid());
drop policy if exists "users read own diagnostics" on public.diagnostic_events;
create policy "users read own diagnostics"
  on public.diagnostic_events for select to authenticated
  using (user_id = auth.uid());

-- Owner inbox notifications are written by trusted database functions/triggers only.
create table if not exists public.owner_notifications (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  reservation_id uuid references public.reservations(id) on delete cascade,
  notification_type text not null,
  title text not null,
  body text not null default '',
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create index if not exists owner_notifications_owner_unread_idx
  on public.owner_notifications(owner_id, created_at desc) where read_at is null;

alter table public.owner_notifications enable row level security;
drop policy if exists "owners read own notifications" on public.owner_notifications;
create policy "owners read own notifications"
  on public.owner_notifications for select to authenticated
  using (owner_id = auth.uid());

create or replace function public.owner_mark_notification_read(p_notification_id uuid)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  update public.owner_notifications
  set read_at = coalesce(read_at, now())
  where id = p_notification_id and owner_id = auth.uid();
  if not found then raise exception 'Notification not found'; end if;
end;
$$;

revoke all on function public.owner_mark_notification_read(uuid) from public;
grant execute on function public.owner_mark_notification_read(uuid) to authenticated;

-- Public aggregate for apartment cards; only published review scores are exposed.
create or replace view public.apartment_review_summary
with (security_invoker = true)
as
select apartment_id,
       count(*)::integer as review_count,
       round(avg(rating)::numeric, 2) as average_rating
from public.reviews
where published = true
group by apartment_id;

grant select on public.apartment_review_summary to anon, authenticated;
