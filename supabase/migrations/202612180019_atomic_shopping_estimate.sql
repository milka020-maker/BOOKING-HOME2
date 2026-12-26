-- Atomic product-price application to reservation totals.
-- Trusted Edge Function only; does not mark a reservation paid.
create or replace function public.apply_shopping_estimate_to_booking(
  p_reservation_id uuid,p_guest_id uuid,p_product_total bigint
) returns bigint language plpgsql security definer set search_path=public as $$
declare v_res public.reservations%rowtype; v_total bigint;
begin
  if auth.uid() is not null then raise exception 'Only trusted server may apply price-agent totals'; end if;
  if p_product_total is null or p_product_total<0 then raise exception 'Invalid product estimate'; end if;
  select * into v_res from public.reservations
    where id=p_reservation_id and guest_id=p_guest_id for update;
  if not found then raise exception 'Reservation not found'; end if;
  if v_res.payment_status in ('paid','refunded') or v_res.status in ('cancelled','declined','checked_out') then
    raise exception 'Reservation is no longer editable';
  end if;
  v_total:=v_res.accommodation_total+v_res.services_total+p_product_total;
  update public.reservations set product_total=p_product_total,total=v_total,updated_at=now()
    where id=v_res.id;
  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
    values(v_res.id,p_guest_id,'shopping_estimate_applied','Автоматическая оценка продуктов добавлена к итоговой сумме бронирования');
  return v_total;
end;
$$;
revoke all on function public.apply_shopping_estimate_to_booking(uuid,uuid,bigint) from public,anon,authenticated;
grant execute on function public.apply_shopping_estimate_to_booking(uuid,uuid,bigint) to service_role;
