-- Owner signup is invitation-only. Client metadata only requests a role;
-- the private allowlist is the authority that grants it.
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create table if not exists private.owner_signup_allowlist (
  email text primary key,
  created_at timestamptz not null default now()
);

revoke all on table private.owner_signup_allowlist from public, anon, authenticated;

insert into private.owner_signup_allowlist(email)
values (lower('amiran.khalilov020@gmail.com'))
on conflict (email) do nothing;

create or replace function public.handle_new_user_profile()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  requested_role text;
  assigned_role public.account_role;
begin
  requested_role := lower(coalesce(new.raw_user_meta_data ->> 'requested_app_role', 'guest'));

  if requested_role = 'owner' then
    if not exists (
      select 1
      from private.owner_signup_allowlist a
      where a.email = lower(coalesce(new.email, ''))
    ) then
      raise exception 'Owner registration requires an approved invitation.'
        using errcode = '42501';
    end if;
    assigned_role := 'owner'::public.account_role;
  else
    assigned_role := 'guest'::public.account_role;
  end if;

  insert into public.profiles(id, role, display_name)
  values (
    new.id,
    assigned_role,
    coalesce(new.raw_user_meta_data ->> 'display_name', '')
  )
  on conflict (id) do nothing;

  return new;
end;
$function$;

revoke all on function public.handle_new_user_profile() from public, anon, authenticated;
