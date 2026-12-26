-- BOOKING HOME PREMIUM: paid guest checkout and owner fulfillment only.
-- Additive source migration; replay and review in an isolated Supabase database before any production apply.
-- Payment is confirmed only by a trusted gateway callback/service-role call, never by the guest or owner client.

alter table public.reservations
  add column if not exists product_total bigint not null default 0 check (product_total >= 0);

alter table public.service_catalog
  alter column requires_owner_approval set default false;
update public.service_catalog set requires_owner_approval=false;
alter table public.service_catalog drop column if exists requires_owner_approval;

update public.reservation_services set approval_status='approved';
alter table public.reservation_services alter column approval_status set default 'approved';
alter table public.reservation_services drop constraint if exists reservation_services_approval_status_check;
alter table public.reservation_services drop column if exists approval_status;

-- Disable/remove the former owner approval and price negotiation RPC surface.
drop function if exists public.owner_review_reservation_services(uuid,uuid[],boolean);
drop function if exists public.owner_create_price_offer(uuid,bigint,text,integer);
drop function if exists public.guest_respond_price_offer(uuid,boolean);
drop function if exists public.guest_select_grocery_quote(uuid,boolean);
drop function if exists public.owner_quote_grocery_order(uuid,bigint,integer);
drop function if exists public.owner_decline_grocery_order(uuid);
drop function if exists public.guest_respond_grocery_quote(uuid,boolean);
drop table if exists public.reservation_price_offers;

-- Guest chooses enabled service catalog items; current server catalog prices are final
-- and included in the booking estimate immediately. No owner approval stage exists.
create or replace function public.guest_select_reservation_services(
  p_reservation_id uuid,
  p_items jsonb
) returns bigint
language plpgsql security definer set search_path=public as $$
declare
  v_uid uuid := auth.uid();
  v_res public.reservations%rowtype;
  v_item jsonb;
  v_service public.service_catalog%rowtype;
  v_qty integer;
  v_service_total bigint := 0;
  v_product_total bigint := 0;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items)>40 then
    raise exception 'Service list must be an array of up to 40 items';
  end if;
  select * into v_res from public.reservations
    where id=p_reservation_id and guest_id=v_uid for update;
  if not found then raise exception 'Reservation not found'; end if;
  if v_res.payment_status in ('paid','refunded') or v_res.status in ('cancelled','declined','checked_out') then
    raise exception 'Booking is no longer editable';
  end if;

  delete from public.reservation_services where reservation_id=p_reservation_id;
  for v_item in select value from jsonb_array_elements(p_items) loop
    if jsonb_typeof(v_item)<>'object' or nullif(v_item->>'service_id','') is null then
      raise exception 'Invalid service item';
    end if;
    v_qty := coalesce((v_item->>'quantity')::integer,1);
    if v_qty<1 or v_qty>20 then raise exception 'Service quantity must be from 1 to 20'; end if;
    select * into v_service from public.service_catalog
      where id=(v_item->>'service_id')::uuid and enabled=true
      and (owner_id is null or owner_id=(select a.owner_id from public.apartments a where a.id=v_res.apartment_id));
    if not found then raise exception 'Service is unavailable'; end if;
    insert into public.reservation_services(reservation_id,service_id,service_name,quantity,unit_price,guest_details)
    values(p_reservation_id,v_service.id,v_service.name,v_qty,v_service.price,left(coalesce(v_item->>'details',''),1000));
    v_service_total := v_service_total + v_service.price*v_qty;
  end loop;

  select coalesce(customer_estimate_total,0) into v_product_total
    from public.shopping_agent_runs where reservation_id=p_reservation_id
    order by created_at desc limit 1;
  v_product_total := coalesce(v_product_total,0);
  update public.reservations
    set services_total=v_service_total, product_total=v_product_total,
        total=accommodation_total+v_service_total+v_product_total, updated_at=now()
    where id=p_reservation_id;
  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
    values(p_reservation_id,v_uid,'services_selected','Гость выбрал услуги; стоимость рассчитана по каталогу');
  return v_service_total;
end;
$$;
revoke all on function public.guest_select_reservation_services(uuid,jsonb) from public;
grant execute on function public.guest_select_reservation_services(uuid,jsonb) to authenticated;

-- Product requests no longer wait for an owner quote or guest acceptance.
create or replace function public.guest_create_grocery_order(p_reservation_id uuid,p_items jsonb)
returns uuid language plpgsql security definer set search_path=public as $$
declare
  v_uid uuid:=auth.uid();
  v_res public.reservations%rowtype;
  v_items jsonb;
  v_id uuid;
  v_count integer;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if p_items is null or jsonb_typeof(p_items)<>'array' then raise exception 'Product items must be an array'; end if;
  v_count:=jsonb_array_length(p_items);
  if v_count<1 or v_count>30 then raise exception 'A product request must contain 1 to 30 items'; end if;
  if exists(select 1 from jsonb_array_elements(p_items) e(item)
    where jsonb_typeof(e.item)<>'object' or nullif(trim(e.item->>'name'),'') is null
      or char_length(trim(e.item->>'name'))>120
      or coalesce(e.item->>'quantity','') !~ '^[1-9][0-9]{0,1}$'
      or (e.item->>'quantity')::integer>99) then
    raise exception 'Each product requires a name and quantity from 1 to 99';
  end if;
  select * into v_res from public.reservations where id=p_reservation_id and guest_id=v_uid for update;
  if not found then raise exception 'Reservation not found or access denied'; end if;
  if v_res.payment_status in ('paid','refunded') or v_res.status in ('cancelled','declined','checked_out') then
    raise exception 'Products cannot be changed for this booking';
  end if;
  select jsonb_agg(jsonb_build_object('name',trim(e.item->>'name'),'quantity',(e.item->>'quantity')::integer))
    into v_items from jsonb_array_elements(p_items) e(item);
  insert into public.reservation_grocery_orders(reservation_id,guest_id,items,status,quote_status)
    values(p_reservation_id,v_uid,v_items,'requested','requested') returning id into v_id;
  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
    values(p_reservation_id,v_uid,'grocery_order_requested','Гость отправил корзину для автоматического расчёта');
  return v_id;
end;
$$;
revoke all on function public.guest_create_grocery_order(uuid,jsonb) from public;
grant execute on function public.guest_create_grocery_order(uuid,jsonb) to authenticated;

-- Owner reservation visibility is restricted at database policy level to fully paid bookings.
drop policy if exists "guest or owner reads reservations" on public.reservations;
create policy "guest reads own and owner reads paid bookings" on public.reservations
  for select to authenticated using (
    guest_id=auth.uid() or (
      payment_status='paid' and exists(select 1 from public.apartments a
        where a.id=apartment_id and a.owner_id=auth.uid())
    )
  );

drop policy if exists "reservation service read guest owner" on public.reservation_services;
create policy "guest reads own services and owner reads paid booking services" on public.reservation_services
  for select to authenticated using (
    exists(select 1 from public.reservations r join public.apartments a on a.id=r.apartment_id
      where r.id=reservation_id and (r.guest_id=auth.uid()
        or (r.payment_status='paid' and a.owner_id=auth.uid())))
  );

create or replace function public.owner_list_grocery_orders()
returns table(id uuid,reservation_id uuid,guest_id uuid,items jsonb,supplier_subtotal bigint,
 markup_percent numeric,customer_quote_total bigint,quote_status text,status text,deadline timestamptz,created_at timestamptz)
language sql stable security definer set search_path=public as $$
 select g.id,g.reservation_id,g.guest_id,g.items,g.supplier_subtotal,g.markup_percent,
        g.customer_quote_total,g.quote_status,g.status,g.deadline,g.created_at
 from public.reservation_grocery_orders g join public.reservations r on r.id=g.reservation_id
 join public.apartments a on a.id=r.apartment_id
 where a.owner_id=auth.uid() and r.payment_status='paid'
 order by g.created_at desc;
$$;
revoke all on function public.owner_list_grocery_orders() from public;
grant execute on function public.owner_list_grocery_orders() to authenticated;

create or replace function public.owner_list_shopping_agent_runs()
returns table(id uuid,reservation_id uuid,guest_id uuid,request_items jsonb,status text,supplier_subtotal bigint,
 customer_estimate_total bigint,currency text,confidence numeric,source_summary jsonb,agent_notes text,created_at timestamptz,completed_at timestamptz)
language sql stable security definer set search_path=public as $$
 select g.id,g.reservation_id,g.guest_id,g.request_items,g.status,g.supplier_subtotal,
        g.customer_estimate_total,g.currency,g.confidence,g.source_summary,g.agent_notes,g.created_at,g.completed_at
 from public.shopping_agent_runs g join public.reservations r on r.id=g.reservation_id
 join public.apartments a on a.id=r.apartment_id
 where a.owner_id=auth.uid() and r.payment_status='paid'
 order by g.created_at desc limit 200;
$$;
revoke all on function public.owner_list_shopping_agent_runs() from public;
grant execute on function public.owner_list_shopping_agent_runs() to authenticated;

-- Trusted payment callback creates an idempotent payment record and confirms the booking.
create table if not exists public.booking_payment_transactions(
  id uuid primary key default gen_random_uuid(),
  reservation_id uuid not null references public.reservations(id) on delete restrict,
  provider text not null check(provider in ('click','payme')),
  provider_transaction_id text not null,
  amount bigint not null check(amount>0),
  currency text not null default 'UZS',
  result text not null check(result in ('confirmed','rejected','refunded')),
  created_at timestamptz not null default now(),
  unique(provider,provider_transaction_id)
);
alter table public.booking_payment_transactions enable row level security;
revoke all on public.booking_payment_transactions from anon,authenticated;
grant all on public.booking_payment_transactions to service_role;

create table if not exists public.owner_booking_notification_outbox(
  id uuid primary key default gen_random_uuid(),
  reservation_id uuid not null references public.reservations(id) on delete cascade,
  owner_id uuid not null references public.profiles(id),
  event_type text not null default 'booking_paid',
  delivery_status text not null default 'queued' check(delivery_status in ('queued','sent','failed')),
  created_at timestamptz not null default now(),
  delivered_at timestamptz,
  unique(reservation_id,event_type)
);
alter table public.owner_booking_notification_outbox enable row level security;
revoke all on public.owner_booking_notification_outbox from anon,authenticated;
grant all on public.owner_booking_notification_outbox to service_role;

create or replace function public.confirm_booking_payment(
  p_reservation_id uuid,p_provider text,p_provider_transaction_id text,p_amount bigint
) returns uuid language plpgsql security definer set search_path=public as $$
declare
  v_res public.reservations%rowtype;
  v_owner uuid;
  v_tx uuid;
begin
  if auth.uid() is not null then raise exception 'Only trusted server callback may confirm payment'; end if;
  if p_provider not in ('click','payme') or nullif(trim(p_provider_transaction_id),'') is null then
    raise exception 'Invalid payment provider transaction';
  end if;
  select * into v_res from public.reservations where id=p_reservation_id for update;
  if not found then raise exception 'Reservation not found'; end if;
  if v_res.payment_status='paid' then
    select id into v_tx from public.booking_payment_transactions
      where provider=p_provider and provider_transaction_id=p_provider_transaction_id and reservation_id=p_reservation_id;
    if v_tx is not null then return v_tx; end if;
    raise exception 'Reservation already paid by another transaction';
  end if;
  if v_res.payment_status not in ('demo_unpaid','pending') or v_res.status in ('cancelled','declined','checked_out') then
    raise exception 'Reservation is not payable';
  end if;
  if v_res.payment_deadline_at is not null and v_res.payment_deadline_at<=now() then
    raise exception 'Payment deadline expired';
  end if;
  if p_amount<>v_res.total then raise exception 'Payment amount does not match current server total'; end if;
  insert into public.booking_payment_transactions(reservation_id,provider,provider_transaction_id,amount,currency,result)
    values(p_reservation_id,p_provider,p_provider_transaction_id,p_amount,v_res.currency,'confirmed')
    on conflict(provider,provider_transaction_id) do nothing returning id into v_tx;
  if v_tx is null then raise exception 'Provider transaction already processed'; end if;
  update public.reservations set payment_status='paid',status='confirmed',updated_at=now()
    where id=p_reservation_id;
  select owner_id into v_owner from public.apartments where id=v_res.apartment_id;
  insert into public.owner_booking_notification_outbox(reservation_id,owner_id)
    values(p_reservation_id,v_owner) on conflict(reservation_id,event_type) do nothing;
  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
    values(p_reservation_id,null,'payment_confirmed','Оплата подтверждена сервером; бронирование передано владельцу');
  return v_tx;
end;
$$;
revoke all on function public.confirm_booking_payment(uuid,text,text,bigint) from public,anon,authenticated;
grant execute on function public.confirm_booking_payment(uuid,text,text,bigint) to service_role;

comment on function public.confirm_booking_payment(uuid,text,text,bigint) is
  'Trusted server-only callback handler. Gateway signature verification must occur in the payment Edge Function before calling this RPC.';

-- Owner/guest chat for a reservation is opened only after verified payment.
drop policy if exists "participants read conversations" on public.reservation_conversations;
create policy "participants read paid booking conversations" on public.reservation_conversations
  for select to authenticated using (
    exists(select 1 from public.reservations r join public.apartments a on a.id=r.apartment_id
      where r.id=reservation_id and r.payment_status='paid'
        and (r.guest_id=auth.uid() or a.owner_id=auth.uid()))
  );
drop policy if exists "participants read messages" on public.reservation_messages;
create policy "participants read paid booking messages" on public.reservation_messages
  for select to authenticated using (
    exists(select 1 from public.reservation_conversations c
      join public.reservations r on r.id=c.reservation_id
      join public.apartments a on a.id=r.apartment_id
      where c.id=conversation_id and r.payment_status='paid'
        and (r.guest_id=auth.uid() or a.owner_id=auth.uid()))
  );

create or replace function public.reservation_send_message(p_reservation_id uuid,p_body text)
returns uuid language plpgsql security definer set search_path=public as $$
declare v_uid uuid:=auth.uid(); v_guest uuid; v_owner uuid; v_paid boolean; v_conversation uuid; v_message uuid;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if char_length(trim(coalesce(p_body,''))) not between 1 and 5000 then raise exception 'Invalid message'; end if;
  select r.guest_id,a.owner_id,(r.payment_status='paid') into v_guest,v_owner,v_paid
    from public.reservations r join public.apartments a on a.id=r.apartment_id
    where r.id=p_reservation_id;
  if not found or v_uid not in (v_guest,v_owner) then raise exception 'Reservation not found or access denied'; end if;
  if not v_paid then raise exception 'Chat is available after full payment confirmation'; end if;
  insert into public.reservation_conversations(reservation_id,guest_id,owner_id)
    values(p_reservation_id,v_guest,v_owner) on conflict(reservation_id) do update set reservation_id=excluded.reservation_id
    returning id into v_conversation;
  insert into public.reservation_messages(conversation_id,sender_id,body)
    values(v_conversation,v_uid,trim(p_body)) returning id into v_message;
  update public.reservation_conversations set last_message_at=now() where id=v_conversation;
  return v_message;
end;
$$;
revoke all on function public.reservation_send_message(uuid,text) from public;
grant execute on function public.reservation_send_message(uuid,text) to authenticated;

-- Owner operational tasks are visible only for fully paid stays.
drop policy if exists "owner reads tasks for owned apartments" on public.reservation_tasks;
drop policy if exists "owner manages tasks for owned apartments" on public.reservation_tasks;
create policy "owner reads tasks for paid stays"
  on public.reservation_tasks for select to authenticated using (
    owner_id=auth.uid() and exists(
      select 1 from public.reservations r join public.apartments a on a.id=r.apartment_id
      where r.id=reservation_id and a.owner_id=auth.uid() and r.payment_status='paid')
  );
create policy "owner manages tasks for paid stays"
  on public.reservation_tasks for all to authenticated using (
    owner_id=auth.uid() and exists(
      select 1 from public.reservations r join public.apartments a on a.id=r.apartment_id
      where r.id=reservation_id and a.owner_id=auth.uid() and r.payment_status='paid')
  ) with check (
    owner_id=auth.uid() and exists(
      select 1 from public.reservations r join public.apartments a on a.id=r.apartment_id
      where r.id=reservation_id and a.owner_id=auth.uid() and r.payment_status='paid')
  );

-- The owner may manage the paid stay after payment; payment itself auto-confirms it.
create or replace function public.owner_update_reservation_status(
  p_reservation_id uuid,p_status public.reservation_status,p_owner_note text default null
) returns void language plpgsql security definer set search_path=public as $$
declare v_uid uuid:=auth.uid();
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if p_status not in ('preparing','ready_for_arrival','checked_in','checked_out','cancelled') then
    raise exception 'Owner status transition is not allowed';
  end if;
  update public.reservations r set status=p_status,owner_note=coalesce(p_owner_note,r.owner_note),updated_at=now()
    where r.id=p_reservation_id and r.payment_status='paid'
      and exists(select 1 from public.apartments a where a.id=r.apartment_id and a.owner_id=v_uid)
      and ((r.status='confirmed' and p_status in ('preparing','cancelled'))
        or (r.status='preparing' and p_status in ('ready_for_arrival','cancelled'))
        or (r.status='ready_for_arrival' and p_status in ('checked_in','cancelled'))
        or (r.status='checked_in' and p_status='checked_out'));
  if not found then raise exception 'Paid reservation not found or status transition denied'; end if;
  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
    values(p_reservation_id,v_uid,'owner_status_changed','Владелец обновил статус оплаченного бронирования: '||p_status::text);
end;
$$;
revoke all on function public.owner_update_reservation_status(uuid,public.reservation_status,text) from public;
grant execute on function public.owner_update_reservation_status(uuid,public.reservation_status,text) to authenticated;

drop policy if exists "guest owner read events" on public.reservation_events;
create policy "guest reads own and owner reads paid booking events"
  on public.reservation_events for select to authenticated using (
    exists(select 1 from public.reservations r join public.apartments a on a.id=r.apartment_id
      where r.id=reservation_id and (r.guest_id=auth.uid()
        or (r.payment_status='paid' and a.owner_id=auth.uid())))
  );
