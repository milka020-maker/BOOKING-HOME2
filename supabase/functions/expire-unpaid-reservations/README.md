# Unpaid reservation expiry

This trusted server function invokes `public.expire_unpaid_reservations()`, which cancels requested or owner-confirmed reservations whose `demo_unpaid` payment status has passed the database-generated 15-minute deadline.

## Required Edge Function secret

- `BOOKING_HOME_EXPIRY_SECRET` — a long random secret used only by the scheduler. Never expose it to the Flutter client.

The Supabase Edge Function runtime must also provide `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY`. The service-role key is used only inside the server function and must never be placed in app configuration.

## Scheduling

After the migration and function are deployed with explicit owner authorization, configure Supabase Cron (or another trusted scheduler) to POST to this function every minute and send the `x-booking-home-expiry-secret` header. The endpoint is not active until deployment and scheduling are completed.

## Safety

- The database RPC is revoked from `anon` and `authenticated`; only `service_role` can execute it.
- The Edge Function validates the scheduler secret.
- The function returns the number of rows expired and does not pretend to process a payment.
- This implementation handles `demo_unpaid` requests. Real payment states and verified provider callbacks must be integrated before live payments are enabled.
