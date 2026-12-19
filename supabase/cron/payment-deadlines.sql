-- Run every minute; the database function is security-definer and executable only by service_role/DB owner.
create extension if not exists pg_cron;
select cron.unschedule('booking-home-payment-deadlines')
where exists (select 1 from cron.job where jobname='booking-home-payment-deadlines');
select cron.schedule(
  'booking-home-payment-deadlines',
  '* * * * *',
  'select public.expire_unpaid_reservations();'
);
