# Supabase deployment for Booking Home

The repository now contains an automated, manually triggered deployment workflow:
`.github/workflows/deploy-supabase.yml`.

## One-time Supabase project setup

Create a Supabase project for Booking Home and keep its project reference, database password, API URL and keys private. Do not paste service-role or payment secrets into source files or chat.

Add these GitHub Actions repository secrets:

### Required for backend deployment
- `SUPABASE_ACCESS_TOKEN` — Supabase personal access token used by the CLI.
- `SUPABASE_PROJECT_REF` — project reference.
- `SUPABASE_DB_PASSWORD` — database password.
- `SUPABASE_DB_URL` — PostgreSQL connection string for the project.
- `SUPABASE_URL` — project API URL.
- `SUPABASE_SERVICE_ROLE_KEY` — service-role key; server-side only.
- `MARKET_AGENT_CRON_SECRET` — long random secret for scheduled agent calls.

### Required for live mobile app builds
- `SUPABASE_ANON_KEY` — public anon key. It is passed to the Flutter apps as a build-time define; RLS remains the security boundary.

### Optional integrations
- `YANDEX_WEATHER_API_KEY` — primary weather source. If absent or unavailable, the app falls back to Open-Meteo.
- `MET_WEATHER_USER_AGENT` — only for the legacy MET Norway Edge Function; it is not the active client weather path.
- `BOOKING_API_TOKEN` and `BOOKING_AFFILIATE_ID` — only after Booking.com Managed Affiliate Partner approval.
- `BOOKING_API_ENV` — set to `sandbox` for sandbox access; omit for production.
- `PAYME_MERCHANT_ID` and `PAYME_SECRET_KEY` — after Payme merchant onboarding.
- `PAYME_CHECKOUT_ENDPOINT`, `PAYME_CALLBACK_URL`, `PAYME_RESPONSE_URL`, `PAYME_REVERSE_ENDPOINT` — optional Payme overrides.
- `RESEND_API_KEY`, `BOOKING_HOME_REPORTS_TO`, `BOOKING_HOME_REPORTS_FROM` — required for automatic diagnostic report email delivery.

## Deploy

Apply every SQL migration in timestamp order through `202612190004_guest_categories.sql` before enabling the updated Guest and Owner apps. This includes the unified customer-facing order quote, private diagnostic report journal the 15-minute payment deadline and admin-assigned Regular/VIP guest classification. This includes the OptoGo quote workflow, private procurement records, Booking Home support requests, guest quote approval, the Wishes (driver/guide) request and quote workflow, guest controls for including or removing accepted extras from the booking total, and verified per-apartment guest reviews with automatic star averages.

OptoGo pricing is currently an operator-verified workflow, not a live API integration. The owner/admin checks each requested product in the OptoGo catalog, marks whether it has a catalog entry and listed price, and enters its unit price. Stock checks are not required. The database applies the 30% markup to matched items only. The guest sees item match indicators and one final amount, never individual prices or procurement totals. Do not claim live catalog sync until authorized OptoGo API access is implemented.

After the first administrator is promoted, configure the Booking Home phone, WhatsApp and Telegram links in **Admin → Контакты и запросы**. Leave unavailable contact channels blank. Guest support must never display an apartment owner's personal phone number.

1. Open GitHub Actions in the Booking-Home repository.
2. Select **Deploy Booking Home backend**.
3. Run workflow on the feature branch after reviewing its migrations.
4. The workflow links the project, applies all migrations, sets server secrets, deploys the Edge Functions and installs the daily market-agent schedule.

The deployment workflow is intentionally manual. It must not deploy to a production project on every feature-branch push.

## What the deployment performs

- Applies migrations in timestamp order, including the Market Agent, owner calendar/rates, admin moderation and payment ledger.
- Deploys `market-agent`, `market-monitor`, `met-weather` (legacy), `yandex-weather`, `payme-checkout`, `payme-callback`, `payme-refund` and `send-diagnostic-report`.
- Configures JWT verification per `supabase/config.toml`.
- Creates the two Vault secrets needed by pg_cron, schedules the daily market-agent run at 01:00 UTC (06:00 Uzbekistan time), and runs unpaid-reservation expiry checks every minute.

Vault secret creation is idempotent. To rotate an existing Vault secret, remove the matching entry from `vault.secrets` and rerun the deployment workflow.

## First administrator

The first admin account must be promoted once by a trusted operator through the Supabase SQL editor/service role. After that, the in-app admin panel can approve guest accounts as owners and moderate listings. The app never lets a user assign themselves the admin role.

## External partner credentials

The backend and mobile code can be deployed without Booking.com or Payme credentials, but those integrations remain dormant until the relevant partner/merchant onboarding is approved and secrets are supplied. Yandex Weather is the primary weather source when its server-side key is configured; Open-Meteo is the no-key fallback. The legacy MET Norway function remains available but is not used by the active client flow. No production credentials are committed to Git.

## Diagnostic report email delivery

Deploy `supabase/functions/send-diagnostic-report` after applying
`supabase/migrations/202612190002_diagnostic_reports.sql`.

Configure these Edge Function secrets in the dedicated Booking Home Supabase project:

- `RESEND_API_KEY` — Resend API key for the verified sender domain.
- `BOOKING_HOME_REPORTS_TO` — destination mailbox for Booking Home diagnostic reports.
- `BOOKING_HOME_REPORTS_FROM` — verified sender address, for example `Booking Home Reports <reports@your-verified-domain>`.

The endpoint requires an authenticated Booking Home account, stores a private delivery record,
limits each account to five reports per 15 minutes, sanitizes contact details and tokens, and
returns the provider delivery status. Do not put these secrets in the Flutter app or GitHub client build variables.

