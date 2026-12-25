# Booking Home diagnostic email function

This function sends a diagnostic report to the fixed Booking Home destination:
`amiran.khalilov@yandex.com`.

## Required Supabase Edge Function secrets

Set these in the Supabase project before deploying the function:

- `RESEND_API_KEY` — server-side Resend API key. Never put this value in the Flutter app or GitHub source.
- `BOOKING_HOME_REPORT_FROM` — sender address on a domain verified in Resend.

The Supabase Edge Function runtime supplies `SUPABASE_URL` and `SUPABASE_ANON_KEY`. The function validates the caller's Supabase access token and requires an explicit `consent: true` payload. It rejects unauthenticated calls, missing consent, malformed reports and reports over 100 KB.

## Deployment

Deploy only after the owner explicitly authorizes backend deployment. This repository change does not deploy the function or create/configure any secrets.

## App behavior

- If the function returns `sent: true`, the app records that the provider accepted the email request.
- If the function is not deployed/configured, the app displays the actual error; it does not claim the email was sent.
- If no authenticated backend session exists, the iOS share sheet is a manual fallback and the app explicitly tells the user that manual sending is required.
