# External research and reuse decisions

Research scope: open-source code, full-stack booking architecture, reusable marketplace logic, visual references and official provider documentation. A public repository is not assumed to be open-source unless a license was verified.

## Best technical references

### 1. Hotelyn — strongest architecture reference, not a code donor

- Source: https://github.com/enzoftware/hotelyn
- Stack: Flutter mobile app, Flutter staff dashboard, Dart Frog REST API, Supabase/PostgreSQL, Melos workspace, shared domain/API/UI packages.
- Relevant patterns: monorepo separation, guest/admin surfaces, typed API client, shared domain package, realtime inventory, short-lived reservation holds, concurrency-aware booking, Supabase RLS and deterministic seed data.
- Limitation: no `LICENSE` file was present in the inspected repository tree. Do not copy or redistribute its source code unless the owner supplies a license. Use only as an architectural reference.
- Code activity and feature claims must be rechecked at the source before any future adoption.
- Visual reference (separate Dribbble design, not the repository's UI and not the BOOKING HOME target): https://dribbble.com/shots/17986444-Hotelyn-Dark-Mode-Hotel-Booking-App
- Preview image: https://cdn.dribbble.com/userupload/36510199/file/original-057890802245918f5a3808720b3af34d.png?resize=4800x3600

### 2. Flutter Marketplace Template — selective code patterns permitted by MIT

- Source: https://github.com/M-P-IT-SOLUTIONS/flutter-marketplace-template
- License: MIT was verified in its `LICENSE` file. Preserve the copyright/license notice if any code is reused.
- Relevant parts: Supabase-backed auth and listing services, service interfaces, view-model separation, pagination/filtering, profile, chat and notification service patterns.
- Limitations: it is a directory/marketplace starter, not a complete short-stay booking platform. It does not provide our booking hold/price negotiation/payment rules. Its UI is not our approved design. It also contains Firebase dependencies and a sample Edge Function with a placeholder FCM access token and insufficiently demonstrated sender authorization; do not copy that function as-is.
- Decision: do not replace BOOKING HOME with this app. Reuse only individually reviewed, license-compatible patterns if they reduce implementation effort.

### 3. Free Figma Hotel Booking template — visual inventory only

- Source: https://www.freefigmatemplates.com/gallery/hotel-booking-app
- Described contents: 27 dark-themed screens including authentication, booking calendar, payment, notifications, search, apartment browsing, chat and profile.
- Type: Figma/UI template only; not an application backend or functional source code.
- License/redistribution terms: not independently confirmed. Do not copy assets into the product until terms are checked.
- Decision: use only as a checklist of common screen states, never as a replacement for the BOOKING HOME mockup.
- Preview image: https://cdn.prod.website-files.com/600b6ab92506fd10a1ca3f8a/6928441d112bd3849bc9ca66_hotel%20booking%20app%20screens.png

### 4. Horizon Hotel Booking UI Kit — paid visual reference, not required

- Source: https://ui8.net/rl-studio/products/horizon---hotel-booking-app-ui-kit
- Listed price at research time: $30.
- Described contents: 60+ iOS screens, light/dark modes, Figma variables and design system.
- Type: paid Figma UI kit; no working application code.
- Decision: not necessary for the technical foundation and not a design replacement.

## Official platform and provider sources

- Supabase Flutter quickstart: https://supabase.com/docs/guides/getting-started/quickstarts/flutter
- Supabase Dart/Flutter API: https://supabase.com/docs/reference/dart/introduction
- Flutter focus system: https://docs.flutter.dev/ui/interactivity/focus
- Android TV D-pad navigation: https://developer.android.com/training/tv/get-started/navigation
- Android TV adaptive layout guidance: https://developer.android.com/develop/adaptive-apps/guides/tv/build-adaptive-apps-for-tv
- Payme API: https://docs.payme.uz/ru/getting-started/get-started/
- Click developer documentation: https://docs.click.uz
- Click integration repository: https://github.com/click-llc/click-integration-php
- Yandex Weather API: https://yandex.com/dev/weather/doc/ru/concepts/api

## Bottom line

No reviewed single starter is suitable for wholesale adoption. Hotelyn is the strongest architectural reference but has no verified license. M&P is MIT-licensed and has useful Supabase service patterns, but it is not a booking engine and includes sample code that requires security review. The safest route is the new isolated BOOKING HOME foundation package: preserve our current UI/TV work, use the approved backend platform, and implement the business rules in our own domain and server contracts.


## Expanded candidate review — 2026-12-25

The following repositories were inspected directly through their source files and manifests. The user requested broad research; missing or restrictive licenses do not exclude a candidate from research, but code reuse still follows the actual license.

### A. Openfront Rental — primary backend/domain reference; MIT verified

- Repository: https://github.com/openshiporg/openfront-rental
- Live guest storefront: https://rental.openship.org
- Live host dashboard: https://rental.openship.org/dashboard
- Documentation: https://docs.openship.org/docs/openfront/rental
- License: MIT verified directly in both `LICENSE` and `package.json` (package version 0.1.0, `license: MIT`).
- Stack: Next.js 16.3.8, React 19, Keystone 6, GraphQL, Prisma 6, PostgreSQL, Stripe integration adapter, Nodemailer, Tailwind 4, Radix UI.
- Source tree inspected: `features/keystone/models`, `features/keystone/mutations`, `features/platform`, `features/storefront`.
- Directly relevant workflows: properties/listings, photos/media, calendar blocks, seasonal rates, pricing/fees/taxes, quotes, guest profiles, reservations, amendments, agreements, payment records, refunds, reviews, conversations/messages, property tasks, payouts, owner statements, reports.
- Source files identified for deeper module-level inspection:
  - `features/keystone/models/Listing.ts`
  - `features/keystone/mutations/createStayReservation.ts`
  - `features/keystone/mutations/transitionStayReservation.ts`
  - `features/keystone/mutations/amendConfirmedStay.ts`
  - `features/keystone/utils/propertyTaskLifecycle.ts`
  - `features/platform/calendar/actions/calendar.ts`
  - `features/platform/reservations/actions/reservations.ts`
  - `features/platform/reservations/screens/ReservationDetailPage.tsx`
  - `features/dashboard/middleware.ts`
- Strong match: this is the closest feature-domain match to BOOKING HOME among inspected candidates. It explicitly covers guest quote/reservation flow and host operations, including property tasks, inbox, pricing, payment records and reviews.
- Important QA caveat found in its own repository: an October 2026 QA audit reported a configuration where instant-book reservations could be created without payment commitment when no payment provider was active, and the host dashboard login recovery depended on configured SMTP. These are not assumed to be current production defects; they are specific documented QA findings that must be rechecked before reuse. See `audits/2026-10-23-qa.md` and `audits/2026-10-23-qa-r2.md`.
- Adaptation decision: do not transplant the Next.js storefront or dashboard UI into our Flutter/Android TV clients. Use the MIT code as a donor/reference for isolated server-side domain workflows and authorization concepts only after dependency, security, migration, and API compatibility review. Our Flutter guest/owner clients and Kotlin TV client keep their own presentation and consume one stable API contract.

### B. OpenStay — MIT booking/calendar integrity reference

- Repository: https://github.com/antsal06/openstay
- License: MIT verified in `LICENSE` and `package.json`.
- Stack: Next.js 16.2.10, React 19.2.4, Supabase/Postgres, Tailwind 4, Stripe optional, Resend optional, Vitest.
- Strengths: occupancy calendar, room booking management, guest check-in, owner/staff roles, RLS, optional payment/email, iCal channel sync. The README explicitly states double-booking prevention is enforced in PostgreSQL using an EXCLUDE/GiST constraint rather than only application logic.
- Limitation: explicitly designed for one business/property, not a multi-owner marketplace.
- Adaptation decision: borrow patterns for atomic no-overlap booking protection, server-side role policies, guest registration and calendar sync; adapt schema for multiple independent apartment listings/owners. Do not use its UI as the BOOKING HOME design.

### C. Freshair — 0BSD owner operations / messaging reference

- Repository: https://github.com/bjornpagen/freshair
- License: 0BSD verified directly in `LICENSE` and `package.json`.
- Stack: Next.js 15, React 19 RC in the inspected manifest, TypeScript, Clerk, PostgreSQL, Drizzle ORM, Tailwind 3, Mapbox, Postmark.
- Strengths claimed in README: listing import, direct guest messaging, real-time sync, owner dashboard, direct bookings.
- Limitations: host-management product rather than a full apartment marketplace; its authentication, database and email providers differ from the existing Booking Home Supabase setup.
- Adaptation decision: inspect message threading, host inbox and listing synchronization patterns selectively. Do not import Clerk/Drizzle/Postmark stack into BOOKING HOME without a separate architecture decision.

### D. QloApps — full PMS reference; OSL-3.0 / AFL-3.0

- Repository: https://github.com/Qloapps/QloApps
- Demo: https://demo.qloapps.com (credentials shown in upstream README; do not rely on demo state as production behavior).
- License: core OSL-3.0 verified in `LICENSE.md`; Webkul-authored modules carry their own applicable licenses and other modules may be AFL-3.0. Inspect every module before reuse.
- Stack: PHP 8.2+, MySQL, PrestaShop-derived MVC, Smarty, jQuery; current README lists PHP 8.2–8.5 and MySQL 5.7–8.4.
- Strengths: mature hotel PMS, booking engine, front desk, reservations and hotel website.
- Limitations: monolithic PHP/MySQL architecture, hotel-room assumptions, OSL-3.0 copyleft/source distribution obligations for derivative distributions, and module-by-module license variation. It does not align naturally with Flutter + Supabase + Kotlin TV.
- Adaptation decision: functional reference/checklist only; no wholesale import. Review individual modules and license before any extraction.

### E. LuxeStay — UI/flow reference only

- Repository: https://github.com/addynoven/LuxeStay
- Stack: React Native, Expo, Supabase.
- License: repository marked Private & Proprietary in the inspected README; do not copy code or assets without explicit permission.
- Adaptation decision: visual/navigation reference only if still useful. BOOKING HOME's own master mockup always overrides it.

### Current recommendation

1. **Primary source-code candidate:** Openfront Rental (MIT) for carefully isolated booking, reservation, pricing, guest, host-task, messaging and review domain logic.
2. **Database correctness reference:** OpenStay (MIT) for Postgres exclusion constraints, booking conflict prevention, and Supabase RLS patterns.
3. **Supplemental host messaging reference:** Freshair (0BSD) for messaging/listing-sync patterns, after verifying exact code paths.
4. **PMS research only:** QloApps, due stack mismatch and OSL/AFL license obligations.
5. **No donor UI replaces the master design.** The visual implementation remains custom to the eight-screen BOOKING HOME reference.

No external source code has been copied into BOOKING HOME by this research update.


## Additional Flutter candidate audit — 2026-12-25

### F. Hotelyn — full-stack Flutter hospitality platform; architecture reference only

- Repository: https://github.com/enzoftware/hotelyn
- README and workspace manifest inspected. Flutter mobile guest app, Flutter staff dashboard, Dart Frog REST backend, Supabase/PostgreSQL, Melos monorepo, typed API client, shared domain package and a reusable `california_ui` component library with Widgetbook.
- Relevant product patterns: guest discovery, short-lived reservation holds, concurrency-aware booking, passwordless guest OTP, staff authentication, inventory management and a shared UI component catalog.
- License check: no `LICENSE` file was found at the inspected repository root. Despite being publicly readable, this is not enough to grant permission to copy its source. **Do not transplant its code** unless an explicit compatible license is added or obtained.
- Decision: keep as a technical architecture reference only. Its separate Dribbble dark-mode preview is not our design target.

### G. StayEase — MIT Flutter + Supabase hotel app; selective review only

- Repository: https://github.com/anum-zafar/flutter-hotel-booking-app
- MIT license verified in `LICENSE`.
- README describes guest, manager and admin roles, Supabase Auth/Storage/PostgreSQL, room details, booking history, payment screenshot upload and management screens.
- Source review found `BookingService` performs direct client-side table inserts and updates for booking creation, cancellation and status changes. This is not an acceptable pattern for BOOKING HOME's protected booking state machine without a separate RLS/RPC security audit. Its review/rating feature is listed as future work.
- Decision: no wholesale adoption and no direct reuse of its booking mutation code. It may be consulted for screen/route inventory only.

### H. Hotel-Booking-App-UI — Apache-2.0 visual source

- Repository: https://github.com/MonsieurZbanowanYY/Hotel-Booking-App-UI
- Apache License 2.0 verified in `LICENSE`.
- README shows home, hotel details, dark and light mode. The project targets Flutter 2.8.1 and is a UI starter rather than a production booking backend.
- Decision: license permits adaptation subject to Apache-2.0 notice/attribution obligations, but its old framework target and visual mismatch make wholesale adoption inefficient. Reuse only a specifically reviewed component if it offers a measurable advantage.

### I. StayManager NG — MIT local hospitality demo

- Repository: https://github.com/Josephobaje/flutter-hotel-management-app
- MIT license verified. Flutter 3 / Dart 3, no third-party runtime dependencies, separate `logic.dart`, widget and domain tests.
- Scope is a standalone demo with seeded local rooms/bookings and simple occupancy/billing. It does not provide a server, authentication, marketplace or concurrent reservation protection.
- Decision: useful as a small example of keeping pure business logic testable, but not a viable application skeleton.

### Updated reuse decision

The previously recorded Openfront Rental (MIT) and OpenStay (MIT) remain stronger domain/database donors than these Flutter candidates. Hotelyn is the strongest Flutter hospitality architecture reference, but without a verified license it is not a code donor. The Apache-2.0 UI starter is too old and visually mismatched to replace our existing Flutter source. No external code or assets from these newly inspected repositories were copied into BOOKING HOME.
