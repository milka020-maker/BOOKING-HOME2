# BOOKING HOME — implementation status

Updated: 2026-12-25 — implementation session  
Working branch: `foundation/booking-home-platform`  
Production/default branch: unchanged.  
Build status: NOT STARTED — user has authorized the eventual final build, but the completion and verification gates are not yet satisfied.

## User's current instruction
Assemble the complete application architecture and begin source implementation on the isolated foundation branch. Use the approved eight-screen master image as the immutable visual reference. Add the existing welcome photo, four apartment photos and Bukhara background. The separate logo will be handled later. All screens and integrations must ultimately work, including weather. Do not send anything to a build.

## Source changes actually committed in this stage
- `lib/main.dart`: changed the four apartment catalogue entries to the original repository images and names Registan, Ark, Lyabi House, Mirzo Ulugbek; removed the remote Unsplash cover references from the catalogue/owner preview; changed the home app background to the original Bukhara background; changed the home welcome panel to the supplied `welcome-screen.JPG`; removed the old logo placeholder from the top bar; changed the diagnostic recipient to `amiran.khalilov@yandex.com`; moved the primary accent from gold to blue.
- `pubspec.yaml`: registered the original background, welcome, apartment and branding asset directories; added the HTTP package dependency.
- `foundation/ASSET_MAP.md`: records confirmed original image paths and assets still missing.
- `foundation/DESIGN_REFERENCE.md`: immutable visual specification of all eight screens and the required appearance choices.
- Weather logic in `lib/main.dart` is ported from `android-tv-ultra/app/src/main/java/com/bookinghome/ultra/MainActivity.kt` on `booking-home-ultra`. A detailed source audit and visual implementation contract is recorded in `foundation/WEATHER_INTEGRATION.md`.

## Source implementation added in the current session
- `lib/main.dart`: apartment cards now open a separate `ApartmentDetailsPage` instead of jumping directly into the booking form. The detail page uses the existing original main/interior photo pair, provides a swipe gallery, back navigation, a local favorite toggle, apartment summary, review entry point and persistent booking action.
- `lib/main.dart`: added a separate `ApartmentReviewsPage`. It deliberately does not invent review authors, avatars or review text; the existing catalog rating is identified as unverified summary data until real reviews are connected.
- `lib/main.dart`: booking date selection now uses Flutter's date-range picker and calculates nights from the selected check-in/check-out range. This is a client-side selection only; availability validation and atomic reservation holds remain unimplemented.
- `test/apartment_and_appearance_test.dart`: added widget tests for the apartment detail screen, non-fabricated reviews state and the three approved appearance choices. These tests have been committed but have NOT been executed.
- Commits: `1c9a40b6ec41e8f6a24f122237644300c7484e29` (detail/reviews destinations), `715bb480fea510130ddae56019f956bb77895463` (date range selection), `ad59f3036400064d2805b9c33e438bf507b66a29`, `4814a19eebcef520f56bcb1e3e5880c1d4c1d6a5`, `1fad792dae554058303d820e198b054c0bc04eb9` (widget tests and viewport setup correction), `94ee6dbaa3154d5e9e0d73971693f4bc91d03681` (detail widget nesting correction), and `8ec56e32201f46d256ce476b2e7e456e9198c396` (isolated validation workflow).
- GitHub source verification after the edits confirmed both new screen classes, the date picker, the widget test file and the isolated validation workflow are present on the working branch. The validation workflow runs only `flutter analyze` and `flutter test`; it contains no APK build, Gradle assemble, release upload or publication step. GitHub returned no workflow run or status check for the workflow commit, so execution is not confirmed. No Flutter analyzer, widget tests, APK build, device test or visual comparison has been run.

## Not yet implemented / not verified
- Welcome image and main background need visual crop/contrast review on actual phone/tablet/TV aspect ratios.
- Separate apartment detail galleries need to bind each interior image.
- The screen compositions still need full alignment with the eight-screen reference; current code remains a demo and contains old flows. The apartment-detail and reviews screens are not yet implemented as separate guest destinations, and the guest service-selection flow is not complete.
- Appearance preference source implementation was added to `lib/main.dart` in commits `f549f25058f3db6f7cfbe1f0f40592c16c8b2d3a` and `c3329f877394d924d198ba40db5fa5f7ae724346`: exactly three choices (Тёмная, Светлая, Как на устройстве), persisted through SharedPreferences and wired to MaterialApp theme mode. This remains UNVERIFIED until Flutter analysis, widget tests and device visual checks run; light-mode component colors still need a full contrast pass. Do not mark the requirement complete yet.
- Weather source audit completed against `booking-home-ultra`: both versions use Open-Meteo and the same four city coordinates. Flutter requests current temperature/condition/daylight plus apparent temperature, humidity, wind speed and surface pressure, and a five-day forecast. It has per-city SharedPreferences caching, a 15-minute timer, refresh on app resume, request-generation protection against stale city responses, and diagnostic logging. The current weather screen already displays these data points, but its visual composition still needs alignment to the master photo mockup (including replacing its yellow weather accent with the approved blue/neutral palette). No runtime network/offline verification has been performed.
- Supabase is not initialized in the app; backend, auth, real bookings, owner approval/price negotiation, payments, product sourcing, driver/guide, reviews, chat, reports/email and push are not yet wired end-to-end.
- Added `supabase/migrations/202612180008_backend_security_and_booking_rpcs.sql`: profile users cannot update their own role; direct authenticated reservation writes are revoked; overlapping active date ranges are rejected by a GiST exclusion constraint; guest reservation creation and owner status transitions are exposed through restricted RPCs. Source presence and grants were verified in GitHub, but SQL execution, conflict preflight, and migration replay are pending. - The existing migration set has known security gaps documented in `SECURITY_AND_DATA.md`; no database changes have been applied. A new source migration `202612180006_grocery_orders_base.sql` was added before `202612180007_guest_cart_selection.sql` to create the missing prerequisite table with RLS and no direct client table access. GitHub source and lexical migration order were verified; SQL replay and remote migration history remain unverified.
- No Flutter analysis/tests/build or Android TV build was run. No runtime behavior is claimed verified.

## External integration blockers
- Supabase: project URL and anon key/configuration are not present in the inspected source; server functions and migrations require separate review and authorization.
- Opto Go: no verified public partner API/access.
- Click/Payme: merchant credentials and callback endpoints are not present.
- Email: server-side provider credentials/configuration are not present; correct destination is set in the report contract only.
- Push: FCM/APNs credentials and device registration backend are not connected.

## Safety boundary
No build, release, merge, deployment, production database migration, deletion, or publication. Keep the current working app untouched. Work only on this isolated branch until the owner explicitly authorizes the next stage.


## Full execution tracking
- Added `foundation/WORKSTREAMS.md` with eight independently tracked workstreams: visual/app shell, catalog/details, booking/pricing, services/products, owner operations, communications/reviews/reports, platform/integrations, security/release readiness.
- The ledger preserves the exact three appearance choices (Dark, Light, As on device), original asset requirements, all booking/service/payment/report features, Android TV and strict build/change-control gates.
- No autonomous sub-agent dispatch capability is exposed by the connected GitHub workspace. No agents are claimed to have been created; work is divided into independently auditable streams and coordinated here.
- This is planning/traceability only. It does not mark the application or any unverified feature complete.
