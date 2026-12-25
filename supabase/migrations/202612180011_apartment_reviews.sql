-- Verified apartment reviews: one review per completed reservation.
create table if not exists public.apartment_reviews (
  id uuid primary key default gen_random_uuid(),
  apartment_id uuid not null references public.apartments(id) on delete cascade,
  reservation_id uuid not null unique references public.reservations(id) on delete cascade,
  guest_id uuid not null references public.profiles(id) on delete restrict,
  guest_display_name text not null default 'Гость',
  rating smallint not null check (rating between 1 and 5),
  comment text not null check (char_length(trim(comment)) between 10 and 2000),
  created_at timestamptz not null default now()
);

create index if not exists apartment_reviews_apartment_created_idx
  on public.apartment_reviews(apartment_id, created_at desc);

alter table public.apartment_reviews enable row level security;

drop policy if exists "public can read apartment reviews" on public.apartment_reviews;
create policy "public can read apartment reviews"
  on public.apartment_reviews for select
  to anon, authenticated
  using (true);

revoke insert, update, delete on table public.apartment_reviews from anon, authenticated;
grant select on table public.apartment_reviews to anon, authenticated;

create or replace function public.guest_can_review_apartment(p_apartment_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select auth.uid() is not null and exists (
    select 1
    from public.reservations r
    where r.apartment_id = p_apartment_id
      and r.guest_id = auth.uid()
      and r.status = 'checked_out'
      and not exists (
        select 1 from public.apartment_reviews ar where ar.reservation_id = r.id
      )
  );
$$;

create or replace function public.guest_submit_apartment_review(
  p_reservation_id uuid,
  p_rating smallint,
  p_comment text
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_res public.reservations%rowtype;
  v_display_name text;
  v_review_id uuid;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if p_rating is null or p_rating < 1 or p_rating > 5 then
    raise exception 'Rating must be between 1 and 5';
  end if;
  if p_comment is null or char_length(trim(p_comment)) < 10 or char_length(trim(p_comment)) > 2000 then
    raise exception 'Review text must contain 10 to 2000 characters';
  end if;

  select * into v_res
  from public.reservations
  where id = p_reservation_id and guest_id = v_uid
  for update;

  if not found or v_res.status <> 'checked_out' then
    raise exception 'A completed stay is required to submit a review';
  end if;

  select coalesce(nullif(trim(display_name), ''), 'Гость')
    into v_display_name
  from public.profiles
  where id = v_uid;

  insert into public.apartment_reviews(
    apartment_id, reservation_id, guest_id, guest_display_name, rating, comment
  ) values (
    v_res.apartment_id, v_res.id, v_uid, coalesce(v_display_name, 'Гость'), p_rating, trim(p_comment)
  )
  returning id into v_review_id;

  insert into public.reservation_events(reservation_id, actor_id, event_type, message)
  values(v_res.id, v_uid, 'guest_review_submitted', 'Гость оставил отзыв о проживании');

  return v_review_id;
exception
  when unique_violation then
    raise exception 'A review has already been submitted for this reservation';
end;
$$;

revoke all on function public.guest_can_review_apartment(uuid) from public;
grant execute on function public.guest_can_review_apartment(uuid) to anon, authenticated;

revoke all on function public.guest_submit_apartment_review(uuid,smallint,text) from public;
grant execute on function public.guest_submit_apartment_review(uuid,smallint,text) to authenticated;

comment on table public.apartment_reviews is
  'One public review per checked-out reservation; guests cannot forge reviews through direct table writes.';
