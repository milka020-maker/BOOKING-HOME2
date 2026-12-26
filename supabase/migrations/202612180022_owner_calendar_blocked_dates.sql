-- BOOKING HOME PREMIUM: owner-managed blocked date ranges for live apartment availability.
-- Source migration only; replay in an isolated database and inspect the live project before apply.

create table if not exists public.apartment_blocked_dates (
  id uuid primary key default gen_random_uuid(),
  apartment_id uuid not null references public.apartments(id) on delete cascade,
  owner_id uuid not null references public.profiles(id) on delete cascade,
  start_date date not null,
  end_date date not null,
  reason text not null default 'Закрыто владельцем',
  created_at timestamptz not null default now(),
  check (end_date > start_date)
);
create index if not exists apartment_blocked_dates_owner_idx
  on public.apartment_blocked_dates(owner_id, apartment_id, start_date);
alter table public.apartment_blocked_dates enable row level security;
alter table public.apartment_blocked_dates
  add constraint apartment_blocked_dates_no_overlap
  exclude using gist (
    apartment_id with =,
    daterange(start_date,end_date,'[)') with &&
  );
revoke all on public.apartment_blocked_dates from anon, authenticated;
grant select on public.apartment_blocked_dates to authenticated;
create policy "owner role reads own blocked dates" on public.apartment_blocked_dates
  for select to authenticated using (
    owner_id=auth.uid()
    and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
    and exists(select 1 from public.apartments a where a.id=apartment_id and a.owner_id=auth.uid())
  );

create or replace function public.owner_list_apartment_blocked_dates(p_apartment_id uuid)
returns table(id uuid,start_date date,end_date date,reason text,created_at timestamptz)
language sql stable security definer set search_path=public as $$
  select d.id,d.start_date,d.end_date,d.reason,d.created_at
  from public.apartment_blocked_dates d
  where d.apartment_id=p_apartment_id and d.owner_id=auth.uid()
    and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
    and exists(select 1 from public.apartments a where a.id=d.apartment_id and a.owner_id=auth.uid())
  order by d.start_date;
$$;
revoke all on function public.owner_list_apartment_blocked_dates(uuid) from public;
grant execute on function public.owner_list_apartment_blocked_dates(uuid) to authenticated;

create or replace function public.owner_list_apartment_unavailable_periods(p_apartment_id uuid)
returns table(check_in date,check_out date)
language sql stable security definer set search_path=public as $$
  select (r.check_in at time zone 'Asia/Tashkent')::date,
         (r.check_out at time zone 'Asia/Tashkent')::date
  from public.reservations r
  join public.apartments a on a.id=r.apartment_id
  where r.apartment_id=p_apartment_id and a.owner_id=auth.uid()
    and r.status in ('requested','confirmed','preparing','ready_for_arrival','checked_in')
    and (r.status<>'requested' or r.payment_deadline_at is null or r.payment_deadline_at>now())
    and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
  order by r.check_in;
$$;
revoke all on function public.owner_list_apartment_unavailable_periods(uuid) from public;
grant execute on function public.owner_list_apartment_unavailable_periods(uuid) to authenticated;

create or replace function public.owner_add_apartment_blocked_dates(
  p_apartment_id uuid,p_start_date date,p_end_date date,p_reason text default 'Закрыто владельцем'
) returns uuid language plpgsql security definer set search_path=public as $$
declare v_uid uuid:=auth.uid(); v_id uuid;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if not exists(select 1 from public.profiles p where p.id=v_uid and p.role in ('owner','admin')) then
    raise exception 'Owner role required';
  end if;
  if p_start_date is null or p_end_date is null or p_end_date<=p_start_date
     or p_start_date<current_date or p_end_date>current_date+730 then
    raise exception 'Invalid blocked date range';
  end if;
  -- Lock the apartment row to serialize owner blocking against guest reservation creation.
  perform 1 from public.apartments a where a.id=p_apartment_id and a.owner_id=v_uid for update;
  if not found then raise exception 'Apartment not found or access denied'; end if;
  if exists(select 1 from public.reservations r where r.apartment_id=p_apartment_id
    and r.status not in ('cancelled','declined')
    and r.check_in < (p_end_date::timestamp at time zone 'Asia/Tashkent')
    and r.check_out > (p_start_date::timestamp at time zone 'Asia/Tashkent')
    and (r.status<>'requested' or r.payment_deadline_at is null or r.payment_deadline_at>now())) then
    raise exception 'Blocked range overlaps an active reservation';
  end if;
  insert into public.apartment_blocked_dates(apartment_id,owner_id,start_date,end_date,reason)
  values(p_apartment_id,v_uid,p_start_date,p_end_date,left(coalesce(nullif(trim(p_reason),''),'Закрыто владельцем'),200))
  returning id into v_id;
  return v_id;
end; $$;
revoke all on function public.owner_add_apartment_blocked_dates(uuid,date,date,text) from public;
grant execute on function public.owner_add_apartment_blocked_dates(uuid,date,date,text) to authenticated;

create or replace function public.owner_remove_apartment_blocked_dates(p_block_id uuid)
returns void language plpgsql security definer set search_path=public as $$
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if not exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin')) then
    raise exception 'Owner role required';
  end if;
  delete from public.apartment_blocked_dates d
  where d.id=p_block_id and d.owner_id=auth.uid()
    and exists(select 1 from public.apartments a where a.id=d.apartment_id and a.owner_id=auth.uid());
  if not found then raise exception 'Blocked range not found or access denied'; end if;
end; $$;
revoke all on function public.owner_remove_apartment_blocked_dates(uuid) from public;
grant execute on function public.owner_remove_apartment_blocked_dates(uuid) to authenticated;

create or replace function public.guest_create_reservation(
  p_apartment_id uuid,p_check_in timestamptz,p_check_out timestamptz,p_guest_count integer,p_guest_note text default ''
) returns uuid language plpgsql security definer set search_path=public as $$
declare
  v_uid uuid:=auth.uid();
  v_apartment public.apartments%rowtype;
  v_nights integer;
  v_total bigint;
  v_reservation_id uuid;
  v_check_in_date date;
  v_check_out_date date;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if p_check_in is null or p_check_out is null or p_check_out<=p_check_in then
    raise exception 'Invalid reservation dates';
  end if;
  if p_check_in<now() then raise exception 'Check-in must be in the future'; end if;
  if p_guest_count is null or p_guest_count<1 then raise exception 'Invalid guest count'; end if;

  -- SHARE lock coordinates with owner_add_apartment_blocked_dates FOR UPDATE.
  select * into v_apartment from public.apartments
  where id=p_apartment_id and active=true for share;
  if not found then raise exception 'Apartment is unavailable'; end if;
  if p_guest_count>v_apartment.max_guests then raise exception 'Guest limit exceeded'; end if;

  v_check_in_date := (p_check_in at time zone 'Asia/Tashkent')::date;
  v_check_out_date := (p_check_out at time zone 'Asia/Tashkent')::date;
  if exists(select 1 from public.apartment_blocked_dates d
    where d.apartment_id=p_apartment_id
      and d.start_date<v_check_out_date and d.end_date>v_check_in_date) then
    raise exception 'Selected dates are closed by the owner';
  end if;

  v_nights:=greatest(1,ceil(extract(epoch from (p_check_out-p_check_in))/86400.0)::integer);
  v_total:=v_apartment.nightly_price*v_nights;
  insert into public.reservations(
    apartment_id,guest_id,check_in,check_out,guest_count,status,currency,
    accommodation_total,services_total,total,guest_note,demo_booking,payment_status
  ) values(
    v_apartment.id,v_uid,p_check_in,p_check_out,p_guest_count,'requested',
    v_apartment.currency,v_total,0,v_total,coalesce(p_guest_note,''),true,'demo_unpaid'
  ) returning id into v_reservation_id;
  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
  values(v_reservation_id,v_uid,'reservation_requested','Гость отправил запрос на бронирование');
  return v_reservation_id;
exception when exclusion_violation then
  raise exception 'Selected dates are no longer available';
end; $$;
revoke all on function public.guest_create_reservation(uuid,timestamptz,timestamptz,integer,text) from public;
grant execute on function public.guest_create_reservation(uuid,timestamptz,timestamptz,integer,text) to authenticated;

-- Replace legacy guest-note keyword task creation with structured reservation services/orders.
create or replace function public.create_owner_tasks_for_confirmed_reservation()
returns trigger language plpgsql security definer set search_path=public as $$
declare v_owner_id uuid;
begin
  if new.status='confirmed' and old.status is distinct from 'confirmed' then
    select a.owner_id into v_owner_id from public.apartments a where a.id=new.apartment_id;
    if v_owner_id is null then raise exception 'Reservation owner not found'; end if;

    insert into public.reservation_tasks(reservation_id,owner_id,title,details,due_at)
    values(new.id,v_owner_id,'Подготовить апартаменты',
      'Проверить уборку, бельё, доступ и готовность квартиры к заезду.',new.check_in-interval '3 hours');

    insert into public.reservation_tasks(reservation_id,owner_id,title,details,due_at)
    values(new.id,v_owner_id,'Подготовить выезд и уборку',
      'Согласовать выезд, проверить квартиру и организовать уборку после проживания.',new.check_out);

    if exists(select 1 from public.reservation_services rs where rs.reservation_id=new.id
      and (lower(rs.service_name) like '%трансфер%' or lower(rs.service_name) like '%водител%'
        or lower(rs.service_name) like '%transfer%' or lower(rs.service_name) like '%driver%')) then
      insert into public.reservation_tasks(reservation_id,owner_id,title,details,due_at)
      values(new.id,v_owner_id,'Подтвердить транспорт',
        'Проверить структурированные детали поездки, место и время встречи, обратный маршрут.',new.check_in-interval '2 hours');
    end if;

    if exists(select 1 from public.reservation_services rs where rs.reservation_id=new.id
      and (lower(rs.service_name) like '%гид%' or lower(rs.service_name) like '%guide%')) then
      insert into public.reservation_tasks(reservation_id,owner_id,title,details,due_at)
      values(new.id,v_owner_id,'Согласовать гида',
        'Проверить пожелания гостя по гиду и доступность выбранной услуги.',new.check_in-interval '1 day');
    end if;

    if exists(select 1 from public.reservation_grocery_orders g where g.reservation_id=new.id)
       or exists(select 1 from public.shopping_agent_runs a where a.reservation_id=new.id) then
      insert into public.reservation_tasks(reservation_id,owner_id,title,details,due_at)
      values(new.id,v_owner_id,'Подготовить заказ продуктов',
        'Проверить оплаченный список продуктов и источники цены по каждой позиции.',new.check_in-interval '4 hours');
    end if;
  end if;
  return new;
end; $$;
revoke all on function public.create_owner_tasks_for_confirmed_reservation() from public,anon,authenticated;

drop trigger if exists reservations_create_owner_tasks on public.reservations;
create trigger reservations_create_owner_tasks after update of status on public.reservations
for each row execute function public.create_owner_tasks_for_confirmed_reservation();

-- Guest calendar receives only unavailable date ranges, never owner notes or reservation IDs.
create or replace function public.guest_list_apartment_unavailable_periods(
  p_apartment_id uuid,p_from date,p_to date
) returns table(check_in date,check_out date)
language sql stable security definer set search_path=public as $$
  select (r.check_in at time zone 'Asia/Tashkent')::date,
         (r.check_out at time zone 'Asia/Tashkent')::date
  from public.reservations r
  where r.apartment_id=p_apartment_id
    and r.status in ('requested','confirmed','preparing','ready_for_arrival','checked_in')
    and r.check_in < ((p_to+1)::timestamp at time zone 'Asia/Tashkent')
    and r.check_out > (p_from::timestamp at time zone 'Asia/Tashkent')
    and (r.status<>'requested' or r.payment_deadline_at is null or r.payment_deadline_at>now())
  union all
  select d.start_date,d.end_date
  from public.apartment_blocked_dates d
  where d.apartment_id=p_apartment_id
    and d.start_date<=p_to and d.end_date>p_from
  order by check_in;
$$;
revoke all on function public.guest_list_apartment_unavailable_periods(uuid,date,date) from public;
grant execute on function public.guest_list_apartment_unavailable_periods(uuid,date,date) to anon,authenticated;
