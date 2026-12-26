-- BOOKING HOME PREMIUM: safe owner-controlled apartment photo ordering.
-- Source migration only; validate on an isolated database before applying remotely.

create or replace function public.owner_reorder_apartment_photos(
  p_apartment_id uuid,p_photo_ids uuid[]
) returns integer language plpgsql security definer set search_path=public as $$
declare v_uid uuid:=auth.uid(); v_count integer; v_expected integer;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  if not exists(select 1 from public.profiles p where p.id=v_uid and p.role in ('owner','admin')) then
    raise exception 'Owner role required';
  end if;
  if not exists(select 1 from public.apartments a where a.id=p_apartment_id and a.owner_id=v_uid) then
    raise exception 'Apartment not found or access denied';
  end if;
  if p_photo_ids is null or cardinality(p_photo_ids)>100 then
    raise exception 'Photo order must contain at most 100 IDs';
  end if;
  if cardinality(p_photo_ids)<>(select count(distinct photo_id) from unnest(p_photo_ids) as u(photo_id)) then
    raise exception 'Photo order contains duplicate IDs';
  end if;
  select count(*) into v_expected from public.apartment_photos p where p.apartment_id=p_apartment_id;
  if cardinality(p_photo_ids)<>v_expected then
    raise exception 'Photo order must include every photo exactly once';
  end if;
  if exists(select 1 from unnest(p_photo_ids) x
    where not exists(select 1 from public.apartment_photos p where p.id=u.photo_id and p.apartment_id=p_apartment_id) from unnest(p_photo_ids) as u(photo_id)) then
    raise exception 'Photo ownership check failed';
  end if;
  update public.apartment_photos p set sort_order=ordered.position-1
  from unnest(p_photo_ids) with ordinality as ordered(photo_id,position)
  where p.id=ordered.photo_id and p.apartment_id=p_apartment_id;
  get diagnostics v_count=row_count;
  return v_count;
end; $$;
revoke all on function public.owner_reorder_apartment_photos(uuid,uuid[]) from public;
grant execute on function public.owner_reorder_apartment_photos(uuid,uuid[]) to authenticated;
