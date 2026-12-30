-- BOOKING HOME PREMIUM — preserve owner role guard and validate public calendar ranges.
-- This migration tightens access/inputs without changing production data or payment behavior.

begin;

create or replace function public.owner_list_grocery_orders()
returns table(
  id uuid,
  reservation_id uuid,
  guest_id uuid,
  items jsonb,
  supplier_subtotal bigint,
  markup_percent numeric,
  customer_quote_total bigint,
  quote_status text,
  status text,
  deadline timestamptz,
  created_at timestamptz,
  fulfillment_status text
)
language sql
stable
security definer
set search_path = public
as $function$
  select g.id,g.reservation_id,g.guest_id,g.items,g.supplier_subtotal,
         g.markup_percent,g.customer_quote_total,g.quote_status,g.status,
         g.deadline,g.created_at,g.fulfillment_status
  from public.reservation_grocery_orders g
  join public.reservations r on r.id=g.reservation_id
  join public.apartments a on a.id=r.apartment_id
  where a.owner_id=auth.uid()
    and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role in ('owner','admin'))
    and r.payment_status='paid'
    and r.status in ('confirmed','preparing','ready_for_arrival','checked_in','checked_out')
  order by g.created_at desc;
$function$;

revoke all on function public.owner_list_grocery_orders() from public, anon;
grant execute on function public.owner_list_grocery_orders() to authenticated;

create or replace function public.guest_list_apartment_unavailable_periods(
  p_apartment_id uuid,
  p_from date,
  p_to date
)
returns table(check_in date, check_out date)
language plpgsql
stable
security definer
set search_path = public
as $function$
begin
  if p_apartment_id is null or p_from is null or p_to is null or p_to < p_from then
    raise exception 'Invalid apartment or calendar date range';
  end if;

  return query
  select (r.check_in at time zone 'Asia/Tashkent')::date,
         (r.check_out at time zone 'Asia/Tashkent')::date
  from public.reservations r
  where r.apartment_id=p_apartment_id
    and r.status in ('requested','confirmed','preparing','ready_for_arrival','checked_in')
    and r.check_in < ((p_to+1)::timestamp at time zone 'Asia/Tashkent')
    and r.check_out > (p_from::timestamp at time zone 'Asia/Tashkent')
    and (r.status<>'requested' or r.payment_deadline_at is null or r.payment_deadline_at>now())
  union all
  select d.start_date,d.end_date
  from public.apartment_blocked_dates d
  where d.apartment_id=p_apartment_id
    and d.start_date<=p_to and d.end_date>p_from
  order by 1;
end;
$function$;

revoke all on function public.guest_list_apartment_unavailable_periods(uuid,date,date) from public;
grant execute on function public.guest_list_apartment_unavailable_periods(uuid,date,date) to anon, authenticated;

comment on function public.owner_list_grocery_orders() is
  'Owner-scoped paid booking grocery orders; requires owner/admin role and apartment ownership.';
comment on function public.guest_list_apartment_unavailable_periods(uuid,date,date) is
  'Returns blocked date ranges for an apartment; rejects null or reversed date windows.';

commit;
