-- 15-minute guest payment window. The server is authoritative; the client countdown is informational.
alter table public.reservations
  add column if not exists payment_deadline timestamptz;

-- Give already-confirmed unpaid reservations one fresh window when this migration is applied.
update public.reservations
set payment_deadline=now()+interval '15 minutes'
where status='confirmed' and payment_status='pending' and payment_deadline is null;

create or replace function public.set_reservation_payment_deadline()
returns trigger
language plpgsql
security definer
set search_path=public
as $$
begin
  if new.payment_status in ('paid','refunded') then
    new.payment_deadline:=null;
  elsif new.status='confirmed' and coalesce(new.payment_status,'pending')='pending' then
    if tg_op='INSERT' then
      new.payment_deadline:=coalesce(new.payment_deadline,now()+interval '15 minutes');
    elsif old.status is distinct from new.status then
      new.payment_deadline:=coalesce(new.payment_deadline,now()+interval '15 minutes');
    end if;
  elsif new.status in ('declined','cancelled','checked_out')
    and coalesce(new.owner_note,'')<>'PAYMENT_DEADLINE_EXPIRED' then
    new.payment_deadline:=null;
  end if;
  return new;
end;
$$;

drop trigger if exists reservation_payment_deadline_trigger on public.reservations;
create trigger reservation_payment_deadline_trigger
before insert or update of status,payment_status,owner_note on public.reservations
for each row execute function public.set_reservation_payment_deadline();

create or replace function public.expire_unpaid_reservations()
returns integer
language plpgsql
security definer
set search_path=public
as $$
declare
  v_count integer:=0;
begin
  with expired as (
    update public.reservations
      set status='cancelled',
          payment_status='failed',
          owner_note='PAYMENT_DEADLINE_EXPIRED',
          updated_at=now()
    where status='confirmed'
      and payment_status='pending'
      and payment_deadline is not null
      and payment_deadline<=now()
    returning id
  ), cancelled_transactions as (
    update public.payment_transactions
      set status='cancelled',updated_at=now()
    where reservation_id in (select id from expired)
      and status in ('created','pending')
    returning reservation_id
  )
  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
  select id,null,'payment_deadline_expired','Бронирование отменено: 15-минутный срок оплаты истёк'
  from expired;
  get diagnostics v_count=row_count;
  return v_count;
end;
$$;
revoke all on function public.expire_unpaid_reservations() from public,anon,authenticated;
grant execute on function public.expire_unpaid_reservations() to service_role;

-- A Payme callback can arrive after the expiry worker ran. If the Payme transaction
-- was created before the deadline, its 900-second provider lifetime guarantees it
-- could only have been approved inside the guest's payment window; restore the booking.
create or replace function public.apply_payme_payment_status(
  p_payment_transaction_id uuid,
  p_provider_payment_id text,
  p_status text,
  p_amount_tiyin bigint
) returns void
language plpgsql
security definer
set search_path=public
as $$
declare
  v_payment public.payment_transactions%rowtype;
  v_res public.reservations%rowtype;
  v_new_status text;
begin
  if coalesce(auth.role(),'')<>'service_role' then raise exception 'Service role required'; end if;
  -- Lock reservation before payment row, matching the expiry worker's lock order.
  select * into v_payment from public.payment_transactions
    where id=p_payment_transaction_id and provider='payme';
  if not found then raise exception 'Payment transaction not found'; end if;
  select * into v_res from public.reservations where id=v_payment.reservation_id for update;
  if not found then raise exception 'Reservation not found'; end if;
  select * into v_payment from public.payment_transactions
    where id=p_payment_transaction_id and provider='payme' for update;
  if not found then raise exception 'Payment transaction not found'; end if;
  if v_payment.currency<>'UZS' or p_amount_tiyin<>v_payment.amount*100 then
    raise exception 'Payment amount mismatch';
  end if;
  if p_status not in ('approved','declined','expired','reversed') then
    raise exception 'Unsupported Payme status';
  end if;
  if v_payment.status='refunded' then return; end if;
  if v_payment.status='paid' and p_status<>'reversed' then return; end if;

  if v_res.owner_note='PAYMENT_DEADLINE_EXPIRED'
    and p_status='approved'
    and v_res.payment_deadline is not null
    and v_payment.created_at<=v_res.payment_deadline then
    update public.payment_transactions
      set provider_payment_id=coalesce(p_provider_payment_id,provider_payment_id),
          status='paid',updated_at=now()
      where id=p_payment_transaction_id;
    update public.reservations
      set status='confirmed',payment_status='paid',owner_note='',updated_at=now()
      where id=v_res.id;
    insert into public.reservation_events(reservation_id,actor_id,event_type,message)
    values(v_res.id,null,'payment_paid_before_deadline_callback_delayed',
      'Оплата подтверждена провайдером; callback пришёл после запуска задачи истечения срока');
    return;
  end if;

  v_new_status:=case p_status
    when 'approved' then 'paid'
    when 'reversed' then 'refunded'
    else 'failed'
  end;
  update public.payment_transactions
    set provider_payment_id=coalesce(p_provider_payment_id,provider_payment_id),
        status=v_new_status,updated_at=now()
    where id=p_payment_transaction_id;
  update public.reservations
    set payment_status=case v_new_status when 'paid' then 'paid' when 'refunded' then 'refunded' else 'failed' end,
        updated_at=now()
    where id=v_res.id;
  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
  values(v_res.id,null,'payment_'||v_new_status,'Payme payment status: '||p_status);
end;
$$;
revoke all on function public.apply_payme_payment_status(uuid,text,text,bigint) from public,anon,authenticated;
grant execute on function public.apply_payme_payment_status(uuid,text,text,bigint) to service_role;

-- Owner cannot start preparation or progress a stay before the guest payment is confirmed.
create or replace function public.update_booking_status(
  p_reservation_id uuid,
  p_new_status public.reservation_status,
  p_note text default ''
) returns void
language plpgsql
security definer
set search_path=public
as $
declare
  v_uid uuid:=auth.uid();
  v_res public.reservations%rowtype;
  v_owner uuid;
  v_allowed boolean:=false;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  select r.* into v_res from public.reservations r
    where r.id=p_reservation_id for update;
  if not found then raise exception 'Booking not found'; end if;
  select a.owner_id into v_owner from public.apartments a where a.id=v_res.apartment_id;

  if p_new_status='cancelled' and exists(
    select 1 from public.payment_transactions pt
    where pt.reservation_id=p_reservation_id and pt.provider='payme'
      and pt.status in ('created','pending')
  ) then
    raise exception 'Оплата уже начата. Дождитесь результата Payme или окончания срока оплаты.';
  end if;

  if v_uid=v_owner and exists(select 1 from public.profiles p where p.id=v_uid and p.role in ('owner','admin')) then
    v_allowed:=(v_res.status='requested' and p_new_status in ('confirmed','declined'))
      or (v_res.status='confirmed' and p_new_status in ('preparing','cancelled'))
      or (v_res.status='preparing' and p_new_status in ('ready_for_arrival','cancelled'))
      or (v_res.status='ready_for_arrival' and p_new_status in ('checked_in','cancelled'))
      or (v_res.status='checked_in' and p_new_status='checked_out');
    if p_new_status in ('preparing','ready_for_arrival','checked_in','checked_out')
      and v_res.payment_status<>'paid' then
      raise exception 'Оплата гостя ещё не подтверждена';
    end if;
  elsif v_uid=v_res.guest_id then
    v_allowed:=p_new_status='cancelled' and v_res.status in ('requested','confirmed');
  end if;

  if not v_allowed then raise exception 'This account cannot make the requested status transition'; end if;
  if length(coalesce(p_note,''))>1000 then raise exception 'Note is too long'; end if;

  update public.reservations
    set status=p_new_status,
        owner_note=case when v_uid=v_owner then coalesce(p_note,'') else owner_note end,
        updated_at=now()
    where id=p_reservation_id;

  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
  values(p_reservation_id,v_uid,'status_'||p_new_status::text,coalesce(nullif(p_note,''),p_new_status::text));
end;
$;
revoke all on function public.update_booking_status(uuid,public.reservation_status,text) from public,anon;
grant execute on function public.update_booking_status(uuid,public.reservation_status,text) to authenticated;

comment on column public.reservations.payment_deadline is
  'Server-enforced 15-minute deadline starting when owner confirms an unpaid reservation.';
