-- BOOKING HOME PREMIUM: automatically expire unpaid reservation requests every five minutes.
create extension if not exists pg_cron with schema pg_catalog;

select cron.schedule(
  'booking-home-expire-unpaid-reservations',
  '*/5 * * * *',
  'select public.expire_unpaid_reservations();'
);
