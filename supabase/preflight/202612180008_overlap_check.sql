-- Manual preflight for migration 202612180008.
-- Run against a disposable copy or read-only inspection session BEFORE applying
-- the reservations_no_active_date_overlap exclusion constraint.
-- Any returned row pair must be reviewed and resolved by an authorized operator.
-- This script is diagnostic only and does not modify data.

select
  a.id as apartment_id,
  a.title as apartment_title,
  r1.id as reservation_id_1,
  r1.status as status_1,
  r1.check_in as check_in_1,
  r1.check_out as check_out_1,
  r2.id as reservation_id_2,
  r2.status as status_2,
  r2.check_in as check_in_2,
  r2.check_out as check_out_2
from public.reservations r1
join public.reservations r2
  on r1.apartment_id = r2.apartment_id
 and r1.id < r2.id
 and tstzrange(r1.check_in, r1.check_out, '[)') &&
     tstzrange(r2.check_in, r2.check_out, '[)')
join public.apartments a on a.id = r1.apartment_id
where r1.status not in ('cancelled', 'declined')
  and r2.status not in ('cancelled', 'declined')
order by a.title, r1.check_in, r2.check_in;
