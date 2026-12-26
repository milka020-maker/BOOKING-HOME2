# BOOKING HOME PREMIUM — Price agents specification

Updated: 2026-12-26
Branch: `foundation/booking-home-platform`

## Shopping price agent

Guest supplies a product wish list in the existing booking flow. After the reservation and product request are stored, the server-side `booking-home-price-agent` Edge Function:
1. validates the signed-in guest and that the reservation belongs to them and remains eligible;
2. creates a private agent run record with requested product names and quantities;
3. reads public product pages from the configured allowlisted sources (default Korzinka public catalog and OptoGo public Telegram channel);
4. matches product text to requested names and only extracts price values adjacent to explicit price labels/currency markers, rather than treating weights/IDs as prices;
5. stores source links, matching evidence snippets, confidence, estimated supplier subtotal and a guest-facing estimate with the agreed 30% uplift;
6. returns a result explicitly marked as an estimate and requiring owner confirmation.

The existing owner grocery quote RPC remains the authoritative final quote. The owner must confirm current stock and the final supplier subtotal before sending a binding quote. Guest projections do not expose supplier subtotal or margin. Partial matches do not become a full cart total; unavailable/missing prices are surfaced as partial estimates.

## Public source notes

- Korzinka's official catalog is publicly accessible at `https://www.korzinka.uz/ru/catalog/`. Its website states that prices and assortment can differ by region/store, and catalog promotions may be limited. The page currently indicates Tashkent region, so the agent must not label it as a confirmed Bukhara store price.
- OptoGo public product price posts are accessible via `https://t.me/s/OptoGo`. The channel describes the Bukhara hypermarket and includes product posts with a price/date/location text. It is public channel content, not a verified official partner API.
- No undocumented private endpoints, account bypass, or checkout automation is used. The source adapter only reads public HTML/JSON pages; provider changes, rate limits, geo-specific prices and anti-bot responses may cause partial results.

## Apartment market monitor

Owner can add a public competitor listing URL and source label in the Owner Cabinet → Market Monitoring. The function checks an allowlisted public listing host, extracts title/price evidence where available, stores a timestamped observation, and displays the source link and confidence.

The agent does not infer a nightly rate when the listing period is not explicit, does not silently normalize unlike apartment types, and does not change Booking Home rates. A meaningful market recommendation requires follow-up normalization of location, dates, guests, property type, cleaning fees, cancellation terms and price period. Owner remains responsible for confirming each observation and any rate change.

## Data/security boundary

- Agent runs, supplier prices and margin are server-side; direct anon/authenticated table access is revoked.
- Guest and owner results are returned through ownership-scoped RPC projections.
- Competitor source rows are owner-scoped by RLS; observations are owner-readable only.
- Edge Function requires a valid Supabase Auth session and service-side secrets. Never ship service-role keys to the iOS app.
- Public source extraction is not a substitute for a provider API or verified stock/order availability.

## Current verification / blockers

- Source files and Flutter client invocation are committed on the foundation branch.
- Migration 017 and the new Edge Function are source-only until PostgreSQL migration replay and Supabase runtime tests.
- CI was updated to Deno-check the new function; its result must be checked before marking this workstream validated.
- Public source parsing has not been runtime-tested against live provider pages from the Edge Function. Actual result completeness and rate limits remain unverified.
- No scheduled market polling job is configured yet. Owner can trigger a manual check from the monitor screen; recurring automated checks require a scheduled Edge Function/cron and deployment approval.
- No IPA/APK build, migration apply, Edge Function deploy, merge, or publication was run.

## Scheduled monitoring

- Added `.github/workflows/booking-home-market-monitor.yml` with a twice-daily scheduled run plus manual dispatch.
- It calls the secret-protected `scheduled-monitor` mode and records observations for all enabled owner listing sources (up to 100 per run).
- Required GitHub Actions secrets: `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, and `BOOKING_HOME_MARKET_MONITOR_SECRET`. The same monitor secret must be configured in Supabase Edge Function secrets.
- GitHub scheduled workflows execute from the repository default branch; because this work is isolated on `foundation/booking-home-platform`, the schedule will not become active until an authorized merge/promotion to the default branch. No merge or deployment was performed.
