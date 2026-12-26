-- BOOKING HOME PREMIUM: owner role is a server-granted authorization, not a client-set owner_id.
-- Additive source migration. Validate policy behavior in isolated PostgreSQL before remote apply.

-- Apartment inventory: only owner/admin profiles may create or mutate owner listings.
drop policy if exists "owner insert apartment" on public.apartments;
create policy "owner role insert apartment" on public.apartments
  for insert to authenticated with check (
    owner_id=auth.uid() and exists (
      select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin')
    )
  );
drop policy if exists "owner update apartment" on public.apartments;
create policy "owner role update apartment" on public.apartments
  for update to authenticated using (
    owner_id=auth.uid() and exists (
      select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin')
    )
  ) with check (
    owner_id=auth.uid() and exists (
      select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin')
    )
  );
drop policy if exists "owner delete apartment" on public.apartments;
create policy "owner role delete apartment" on public.apartments
  for delete to authenticated using (
    owner_id=auth.uid() and exists (
      select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin')
    )
  );

-- Owner service catalog write access is also role-gated.
drop policy if exists "owner create services" on public.service_catalog;
create policy "owner role create services" on public.service_catalog
  for insert to authenticated with check (
    owner_id=auth.uid() and exists (
      select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin')
    )
  );
drop policy if exists "owner update services" on public.service_catalog;
create policy "owner role update services" on public.service_catalog
  for update to authenticated using (
    owner_id=auth.uid() and exists (
      select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin')
    )
  ) with check (
    owner_id=auth.uid() and exists (
      select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin')
    )
  );
drop policy if exists "owner delete services" on public.service_catalog;
create policy "owner role delete services" on public.service_catalog
  for delete to authenticated using (
    owner_id=auth.uid() and exists (
      select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin')
    )
  );

-- Paid reservation and service reads remain limited to a real owner/admin account.
drop policy if exists "guest reads own and owner reads paid confirmed bookings" on public.reservations;
create policy "guest reads own and owner role reads paid confirmed bookings" on public.reservations
  for select to authenticated using (
    guest_id=auth.uid() or (
      payment_status='paid'
      and status in ('confirmed','preparing','ready_for_arrival','checked_in','checked_out')
      and exists(select 1 from public.apartments a where a.id=apartment_id and a.owner_id=auth.uid())
      and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
    )
  );

drop policy if exists "guest reads own services and owner reads paid confirmed booking services" on public.reservation_services;
create policy "guest reads own services and owner role reads paid confirmed booking services" on public.reservation_services
  for select to authenticated using (
    exists(select 1 from public.reservations r join public.apartments a on a.id=r.apartment_id
      where r.id=reservation_id and (r.guest_id=auth.uid() or (
        r.payment_status='paid'
        and r.status in ('confirmed','preparing','ready_for_arrival','checked_in','checked_out')
        and a.owner_id=auth.uid()
        and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
      )))
  );

-- Owner task visibility/completion requires owner/admin profile and reservation ownership.
drop policy if exists "owner reads tasks for owned apartments" on public.reservation_tasks;
create policy "owner role reads tasks for owned apartments" on public.reservation_tasks
  for select to authenticated using (
    owner_id=auth.uid()
    and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
    and exists(select 1 from public.reservations r join public.apartments a on a.id=r.apartment_id
      where r.id=reservation_id and a.owner_id=auth.uid())
  );
drop policy if exists "owner manages tasks for owned apartments" on public.reservation_tasks;
create policy "owner role manages tasks for owned apartments" on public.reservation_tasks
  for all to authenticated using (
    owner_id=auth.uid()
    and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
    and exists(select 1 from public.reservations r join public.apartments a on a.id=r.apartment_id
      where r.id=reservation_id and a.owner_id=auth.uid())
  ) with check (
    owner_id=auth.uid()
    and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
    and exists(select 1 from public.reservations r join public.apartments a on a.id=r.apartment_id
      where r.id=reservation_id and a.owner_id=auth.uid())
  );

-- Owner market source writes require a server-granted role.
drop policy if exists market_sources_owner_insert on public.market_listing_sources;
create policy market_sources_owner_role_insert on public.market_listing_sources
  for insert to authenticated with check (
    owner_id=auth.uid() and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
  );
drop policy if exists market_sources_owner_update on public.market_listing_sources;
create policy market_sources_owner_role_update on public.market_listing_sources
  for update to authenticated using (
    owner_id=auth.uid() and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
  ) with check (
    owner_id=auth.uid() and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
  );
drop policy if exists market_sources_owner_delete on public.market_listing_sources;
create policy market_sources_owner_role_delete on public.market_listing_sources
  for delete to authenticated using (
    owner_id=auth.uid() and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
  );

-- Owner-only functions independently verify the profile role (RLS is not the only boundary).
create or replace function public.owner_add_market_listing_source(
  p_source_name text, p_listing_url text, p_apartment_id uuid default null
) returns uuid language plpgsql security definer set search_path=public as $$
declare v_uid uuid:=auth.uid(); v_id uuid;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if not exists(select 1 from public.profiles p where p.id=v_uid and p.role in ('owner','admin')) then
    raise exception 'Owner role required';
  end if;
  if length(trim(p_source_name))<2 or p_listing_url !~ '^https://'
     or length(p_listing_url)>2000 then raise exception 'Invalid source name or HTTPS listing URL'; end if;
  if p_apartment_id is not null and not exists(
    select 1 from public.apartments where id=p_apartment_id and owner_id=v_uid
  ) then raise exception 'Apartment ownership check failed'; end if;
  insert into public.market_listing_sources(owner_id,source_name,listing_url,apartment_id)
  values(v_uid,trim(p_source_name),trim(p_listing_url),p_apartment_id)
  on conflict(owner_id,listing_url) do update set source_name=excluded.source_name,apartment_id=excluded.apartment_id
  returning id into v_id;
  return v_id;
end; $$;
revoke all on function public.owner_add_market_listing_source(text,text,uuid) from public;
grant execute on function public.owner_add_market_listing_source(text,text,uuid) to authenticated;

-- Owner listing/media/amenity RPCs must not be callable by a guest profile.
create or replace function public.owner_update_apartment_listing_details(
  p_apartment_id uuid,p_title text,p_description text,p_nightly_price bigint,p_max_guests integer
) returns void language plpgsql security definer set search_path=public as $$
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if not exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin')) then
    raise exception 'Owner role required';
  end if;
  if p_title is null or char_length(trim(p_title))<3 or char_length(trim(p_title))>120 then
    raise exception 'Apartment title must contain 3 to 120 characters'; end if;
  if char_length(coalesce(p_description,''))>5000 then raise exception 'Apartment description is too long'; end if;
  if p_nightly_price is null or p_nightly_price<=0 then raise exception 'Nightly price must be positive'; end if;
  if p_max_guests is null or p_max_guests<1 or p_max_guests>30 then
    raise exception 'Guest capacity must be between 1 and 30'; end if;
  update public.apartments set title=trim(p_title),description=trim(coalesce(p_description,'')),
    nightly_price=p_nightly_price,max_guests=p_max_guests,updated_at=now()
    where id=p_apartment_id and owner_id=auth.uid();
  if not found then raise exception 'Apartment not found or access denied'; end if;
end; $$;
revoke all on function public.owner_update_apartment_listing_details(uuid,text,text,bigint,integer) from public;
grant execute on function public.owner_update_apartment_listing_details(uuid,text,text,bigint,integer) to authenticated;

create or replace function public.owner_replace_apartment_amenities(
  p_apartment_id uuid,p_amenities jsonb
) returns integer language plpgsql security definer set search_path=public as $$
declare v_count integer;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if not exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin')) then
    raise exception 'Owner role required';
  end if;
  if p_amenities is null or jsonb_typeof(p_amenities)<>'array' or jsonb_array_length(p_amenities)>30 then
    raise exception 'Amenities must be an array containing at most 30 items'; end if;
  if not exists(select 1 from public.apartments where id=p_apartment_id and owner_id=auth.uid()) then
    raise exception 'Apartment not found or access denied'; end if;
  delete from public.apartment_amenities where apartment_id=p_apartment_id;
  insert into public.apartment_amenities(apartment_id,amenity_key,label)
  select p_apartment_id,lower(trim(item.amenity_key)),trim(item.label)
  from jsonb_to_recordset(p_amenities) as item(amenity_key text,label text);
  get diagnostics v_count=row_count;
  return v_count;
end; $$;
revoke all on function public.owner_replace_apartment_amenities(uuid,jsonb) from public;
grant execute on function public.owner_replace_apartment_amenities(uuid,jsonb) to authenticated;

comment on migration 202612180021 is 'Owner/admin role is required for all owner inventory, services, task, market and paid fulfillment access.';
