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
  if not exists(select 1 from public.apartments a where a.id=p_apartment_id and a.owner_id=v_uid) then
    raise exception 'Apartment not found or access denied';
  end if;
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
  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
  select r.id,v_uid,'availability_blocked','Владелец закрыл даты '||p_start_date::text||' — '||p_end_date::text
  from public.reservations r where r.apartment_id=p_apartment_id limit 1;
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
