-- Store a guest's free-form "Мои пожелания" separately from optional paid services.
create table if not exists public.reservation_guest_wishes (
  id uuid primary key default gen_random_uuid(),
  reservation_id uuid not null references public.reservations(id) on delete cascade,
  apartment_id uuid not null references public.apartments(id) on delete cascade,
  guest_id uuid not null references public.profiles(id) on delete cascade,
  owner_id uuid not null references public.profiles(id) on delete cascade,
  message text not null check (length(btrim(message)) between 1 and 2000),
  created_at timestamptz not null default now()
);
create index if not exists reservation_guest_wishes_owner_idx
  on public.reservation_guest_wishes(owner_id, created_at desc);
alter table public.reservation_guest_wishes enable row level security;
drop policy if exists "participants read free-form guest wishes" on public.reservation_guest_wishes;
create policy "participants read free-form guest wishes" on public.reservation_guest_wishes
for select to authenticated
using (guest_id = auth.uid() or owner_id = auth.uid() or public.is_current_user_admin());
revoke all on public.reservation_guest_wishes from anon, authenticated;

create or replace function public.guest_create_general_wish(p_reservation_id uuid, p_message text)
returns uuid language plpgsql security definer set search_path=public
as $$
declare
  v_uid uuid := auth.uid();
  v_res public.reservations%rowtype;
  v_owner uuid;
  v_id uuid;
  v_message text := btrim(coalesce(p_message, ''));
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if length(v_message) < 1 or length(v_message) > 2000 then
    raise exception 'Пожелание должно содержать от 1 до 2000 символов';
  end if;
  select * into v_res from public.reservations
    where id = p_reservation_id for update;
  if not found or v_res.guest_id <> v_uid
     or v_res.status not in ('requested','confirmed')
     or coalesce(v_res.payment_status,'pending') = 'paid' then
    raise exception 'Бронирование закрыто для изменения пожеланий';
  end if;
  select owner_id into v_owner from public.apartments where id = v_res.apartment_id;
  insert into public.reservation_guest_wishes(reservation_id,apartment_id,guest_id,owner_id,message)
  values(p_reservation_id,v_res.apartment_id,v_uid,v_owner,v_message)
  returning id into v_id;
  perform public.enqueue_owner_notification(
    v_owner,p_reservation_id,
    'guest_note:' || v_id::text,
    'Новое пожелание гостя',
    'Гость добавил свободное пожелание к бронированию.',
    now(),
    jsonb_build_object('type','guest_general_wish','reservation_id',p_reservation_id,'wish_id',v_id)
  );
  return v_id;
end;
$$;
revoke all on function public.guest_create_general_wish(uuid,text) from public;
grant execute on function public.guest_create_general_wish(uuid,text) to authenticated;

create or replace function public.owner_list_general_wishes()
returns table(
  id uuid, reservation_id uuid, message text, created_at timestamptz,
  apartment_title text, check_in timestamptz, check_out timestamptz,
  guest_count integer
)
language plpgsql stable security definer set search_path=public
as $$
begin
  return query
  select w.id,w.reservation_id,w.message,w.created_at,a.title,r.check_in,r.check_out,r.guest_count
  from public.reservation_guest_wishes w
  join public.apartments a on a.id=w.apartment_id
  join public.reservations r on r.id=w.reservation_id
  where w.owner_id=auth.uid() or public.is_current_user_admin()
  order by w.created_at desc
  limit 100;
end;
$$;
revoke all on function public.owner_list_general_wishes() from public;
grant execute on function public.owner_list_general_wishes() to authenticated;
