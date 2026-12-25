-- Public, privacy-safe availability projection for the guest booking calendar.
create or replace function public.guest_list_apartment_unavailable_periods(
  p_apartment_id uuid,
  p_from date,
  p_to date
)
returns table(check_in date, check_out date)
language sql
stable
security definer
set search_path = public
as $$
  select (r.check_in at time zone 'Asia/Tashkent')::date,
         (r.check_out at time zone 'Asia/Tashkent')::date
  from public.reservations r
  where r.apartment_id = p_apartment_id
    and r.status in ('requested','confirmed','preparing','ready_for_arrival','checked_in')
    and r.check_in < ((p_to + 1)::timestamp at time zone 'Asia/Tashkent')
    and r.check_out > (p_from::timestamp at time zone 'Asia/Tashkent')
    and (
      r.status <> 'requested'
      or r.payment_deadline_at is null
      or r.payment_deadline_at > now()
    )
  order by r.check_in;
$$;

revoke all on function public.guest_list_apartment_unavailable_periods(uuid,date,date) from public;
grant execute on function public.guest_list_apartment_unavailable_periods(uuid,date,date) to anon, authenticated;

comment on function public.guest_list_apartment_unavailable_periods(uuid,date,date) is
  'Returns occupied date ranges only; guest names, prices and reservation identifiers are never exposed.';
