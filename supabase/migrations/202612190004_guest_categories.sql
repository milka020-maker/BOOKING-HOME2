-- Regular/VIP guest classification is assigned by an administrator and snapshotted on bookings.
alter table public.profiles
  add column if not exists guest_category text not null default 'regular'
  check (guest_category in ('regular','vip'));

alter table public.reservations
  add column if not exists guest_category text not null default 'regular'
  check (guest_category in ('regular','vip'));

update public.reservations r
set guest_category=p.guest_category
from public.profiles p
where p.id=r.guest_id and r.guest_category is distinct from p.guest_category;

create or replace function public.set_reservation_guest_category()
returns trigger
language plpgsql
security definer
set search_path=public
as $$
declare
  v_category text;
begin
  select guest_category into v_category from public.profiles where id=new.guest_id;
  if v_category in ('regular','vip') then new.guest_category:=v_category; end if;
  return new;
end;
$$;
revoke all on function public.set_reservation_guest_category() from public,anon,authenticated;

drop trigger if exists reservation_guest_category_snapshot on public.reservations;
create trigger reservation_guest_category_snapshot
before insert on public.reservations
for each row execute function public.set_reservation_guest_category();

create or replace function public.admin_set_guest_category(
  p_guest_id uuid,
  p_category text
) returns void
language plpgsql
security definer
set search_path=public
as $$
begin
  if not public.is_current_user_admin() then raise exception 'Admin access required'; end if;
  if p_category not in ('regular','vip') then raise exception 'Unsupported guest category'; end if;
  update public.profiles set guest_category=p_category
    where id=p_guest_id and role='guest';
  if not found then raise exception 'Guest profile not found'; end if;
  update public.reservations set guest_category=p_category
    where guest_id=p_guest_id and status in ('requested','confirmed','preparing','ready_for_arrival','checked_in');
end;
$$;
revoke all on function public.admin_set_guest_category(uuid,text) from public,anon;
grant execute on function public.admin_set_guest_category(uuid,text) to authenticated;

comment on column public.profiles.guest_category is
  'Regular/VIP classification assigned by Booking Home admin; guests cannot self-promote.';
comment on column public.reservations.guest_category is
  'Snapshot of the guest classification at booking time, visible to the apartment owner.';

-- Include the classification in the admin profile list without exposing it to guests.
drop function if exists public.admin_list_profiles();
create function public.admin_list_profiles()
returns table(
  id uuid,
  role public.account_role,
  display_name text,
  phone text,
  guest_category text,
  created_at timestamptz
)
language plpgsql
security definer
set search_path=public
as $$
begin
  if not public.is_current_user_admin() then raise exception 'Administrator access required'; end if;
  return query
    select p.id,p.role,p.display_name,p.phone,p.guest_category,p.created_at
    from public.profiles p order by p.created_at desc;
end;
$$;
revoke all on function public.admin_list_profiles() from public,anon;
grant execute on function public.admin_list_profiles() to authenticated;

-- Guests may update their own profile, but cannot self-promote to VIP.
create or replace function public.protect_profile_privileges()
returns trigger
language plpgsql
set search_path=public
as $$
begin
  if new.role is distinct from old.role
    and coalesce(auth.role(), '') <> 'service_role'
    and not public.is_current_user_admin() then
    raise exception 'Only trusted administrators may change account roles';
  end if;
  if new.guest_category is distinct from old.guest_category
    and coalesce(auth.role(), '') <> 'service_role'
    and not public.is_current_user_admin() then
    raise exception 'Only Booking Home administrators may change guest category';
  end if;
  if new.id is distinct from old.id then
    raise exception 'Profile identity cannot be changed';
  end if;
  new.updated_at:=now();
  return new;
end;
$$;
