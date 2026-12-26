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



-- Owner apartment photos and Storage objects are role-gated as well as apartment-scoped.
drop policy if exists "owner manages apartment photos" on public.apartment_photos;
create policy "owner role manages apartment photos" on public.apartment_photos
  for all to authenticated using (
    exists(select 1 from public.apartments a where a.id=apartment_id and a.owner_id=auth.uid())
    and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
  ) with check (
    exists(select 1 from public.apartments a where a.id=apartment_id and a.owner_id=auth.uid())
    and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
  );

drop policy if exists "owners upload their apartment images" on storage.objects;
create policy "owner role uploads apartment images" on storage.objects
  for insert to authenticated with check (
    bucket_id='booking-home-apartments'
    and split_part(name,'/',1) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    and exists(select 1 from public.apartments a where a.id::text=split_part(name,'/',1) and a.owner_id=auth.uid())
    and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
  );
drop policy if exists "owners update their apartment images" on storage.objects;
create policy "owner role updates apartment images" on storage.objects
  for update to authenticated using (
    bucket_id='booking-home-apartments'
    and split_part(name,'/',1) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    and exists(select 1 from public.apartments a where a.id::text=split_part(name,'/',1) and a.owner_id=auth.uid())
    and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
  ) with check (
    bucket_id='booking-home-apartments'
    and split_part(name,'/',1) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    and exists(select 1 from public.apartments a where a.id::text=split_part(name,'/',1) and a.owner_id=auth.uid())
    and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
  );
drop policy if exists "owners delete their apartment images" on storage.objects;
create policy "owner role deletes apartment images" on storage.objects
  for delete to authenticated using (
    bucket_id='booking-home-apartments'
    and split_part(name,'/',1) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    and exists(select 1 from public.apartments a where a.id::text=split_part(name,'/',1) and a.owner_id=auth.uid())
    and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
  );

-- Server-side owner task completion must check role as well as record ownership.
create or replace function public.owner_complete_reservation_task(p_task_id uuid)
returns void language plpgsql security definer set search_path=public as $$
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if not exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin')) then
    raise exception 'Owner role required';
  end if;
  update public.reservation_tasks t set status='done',completed_at=now()
  where t.id=p_task_id and t.owner_id=auth.uid() and t.status in ('pending','in_progress')
    and exists(select 1 from public.reservations r join public.apartments a on a.id=r.apartment_id
      where r.id=t.reservation_id and a.owner_id=auth.uid());
  if not found then raise exception 'Task not found, already completed, or access denied'; end if;
end; $$;
revoke all on function public.owner_complete_reservation_task(uuid) from public;
grant execute on function public.owner_complete_reservation_task(uuid) to authenticated;

create or replace function public.owner_update_reservation_status(
  p_reservation_id uuid,p_status public.reservation_status,p_owner_note text default null
) returns void language plpgsql security definer set search_path=public as $
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if not exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin')) then
    raise exception 'Owner role required';
  end if;
  if p_status not in ('confirmed','preparing','ready_for_arrival','checked_in','checked_out','cancelled','declined') then
    raise exception 'Status transition is not allowed';
  end if;
  update public.reservations r set status=p_status,
    owner_note=coalesce(p_owner_note,r.owner_note),updated_at=now()
  where r.id=p_reservation_id
    and exists(select 1 from public.apartments a where a.id=r.apartment_id and a.owner_id=auth.uid())
    and (
      (r.status='requested' and p_status in ('confirmed','declined','cancelled'))
      or (r.status='confirmed' and p_status in ('preparing','cancelled'))
      or (r.status='preparing' and p_status in ('ready_for_arrival','cancelled'))
      or (r.status='ready_for_arrival' and p_status in ('checked_in','cancelled'))
      or (r.status='checked_in' and p_status='checked_out')
    );
  if not found then raise exception 'Reservation not found or access denied'; end if;
  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
  values(p_reservation_id,auth.uid(),'owner_status_changed','Владелец изменил статус бронирования на '||p_status::text);
end; $;
revoke all on function public.owner_update_reservation_status(uuid,public.reservation_status,text) from public;
grant execute on function public.owner_update_reservation_status(uuid,public.reservation_status,text) to authenticated;

-- Owner-only market read RPCs verify the role even though they are SECURITY DEFINER.
create or replace function public.owner_list_market_sources()
returns table(id uuid,source_name text,listing_url text,apartment_id uuid,enabled boolean,created_at timestamptz)
language sql stable security definer set search_path=public as $$
  select s.id,s.source_name,s.listing_url,s.apartment_id,s.enabled,s.created_at
  from public.market_listing_sources s
  where s.owner_id=auth.uid()
    and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
  order by s.created_at desc;
$$;
revoke all on function public.owner_list_market_sources() from public;
grant execute on function public.owner_list_market_sources() to authenticated;

create or replace function public.owner_list_market_observations()
returns table(id uuid,source_id uuid,source_name text,listing_title text,observed_price bigint,
 currency text,price_period text,location_text text,guest_capacity integer,source_url text,
 evidence_text text,confidence numeric,observation_status text,observed_at timestamptz)
language sql stable security definer set search_path=public as $$
  select o.id,o.source_id,s.source_name,o.listing_title,o.observed_price,o.currency,o.price_period,
         o.location_text,o.guest_capacity,o.source_url,o.evidence_text,o.confidence,o.observation_status,o.observed_at
  from public.market_price_observations o join public.market_listing_sources s on s.id=o.source_id
  where o.owner_id=auth.uid() and s.owner_id=auth.uid()
    and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
  order by o.observed_at desc limit 500;
$$;
revoke all on function public.owner_list_market_observations() from public;
grant execute on function public.owner_list_market_observations() to authenticated;

create or replace function public.owner_list_grocery_orders()
returns table(id uuid,reservation_id uuid,guest_id uuid,items jsonb,supplier_subtotal bigint,
 markup_percent numeric,customer_quote_total bigint,quote_status text,status text,deadline timestamptz,created_at timestamptz)
language sql stable security definer set search_path=public as $$
  select g.id,g.reservation_id,g.guest_id,g.items,g.supplier_subtotal,g.markup_percent,
         g.customer_quote_total,g.quote_status,g.status,g.deadline,g.created_at
  from public.reservation_grocery_orders g join public.reservations r on r.id=g.reservation_id
  join public.apartments a on a.id=r.apartment_id
  where a.owner_id=auth.uid() and r.payment_status='paid'
    and r.status in ('confirmed','preparing','ready_for_arrival','checked_in','checked_out')
    and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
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
    and r.status in ('confirmed','preparing','ready_for_arrival','checked_in','checked_out')
    and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
  order by g.created_at desc limit 200;
$$;
revoke all on function public.owner_list_shopping_agent_runs() from public;
grant execute on function public.owner_list_shopping_agent_runs() to authenticated;

-- Legacy owner listing update API is no longer used by the client; block it in favor of the role-checked details RPC.
revoke execute on function public.owner_update_apartment_listing(uuid,text,bigint,integer) from authenticated;
