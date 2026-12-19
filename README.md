# Booking Home
Private Apartments in Uzbekistan.

Two separate Flutter apps (Guest and Owner) share one Supabase/PostgreSQL backend. The interface keeps the Booking Home dark-glass visual system and adapts to phones, tablets and Android TV.

## Approved visual reference
The original four-screen render from the 18 December 2026 email and all later user-approved exclusions are recorded in `docs/design/approved-render-reference.md`. This document is the visual review baseline; its presence does not mean the current UI has passed pixel-by-pixel comparison.

## Backend architecture
- Supabase Auth creates a guest profile automatically. Owner/admin roles are assigned only by a trusted operator.
- PostgreSQL stores profiles, apartments, service catalog, reservations, selected add-ons, reservation events, private messages, payment ledger and market price observations.
- Row Level Security scopes private records to their owner/guest participants.
- Booking creation and status transitions use server-side RPCs. A PostgreSQL exclusion constraint prevents overlapping live reservations.
- Payment storage contains provider references and statuses only. Never store card numbers, CVV, PINs or bank credentials.
- The mobile app uses Yandex Weather as the primary source for current conditions and a 7-day forecast in Bukhara, Samarkand and Tashkent when `YANDEX_WEATHER_API_KEY` is configured. Open-Meteo is the automatic fallback; the weather section displays the active provider and last refresh time.
- Competitor prices are recorded only when a public source exposes a verifiable structured price. A blocked/opaque page is reported as unavailable, never estimated.

## Supabase setup (required before live mode)
1. Create a dedicated Supabase project for Booking Home.
2. In SQL Editor, apply migrations in order:
   - `supabase/migrations/202612170001_booking_home_shared_backend.sql`
   - `supabase/migrations/202612170002_market_price_observations.sql`
   - `supabase/migrations/202612170003_booking_security_messaging_payments.sql`
   - Apply every subsequent migration in timestamp order through `supabase/migrations/202612190003_payment_deadline_15m.sql`, including the unified final-order quote, private diagnostic delivery journal and 15-minute payment deadline.
3. Deploy Edge Functions:
   - `supabase/functions/market-agent`
   - `supabase/functions/market-monitor`
   - `supabase/functions/payme-checkout`, `payme-callback` and `payme-refund` (after Payme merchant onboarding)
   - `supabase/functions/send-diagnostic-report` (after configuring the Resend secrets documented below)
4. Set Edge Function secrets required by the deployed server functions, including `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, and the Resend report-delivery secrets `RESEND_API_KEY`, `BOOKING_HOME_REPORTS_TO`, and `BOOKING_HOME_REPORTS_FROM`. Never put service-role, Resend, or payment secrets in the app or GitHub client build variables.
5. Add GitHub Actions repository secrets `SUPABASE_URL` and `SUPABASE_ANON_KEY`. The anon key is public client configuration; RLS is the security boundary.
6. Promote approved host accounts to role `owner` using a trusted admin process. Never allow client-side role selection.
7. Configure Auth email templates, SMTP, allowed redirect URLs, password policy and rate limits.
8. Complete security review, backup/restore test and real-device QA before production.

The mobile client uses the public Supabase REST/Auth endpoints. It includes sign-up/sign-in/session refresh, profile lookup, public listing retrieval, booking RPC, status RPC and reservation messaging. The UI remains in staged integration until the project URL/anon key are configured and the corresponding screens are wired to live records.

## Required provider onboarding
- Yandex Weather (server-side API key; Open-Meteo fallback when unavailable).
- Uzbekistan payment provider merchant account and webhook credentials (select provider after legal entity/KYC onboarding).
- Email/SMTP provider for confirmations and recovery.
- Push notification credentials.
- Any required guest registration / E-mehmon process must be confirmed with the competent authority and integrated only through an authorized route.

## Typography and assets
The app bundles the Manrope variable font for Cyrillic and Latin text. The SIL Open Font License is included at `assets/fonts/OFL-Manrope.txt`.

## Legal drafts
Working Russian drafts are in `docs/legal/`: terms, privacy, cancellation/refunds and owner agreement. They contain placeholders and are NOT ready for publication or signature. Fill operator details, fees, tax/commission model, data-retention and complaint contacts, then obtain Uzbekistan legal review.

## Build
GitHub Actions builds separate Guest and Owner Android APKs for ARM32 (`armeabi-v7a`) for the current Android TV Box target and stores them as workflow artifacts. GitHub Release publishing is a separate manual opt-in (`publish_release=true`); normal builds do not publish releases. iOS builds are a manual opt-in and unsigned; they are stored as workflow artifacts and still require a valid signing/distribution route for installation on iPhone. iOS builds are a manual opt-in and unsigned; they still require a valid signing and distribution route for installation on iPhone.

Do not describe a build as a live booking service until the Supabase project, secrets, migrations, Edge Functions, payment provider, legal texts and real-world booking tests are completed.


Guest accounts support admin-assigned Regular/VIP classification; the category is snapshotted on reservations and shown to owners. Guests cannot self-promote.
