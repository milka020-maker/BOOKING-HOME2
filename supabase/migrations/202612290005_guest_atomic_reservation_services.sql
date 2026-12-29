-- BOOKING HOME PREMIUM: atomically create a guest reservation and its selected catalog services.
-- If service validation or insertion fails, PostgreSQL rolls back the reservation as well.
-- This wrapper preserves the existing reservation and service RPC validations.
create or replace function public.guest_create_reservation_with_services(
  p_apartment_id uuid,
  p_check_in timestamptz,
  p_check_out timestamptz,
  p_guest_count integer,
  p_guest_note text default '',
  p_items jsonb default '[]'::jsonb
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_reservation_id uuid;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  if p_items is null or jsonb_typeof(p_items) <> 'array' then
    raise exception 'Service list must be an array';
  end if;

  v_reservation_id := public.guest_create_reservation(
    p_apartment_id,
    p_check_in,
    p_check_out,
    p_guest_count,
    coalesce(p_guest_note, '')
  );

  perform public.guest_select_reservation_services(
    v_reservation_id,
    p_items
  );

  return v_reservation_id;
end;
$$;

revoke all on function public.guest_create_reservation_with_services(uuid,timestamptz,timestamptz,integer,text,jsonb)
  from public, anon;
grant execute on function public.guest_create_reservation_with_services(uuid,timestamptz,timestamptz,integer,text,jsonb)
  to authenticated;
