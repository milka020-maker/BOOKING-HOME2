-- Booking Home: controlled profile role assignment by existing administrators.

create or replace function public.prevent_client_role_escalation()
returns trigger
language plpgsql
security invoker
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is not null
     and new.role is distinct from old.role
     and not exists (
       select 1 from public.profiles
       where id = auth.uid() and role = 'admin'
     ) then
    raise exception 'Only an administrator can change account roles';
  end if;
  return new;
end;
$$;

create or replace function public.admin_set_profile_role(
  p_profile_id uuid,
  p_role public.account_role
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null or not exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin'
  ) then
    raise exception 'Administrator access required';
  end if;

  update public.profiles
  set role = p_role, updated_at = now()
  where id = p_profile_id;

  if not found then raise exception 'Profile not found'; end if;
end;
$$;

revoke all on function public.admin_set_profile_role(uuid,public.account_role) from public;
grant execute on function public.admin_set_profile_role(uuid,public.account_role) to authenticated;
