-- Booking Home: apartment photo metadata and reservation chat.

create table if not exists public.apartment_photos (
  id uuid primary key default gen_random_uuid(),
  apartment_id uuid not null references public.apartments(id) on delete cascade,
  storage_path text not null unique,
  caption text not null default '',
  sort_order integer not null default 0 check (sort_order >= 0),
  is_cover boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index if not exists apartment_photos_one_cover_idx
  on public.apartment_photos(apartment_id) where is_cover = true;
create index if not exists apartment_photos_order_idx
  on public.apartment_photos(apartment_id, sort_order);

alter table public.apartment_photos enable row level security;

drop policy if exists "public read active apartment photos" on public.apartment_photos;
create policy "public read active apartment photos"
  on public.apartment_photos for select to anon, authenticated
  using (
    exists (
      select 1 from public.apartments a
      where a.id = apartment_id and a.active = true
    )
    or exists (
      select 1 from public.apartments a
      where a.id = apartment_id and a.owner_id = auth.uid()
        and public.has_booking_home_owner_role(auth.uid())
    )
  );

drop policy if exists "owners add apartment photos" on public.apartment_photos;
create policy "owners add apartment photos"
  on public.apartment_photos for insert to authenticated
  with check (
    public.has_booking_home_owner_role(auth.uid())
    and exists (
      select 1 from public.apartments a
      where a.id = apartment_id and a.owner_id = auth.uid()
    )
    and split_part(storage_path, '/', 1) = auth.uid()::text
    and split_part(storage_path, '/', 2) = apartment_id::text
  );

drop policy if exists "owners update apartment photos" on public.apartment_photos;
create policy "owners update apartment photos"
  on public.apartment_photos for update to authenticated
  using (
    public.has_booking_home_owner_role(auth.uid())
    and exists (
      select 1 from public.apartments a
      where a.id = apartment_id and a.owner_id = auth.uid()
    )
  )
  with check (
    public.has_booking_home_owner_role(auth.uid())
    and exists (
      select 1 from public.apartments a
      where a.id = apartment_id and a.owner_id = auth.uid()
    )
    and split_part(storage_path, '/', 1) = auth.uid()::text
    and split_part(storage_path, '/', 2) = apartment_id::text
  );

drop policy if exists "owners delete apartment photos" on public.apartment_photos;
create policy "owners delete apartment photos"
  on public.apartment_photos for delete to authenticated
  using (
    public.has_booking_home_owner_role(auth.uid())
    and exists (
      select 1 from public.apartments a
      where a.id = apartment_id and a.owner_id = auth.uid()
    )
  );

create table if not exists public.reservation_conversations (
  id uuid primary key default gen_random_uuid(),
  reservation_id uuid not null unique references public.reservations(id) on delete cascade,
  guest_id uuid not null references public.profiles(id),
  owner_id uuid not null references public.profiles(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.reservation_messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.reservation_conversations(id) on delete cascade,
  sender_id uuid not null references public.profiles(id),
  body text not null check (char_length(body) between 1 and 4000),
  attachments jsonb not null default '[]'::jsonb
    check (jsonb_typeof(attachments) = 'array' and pg_column_size(attachments) <= 8192),
  created_at timestamptz not null default now(),
  read_at timestamptz
);

create index if not exists reservation_messages_conversation_idx
  on public.reservation_messages(conversation_id, created_at);

alter table public.reservation_conversations enable row level security;
alter table public.reservation_messages enable row level security;

drop policy if exists "participants read reservation conversations" on public.reservation_conversations;
create policy "participants read reservation conversations"
  on public.reservation_conversations for select to authenticated
  using (
    guest_id = auth.uid()
    or (owner_id = auth.uid() and public.has_booking_home_owner_role(auth.uid()))
  );

drop policy if exists "participants read reservation messages" on public.reservation_messages;
create policy "participants read reservation messages"
  on public.reservation_messages for select to authenticated
  using (exists (
    select 1 from public.reservation_conversations c
    where c.id = conversation_id
      and (
        c.guest_id = auth.uid()
        or (c.owner_id = auth.uid() and public.has_booking_home_owner_role(auth.uid()))
      )
  ));

create or replace function public.get_or_create_reservation_conversation(p_reservation_id uuid)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_user uuid := auth.uid();
  v_guest uuid;
  v_owner uuid;
  v_conversation_id uuid;
begin
  if v_user is null then raise exception 'Authentication required'; end if;

  select r.guest_id, a.owner_id into v_guest, v_owner
  from public.reservations r
  join public.apartments a on a.id = r.apartment_id
  where r.id = p_reservation_id;

  if v_guest is null then raise exception 'Reservation not found'; end if;
  if v_user <> v_guest and not (
    v_user = v_owner and public.has_booking_home_owner_role(v_user)
  ) then
    raise exception 'Conversation access denied';
  end if;

  insert into public.reservation_conversations(reservation_id, guest_id, owner_id)
  values (p_reservation_id, v_guest, v_owner)
  on conflict (reservation_id) do update
    set updated_at = public.reservation_conversations.updated_at
  returning id into v_conversation_id;

  return v_conversation_id;
end;
$$;

revoke all on function public.get_or_create_reservation_conversation(uuid) from public;
grant execute on function public.get_or_create_reservation_conversation(uuid) to authenticated;

create or replace function public.send_reservation_message(
  p_conversation_id uuid,
  p_body text
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_user uuid := auth.uid();
  v_guest uuid;
  v_owner uuid;
  v_reservation_id uuid;
  v_message_id uuid;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if char_length(trim(coalesce(p_body, ''))) < 1
     or char_length(p_body) > 4000 then
    raise exception 'Message must contain 1 to 4000 characters';
  end if;

  select c.guest_id, c.owner_id, c.reservation_id
    into v_guest, v_owner, v_reservation_id
  from public.reservation_conversations c
  where c.id = p_conversation_id
  for update;

  if v_guest is null then raise exception 'Conversation not found'; end if;
  if v_user <> v_guest and not (
    v_user = v_owner and public.has_booking_home_owner_role(v_user)
  ) then
    raise exception 'Conversation access denied';
  end if;

  insert into public.reservation_messages(conversation_id, sender_id, body)
  values (p_conversation_id, v_user, trim(p_body))
  returning id into v_message_id;

  update public.reservation_conversations
  set updated_at = now()
  where id = p_conversation_id;

  insert into public.reservation_events(reservation_id, actor_id, event_type, message)
  values (v_reservation_id, v_user, 'chat_message_sent', 'Отправлено сообщение в чате бронирования');

  if v_user = v_guest then
    insert into public.owner_notifications(owner_id, reservation_id, notification_type, title, body)
    values (v_owner, v_reservation_id, 'chat_message', 'Новое сообщение гостя', left(trim(p_body), 240));
  end if;

  return v_message_id;
end;
$$;

revoke all on function public.send_reservation_message(uuid,text) from public;
grant execute on function public.send_reservation_message(uuid,text) to authenticated;

create or replace function public.mark_reservation_messages_read(p_conversation_id uuid)
returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_user uuid := auth.uid();
  v_count integer;
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if not exists (
    select 1 from public.reservation_conversations c
    where c.id = p_conversation_id
      and (
        c.guest_id = v_user
        or (c.owner_id = v_user and public.has_booking_home_owner_role(v_user))
      )
  ) then
    raise exception 'Conversation access denied';
  end if;

  update public.reservation_messages
  set read_at = coalesce(read_at, now())
  where conversation_id = p_conversation_id and sender_id <> v_user and read_at is null;

  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

revoke all on function public.mark_reservation_messages_read(uuid) from public;
grant execute on function public.mark_reservation_messages_read(uuid) to authenticated;

do $$
declare
  v_table text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    foreach v_table in array array['reservation_conversations', 'reservation_messages'] loop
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
