-- Booking Home: apartment image storage and realtime publication setup.

insert into storage.buckets(id, name, public, file_size_limit, allowed_mime_types)
values (
  'apartment-photos',
  'apartment-photos',
  true,
  10485760,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "public read apartment photos" on storage.objects;
create policy "public read apartment photos"
  on storage.objects for select to anon, authenticated
  using (bucket_id = 'apartment-photos');

drop policy if exists "owners upload own apartment photos" on storage.objects;
create policy "owners upload own apartment photos"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'apartment-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
    and public.has_booking_home_owner_role(auth.uid())
    and exists (
      select 1 from public.apartments a
      where a.id::text = (storage.foldername(name))[2]
        and a.owner_id = auth.uid()
    )
  );

drop policy if exists "owners update own apartment photos" on storage.objects;
create policy "owners update own apartment photos"
  on storage.objects for update to authenticated
  using (
    bucket_id = 'apartment-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
    and public.has_booking_home_owner_role(auth.uid())
    and exists (
      select 1 from public.apartments a
      where a.id::text = (storage.foldername(name))[2]
        and a.owner_id = auth.uid()
    )
  )
  with check (
    bucket_id = 'apartment-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
    and public.has_booking_home_owner_role(auth.uid())
    and exists (
      select 1 from public.apartments a
      where a.id::text = (storage.foldername(name))[2]
        and a.owner_id = auth.uid()
    )
  );

drop policy if exists "owners delete own apartment photos" on storage.objects;
create policy "owners delete own apartment photos"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'apartment-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
    and public.has_booking_home_owner_role(auth.uid())
    and exists (
      select 1 from public.apartments a
      where a.id::text = (storage.foldername(name))[2]
        and a.owner_id = auth.uid()
    )
  );

-- Add realtime tables only if they are not already in the publication.
do $$
declare
  v_table text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    foreach v_table in array array['owner_notifications', 'reviews', 'payment_attempts'] loop
      if not exists (
        select 1 from pg_publication_tables
        where pubname = 'supabase_realtime'
          and schemaname = 'public'
          and tablename = v_table
      ) then
        execute format('alter publication supabase_realtime add table public.%I', v_table);
      end if;
    end loop;
  end if;
end;
$$;
