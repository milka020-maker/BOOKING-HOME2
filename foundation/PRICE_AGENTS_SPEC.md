# BOOKING HOME PREMIUM — Price agents specification

Updated: 2026-12-26
Branch: `foundation/booking-home-platform`

## Shopping price agent

Guest adds product names and quantities to the reservation. After saving the reservation and product request, the server-side `booking-home-price-agent` Edge Function:
1. validates the signed-in guest and reservation ownership/eligibility;
2. reads public product pages from allowlisted sources (Korzinka public catalog and OptoGo public Telegram channel);
3. searches public Google/Bing result pages for approximate market pricing when no price match is found in the supplier sources;
4. stores source URLs, evidence snippets and confidence internally and calculates a guest-facing product estimate with the agreed 30% uplift;
5. labels public catalog prices as estimates and general web-search fallback prices as low-confidence approximations. It does not claim verified local stock, exact Bukhara store price or supplier availability.

**No owner quote or price-approval step exists in the guest flow.** The guest sees the calculated estimate, selects the final basket and pays the full reservation total. Owner-facing reservation/product/agent details are gated to reservations whose payment status is `paid`. After payment the owner sees the purchased products and selected services and fulfills them. Owner is not asked to send a quote to the guest.

Missing source price does not by itself block the basket if public market search finds a plausible price. If no reliable price can be extracted even from fallback search, the item remains unpriced and the total must not be represented as complete. Exact stock and final retail price are not guaranteed by public search snippets.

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


## 2026-12-26 final guest/owner flow clarification
- Guest selects apartment, dates, guest count, optional services and product basket. The price agent searches supplier/public sources and falls back to approximate public market pricing when exact pricing is unavailable; estimate status/confidence must be explicit and no stock/availability guarantee may be invented.
- Agent computes the final guest-facing total including the agreed 30% product uplift and selected services. Owner is not a pre-booking pricing approver and must not send a quote to the guest.
- Owner must receive a booking/fulfillment notification only after the reservation is fully confirmed and the full payment is verified. Owner then sees the reservation and all selected/paid extras and fulfills them.
- IMPLEMENTATION GAP: current source still contains legacy owner price-offer / guest accept-reject negotiation widgets and demo/local booking flow. These are not compliant with the final flow and must be removed/reworked in a subsequent code pass. The current owner grocery UI filters agent runs and grocery orders by paid reservation status, but this alone does not establish an end-to-end paid booking or notification. Payment callbacks, total calculation, reservation confirmation and owner notification remain unimplemented/runtime-unverified.


## Client-side legacy negotiation removal (source-only)
- Latest Flutter client no longer renders owner price offers, guest accept/reject of offers, or guest controls to include a quoted product order before payment.
- Owner dashboard and reservation queue now display only records whose payment_status is paid; owner-side reservation approve/decline, service-price approval and owner quote controls were removed from that queue.
- Backend migration/RPC artifacts for legacy offer/approval are not yet removed or rewritten. Server-side paid-only notification and owner access must be enforced in a reviewed backend migration/RPC, not trusted to Flutter filtering. Full payment and atomic confirmation are still missing.
