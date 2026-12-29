-- BOOKING HOME PREMIUM: reduce public availability-calendar information leakage.
-- Preserve anonymous calendar access, but return merged blackout ranges only.
-- No reservation IDs, guest IDs, payment state, or per-reservation interval counts are exposed.
begin;

create or replace function public.guest_list_apartment_unavailable_periods(
  p_apartment_id uuid,
  p_from date,
  p_to date
)
returns table(check_in date, check_out date)
language plpgsql
stable
security definer
set search_path = pg_catalog, public
as $$
begin
  if p_apartment_id is null or p_from is null or p_to is null then
    raise exception 'Apartment and date range are required';
  end if;

  if p_to < p_from then
    raise exception 'Invalid availability date range';
  end if;

  -- The public endpoint is intentionally bounded to prevent unbounded scans/enumeration.
  if p_to - p_from > 366 then
    raise exception 'Availability range cannot exceed 366 days';
  end if;

  if not exists (
    select 1
    from public.apartments a
    where a.id = p_apartment_id
      and a.active = true
  ) then
    return;
  end if;

  return query
  with raw_ranges as (
    select
      (r.check_in at time zone 'Asia/Tashkent')::date as starts_on,
      (r.check_out at time zone 'Asia/Tashkent')::date as ends_on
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

    union all

    select d.start_date, d.end_date
    from public.apartment_blocked_dates d
    where d.apartment_id = p_apartment_id
      and d.start_date <= p_to
      and d.end_date > p_from
  ),
  normalized as (
    select daterange(
      greatest(starts_on, p_from),
      least(ends_on, p_to + 1),
      '[)'
    ) as period
    from raw_ranges
    where starts_on < ends_on
  ),
  merged as (
    select unnest(range_agg(period)) as period
    from normalized
  )
  select lower(period), upper(period)
  from merged
  order by lower(period);
end;
$$;

revoke all on function public.guest_list_apartment_unavailable_periods(uuid,date,date)
  from public;
grant execute on function public.guest_list_apartment_unavailable_periods(uuid,date,date)
  to anon, authenticated;

comment on function public.guest_list_apartment_unavailable_periods(uuid,date,date) is
  'Public calendar projection: returns merged occupied/blocked date ranges only; hides per-reservation boundaries and all guest/payment identifiers. Requests are limited to 366 days.';

commit;
