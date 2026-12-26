# BOOKING HOME PREMIUM — implementation status

Updated: 2026-12-25  
Working branch: `fix/guest-ui-safe-pass-2026-12-26` (current isolated guest-source repair branch)  
Default/production branch: unchanged.

## Release target and change controls
- Primary release target: installable iOS app for iPhone.
- Android TV is outside BOOKING HOME PREMIUM scope and remains in the separate BOOKING HOME ULTRA project.
- No APK, IPA, App Store submission, TestFlight upload, deployment, merge, production database migration, or data deletion has been run in this work stage.
- The iOS native project directory is absent from the current branch. A macOS/Xcode cloud build path must be prepared and signing prerequisites confirmed before an installable IPA can be produced.

## Verified source changes
- Original Booking Home background, welcome image and four apartment main photos are referenced by the Flutter app.
- `foundation/DESIGN_REFERENCE.md` records the approved master as a square composite of eight iPhone screens and describes its composition. A repository tree audit found the original apartment/background/welcome/branding photos but no actual eight-screen mockup composite image file. Exact visual/pixel comparison is therefore blocked until that master image is available in the active project files; do not claim a match from the written description alone.
- Guest apartment detail and reviews destinations exist in `lib/main.dart`; reviews intentionally do not fabricate guest names or comments.
- Booking date-range selection exists in the guest flow. It is still a local demonstration and does not create a server reservation.
- Appearance choices are implemented as exactly three values: Тёмная, Светлая, Как на устройстве; persistence uses SharedPreferences. Flutter tests are committed but execution is not yet verified.
- Weather source uses Open-Meteo, four configured Uzbekistan cities, five-day forecast, per-city cache, 15-minute refresh and app-resume refresh. Runtime and offline behavior remain unverified.
- `supabase/migrations/202612180006_grocery_orders_base.sql` creates the grocery order prerequisite table before migration 007 and denies direct anon/authenticated table access.
- `supabase/migrations/202612180008_backend_security_and_booking_rpcs.sql` removes client profile-role updates and direct reservation writes, adds an exclusion constraint for overlapping active stays, and provides restricted guest-create and owner-status RPCs. These are source-level changes only; no SQL migration has been applied or replayed.
- Follow-up migration hardening commit `c298c871c10ca48bf7debbc9336e74b432b96ca0` also revokes direct client writes to reservation event history and service line items, preventing forged events and client-supplied service prices/approval states. The service-selection RPC is still pending, so live service writes remain intentionally unavailable.
- Migration hardening commit `07c6640aab76789831bae6dfd17093e08e33b48e` additionally scopes owner task reads/writes to tasks whose linked reservation belongs to an apartment owned by that user. SQL remains source-only and has not been replayed.
- Read-only preflight query `supabase/preflight/202612180008_overlap_check.sql` was added to identify existing overlapping active reservations before migration replay. It has not been executed against any database.
- `.github/workflows/foundation-validation.yml` runs Flutter dependency resolution, static analysis and tests only. It does not build APKs or publish releases.

## Validation evidence
- GitHub source reads confirmed the migration files, Flutter source changes, tests and validation workflow are present on this branch.
- GitHub Actions run `51741068837` (commit `00cfe802b45afbadf3e6fb562c05002d6be0d1d8`) completed with failure at Flutter static analysis. The analyzer reported 11 `info`-level deprecation notices from Flutter SDK APIs/imports; widget tests and package checks were skipped. No test pass is claimed.
- Corrective source commit `e758e2c289a47b4a3721809ccc60d8a34de68c94` adds aggregated frame-hitch diagnostics (frames exceeding a 16 ms baseline, with build/raster timing maxima) and reports the actual Flutter target platform instead of hardcoding Android in diagnostics. This instrumentation is source-verified only; real-device smoothness is not yet measured.
- Source commit `82d689343925b3b0b7ae639ff3ef6c2bb36530f3` makes semantic user-action diagnostics opt-in, adds an in-app consent switch and removes raw touch-coordinate/key-press capture. Technical error/integration logs remain separate. Follow-up test `test/diagnostics_consent_test.dart` covers opt-in gating and persistence; CI execution is pending.
- Source commit `7cfc719c84aa41a07f928936030a67b312b57c7e` removes Diagnostics from primary guest/owner navigation and exposes the separate journal through Reports → “Посмотреть отчёт”, consistent with the approved five-item guest navigation. `test/navigation_layout_test.dart` checks the five destinations and hidden diagnostics entry; CI execution is pending.
- Source commit `14c699de83a592bac927e4b6574c18f99b00ea09` removes an unused frame-monitor timer handle; the monitor remains app-lifetime and emits only aggregated slow-frame records.
- Source commit `db8d33e9ff697c2f7ed8855a859b4e46aaa3a928` removes the repeated `BackdropFilter` from every `InfoPanel` and keeps the translucent matte gradient with a lighter shadow. This reduces repeated GPU blur work during scrolling; actual frame-time improvement still needs device profiling.
- Source commit `3ab714f3680c329a0f657c0910fd59a9faa50023` bounds decoded sizes for apartment cards, detail-gallery images, welcome imagery and weather photography according to display pixel density (with a cap), reducing full-resolution decode and memory pressure. Device profiling remains required.
- The validation workflow now uses `flutter analyze --no-pub --no-fatal-infos`: deprecation infos do not block the run, while analyzer warnings/errors remain fatal. Run `51743625426` then exposed one real analyzer error: missing `SchedulerBinding` import for frame timing. Commit `f414247c09843e891115446efd5d40ae93795f3e` adds the explicit Flutter scheduler import. The latest run must confirm the fix and execute tests/package checks.
- The domain package now has a public barrel export and corrected const/immutable-list constructor definitions; root analyzer excludes nested package workspaces, while CI now runs separate `dart analyze`/`dart test` steps for the domain package and `dart analyze` for the ports package.
- Grocery quote selection now locks its reservation and rejects changes after paid/refunded or cancelled/declined/checked-out states. Profile bootstrap for new Supabase Auth users was added to migration 008 with the guest role as the only automatic role.
- No Flutter analyzer, widget test, PostgreSQL migration replay, iOS build, device test, or visual comparison is claimed as passed.

## Not implemented end-to-end
- Supabase initialization, authentication, profile bootstrap, live apartment data and cross-device synchronization.
- Reservation RPC integration in Flutter, owner approval, price negotiation, 15-minute payment deadline and availability UI.
- Click/Payme production payment integration and verified callbacks.
- Opto Go/provider product sourcing, server-side 30% markup workflow, grocery approval and booking-total integration.
- Driver and guide booking workflows.
- Verified reviews submission and moderation.
- Guest-owner chat and push notifications.
- Server-side diagnostic ingestion, report journal synchronization and automatic email delivery to `amiran.khalilov@yandex.com`.
- Owner operations, apartment editing/photo management, task reminders and competitor price data ingestion.
- Complete visual comparison against all eight approved reference screens on iPhone and iPad only.
- Bundled Plus Jakarta Sans, Manrope and Inter variable TTF files with their OFL notices and registered them in Flutter. The original square premium mark is configured for the iOS launcher icon. Runtime iOS font rendering and icon appearance still need screenshot verification.
- iOS Human Interface Guidelines adaptation: safe areas, Dynamic Type, VoiceOver, touch-target sizing, Reduce Motion, native navigation gestures and iOS responsiveness profiling.
- App Store privacy/review gates: privacy policy, explicit consent for user-activity logging, permission-purpose strings, account deletion when account creation is enabled, reviewer access and complete non-placeholder flows.
- iOS native project generation, macOS build workflow and signing/export setup.

## Latest verified source checks

- Branch: `foundation/booking-home-platform`
- Commit: `baa903d8bb5b2a72e21b91f4ceff0e7cf0c16d76`
- GitHub Actions run: [#99 — Flutter analyze and widget tests (no APK)](https://github.com/amirankhalilov020-jpg/BOOKING-HOME2/actions/runs/51764428663)
- Result: **success** — dependency resolution, static analysis, widget/unit tests, domain package validation and ports package validation.
- This run did not build an IPA/APK and did not verify the UI on a physical iPhone.

## External credentials and access blockers
- Supabase project URL, anon key, service configuration and access to inspect remote migration history are not present in the checked source.
- Opto Go partner API access is not verified.
- Click/Payme merchant credentials and callback configuration are absent.
- Email provider credentials and APNs/FCM configuration are absent.
- Installable iOS distribution requires Apple signing assets/account configuration; none are present in the checked source.

## Next required gates
1. Re-run the isolated validation workflow after the analyzer command adjustment; resolve any remaining warnings/errors and execute all tests/package checks.
2. Complete and review backend migrations/RPCs in an isolated disposable Supabase/PostgreSQL environment; check existing date overlaps before applying the exclusion constraint.
2. Connect Flutter auth, catalog, reservation, owner, product, messaging, reviews and diagnostics flows to the reviewed backend.
3. Prepare the iOS project and a macOS cloud workflow; verify Xcode compatibility and signing/export path.
4. Run static analysis and automated tests; fix all reported failures.
5. Verify visual layout and native iOS navigation on iPhone and iPad; no Android TV work is in Premium scope.
6. Only after all implementation and verification gates pass, perform the authorized final iOS build. Do not publish or deploy without separate permission.
 

## Work completed in the current backend pass (2026-12-25)

- Added source migration `supabase/migrations/202612180009_services_offers_and_chat.sql` on the isolated foundation branch.
- The migration adds a database-set 15-minute reservation payment deadline timestamp; the deadline is recorded on new requested demo reservations, but expiry enforcement/worker and payment processing are not yet implemented.
- Added server-side service selection and owner approval RPCs. Prices are read from the owner/global service catalog; clients cannot write arbitrary line-item prices or approval states. Approved services and accepted product quotes are included in the recalculated service total.
- Added owner price-offer creation and guest accept/reject RPCs with expiry timestamps and reservation event records.
- Added reservation-linked private chat tables, participant-scoped read policies, message-send RPC and read-receipt RPC; Realtime publication entries are included.
- Security boundary: client mutations for offers/messages/services go through SECURITY DEFINER RPCs with ownership checks; direct table writes are revoked.
- Verification status: migration file was committed and re-read from GitHub. It has **not** been replayed in PostgreSQL, tested against a disposable Supabase instance, or applied to a live project. No Flutter client wiring, realtime runtime test, push notification, attachment upload, or payment integration is claimed complete.
- Commit: `76d85089450de1c94b21563c7f34fdcea14ca7e8` (latest at the time of this note). No build was run.



## SQL source correction pass (2026-12-25)

- Re-read migrations 008 and 009 from the isolated branch and found malformed PL/pgSQL dollar-quote delimiters in each trigger function (as $ / $;).
- Corrected both delimiters to PostgreSQL dollar-quoted bodies (as $$ / $$;).
- Re-fetched both files from GitHub after the writes. Verified there are no remaining standalone malformed delimiter lines in either migration; all function bodies now have matching $$ delimiters.
- Commits: 48553ab305b5c8696873a772e62d1baf94d0bcf0 (008), then 7687a784d8bbfcf8e55ecabc8df92522430c418b (009 and current branch head after the sequential writes).
- This is source-level verification only. No PostgreSQL parser, disposable database replay, SQL policy test, Flutter analyzer/test, or app build has been run in this pass. Migration chain remains unverified and must not be applied remotely.


## Flutter backend client foundation (2026-12-25)

- Added the Supabase Flutter runtime dependency and a dedicated `lib/backend/booking_backend.dart` boundary.
- Added build-time configuration via `SUPABASE_URL` and `SUPABASE_ANON_KEY`; the client explicitly refuses to initialize without both values. No service-role key or payment secret is accepted in the app.
- Added typed client operations for email/password sign-in and sign-up, current-profile read, atomic guest reservation RPC, service selection RPC, owner status/price-offer RPCs, guest price-offer response, reservation chat send/read, conversation lookup and realtime message stream.
- App startup now attempts Supabase initialization and records the actual state in diagnostics. Missing configuration is reported as CONFIGURATION MISSING / DEMO MODE; this is not represented as a connected backend.
- This is a client boundary, not a completed end-to-end booking flow. The current profile, catalogue, booking form, owner screens and chat UI have not yet been wired to these methods.
- External blocker: the Supabase project URL and public anon key are not present in the repository or session. No credentials were invented or embedded.
- No Flutter dependency resolution, analyzer, tests, PostgreSQL replay, or app build has been run after these changes. Do not mark the backend integration complete.


## Guest and owner workflow wiring (2026-12-25)

- Added guest email/password sign-in and account creation UI. New profiles are created through the existing least-privilege Auth trigger; clients cannot assign their own role.
- The home catalogue now requests active apartment records from Supabase when configured and retains clearly marked local demo data only when the backend is not configured or the request fails.
- Server-backed apartment rows carry their database ID, owner ID, currency, nightly price and guest capacity into the booking flow.
- Booking date selection now defaults to a future date and disables dates that are already in the past. Guest count is capped by the selected apartment's server capacity.
- Booking submission calls the atomic guest_create_reservation RPC when the backend is configured and the user is authenticated. It does not silently create a demo reservation in a configured-but-unauthenticated state.
- Selected service categories are matched against the enabled owner/global service_catalog and submitted through guest_select_reservation_services. Unmatched categories are retained in the guest note and reported as not submitted; they are not represented as approved services.
- Guest bookings load from the server; guest price offers are displayed with accept/reject actions.
- Owner cabinet now has a server-backed reservation queue, confirm/decline actions, service-line approval/rejection, price-offer creation and a reservation-linked chat entry.
- Guest and owner chat UI uses the reservation conversation/message tables, server RPCs, realtime message stream and read-receipt RPC.
- Migration 009 was hardened: service approval now checks and locks reservation state; accepted negotiated totals preserve the agreed accommodation component when service totals are recomputed; expired offers are persisted as expired rather than rolled back by an exception.
- Current verified commit: e6eac03a8134602672f482ee9471ce96e9b39525.
- GitHub Actions run #132 for that exact commit completed successfully: Flutter dependency resolution, flutter analyze, widget/unit tests, PostgreSQL SQL syntax parsing, domain package analyze/tests, and ports package analysis all passed.
- No APK/IPA build was run. No remote Supabase connection, migration replay, RLS integration test, payment, push, provider API, or real-device runtime verification has been performed.

### Still incomplete / blocked

- Supabase project URL and public anon/publishable key are not present; the live client will remain in explicit DEMO mode until configuration is supplied.
- Migrations 008/009 still require replay against a disposable PostgreSQL/Supabase instance and security/behavior tests before any remote apply.
- Service category matching is a first integration pass only. Driver pickup/return date-time and AM/PM, guide gender preference, Opto Go product catalogue, 30% supplier markup and fallback sourcing are not yet end-to-end.
- Payment provider integration, verified callbacks, 15-minute unpaid-request expiry job, no-show enforcement and refunds remain unimplemented.
- Chat attachments and APNs push remain unimplemented.
- Automatic diagnostic email delivery is not connected; the current iOS share-sheet path remains manual.
- Reviews backend/submission/moderation and server-derived apartment rating aggregates remain incomplete; demo star ratings stay in place for testing.
- Owner apartment editing/photos/amenities/pricing and Bukhara competitor monitoring remain incomplete.
- Yandex Weather provider integration and real iPhone/iPad visual acceptance remain incomplete.
- Original photos and any remaining missing brand/service assets are still awaited from the owner.


## Diagnostic email server path (2026-12-25)

- Added `supabase/functions/send-diagnostic-report/index.ts` and the Flutter invocation path.
- The function validates the Supabase user session, requires explicit diagnostic-sharing consent, limits report size, and sends only to the fixed Booking Home address `amiran.khalilov@yandex.com`.
- Uses Resend server-side. Required Supabase Edge Function secrets: `RESEND_API_KEY` and `BOOKING_HOME_REPORT_FROM` (verified sender address). The app never receives the Resend secret.
- If the backend function is unavailable, the app uses an explicitly labelled manual iOS share-sheet fallback; it does not claim automatic delivery.
- Added setup/deployment notes in `supabase/functions/send-diagnostic-report/README.md`.
- Added Deno type-checking to the foundation validation workflow.
- Source only: function is not deployed, Resend secrets are not configured, and no email has been sent or verified. Deployment remains blocked pending explicit authorization and provider credentials.


## Driver / guide request details and unpaid expiry (2026-12-25)

- Service Details now captures transfer type (airport, railway station, bus station, city ride), pickup date/time with explicit AM/PM display, optional return transfer date/time, meeting point/flight details, and guide gender preference.
- Service prices on this screen are no longer shown as invented dollar amounts; the UI states that the final amount comes from the server catalogue and owner approval where required.
- Booking-flow regression test now fills the required driver pickup date/time. The earlier test failure (ink splash material and dropdown overflow) was corrected; the next full validation run passed all Flutter tests.
- Added migration 010 with a service-role-only RPC to expire requested/confirmed demo-unpaid reservations after their 15-minute database deadline.
- Added a trusted scheduled Edge Function for the expiry RPC. It requires `BOOKING_HOME_EXPIRY_SECRET` and uses the Supabase service-role key server-side only. Added scheduler setup notes.
- Expiry is **not active yet**: migration/function are not deployed and no Supabase Cron schedule or secrets are configured. It currently covers `demo_unpaid` only; live payment states require verified payment integration.
- Latest code changes require the current validation run to finish before being marked checked.


## Latest validation — unpaid expiry and service detail flow (2026-12-25)

- GitHub Actions run #151 on commit `1c48bc2569c9de52655f5aa7df4110c353cbee16` passed Flutter analyze, all widget/unit tests, SQL syntax parsing for all migrations (including 010), Deno type-checking for both Edge Functions, domain package analyze/tests and ports package analysis.
- Guest booking UI now displays the server-generated 15-minute payment deadline and payment status for each unpaid reservation.
- Follow-up source commits added the payment-status field to the guest reservation query and deadline display. Those two small follow-up commits still require the next CI run.
- No build, migration replay, Supabase deployment, Cron scheduling, provider payment, or email send occurred.


## Verified guest reviews (2026-12-25)

- Added migration 011 with one review per completed reservation, rating constraint 1–5, comment length validation, public read-only review access, and server-only submission RPC.
- Review submission verifies the authenticated guest owns a reservation in `checked_out` status. Direct client table writes are revoked.
- Added Flutter client methods to load reviews, find a completed stay eligible for review, submit a review, and calculate server-derived rating/count for live apartment cards.
- Apartment Reviews screen now displays real comments only when returned by the backend. Demo star ratings remain for test/demo catalogue cards, clearly labelled as demonstration data when no verified reviews exist. No fabricated author names, photos or comments are inserted.
- GitHub Actions run #161 on commit `1989155d875bc3495e302a313fb0a20d1eb7c04e` passed Flutter analyze/tests, SQL syntax parsing (including migration 011), Deno type-check for both Edge Functions, domain package tests/analyze and ports analysis.
- No migration replay, Supabase deployment, live review submission, or real-device visual test has been performed.


## Source pass — weather, owner operations and test coverage (2026-12-25)

- Open-Meteo weather codes now map to condition-specific emoji, including day/night clear-weather symbols, clouds, fog, drizzle, rain, snow and thunderstorms. Both the current-weather panel and forecast use the mapping.
- The main-screen Bukhara weather chip no longer displays a fabricated fixed temperature. It loads the current temperature/code/day-night flag from Open-Meteo, caches the result locally, refreshes every 15 minutes and opens the weather screen when tapped.
- The weather forecast is now configured for seven days.
- The owner dashboard now reads the server reservation queue. It derives new booking counts, confirmed arrivals/departures tomorrow and active driver/transfer, guide and product requests from reservation notes. Static placeholder reminders and the duplicate dead-end “Мои апартаменты” menu item were removed. The owner market-monitor screen is now reachable from the cabinet.
- Added tests for weather-code emoji mapping, seven-day forecast configuration, the live home-weather chip, owner-dashboard behavior without backend data, and actual byte loading of all approved image assets.
- GitHub Actions run #51804335247 passed on commit `5a81281fd3bf5cbf54facd77b6a5a3739f026a8c`: Flutter static analysis, widget/unit tests, SQL migration syntax validation, Deno Edge Function type-checking, domain package validation and ports package validation. This workflow does not build an APK or IPA.
- Additional visual reference material was located in the user's email thread “Фото”: `FullSizeRender.heic` contains a four-screen showcase (welcome, guest home, apartment/service details, owner cabinet), and `IMG_1172.JPG` shows a desktop/mobile composition. These are supplementary references; they do not replace the approved eight-screen source-of-truth described in `DESIGN_REFERENCE.md`. The attachments remain in email and were not copied into the repository.

## Current test-readiness blockers — do not mark as complete

- **iOS delivery:** the active source tree has no generated `ios/` directory and no IPA artifact. The manual `.github/workflows/build-apk.yml` workflow generates the Flutter iOS Runner during its run and packages unsigned Guest + Owner IPAs; it has not been triggered. It uses `--no-codesign`, so installation still requires the user's chosen signing/sideloading route. No IPA build, signing or iPhone installation test has been performed.
- **Backend:** Supabase client and migrations exist in source, but project URL/public key are not configured in the app and migrations have not been replayed against a disposable or live Supabase database. No remote migration or deployment has been performed.
- **Payments:** Click/Payme merchant sandbox credentials, callback verification and end-to-end payment tests are absent. Payment UI/source is not proof of a live payment integration.
- **Products:** Opto Go partner API access and documentation have not been verified. Live catalogue/stock/price sourcing and the required 30% markup path are not proven operational.
- **Reports email:** the Resend Edge Function remains undeployed; API key and verified sender are not configured. No automatic email delivery to `amiran.khalilov@yandex.com` has been tested.
- **Notifications and chat:** APNs credentials/push delivery and chat attachments are not implemented/verified end to end.
- **Owner operations:** editing apartment photos and the complete amenities set is still incomplete. The market-monitor screen has no connected competitor-price sources, so it does not yet produce live market data.
- **Visual acceptance:** no runtime screenshots from a real iPhone/iPad have been compared pixel-by-pixel against the reference. Source tests cannot verify visual fidelity, device smoothness, safe areas or actual navigation on hardware.
- **Release discipline:** no APK/IPA build, deployment, remote migration, publication, merge or data deletion was run in this pass.


## Owner-managed apartment media and amenities source pass (2026-12-25)

- Added migration 013 with ordered apartment-photo metadata, public reads limited to active listings, owner-scoped photo/amenity mutations, a public apartment-photo Storage bucket with owner-folder authorization, and an atomic owner amenity replacement RPC.
- Added Flutter backend methods for listing, uploading and deleting owner apartment photos and replacing amenities. Uploads are limited to JPEG/PNG/WebP and 12 MB; uploaded files are removed if metadata insertion fails.
- Added an owner-side photo-library picker and amenity editor. The guest catalog now consumes server photo URLs and amenity labels when those records exist; local original photos remain the offline/demo fallback.
- Added the iOS photo-library purpose string to the manual iOS project-generation workflow. Owner IPA input now defaults to disabled; Guest remains the default deliverable.
- Source changes are on the isolated foundation branch only. Migration 013 has not been replayed or applied to Supabase, Storage upload has not been runtime-tested, and iOS permission flow has not been tested on a device.
- Current validation is pending for the latest source changes. No IPA/APK build, deployment, migration apply, merge or publication was run.


## Further source implementation pass (2026-12-26)

- **Apartment owner controls:** migration 013 adds an ordered apartment photo table, a public-read/owner-write Storage bucket policy scoped by apartment ownership, apartment amenities and an owner-only atomic amenities RPC. Flutter now uploads/removes photos, loads server photo URLs into the guest catalog/gallery, and displays owner-entered amenities rather than inventing amenities for live listings. The owner editor also saves apartment descriptions through a checked owner RPC.
- **Owner operations:** migration 014 creates persistent preparation and checkout/cleaning tasks when a reservation is confirmed, plus request-specific transport, guide and product tasks when those requests are present. Flutter loads these tasks in the owner cabinet and completes them through an owner-checked RPC.
- **Availability:** migration 015 exposes only occupied date ranges, never guest/reservation details. The booking calendar loads these periods and prevents selecting occupied nights or date ranges that overlap them. Date boundaries are calculated in Asia/Tashkent.
- **Weather:** added a server-side Yandex Weather Edge Function and Flutter adapter for the main weather chip and seven-day forecast. The API key remains server-side; Open-Meteo is used as a documented fallback until YANDEX_WEATHER_API_KEY is configured.
- **Diagnostics:** reports now include OS version, locale, app role and debug/release mode. Event text redacts authorization tokens, API keys, passwords and email addresses. A regression test checks the redaction behavior.
- **iOS owner photo picker:** added image_picker and the photo-library usage description to the manual iOS project-generation workflow. The Owner IPA option is disabled by default; the current requested artifact remains Guest IPA.
- **Validation:** latest source commit before this documentation update: dce11fa738e4b9cc14e6e0a41c7a1be851e72471. GitHub Actions validation for that source was queued/in progress; no passing result is claimed here. The subsequent documentation commits do not change application source.
- **Still not verified:** migrations 013–015 have not been replayed in an isolated database or applied to Supabase; Storage/RPC authorization has not been runtime-tested; Yandex Weather key is absent; no iPhone/iPad screenshots or physical-device performance measurements exist; no IPA build has been run.

## Current hard blockers remain

- Supabase project URL/public anon key and authorization to inspect the dedicated project's migration history.
- Opto Go official partner API documentation/access; no live supplier stock or prices are claimed.
- Click/Payme merchant sandbox credentials and verified callback configuration.
- Resend API key and verified sender, plus explicit authorization to deploy the email function.
- APNs credentials/app registration for push notifications.
- Approved public data sources/permissions for competitor-price monitoring.
- Physical iPhone/iPad visual acceptance and Apple signing/distribution prerequisites.


## Product request and quote workflow source pass (2026-12-26)

- Added migration 016 for guest product requests, owner-only order listing, owner quote/decline, guest accept/decline, and guest-safe product order projection.
- The server enforces the 30% markup and returns only the final customer quote through the guest projection. Supplier subtotal and markup are visible only in the owner projection.
- Flutter now parses the guest's requested product list and quantities, sends a separate grocery order after reservation creation, exposes owner quote management, and lets the guest accept/reject and include/remove the accepted final amount from the booking total.
- The owner-entered supplier subtotal is a manual quote fallback. Automated Opto Go availability/pricing and internet supplier search are not implemented because official provider access/source permissions are not available.
- Migration 016 has not been replayed or applied; no live product order or quote has been runtime-tested.


## Automatic diagnostic email consent and cadence (2026-12-26)

- Added a separate, default-off consent toggle for automatic diagnostic email delivery. It is independent from the consent to record user actions.
- When enabled, an authenticated user with a configured backend can trigger a report at app launch/sign-in, with a maximum cadence of once per 24 hours. The report goes to the configured Booking Home destination, amiran.khalilov@yandex.com. Manual sending remains available from Reports.
- User-action events are included only when the separate action-logging consent is enabled. Credential strings and email addresses in event details are redacted before persistence/reporting.
- The email Edge Function still requires Resend configuration and authorized deployment; automatic delivery has not been verified against a real mailbox. No email delivery is claimed.

## Latest source validation evidence

- Commit validated: b92eba7c87bdaebb1d2389458aefc580eccffefa
- GitHub Actions run: 51851748413 — success.
- Verified steps: Flutter static analysis; all widget/unit tests (including apartment photo gallery, product item parsing and diagnostic redaction/consent); PostgreSQL migration SQL syntax for the migration set; Deno type-check for Supabase Edge Functions; domain and ports package validation.
- This is source/CI validation only. It does not verify a live Supabase project, applied migrations, Storage RLS, provider credentials, email delivery, iOS simulator/device behavior, signing or App Store readiness.
- No IPA/APK build, deployment, database migration apply, merge or publication was run.


## Price-agent implementation pass (2026-12-26) — source implementation, live validation pending

- Added migration 017 for private shopping-agent run records, owner-scoped public competitor source registration, timestamped price observations, and guest/owner result projections.
- Added `supabase/functions/booking-home-price-agent/index.ts`: validates Supabase Auth/reservation ownership; creates and runs a shopping price analysis against public Korzinka catalog and OptoGo public Telegram channel sources; extracts only labelled/currency-backed prices near a matching product; saves source evidence, confidence, supplier estimate and customer estimate with 30% uplift; returns partial status if not all items are priced.
- Existing product request flow now invokes the price agent after creating the guest product request. Agent failure is logged and does not discard the booking/product request. The agent result is not a binding quote: owner confirmation through the existing server quote RPC is still required.
- Added owner APIs for market sources/observations and a working Market Monitoring screen: owner can add public HTTPS listing sources, run a manual check, and view extracted price, source URL, timestamp, confidence and evidence.
- Market monitor only allows known public listing domains; raw observations are owner-scoped. It does not automatically modify apartment rates.
- Updated CI to Deno-check the new Edge Function and added `foundation/PRICE_AGENTS_SPEC.md` describing source selection, data/security boundaries, caveats and acceptance gates.
- Public source review: Korzinka's official catalog is public, but its catalog page indicates Tashkent region and states prices/assortment may differ by region/store. OptoGo public Telegram channel posts include product price/date/location text for Bukhara. These are public web/channel sources, not confirmed official partner APIs. The app must not claim confirmed Bukhara Korzinka prices or live stock based on these pages.
- Validation is pending the GitHub Actions run for the latest commit. Migration 017 has not been replayed in PostgreSQL or applied to Supabase. Edge Function has not been deployed or runtime-tested against live sources. Recurring competitor checks are not scheduled; the owner screen currently supports manual checks.
- No IPA/APK build, migration apply, Edge Function deploy, merge, or publication was run.
- Workstream status: source implementation added; **not accepted as live/production-complete** until CI, isolated migration replay, Supabase runtime authorization, and live-source parsing tests pass.


## Price-agent follow-up hardening (2026-12-26)

- Guest Edge Function response now contains only requested item names/quantities, whether a price match was found, the customer-facing estimate, confidence and owner-confirmation requirement. Supplier subtotal, candidate supplier prices and raw source evidence remain in the private run record and owner-only RPC projection.
- Owner product order screen now loads agent runs, shows supplier subtotal/markup estimate and source candidate evidence, and pre-fills the supplier subtotal field for owner verification. Owner still explicitly confirms and submits the final quote.
- Added secret-protected `scheduled-monitor` mode to the Edge Function and a twice-daily GitHub Actions workflow. It checks enabled public listing URLs and records owner-scoped observations. Schedule requires the three repository secrets plus the Edge Function monitor secret; GitHub scheduled runs activate only from the default branch, so this isolated branch is not currently running it.
- Latest source commits: Edge Function hardening `d8eb85416d98a723f4cc4897d3b7a9565f030c9c`; scheduled workflow `39218475d7b641ddec99fbb0f16f279df60e506b`; status/spec updates continue on the same isolated branch.
- GitHub workflow-run lookup for the latest docs commit returned no run. Therefore **Flutter analyze/tests, Deno type-check, migration syntax and migration replay are not verified for this agent pass**. No green check is claimed.


## Guest-paid product basket and owner fulfillment workflow (2026-12-26) — source change, validation pending

- Removed the owner-side pre-booking product quote/decline interaction from the Flutter owner product-orders page. It no longer displays supplier subtotals/evidence or buttons to calculate/send a guest quote.
- Owner product order and agent result UI now cross-checks owner reservations and displays only records linked to reservations whose payment status is `paid`. Owner reservation dashboard query is also restricted to fully paid bookings.
- Guest product flow copy now treats the product list as part of the reservation basket rather than a quote request sent to owner. Agent estimate messaging no longer implies owner confirmation.
- Shopping price agent now tries public Google/Bing product-price result pages as a low-confidence market-price fallback when the configured Korzinka/OptoGo public sources do not return a matching price. The guest-facing response labels all values as estimates and does not guarantee stock or exact local retail price.
- Updated `foundation/PRICE_AGENTS_SPEC.md` to the agreed flow: guest chooses extras/products, agent estimates prices, guest pays the complete amount, and owner receives paid reservation details for fulfillment only; no pre-payment owner quote approval.
- Source commits: `2471af3e5d490a378fbd05f9f13307459a3637ac` (Flutter owner quote UI removal + paid filtering), `b86ace4cfce35913f0c265a1d91efc1d1230726a` and `11672fd66565bab118f050ee8e35246086c90923` (owner payment-status query), `34f433e4b7ef506b95d4fb87ec05b20b90bf73dc` (internet search price fallback), `c482e696db2a9e6929df39bbda03fd361708431e` (spec).
- **Not yet verified:** Flutter analyze/tests, Deno type-check, CI, migration behavior, live web search extraction, live payment success/callback, and actual post-payment owner notification. UI filtering is in source, but database-level owner RPC access for grocery orders still needs a paid-only security gate. The existing payment flow and total calculation must be reviewed to ensure agent estimates are incorporated into the amount before the full payment request; no claim of end-to-end payment completion is made.
- No build, migration apply, Supabase/Edge Function deployment, merge or publication was run.


## Apple/iOS design adaptation work (2026-12-26)

- Source commit f095e97c0ef26fcc33b4c638a956c48c75b51094 adds Cupertino theme data, iOS-inspired app bar/dialog/form field styling and a Cupertino appearance chooser while preserving the exact three theme options.
- Added foundation/APPLE_DESIGN_CHECKLIST.md to track design implementation and proof gates. This is a partial source-level refinement, not full Apple HIG compliance or visual acceptance.
- Flutter analyze/tests have not been run after this commit. No iPhone/iPad screenshot comparison or runtime test is claimed.
- Legacy owner price-offer and guest negotiation UI remains in the current app; the final no-owner-pricing-approval flow is not end-to-end implemented yet. See foundation/PRICE_AGENTS_SPEC.md for the explicit implementation gap.

## 2026-12-26 source implementation follow-up
- Commit f095e97c0ef26fcc33b4c638a956c48c75b51094 adds global Cupertino theme styling and Apple-like appearance selection; commit fdc9ad737560dd1395c3ece6e8a49431ffb5147a ensures system appearance resolves to the actual iOS device brightness.
- Commit 9798d8b0e31a0d3055590295fd6b4f6f01a48e69 filters the Owner dashboard and reservation queue to paid bookings and removes the owner-side confirm/decline, service approval and price-offer controls from that queue. Owner queue now presents paid reservations for fulfillment/chat only.
- Commit 4d5975c76ec6aee57697d69b40fa39c6f915eeda removes guest-facing owner price offers, quote accept/reject and pre-payment product quote inclusion controls. Guest booking history now displays product basket and the agent's estimate/history instead of a price-negotiation UI. Commit c310efb519aa16da7c643ac45ecf8e8872ca74f9 polishes the UI source.
- These are UI/source-level changes only. Legacy database RPCs and migration structures for offers/approvals remain in the backend; no live migration or database change was applied. The client still lacks a complete checkout/payment callback that atomically confirms the fully paid booking, recalculates the final total, and sends an owner notification. Until this is implemented and runtime-tested, owner visibility is only client-filtered by payment_status and is not a proven server notification/security gate.
- Latest source validation workflow was queued; no passing result after these commits is yet confirmed. No IPA/APK build, deployment, merge or publication was run.


## Paid-only checkout and legacy negotiation removal source pass (2026-12-26)

- Added migration `202612180018_paid_checkout_owner_fulfillment.sql`: removes old owner service-approval RPC, reservation price-offer RPC/table, owner grocery quote/decline RPCs and guest quote accept/reject/selection RPC; service catalog approval flag and reservation-service approval state are removed from the new schema path.
- Service selections are priced immediately from the enabled service catalog and included in the reservation total; no owner service approval or price offer is expected.
- Owner reservation and service-line RLS now limit owner visibility to paid bookings. Owner grocery and price-agent list RPCs filter to paid reservations. Reservation chat is restricted to after payment.
- Added migration `202612180019_atomic_shopping_estimate.sql`: a service-role-only, row-locking RPC applies the agent's product estimate into product_total and the reservation total; it rejects paid/refunded/cancelled/closed reservations.
- Updated the price-agent Edge Function to apply the 30%-marked estimate through the atomic RPC, update the private order estimate and return the total to the guest. Public product search is still an estimate; exact stock/price/fulfillment is not guaranteed.
- Removed old service approval and price negotiation client methods and catalog approval field from `lib/backend/booking_backend.dart`; main UI had no remaining direct references to those methods when inspected.
- Added a screen-by-screen Apple HIG audit matrix and iPhone/iPad accessibility test protocol in `foundation/APPLE_HIG_AUDIT.md`.
- Source read-back was performed after each GitHub write. No SQL migration was applied to a Supabase project, no payment gateway callback was configured or tested, no owner notification dispatcher/push delivery was run, and no app build/release occurred.

### Still blocked / not proven

- Click/Payme gateway callback must verify provider signature/transaction details before calling `confirm_booking_payment`. The SQL function is trusted-server-only, but no callback Edge Function, merchant credentials or runtime gateway test exists.
- `confirm_booking_payment` records confirmed payment and queues an owner notification outbox row. Actual email/push notification delivery worker and delivery status handling are not implemented.
- The complete guest UI checkout sequence is not yet wired to a real payment method; current reservation creation is still demo_unpaid until a trusted payment callback marks it paid.
- Price-agent public-source fetch/parsing has not been run against live sources in this session; exact and approximate pricing cases, unavailable products, confidence, retries and concurrency remain untested.
- The SQL migration chain has not been replayed in an isolated PostgreSQL/Supabase database. Source migration parsing in CI is pending after these latest commits.
- Apple HIG audit is started but not passed. Existing widget tests cover a few viewport sizes, not all screens or iOS accessibility behavior. Actual iPhone/iPad screenshots, VoiceOver, Dynamic Type, Reduce Motion, safe-area/gesture and performance evidence remain pending.
- The eight-screen visual master composite is not in the repository snapshot, so exact layout/crop acceptance remains blocked.
- No IPA build, merge, live migration apply, deployment, TestFlight or App Store publication has been performed or authorized.


## Active branch audit — 2026-12-26

- Active work is confined to `fix/guest-ui-safe-pass-2026-12-26`. The foundation/production branch has not been changed, merged or deployed.
- Current branch head after the validation-workflow correction: `3ad73ecf6fa34fbb828dca59dd47ddf60db4037b`.
- `.github/workflows/build-apk.yml` is the active manual IPA-only workflow on this branch. It defaults to Guest IPA only, keeps Owner IPA disabled by default, generates the Flutter iOS Runner during the workflow, and packages an **unsigned** IPA. It does not sign, upload to TestFlight, publish a release or deploy.
- The checked-in source tree does not contain an `ios/` directory. The IPA workflow creates that native project during its run; no Xcode archive or IPA has yet been produced.
- The source-validation workflow was adjusted in commit `3ad73ecf6fa34fbb828dca59dd47ddf60db4037b` to use `ubuntu-latest` for platform-independent Dart analysis/tests and `flutter analyze --no-pub --no-fatal-infos`. This does not build an IPA.
- Validation run `51976485150` failed before any workflow step ran: GitHub reports `runner_id: 0`, empty runner name and an empty steps list. The failure is therefore an Actions runner/service-level blocker, not a recorded Flutter analyzer/test failure. No green validation result is claimed.
- The failed run's log archive is unavailable from GitHub (`BlobNotFound`); no analyzer/test output can be inferred from it.
- Guest release blockers remain: live Supabase configuration and migration replay, verified payment provider callbacks and merchant credentials, verified Opto Go provider access, driver/guide end-to-end data flow, persistent diagnostics/email provider configuration, complete iPhone/iPad visual acceptance, and runtime/device tests. Refer to `foundation/REQUIREMENTS.md` and the blockers above; none are marked complete by this audit.
- No IPA build, signing, TestFlight/App Store submission, database migration apply, Edge Function deployment, merge, publication or deletion was performed.


### Follow-up changes after the active branch audit

- `supabase/functions/booking-home-price-agent/index.ts`: default grocery sourcing now checks the public Opto Go Telegram channel first. The existing public-internet fallback remains. This is **not** an official Opto Go API integration and does not verify stock or exact store prices; see `foundation/REQUIREMENTS.md`.
- `.github/workflows/build-apk.yml`: the manual Guest IPA workflow now refuses to proceed when the live Supabase project URL or public client key is absent/invalid. This prevents silently packaging a demo/offline IPA.
- `foundation/REQUIREMENTS.md`: updated the Opto Go row to distinguish source priority from verified provider integration.
- These changes are committed on the isolated working branch only. No workflow was dispatched, no IPA was built, and no Supabase migration/function was deployed.


## iOS validation runner failure investigation — 2026-12-26

- Compared the isolated iOS validation workflow with the successful foundation-validation.yml run 51960683414 on the foundation branch. Both use GitHub-hosted ubuntu-latest runners and the same Flutter setup/analyze/test toolchain; the foundation run completed all steps successfully.
- Inspected the iOS validation jobs 160706615461, retry 160707337334, and subsequent workflow run 51977938107. Each failed with runner_id: 0, no runner name, and an empty steps list. GitHub did not start a hosted runner, so there is no Dart/Flutter error output to fix in application source.
- The iOS workflow log download endpoint returned BlobNotFound; GitHub job metadata is the available evidence. The failure is upstream of checkout and Flutter setup.
- Updated .github/workflows/ios-validation.yml in commit 1188f8e017c4c5d49061b5ebb31a00329ad2015c to mirror the known-good foundation workflow concurrency control (cancel-in-progress: true) and flutter test --no-pub, reducing overlapping queued runs and keeping dependency resolution deterministic. The new run 51977938107 still failed before runner assignment (runner_id: 0, zero steps).
- Conclusion: workflow source now matches the known-good runner pattern, but the underlying GitHub-hosted runner allocation failure is not repairable from repository code. It requires GitHub Actions service/account runner availability investigation by the repository owner or GitHub Support. No analyzer/test pass is claimed.
- No build, signing, deployment, migration apply, merge or publication was performed.
