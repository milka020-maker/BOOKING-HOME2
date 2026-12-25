-- Booking Home Premium: secure service selection, owner price offers and reservation chat.
-- Source migration only. Do not apply remotely until the isolated migration chain is replayed and reviewed.

alter table public.reservations
  add column if not exists payment_deadline_at timestamptz,
  add column if not exists no_show_policy_snapshot text not null default
    'После оплаты бронирование считается подтверждённым; при незаезде возврат не производится.';

create or replace function public.set_reservation_payment_deadline()
returns trigger language plpgsql set search_path=public
as $$
begin
  if new.payment_deadline_at is null
     and new.status='requested'
     and new.payment_status='demo_unpaid' then
    new.payment_deadline_at := now() + interval '15 minutes';
  end if;
  return new;
end;
$$;
drop trigger if exists reservation_payment_deadline on public.reservations;
create trigger reservation_payment_deadline
  before insert on public.reservations
  for each row execute function public.set_reservation_payment_deadline();
revoke all on function public.set_reservation_payment_deadline() from public;

create table if not exists public.reservation_price_offers (
  id uuid primary key default gen_random_uuid(),
  reservation_id uuid not null references public.reservations(id) on delete cascade,
  owner_id uuid not null references public.profiles(id),
  guest_id uuid not null references public.profiles(id),
  proposed_total bigint not null check (proposed_total >= 0),
  currency text not null default 'UZS',
  note text not null default '',
  status text not null default 'pending'
    check (status in ('pending','accepted','rejected','expired','superseded')),
  expires_at timestamptz not null,
  created_at timestamptz not null default now(),
  responded_at timestamptz
);
create index if not exists reservation_price_offers_guest_idx
  on public.reservation_price_offers(guest_id, created_at desc);
create index if not exists reservation_price_offers_reservation_idx
  on public.reservation_price_offers(reservation_id, created_at desc);
alter table public.reservation_price_offers enable row level security;
revoke all on public.reservation_price_offers from anon, authenticated;
grant select on public.reservation_price_offers to authenticated;
create policy "reservation participants read price offers"
  on public.reservation_price_offers for select to authenticated
  using (guest_id = auth.uid() or owner_id = auth.uid());

create table if not exists public.reservation_conversations (
  id uuid primary key default gen_random_uuid(),
  reservation_id uuid not null unique references public.reservations(id) on delete cascade,
  guest_id uuid not null references public.profiles(id),
  owner_id uuid not null references public.profiles(id),
  created_at timestamptz not null default now(),
  last_message_at timestamptz
);
create table if not exists public.reservation_messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.reservation_conversations(id) on delete cascade,
  sender_id uuid not null references public.profiles(id),
  body text not null check (char_length(trim(body)) between 1 and 5000),
  created_at timestamptz not null default now(),
  read_at timestamptz
);
create index if not exists reservation_messages_conversation_idx
  on public.reservation_messages(conversation_id, created_at);
alter table public.reservation_conversations enable row level security;
alter table public.reservation_messages enable row level security;
revoke all on public.reservation_conversations, public.reservation_messages from anon, authenticated;
grant select on public.reservation_conversations, public.reservation_messages to authenticated;
create policy "participants read conversations"
  on public.reservation_conversations for select to authenticated
  using (guest_id = auth.uid() or owner_id = auth.uid());
create policy "participants read messages"
  on public.reservation_messages for select to authenticated
  using (exists (
    select 1 from public.reservation_conversations c
    where c.id = conversation_id and (c.guest_id = auth.uid() or c.owner_id = auth.uid())
  ));

create or replace function public.guest_select_reservation_services(
  p_reservation_id uuid,
  p_items jsonb
) returns bigint
language plpgsql security definer set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_res public.reservations%rowtype;
  v_item jsonb;
  v_service public.service_catalog%rowtype;
  v_qty integer;
  v_total bigint := 0;
  v_approval text;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array' then raise exception 'Service list must be an array'; end if;
  select * into v_res from public.reservations
    where id=p_reservation_id and guest_id=v_uid for update;
  if not found then raise exception 'Reservation not found'; end if;
  if v_res.payment_status in ('paid','refunded')
     or v_res.status in ('cancelled','declined','checked_out') then
    raise exception 'Services cannot be changed for this reservation'; end if;

  delete from public.reservation_services
    where reservation_id=p_reservation_id and approval_status='requested';

  for v_item in select value from jsonb_array_elements(p_items)
  loop
    v_qty := greatest(1, least(20, coalesce((v_item->>'quantity')::integer,1)));
    select * into v_service from public.service_catalog
      where id=(v_item->>'service_id')::uuid and enabled=true
      and (owner_id is null or owner_id=(select a.owner_id from public.apartments a where a.id=v_res.apartment_id));
    if not found then raise exception 'Service is unavailable'; end if;
    v_approval := case when v_service.requires_owner_approval then 'requested' else 'approved' end;
    insert into public.reservation_services(
      reservation_id,service_id,service_name,quantity,unit_price,guest_details,approval_status
    ) values (
      p_reservation_id,v_service.id,v_service.name,v_qty,v_service.price,
      left(coalesce(v_item->>'details',''),1000),v_approval
    );
    if v_approval='approved' then v_total := v_total + v_service.price*v_qty; end if;
  end loop;

  select v_total + coalesce(sum(g.customer_quote_total),0) into v_total
    from public.reservation_grocery_orders g
    where g.reservation_id=p_reservation_id and g.included_in_booking=true
      and g.quote_status='accepted';
  update public.reservations
    set services_total=v_total,total=accommodation_total+v_total,updated_at=now()
    where id=p_reservation_id;
  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
    values(p_reservation_id,v_uid,'services_selected','Гость обновил список дополнительных услуг');
  return v_total;
end;
$$;
revoke all on function public.guest_select_reservation_services(uuid,jsonb) from public;
grant execute on function public.guest_select_reservation_services(uuid,jsonb) to authenticated;

create or replace function public.owner_review_reservation_services(
  p_reservation_id uuid,
  p_service_line_ids uuid[],
  p_approve boolean
) returns bigint
language plpgsql security definer set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_total bigint;
  v_res public.reservations%rowtype;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  select r.* into v_res
    from public.reservations r join public.apartments a on a.id=r.apartment_id
    where r.id=p_reservation_id and a.owner_id=v_uid
    for update of r;
  if not found then raise exception 'Reservation not found or access denied'; end if;
  if v_res.payment_status in ('paid','refunded')
     or v_res.status in ('cancelled','declined','checked_out') then
    raise exception 'Services cannot be reviewed for this reservation state';
  end if;
  update public.reservation_services
    set approval_status=case when p_approve then 'approved' else 'declined' end
    where reservation_id=p_reservation_id and id=any(p_service_line_ids)
      and approval_status='requested';
  select coalesce(sum(unit_price*quantity),0) into v_total
    from public.reservation_services
    where reservation_id=p_reservation_id and approval_status='approved';
  select v_total + coalesce(sum(g.customer_quote_total),0) into v_total
    from public.reservation_grocery_orders g
    where g.reservation_id=p_reservation_id and g.included_in_booking=true
      and g.quote_status='accepted';
  update public.reservations
    set services_total=v_total,total=accommodation_total+v_total,updated_at=now()
    where id=p_reservation_id;
  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
    values(p_reservation_id,v_uid,'services_reviewed',
      case when p_approve then 'Владелец одобрил дополнительные услуги' else 'Владелец отклонил дополнительные услуги' end);
  return v_total;
end;
$$;
revoke all on function public.owner_review_reservation_services(uuid,uuid[],boolean) from public;
grant execute on function public.owner_review_reservation_services(uuid,uuid[],boolean) to authenticated;

create or replace function public.owner_create_price_offer(
  p_reservation_id uuid,
  p_proposed_total bigint,
  p_note text default '',
  p_valid_minutes integer default 30
) returns uuid
language plpgsql security definer set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_res public.reservations%rowtype;
  v_owner uuid;
  v_offer uuid;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if p_proposed_total < 0 then raise exception 'Invalid proposed total'; end if;
  select r into v_res
    from public.reservations r
    where r.id=p_reservation_id for update;
  if not found then raise exception 'Reservation not found or access denied'; end if;
  select a.owner_id into v_owner from public.apartments a where a.id=v_res.apartment_id;
  if v_owner<>v_uid then raise exception 'Reservation not found or access denied'; end if;
  if v_res.status in ('cancelled','declined','checked_out') or v_res.payment_status in ('paid','refunded') then
    raise exception 'Price offer is not allowed in this reservation state'; end if;
  update public.reservation_price_offers set status='superseded'
    where reservation_id=p_reservation_id and status='pending';
  insert into public.reservation_price_offers(
    reservation_id,owner_id,guest_id,proposed_total,currency,note,expires_at
  ) values (
    p_reservation_id,v_uid,v_res.guest_id,p_proposed_total,v_res.currency,
    left(coalesce(p_note,''),2000),now()+make_interval(mins=>greatest(5,least(1440,p_valid_minutes)))
  ) returning id into v_offer;
  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
    values(p_reservation_id,v_uid,'price_offer_created','Владелец отправил предложение по цене');
  return v_offer;
end;
$$;
revoke all on function public.owner_create_price_offer(uuid,bigint,text,integer) from public;
grant execute on function public.owner_create_price_offer(uuid,bigint,text,integer) to authenticated;

create or replace function public.guest_respond_price_offer(
  p_offer_id uuid,
  p_accept boolean
) returns void
language plpgsql security definer set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_offer public.reservation_price_offers%rowtype;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  select * into v_offer from public.reservation_price_offers
    where id=p_offer_id and guest_id=v_uid for update;
  if not found or v_offer.status<>'pending' then raise exception 'Offer not found or already processed'; end if;
  if v_offer.expires_at<=now() then
    update public.reservation_price_offers set status='expired' where id=p_offer_id;
    return;
  end if;
  if p_accept then
    update public.reservations
      set accommodation_total = v_offer.proposed_total - coalesce(services_total,0),
          total = v_offer.proposed_total,
          updated_at = now()
      where id=v_offer.reservation_id and guest_id=v_uid
      and payment_status not in ('paid','refunded')
      and status not in ('cancelled','declined','checked_out')
      and v_offer.proposed_total >= coalesce(services_total,0);
    if not found then raise exception 'Reservation cannot accept this offer'; end if;
  end if;
  update public.reservation_price_offers
    set status=case when p_accept then 'accepted' else 'rejected' end,responded_at=now()
    where id=p_offer_id;
  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
    values(v_offer.reservation_id,v_uid,case when p_accept then 'price_offer_accepted' else 'price_offer_rejected' end,
      case when p_accept then 'Гость принял предложение по цене' else 'Гость отклонил предложение по цене' end);
end;
$$;
revoke all on function public.guest_respond_price_offer(uuid,boolean) from public;
grant execute on function public.guest_respond_price_offer(uuid,boolean) to authenticated;

create or replace function public.reservation_send_message(
  p_reservation_id uuid,
  p_body text
) returns uuid
language plpgsql security definer set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_guest uuid;
  v_owner uuid;
  v_conversation uuid;
  v_message uuid;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if char_length(trim(coalesce(p_body,''))) not between 1 and 5000 then raise exception 'Invalid message'; end if;
  select r.guest_id,a.owner_id into v_guest,v_owner
    from public.reservations r join public.apartments a on a.id=r.apartment_id
    where r.id=p_reservation_id;
  if not found or v_uid not in (v_guest,v_owner) then raise exception 'Reservation not found or access denied'; end if;
  insert into public.reservation_conversations(reservation_id,guest_id,owner_id)
    values(p_reservation_id,v_guest,v_owner)
    on conflict(reservation_id) do update set reservation_id=excluded.reservation_id
    returning id into v_conversation;
  insert into public.reservation_messages(conversation_id,sender_id,body)
    values(v_conversation,v_uid,trim(p_body)) returning id into v_message;
  update public.reservation_conversations set last_message_at=now() where id=v_conversation;
  return v_message;
end;
$$;
revoke all on function public.reservation_send_message(uuid,text) from public;
grant execute on function public.reservation_send_message(uuid,text) to authenticated;

create or replace function public.reservation_mark_messages_read(p_conversation_id uuid)
returns integer
language plpgsql security definer set search_path = public
as $$
declare v_uid uuid:=auth.uid(); v_count integer;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if not exists(select 1 from public.reservation_conversations c
    where c.id=p_conversation_id and (c.guest_id=v_uid or c.owner_id=v_uid)) then
    raise exception 'Conversation not found or access denied';
  end if;
  update public.reservation_messages set read_at=now()
    where conversation_id=p_conversation_id and sender_id<>v_uid and read_at is null;
  get diagnostics v_count=row_count;
  return v_count;
end;
$$;
revoke all on function public.reservation_mark_messages_read(uuid) from public;
grant execute on function public.reservation_mark_messages_read(uuid) to authenticated;

alter publication supabase_realtime add table public.reservation_conversations;
alter publication supabase_realtime add table public.reservation_messages;
alter publication supabase_realtime add table public.reservation_price_offers;

comment on table public.reservation_price_offers is
  'Owner price offers; guest can accept/reject until expiry. Mutations only through checked RPCs.';
comment on table public.reservation_messages is
  'Reservation-linked private guest/owner chat; messages are inserted through reservation_send_message().';
