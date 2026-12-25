# BOOKING HOME — execution workstreams

Updated: 2026-12-25
Branch: `foundation/booking-home-platform`

This is an execution ledger, not a claim that the work is complete. Each checkbox may be marked complete only after source inspection plus the required tests/evidence. The approved eight-screen photo mockup is the immutable UI reference.

## Workstream A — visual system and app shell
- [ ] Extract shared design tokens: colors, typography, spacing, radii, panel opacity, shadows and focus states.
- [x] Bundle the approved Plus Jakarta Sans, Manrope and Inter variable font files with their OFL notices; do not rely on first-launch network font downloads.
- [ ] Add persisted appearance preference with exactly: Dark, Light, As on device.
- [ ] Apply the selected theme to every screen and platform.
- [ ] Rebuild welcome/home composition against the master image; preserve original Bukhara background and welcome image; logo deliberately deferred.
- [ ] Replace single-file navigation with named routes and role-aware navigation.
- [ ] Ensure iPhone/iPad responsive layout and iOS navigation behavior.
- Evidence: widget tests at iPhone portrait and iPad portrait/landscape sizes; visual comparison to original eight-screen reference.
- [ ] iOS safe-area, Dynamic Type, VoiceOver, 44 pt touch-target, Reduce Motion and native back-gesture checks.
- [ ] Profile scroll and transitions on iPhone; investigate frame hitches, image decode stalls, unnecessary rebuilds and main-thread work.
- [ ] Verify 60 fps baseline during ordinary scrolling and interactions; record device, refresh rate and measured results rather than assuming smoothness.

## Workstream B — catalog and apartment details
- [ ] Four approved Bukhara apartment records and exact original cover assets.
- [ ] Detail screen with same-height paired information/photo panels where specified by TV mockup.
- [ ] Bind all available interior photos to ordered galleries.
- [ ] Amenities, location, guest capacity, rating/review aggregates and nightly rate.
- [ ] Owner-only listing/photo/amenity editing and upload.
- Evidence: repository tests, asset existence checks, guest/owner authorization tests and layout overflow tests.

## Workstream C — booking and pricing
- [ ] Search/filter and availability calendar.
- [ ] Atomic server-side booking hold; prevent overlapping active stays.
- [ ] Reservation state machine and immutable price snapshot.
- [ ] 15-minute payment deadline enforced by server, not client timer.
- [ ] Owner approval and counter-offer; guest accept/reject; expiry and event log.
- [ ] No-show/cancellation policy represented as a booking-time snapshot.
- Evidence: PostgreSQL concurrency tests, state-transition authorization tests, timezone/date boundary tests.

## Workstream D — services and products
- [ ] Service catalog: transfer, city driver, guide, cleaning and owner-configured services.
- [ ] Transfer: airport/rail/bus pickup and return; date, time, AM/PM and pickup/destination details.
- [ ] Guide gender preference stored and visible only to authorized parties.
- [ ] Owner approval and service line items included in the final quote.
- [ ] Product basket, availability/price observation and owner quote workflow.
- [ ] Apply agreed 30% markup on the server; guest projection must never expose supplier cost or markup.
- [ ] Guest can include/remove accepted product quote from booking total.
- [ ] Opto Go adapter remains blocked until official API/access is verified; never simulate live supplier availability.
- Evidence: domain tests, server quote tests, RLS projection tests and provider contract tests.

## Workstream E — owner operations
- [ ] Owner dashboard for new bookings, tomorrow's arrivals/departures and outstanding approvals.
- [ ] Cleaning/preparation, transfer pickup and guide tasks with due times.
- [ ] Task completion and reminders.
- [ ] Owner price/availability controls and competitor comparison view.
- Evidence: owner-isolation tests, task scheduling tests and end-to-end booking-to-task scenario.

## Workstream F — communications, reviews and reports
- [ ] Apartment-specific review submission, moderation policy and average/count aggregation.
- [ ] Reservation-linked chat, realtime messages, read receipts and attachments.
- [ ] Diagnostics event schema for every user action, failed operation and technical context.
- [ ] Persistent “Посмотреть отчёт” journal with filtering and event details.
- [ ] Explicit opt-in and clear disclosure for user-activity diagnostics; allow revocation and never collect raw touch coordinates/key presses.
- [ ] In-app privacy policy and App Store Connect privacy disclosure aligned with actual data flows.
- [ ] In-app account deletion once account creation is enabled, including associated user data and review content subject to lawful retention.
- [ ] Server-side automatic report delivery to amiran.khalilov@yandex.com, retry and delivery status.
- [ ] Push notifications for guest/owner events.
- Evidence: integration tests, access-control tests, redaction tests and verified delivery receipt.

## Workstream G — platform and integrations
- [x] Inspect and document working Open-Meteo implementation from Booking Home Ultra; Flutter source parity documented.
- [ ] Align weather visual layout to master mockup; test live, cache and offline states on device.
- [ ] Supabase auth bootstrap, RLS, storage rules and realtime policies.
- [ ] Click and Payme adapters with signature-verified callbacks and idempotency; remain test-only until merchant credentials are supplied.
- [ ] iOS configuration and signing path.
- [x] Android TV adaptation excluded from Premium; handled by separate BOOKING HOME ULTRA project.
- [ ] Market price data sources and provenance; no invented prices.
- Evidence: static/unit/integration checks and real provider sandbox/device checks.

## Workstream H — security and release readiness
- [ ] Fix role escalation, unrestricted reservation updates, overlap protection and market write policies.
- [ ] Verify the security hardening migration against a clean disposable PostgreSQL/Supabase database and inspect existing overlap conflicts before any remote apply.
- [ ] Add server-side service-selection/quote RPC before enabling service writes; direct client inserts are intentionally revoked.
- [ ] Implement and connect Flutter Supabase auth, reservation RPC calls, owner status RPC calls, realtime events and guest-safe grocery quote reads.
- [ ] Fix remaining market write policies and review all SECURITY DEFINER functions for ownership/search_path/grant correctness.
- [ ] Verify the newly added grocery-order prerequisite migration by replaying the complete chain in an isolated database; inspect the remote migration history before any remote operation.
- [ ] Inspect live Supabase project/migration history before any migration operation.
- [ ] Verify all secrets stay server-side; redact tokens, payment data and personal data in logs.
- [ ] Dependency/license review for any adopted external source.
- [ ] Complete test matrix and traceability; no release build until all approved requirements are implemented and verified.
- Evidence: SQL policy tests, migration replay in isolated test DB, dependency audit, Flutter static analysis and test reports.

## Current implementation progress (2026-12-25)
- Added `supabase/migrations/202612180006_grocery_orders_base.sql` before `202612180007_guest_cart_selection.sql`. It creates the missing grocery-order table, indexes it, enables RLS, and denies direct client table access to protect supplier subtotal and markup. Source presence and ordering were verified through GitHub; SQL execution, migration replay and live database state remain unverified.
- Added the separate guest apartment-detail destination with the original main/interior image pair, swipe gallery, return navigation and booking action. The local favorite control is not yet persisted or synced.
- Added a separate apartment-reviews destination. It intentionally avoids invented review entries; confirmed review storage, submission eligibility and aggregate calculation remain pending.
- Added a date-range picker to the current booking draft and derives stay duration from the selected range. This is not a live availability check and does not create an atomic reservation hold.
- Added widget tests for apartment details/reviews, the booking-to-service-details path, and the three appearance choices. The latest GitHub validation run passed.
- Added `.github/workflows/foundation-validation.yml` to run Flutter analysis and tests only on the isolated foundation branch. It does not package an app. Run #99 completed successfully: analysis, widget/unit tests, domain and ports checks passed.
- All feature checkboxes above remain unchecked until implementation and required evidence are complete.
- Rebuilt the iPhone source compositions for Home, Apartment Details, Booking, Service Details, Owner Cabinet, Weather, Reviews and Reports. The UI remains **NOT pixel-accepted** until actual iOS screenshots are aligned and compared with the master image.
- Removed Android TV mode and TV navigation paths from the Premium Flutter app. BOOKING HOME ULTRA remains separate and was not modified.
- Added a widget test covering the booking-to-service-details path and verified the selected service is carried into the saved local booking summary.
- The current booking and service flows remain demo/local; server availability, live prices and owner approval are not implemented by these UI changes.

## Current blockers requiring external configuration
- Supabase project URL/anon config and confirmation of target project.
- Click/Payme merchant sandbox credentials and callback configuration.
- Opto Go official partner API access/documentation.
- Email provider credentials for automatic delivery (destination address is already fixed).
- FCM/APNs credentials and app registrations.
- Original separate logo intentionally deferred by user.
- Original vehicle/driver and guide imagery may be needed if not already present in repository.

## Parallelization / agent note
Workstreams are separated so independent reviews can proceed without conflicting edits. No autonomous sub-agent creation/dispatch tool is available in this connected GitHub workspace; do not claim that agents were created. Work is coordinated sequentially here, with independent source audits and commits on this isolated branch.

## Change-control rules
- Do not modify the production/default branch.
- Do not run APK/IPA builds, merge, deploy, publish, apply live migrations, delete data or enable live payments without explicit user approval.
- Before any code edit, inspect the target file and its callers.
- After each workstream, record changed files, commit SHA, tests actually run and remaining blockers in `IMPLEMENTATION_STATUS.md`.


## Backend implementation pass (2026-12-25)

- Added migration 009 for secure service selection/owner approval, owner price offers with guest response, reservation-linked chat, read receipts, and a database-generated 15-minute deadline timestamp.
- These are **source-level backend contracts only**. No migration replay, remote apply, Flutter wiring, realtime runtime test, or provider integration has been performed. Keep related workstream checkboxes unchecked until those proofs exist.
- The deadline timestamp is recorded, but automatic expiry/cancellation and payment processing are still outstanding.
- Chat supports text and read receipts in the schema/RPC layer; attachment storage and APNs push delivery remain outstanding.
- Branch commit: `76d85089450de1c94b21563c7f34fdcea14ca7e8`.



## SQL migration correction (2026-12-25)

- Corrected malformed PL/pgSQL dollar-quote delimiters in migrations 008 and 009.
- Re-read both files from the isolated GitHub branch and verified no standalone malformed delimiter lines remain.
- This does not count as PostgreSQL validation or migration replay; related checklist items remain unchecked.
- Latest correction commit: 7687a784d8bbfcf8e55ecabc8df92522430c418b.


## Flutter Supabase client layer (2026-12-25)

- Added the Supabase Flutter dependency, guarded startup initialization and a dedicated client boundary for auth, profiles, booking RPCs, owner price/status actions, service selection and reservation chat/realtime.
- The current screens still use local demo state and have not been connected to these methods. Keep auth/catalog/booking/owner/chat integration checklist items unchecked.
- Supabase URL and public anon key are still required. No live project has been accessed and no migration has been applied.
- No build or Flutter validation has been run in this pass.


## Guest / owner UI integration and validation (2026-12-25)

- Added guest Auth UI, live catalogue loading, server-backed booking creation, live guest reservation list, guest price-offer response, owner reservation queue, owner status/service approval/price offer actions, and reservation chat UI with realtime stream/read receipts.
- Selected services are sent through the secure service catalogue RPC only when a matching owner/global catalogue item is found. Unmatched categories remain in the guest note and are explicitly reported as not submitted.
- Hardened migration 009 for service-review reservation state and negotiated-total consistency.
- GitHub Actions run #132 on commit e6eac03a8134602672f482ee9471ce96e9b39525 passed:
  - Flutter analyze
  - widget/unit tests
  - PostgreSQL SQL syntax parse of all migration files
  - domain package analyze/tests
  - ports package analyze
- This validates source and automated tests only. No PostgreSQL migration replay, Supabase runtime/RLS verification, real provider calls, real-device checks, or app build occurred.
- Still blocked by missing Supabase URL/public key and external credentials. Payment, Opto Go, Yandex Weather, automated diagnostic email, push, reviews, owner property editing, and complete driver/guide data capture remain open.


## Diagnostic email delivery source (2026-12-25)

- Added authenticated Supabase Edge Function using Resend, fixed recipient `amiran.khalilov@yandex.com`, explicit consent validation and report-size validation.
- Flutter calls the function when an authenticated backend session exists. Without that, the iOS share sheet is labelled as manual and not treated as delivery.
- Required server secrets: `RESEND_API_KEY`, `BOOKING_HOME_REPORT_FROM`. No secrets were added to source.
- Function is not deployed and email delivery has not been runtime-tested. Explicit deployment authorization and provider setup remain required.
- CI now type-checks the Deno function.


## Driver/guide capture and payment deadline enforcement source (2026-12-25)

- Added service detail capture for driver trip type, pickup date/time (AM/PM), optional return transfer date/time, meeting/flight notes and guide gender preference.
- Replaced hardcoded demo service price labels with a clear server-price/owner-approval statement.
- Added migration 010 function `expire_unpaid_reservations()` restricted to service_role and a trusted scheduler Edge Function with a separate secret.
- The expiry function and migration are source-only and not deployed or scheduled. The current implementation covers demo-unpaid reservations only, not live Click/Payme transactions.
- Flutter analyzer/tests and existing SQL/Deno checks passed on the preceding service-details commit; the newest expiry function is being added to the Deno/SQL CI checks.


## Latest validation and payment deadline UI (2026-12-25)

- Run #151 passed on commit `1c48bc2569c9de52655f5aa7df4110c353cbee16`: Flutter analyze/tests, SQL parse (all migrations), Deno type-check (both Edge Functions), domain tests/analyze and ports analysis.
- Guest booking cards now display the server-generated payment deadline and 15-minute window. Follow-up commits `cef37881b9eb0ddd27f64f8aab0bdf1694610075` and `a73d20a7481109b23f9d6c8a112af114d5ad1d5d` add this display and payment status to the guest query; revalidation is pending.
- Migration 010 and the expiry Edge Function remain undeployed and unscheduled. No live payments or email deliveries have been performed.


## Verified review workflow (2026-12-25)

- Added verified post-checkout guest review schema and secure submission RPC; one review per reservation.
- Connected review loading and submission to the Flutter screen; live rating/count are derived from stored reviews, while demo star values remain explicitly demo-only and no fake comments are displayed.
- Run #161 passed on commit `1989155d875bc3495e302a313fb0a20d1eb7c04e`: Flutter analyze/tests, all migration SQL parse, both Edge Function Deno type-checks, domain tests/analyze and ports analysis.
- Database migration is not applied; live review flow remains unverified until Supabase credentials and disposable database replay are available.


## Additional implementation pass (2026-12-26) — source only, not accepted yet

- Added owner-managed apartment photo storage, photo gallery metadata and amenity editing (migration 013); guest catalog consumes uploaded photos and owner-entered amenities when available.
- Added owner-authored apartment description editing through a checked RPC.
- Added persistent owner preparation, checkout/cleaning, transport, guide and product tasks created when a reservation is confirmed (migration 014), plus owner task completion in the cabinet.
- Added a privacy-safe availability RPC (migration 015) and guest calendar blocking for occupied nights, including Bukhara-local date boundaries.
- Added a server-side Yandex Weather adapter with a seven-day normalized forecast; Open-Meteo remains the explicit fallback until the Yandex API key is configured.
- Added diagnostic redaction for authorization tokens, API keys, passwords and email addresses, with a regression test.
- The above items remain unchecked until the latest GitHub Actions validation succeeds and backend migrations/provider configuration are verified. No live migration, deployment, IPA build or device acceptance has occurred.


## Product quote source pass (2026-12-26) — source only, not accepted yet

- Migration 016 adds guest product-request creation, owner-only order projection, owner quote/decline RPCs, guest accept/decline RPCs and a server-enforced fixed 30% markup.
- Guest product names and quantities are submitted separately from service requests. The owner can enter a confirmed supplier subtotal; the server calculates the guest total. The guest projection never returns supplier subtotal or markup.
- Guest UI supports accepting/rejecting a quote and adding/removing the accepted final amount from the reservation total before payment. Owner UI lists product requests and sends quotes.
- Opto Go API access and automated internet supplier lookup are still unavailable. The current owner-entered subtotal is an explicit manual quote path, not a claim that automated sourcing is live. These requirements remain unchecked pending migration replay and runtime authorization tests.


## Diagnostics delivery source pass (2026-12-26) — source validated, live delivery blocked

- Added a separate default-off email-delivery consent switch, independent from user-action logging consent.
- When enabled, an authenticated session can send a diagnostic report at app launch/sign-in, at most once every 24 hours. Manual report sending remains available.
- The action log remains opt-in; technical events are always captured, with credential and email redaction.
- Source validation for commit b92eba7c87bdaebb1d2389458aefc580eccffefa passed: Flutter analyze, widget/unit tests, SQL syntax, Deno type-check and domain/ports checks.
- Email delivery itself is still unverified until Resend credentials/sender configuration and deployment are approved. This is not marked as live.
