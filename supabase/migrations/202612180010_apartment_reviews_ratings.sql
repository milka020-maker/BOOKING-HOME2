-- Booking Home: verified guest reviews and per-apartment aggregate ratings.
create table if not exists public.apartment_reviews (
  id uuid primary key default gen_random_uuid(),
  reservation_id uuid not null unique references public.reservations(id) on delete cascade,
  apartment_id uuid not null references public.apartments(id) on delete cascade,
  guest_id uuid not null references public.profiles(id) on delete cascade,
  rating smallint not null check (rating between 1 and 5),
  body text not null check (length(btrim(body)) between 3 and 2000),
  status text not null default 'published' check (status in ('published','hidden')),
  owner_reply text,
  owner_replied_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists apartment_reviews_public_idx
  on public.apartment_reviews(apartment_id, created_at desc) where status='published';
create index if not exists apartment_reviews_guest_idx
  on public.apartment_reviews(guest_id, created_at desc);
alter table public.apartment_reviews enable row level security;
drop policy if exists "public reads published apartment reviews" on public.apartment_reviews;
create policy "public reads published apartment reviews" on public.apartment_reviews
  for select to anon, authenticated using (status='published');
revoke all on public.apartment_reviews from anon, authenticated;
grant select on public.apartment_reviews to anon, authenticated;

create table if not exists public.apartment_review_stats (
  apartment_id uuid primary key references public.apartments(id) on delete cascade,
  average_rating numeric(3,2) not null default 0,
  review_count integer not null default 0,
  rating_1 integer not null default 0,
  rating_2 integer not null default 0,
  rating_3 integer not null default 0,
  rating_4 integer not null default 0,
  rating_5 integer not null default 0,
  updated_at timestamptz not null default now()
);
alter table public.apartment_review_stats enable row level security;
drop policy if exists "public reads apartment review stats" on public.apartment_review_stats;
create policy "public reads apartment review stats" on public.apartment_review_stats
  for select to anon, authenticated using (true);
grant select on public.apartment_review_stats to anon, authenticated;

create or replace function public.refresh_apartment_review_stats(p_apartment_id uuid)
returns void language plpgsql security definer set search_path=public
as $$
begin
  insert into public.apartment_review_stats(
    apartment_id, average_rating, review_count, rating_1, rating_2, rating_3, rating_4, rating_5, updated_at
  )
  select p_apartment_id,
    coalesce(round(avg(r.rating)::numeric,2),0),
    count(*)::integer,
    count(case when r.rating=1 then 1 end)::integer,
    count(case when r.rating=2 then 1 end)::integer,
    count(case when r.rating=3 then 1 end)::integer,
    count(case when r.rating=4 then 1 end)::integer,
    count(case when r.rating=5 then 1 end)::integer,
    now()
  from public.apartment_reviews r
  where r.apartment_id=p_apartment_id and r.status='published'
  on conflict(apartment_id) do update set
    average_rating=excluded.average_rating,
    review_count=excluded.review_count,
    rating_1=excluded.rating_1,
    rating_2=excluded.rating_2,
    rating_3=excluded.rating_3,
    rating_4=excluded.rating_4,
    rating_5=excluded.rating_5,
    updated_at=now();
end;
$$;
revoke all on function public.refresh_apartment_review_stats(uuid) from public;
create or replace function public.apartment_review_stats_trigger()
returns trigger language plpgsql security definer set search_path=public
as $$
begin
  if tg_op='DELETE' then
    perform public.refresh_apartment_review_stats(old.apartment_id);
    return old;
  end if;
  if tg_op='UPDATE' and old.apartment_id is distinct from new.apartment_id then
    perform public.refresh_apartment_review_stats(old.apartment_id);
  end if;
  perform public.refresh_apartment_review_stats(new.apartment_id);
  return new;
end;
$$;
drop trigger if exists apartment_review_stats_after_change on public.apartment_reviews;
create trigger apartment_review_stats_after_change
after insert or update or delete on public.apartment_reviews
for each row execute function public.apartment_review_stats_trigger();

-- Backfill aggregates for any reviews that already exist (normally empty on first install).
do $$
declare x record;
begin
  for x in select distinct apartment_id from public.apartment_reviews loop
    perform public.refresh_apartment_review_stats(x.apartment_id);
  end loop;
end $$;

revoke all on function public.apartment_review_stats_trigger() from public;

create or replace function public.get_public_apartment_review_stats(p_apartment_ids uuid[])
returns table(
  apartment_id uuid, average_rating numeric, review_count integer,
  rating_1 integer, rating_2 integer, rating_3 integer, rating_4 integer, rating_5 integer
) language sql stable security definer set search_path=public
as $$
  select s.apartment_id,s.average_rating,s.review_count,s.rating_1,s.rating_2,s.rating_3,s.rating_4,s.rating_5
  from public.apartment_review_stats s
  where s.apartment_id=any(coalesce(p_apartment_ids,'{}'::uuid[]));
$$;
revoke all on function public.get_public_apartment_review_stats(uuid[]) from public;
grant execute on function public.get_public_apartment_review_stats(uuid[]) to anon, authenticated;

create or replace function public.guest_submit_apartment_review(
  p_reservation_id uuid, p_rating integer, p_body text
) returns uuid language plpgsql security definer set search_path=public
as $$
declare v_uid uuid:=auth.uid(); v_res public.reservations%rowtype; v_id uuid; v_body text:=btrim(coalesce(p_body,''));
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if p_rating is null or p_rating<1 or p_rating>5 then raise exception 'Оценка должна быть от 1 до 5 звёзд'; end if;
  if length(v_body)<3 or length(v_body)>2000 then raise exception 'Отзыв должен содержать от 3 до 2000 символов'; end if;
  select * into v_res from public.reservations where id=p_reservation_id for update;
  if not found or v_res.guest_id<>v_uid then raise exception 'Бронирование не найдено'; end if;
  if v_res.status<>'checked_out' then raise exception 'Оставить отзыв можно только после завершённого проживания'; end if;
  insert into public.apartment_reviews(reservation_id,apartment_id,guest_id,rating,body)
  values(v_res.id,v_res.apartment_id,v_uid,p_rating,v_body)
  returning id into v_id;
  return v_id;
exception when unique_violation then
  raise exception 'Для этого бронирования отзыв уже оставлен';
end;
$$;
revoke all on function public.guest_submit_apartment_review(uuid,integer,text) from public;
grant execute on function public.guest_submit_apartment_review(uuid,integer,text) to authenticated;

create or replace function public.owner_reply_apartment_review(p_review_id uuid,p_reply text)
returns void language plpgsql security definer set search_path=public
as $$
declare v_reply text:=btrim(coalesce(p_reply,'')); v_owner uuid;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if length(v_reply)<2 or length(v_reply)>2000 then raise exception 'Ответ должен содержать от 2 до 2000 символов'; end if;
  select a.owner_id into v_owner
  from public.apartment_reviews r join public.apartments a on a.id=r.apartment_id
  where r.id=p_review_id and r.status='published';
  if v_owner is null or (v_owner<>auth.uid() and not public.is_current_user_admin()) then
    raise exception 'Нет доступа к ответу на этот отзыв';
  end if;
  update public.apartment_reviews
  set owner_reply=v_reply,owner_replied_at=now(),updated_at=now()
  where id=p_review_id;
end;
$$;
revoke all on function public.owner_reply_apartment_review(uuid,text) from public;
grant execute on function public.owner_reply_apartment_review(uuid,text) to authenticated;

create or replace function public.owner_list_apartment_reviews()
returns table(
  id uuid, apartment_id uuid, apartment_title text, rating smallint, body text,
  created_at timestamptz, owner_reply text, owner_replied_at timestamptz
) language sql stable security definer set search_path=public
as $$
  select r.id,r.apartment_id,a.title,r.rating,r.body,r.created_at,r.owner_reply,r.owner_replied_at
  from public.apartment_reviews r
  join public.apartments a on a.id=r.apartment_id
  where r.status='published' and (a.owner_id=auth.uid() or public.is_current_user_admin())
  order by r.created_at desc limit 200;
$$;
revoke all on function public.owner_list_apartment_reviews() from public;
grant execute on function public.owner_list_apartment_reviews() to authenticated;
