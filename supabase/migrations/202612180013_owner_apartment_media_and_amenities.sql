-- Owner-managed apartment media and amenities.
-- Storage object names must start with the apartment UUID: <apartment-id>/<file-name>.

create table if not exists public.apartment_photos (
  id uuid primary key default gen_random_uuid(),
  apartment_id uuid not null references public.apartments(id) on delete cascade,
  storage_path text not null unique,
  sort_order integer not null default 0 check (sort_order >= 0),
  created_at timestamptz not null default now()
);

create index if not exists apartment_photos_order_idx
  on public.apartment_photos(apartment_id, sort_order, created_at);

alter table public.apartment_photos enable row level security;

drop policy if exists "read apartment photos" on public.apartment_photos;
create policy "read apartment photos"
  on public.apartment_photos for select to anon, authenticated
  using (exists (
    select 1 from public.apartments a
    where a.id = apartment_id and (a.active = true or a.owner_id = auth.uid())
  ));

drop policy if exists "owner manages apartment photos" on public.apartment_photos;
create policy "owner manages apartment photos"
  on public.apartment_photos for all to authenticated
  using (exists (
    select 1 from public.apartments a
    where a.id = apartment_id and a.owner_id = auth.uid()
  ))
  with check (exists (
    select 1 from public.apartments a
    where a.id = apartment_id and a.owner_id = auth.uid()
  ));

create table if not exists public.apartment_amenities (
  apartment_id uuid not null references public.apartments(id) on delete cascade,
  amenity_key text not null check (amenity_key ~ '^[a-z0-9_]{2,48}$'),
  label text not null check (char_length(trim(label)) between 2 and 80),
  created_at timestamptz not null default now(),
  primary key (apartment_id, amenity_key)
);

alter table public.apartment_amenities enable row level security;

-- Amenity writes go through the owner-checked replacement RPC only.
revoke insert, update, delete on table public.apartment_amenities from anon, authenticated;
grant select on table public.apartment_amenities to anon, authenticated;

drop policy if exists "read apartment amenities" on public.apartment_amenities;
create policy "read apartment amenities"
  on public.apartment_amenities for select to anon, authenticated
  using (exists (
    select 1 from public.apartments a
    where a.id = apartment_id and (a.active = true or a.owner_id = auth.uid())
  ));

drop policy if exists "owner manages apartment amenities" on public.apartment_amenities;
create policy "owner manages apartment amenities"
  on public.apartment_amenities for all to authenticated
  using (exists (
    select 1 from public.apartments a
    where a.id = apartment_id and a.owner_id = auth.uid()
  ))
  with check (exists (
    select 1 from public.apartments a
    where a.id = apartment_id and a.owner_id = auth.uid()
  ));

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'booking-home-apartments',
  'booking-home-apartments',
  true,
  12582912,
  array['image/jpeg','image/png','image/webp']
)
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "public reads Booking Home apartment images" on storage.objects;
create policy "public reads Booking Home apartment images"
  on storage.objects for select to anon, authenticated
  using (bucket_id = 'booking-home-apartments');

drop policy if exists "owners upload their apartment images" on storage.objects;
create policy "owners upload their apartment images"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'booking-home-apartments'
    and split_part(name, '/', 1) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    and exists (
      select 1 from public.apartments a
      where a.id::text = split_part(name, '/', 1)
        and a.owner_id = auth.uid()
    )
  );

drop policy if exists "owners update their apartment images" on storage.objects;
create policy "owners update their apartment images"
  on storage.objects for update to authenticated
  using (
    bucket_id = 'booking-home-apartments'
    and split_part(name, '/', 1) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    and exists (
      select 1 from public.apartments a
      where a.id::text = split_part(name, '/', 1)
        and a.owner_id = auth.uid()
    )
  )
  with check (
    bucket_id = 'booking-home-apartments'
    and split_part(name, '/', 1) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    and exists (
      select 1 from public.apartments a
      where a.id::text = split_part(name, '/', 1)
        and a.owner_id = auth.uid()
    )
  );

drop policy if exists "owners delete their apartment images" on storage.objects;
create policy "owners delete their apartment images"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'booking-home-apartments'
    and split_part(name, '/', 1) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    and exists (
      select 1 from public.apartments a
      where a.id::text = split_part(name, '/', 1)
        and a.owner_id = auth.uid()
    )
  );


create or replace function public.owner_replace_apartment_amenities(
  p_apartment_id uuid,
  p_amenities jsonb
)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_count integer;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if p_amenities is null or jsonb_typeof(p_amenities) <> 'array' or jsonb_array_length(p_amenities) > 30 then
    raise exception 'Amenities must be an array containing at most 30 items';
  end if;
  if not exists (
    select 1 from public.apartments
    where id = p_apartment_id and owner_id = auth.uid()
  ) then
    raise exception 'Apartment not found or access denied';
  end if;

  delete from public.apartment_amenities
  where apartment_id = p_apartment_id;

  insert into public.apartment_amenities(apartment_id, amenity_key, label)
  select p_apartment_id, lower(trim(item.amenity_key)), trim(item.label)
  from jsonb_to_recordset(p_amenities) as item(amenity_key text, label text);

  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

revoke all on function public.owner_replace_apartment_amenities(uuid,jsonb) from public;
grant execute on function public.owner_replace_apartment_amenities(uuid,jsonb) to authenticated;


create or replace function public.owner_update_apartment_listing_details(
  p_apartment_id uuid,
  p_title text,
  p_description text,
  p_nightly_price bigint,
  p_max_guests integer
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if p_title is null or char_length(trim(p_title)) < 3 or char_length(trim(p_title)) > 120 then
    raise exception 'Apartment title must contain 3 to 120 characters';
  end if;
  if char_length(coalesce(p_description, '')) > 5000 then
    raise exception 'Apartment description is too long';
  end if;
  if p_nightly_price is null or p_nightly_price <= 0 then
    raise exception 'Nightly price must be positive';
  end if;
  if p_max_guests is null or p_max_guests < 1 or p_max_guests > 30 then
    raise exception 'Guest capacity must be between 1 and 30';
  end if;

  update public.apartments
  set title = trim(p_title),
      description = trim(coalesce(p_description, '')),
      nightly_price = p_nightly_price,
      max_guests = p_max_guests,
      updated_at = now()
  where id = p_apartment_id
    and owner_id = auth.uid();

  if not found then raise exception 'Apartment not found or access denied'; end if;
end;
$$;

revoke all on function public.owner_update_apartment_listing_details(uuid,text,text,bigint,integer) from public;
grant execute on function public.owner_update_apartment_listing_details(uuid,text,text,bigint,integer) to authenticated;

comment on table public.apartment_photos is
  'Owner-managed ordered apartment gallery; public read is limited to active listings.';
comment on table public.apartment_amenities is
  'Owner-managed amenity labels; public read is limited to active listings.';
