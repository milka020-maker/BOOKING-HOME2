# Integration inventory and provider decisions

## Supabase

**Selected backend platform.** Existing migrations already target Supabase/PostgreSQL. Use Auth, Postgres, RLS, Storage, Realtime and Edge Functions as one platform. Flutter uses the official `supabase_flutter` client; the Compose TV app uses a typed HTTP/RPC adapter and the same JWT/RLS contract. Never ship a service-role key in either app.

Official references:
- https://supabase.com/docs/guides/getting-started/quickstarts/flutter
- https://supabase.com/docs/reference/dart/introduction
- https://supabase.com/docs/guides/auth/architecture

The currently inspected app has not initialized Supabase and the README explicitly says the live backend is not connected.

## Payments: Payme and Click

- **Payme:** official API documentation supports hosted checkout URL/token flows and server-to-server callbacks. Merchant credentials and signature verification stay server-side. Payment success must be established from a verified callback/status query, not the app's return screen.
  - https://docs.payme.uz/ru/getting-started/get-started/
  - https://docs.payme.uz/ru/api/create-order/
  - https://docs.payme.uz/api/callbacks/
- **Click:** official vendor integration repository/documentation entry point is available; a merchant account and current Shop API credentials are still required.
  - https://github.com/click-llc/click-integration-php
  - https://docs.click.uz
- Implement a provider-neutral PaymentGateway port and separate server adapters. Do not collect card details directly in BOOKING HOME unless a separately approved PCI-compliant design requires it.

## Products: Opto Go

The project requirement names Opto Go as the preferred product/price source and requires a 30% markup. During this research, no authoritative public developer API documentation or partner endpoint was verified. Therefore:
- Do not claim a working Opto Go API.
- Do not scrape behind login or bypass access controls.
- Keep a provider adapter contract and mark live sourcing blocked until Opto Go supplies official API/partner access and terms.
- The server computes the 30% markup and sends guests only the customer-facing quote total. The owner view may show procurement/base cost and margin only if the existing product rules permit it.
- Any manual/fallback catalog must show source and last-checked time; stale/unavailable stock must never be represented as confirmed.

## Weather: Yandex Weather preferred

Yandex Weather provides a forecast API using coordinates and an API key in the `X-Yandex-Weather-Key` header. Access depends on a selected plan/key. Keep the key server-side and cache forecast responses; do not call it directly from clients.
- https://yandex.com/dev/weather/doc/ru/concepts/api
- https://yandex.ru/dev/weather/doc/en/concepts/forecast-rest

The current TV source calls Open-Meteo directly. This can remain a fallback only if the user accepts it; Yandex remains the preferred provider from the product requirements. No Yandex key or plan was found in the inspected repository.

## Competitor price monitoring

No provider endpoint or approved scraping permission is established. Build source adapters with provenance fields (source URL, observed_at, date range, guest count, currency, price basis). Only collect publicly accessible data in compliance with each source's terms and robots rules. Never infer or fabricate missing prices. Owner recommendations never change apartment rates automatically.

## Email reports

Use a server-side email provider/SMTP adapter. The app should submit a report request; Edge Function sends it, records provider message ID/status and retries transient failures. Target for Booking Home: **amiran.khalilov@yandex.com**. Keep AMICON report delivery separate.

The Flutter demo currently has a hard-coded legacy address and its integration status says “EMAIL COMPOSER ONLY”; this must be replaced before the feature can be considered connected.

## Push notifications

Use FCM for Android and APNs through the approved push provider for iOS. Store device tokens per user/device, support token rotation, role-based recipient checks and delivery receipts. Keep in-app Realtime events even if push delivery fails.

## Maps and location

Maps/geocoding are not currently part of the agreed minimum guest flow unless the approved mockup requires them. If enabled, isolate map/geocoding in an adapter and protect API keys. Do not make a map provider a hard dependency for booking.


## Yandex Weather adapter implementation note (2026-12-26)

- Added supabase/functions/yandex-weather/index.ts, which keeps YANDEX_WEATHER_API_KEY server-side and normalizes current conditions plus up to seven forecast days for Flutter.
- The main Bukhara weather chip and the Weather screen prefer this function when Supabase is configured. Open-Meteo remains the fallback when the function/key is unavailable or the app is offline.
- The key has not been supplied and the function has not been deployed. Do not mark Yandex weather as live until the provider key, function deployment and runtime response are verified.


## Product supplier integration note (2026-12-26)

- The guest/owner quote workflow is now represented in migration 016. The server fixes markup at 30%, stores supplier subtotal privately, and exposes only the final amount to guests.
- The current owner interface accepts a supplier subtotal manually. No Opto Go connector, stock lookup, or automated internet product-price sourcing is live.
- Do not describe product availability or supplier pricing as automated until official Opto Go partner API access and a permitted fallback source are supplied and tested.


## Automatic diagnostic email delivery (2026-12-26)

- The app now has a separate default-off automatic-email consent setting. If enabled, an authenticated app session attempts delivery at startup/sign-in, at most once every 24 hours.
- The destination is fixed to amiran.khalilov@yandex.com. The server function uses Resend and keeps the provider key server-side.
- Required server configuration remains: RESEND_API_KEY and a verified BOOKING_HOME_REPORT_FROM sender; the Edge Function must be deployed to the dedicated Booking Home Supabase project.
- No real email delivery has been tested. Do not mark this integration live until credentials are configured, deployment is authorized, and a report is received at the destination.
