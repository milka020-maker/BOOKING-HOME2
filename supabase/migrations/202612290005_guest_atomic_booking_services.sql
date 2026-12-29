-- BOOKING HOME PREMIUM — atomic guest booking + selected catalog services.
-- The existing booking and service RPCs run in the same PostgreSQL transaction.
-- If service validation/insertion fails, PostgreSQL rolls back the reservation too.

begin;

create or replace function public.guest_create_reservation_with_services(
  p_apartment_id uuid,
  p_check_in timestamptz,
  p_check_out timestamptz,
  p_guest_count integer,
  p_guest_note text default '',
  p_service_items jsonb default '[]'::jsonb
)
returns uuid
language plpgsql
security definer
set search_path = public
as $function$
declare
  v_reservation_id uuid;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;

  if p_service_items is null or jsonb_typeof(p_service_items) <> 'array' then
    raise exception 'Service list must be a JSON array';
  end if;

  -- Keep all existing date, 30-night, two-unpaid-booking, inventory,
  -- capacity and price validation in the canonical booking RPC.
  v_reservation_id := public.guest_create_reservation(
    p_apartment_id,
    p_check_in,
    p_check_out,
    p_guest_count,
    coalesce(p_guest_note, '')
  );

  -- Service RPC validates ownership/catalogue availability and calculates totals.
  -- It is called in this same transaction, so any failure rolls back the booking.
  if jsonb_array_length(p_service_items) > 0 then
    perform public.guest_select_reservation_services(
      v_reservation_id,
      p_service_items
    );
  end if;

  return v_reservation_id;
end;
$function$;

revoke all on function public.guest_create_reservation_with_services(
  uuid, timestamptz, timestamptz, integer, text, jsonb
) from public, anon;

grant execute on function public.guest_create_reservation_with_services(
  uuid, timestamptz, timestamptz, integer, text, jsonb
) to authenticated;

-- Prevent authenticated clients from bypassing the atomic booking + services entry point.
revoke execute on function public.guest_create_reservation(
  uuid, timestamptz, timestamptz, integer, text
) from public, anon, authenticated;

revoke execute on function public.guest_select_reservation_services(
  uuid, jsonb
) from public, anon, authenticated;

comment on function public.guest_create_reservation_with_services(
  uuid, timestamptz, timestamptz, integer, text, jsonb
) is
  'Creates a guest reservation and its selected catalog services atomically in one transaction.';

commit;
