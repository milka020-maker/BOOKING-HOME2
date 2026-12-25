# BOOKING HOME — Source adaptation and assembly plan

**Parent design contract:** `DESIGN_REFERENCE.md` (eight screens; immutable).  
**Research evidence:** `RESEARCH.md`.  
**Working branch:** `foundation/booking-home-platform`.  
**Scope:** preparation and source-level planning only. Do not run builds or deploy.

## 1. Product assembly decision

BOOKING HOME is not to be replaced by a Next.js web template. Current repository has:
- Flutter Guest and Owner variants for iOS (iPhone, responsive iPad).
- Android TV is a separate product, BOOKING HOME ULTRA, and is not part of Premium adaptation.
- Existing Supabase migrations and an isolated pure-Dart domain/ports scaffold under `foundation/`.

Keep the iOS Guest and Owner variants on one authoritative backend contract. Use the selected external repositories as donors for backend/domain patterns and carefully isolated workflows. All clients must call one authoritative backend contract. Do not introduce a second production database or a second authentication authority.

### Selected donors and exact roles

| Donor | Verified license | Use in BOOKING HOME | Do not import |
|---|---|---|---|
| Openfront Rental | MIT | Multi-listing/host domain patterns: quotes, reservation lifecycle, pricing, task lifecycle, guest messaging, reviews, owner reporting | Next.js storefront/dashboard UI, entire Keystone/Prisma stack, demo credentials, unreviewed payment configuration |
| OpenStay | MIT | PostgreSQL exclusion constraint pattern, reservation conflict prevention, Supabase RLS and guest check-in patterns | Single-property UI/data model as-is |
| Freshair | 0BSD | Inspect host inbox/message threading and listing-sync patterns | Clerk/Drizzle/Postmark/Mapbox stack as a wholesale replacement |
| QloApps | OSL-3.0 core; AFL-3.0 and per-module terms also apply | PMS workflow checklist and terminology only | Wholesale core or module copy without separate license/compliance decision |
| LuxeStay | Private/proprietary | No code adoption; visual reference only if useful | Code, images, fonts, brand assets |

## 2. Proposed module mapping to the eight master screens

### Screen 1 — Home / catalogue
- Existing Flutter catalogue remains the presentation host.
- Listing cards, cover photo, rating, nightly price, city background, weather badge and bottom navigation are data-driven.
- Reuse Openfront concepts for listing/property/guest-facing availability and public search; use current Booking Home repository data contract rather than adopting Keystone's GraphQL types directly.
- Asset requirement: original Bukhara background, wordmark/logo, and four original apartment covers.

### Screen 2 — Apartment detail
- The Flutter iOS client renders the same domain data using the approved iPhone composition and responsive iPad layout.
- Listing data: title, address, hero photo, amenities, gallery, description, base nightly rate, rating aggregate.
- Review aggregate must be calculated from persisted reviews; no static values in production.
- Source references: Openfront Listing model and Review model; current client components remain the rendering layer.
- Asset requirement: full-resolution hero and gallery images per apartment plus amenity icons.

### Screen 3 — Booking
- Calendar availability and booking hold must be server-authoritative.
- Adopt the OpenStay PostgreSQL EXCLUDE/GiST non-overlap pattern as a reference; reconcile with the existing Supabase migration structure before implementing.
- Inspect Openfront `createStayReservation.ts` and quote workflow for atomic reservation creation, pricing snapshot, and status transitions.
- Preserve Booking Home-specific 15-minute payment deadline, owner approval/price negotiation, cancellation/no-show rules, and selected service handoff.
- Guest count must validate against apartment capacity.
- Never rely only on a client-side calendar to prevent collisions.

### Screen 4 — Service details
- Use BOOKING HOME's own service domain, not an imported storefront UI.
- Driver: airport/rail/bus pickup and return, plus city driver; date, exact time, AM/PM, route and passenger details.
- Guide: gender preference (woman/man), date, language/route details where applicable.
- Shop: product catalogue, stock/price checks, Opto Go as first source, documented fallback, 30% markup, and final guest price only.
- Selected service/product line items attach to the reservation and owner task list.
- No provider/API should be marked connected until credentials, endpoint, legal access, failure handling and live test are verified.

### Screen 5 — Owner cabinet
- Openfront Rental is the strongest donor for owner operational concepts: reservations, listings, calendar, tasks, inbox, payment records, reviews and reports.
- Translate only the required owner workflows into Booking Home domain entities and API operations.
- Dashboard cards: new bookings, next-day check-ins, cleaning tasks, transport pickup.
- Owner can edit listing content, photos, amenities, pricing and availability.
- Keep host/owner data scoped by authorization at the backend; hiding a button is not authorization.

### Screen 6 — Reviews
- Use the donor Review entity/workflow as a pattern.
- Each review must be linked to a completed/eligible booking and an apartment.
- Store author, date, score, text, moderation status and optional image/avatar reference.
- Compute apartment average and count from persisted approved reviews.
- Prevent review spoofing and duplicate submissions.

### Screen 7 — Weather
- Retain the existing product preference for Yandex Weather API.
- Build a provider adapter behind a domain port; weather UI consumes normalized current conditions and multi-day forecast.
- Include updated-at timestamp, cache, loading/error/unavailable states and location = Bukhara.
- No silent substitution of Open-Meteo or another provider.

### Screen 8 — Diagnostics report
- Dedicated diagnostics domain and journal, not merely an email composer.
- Record action/event ID, actor/session, screen, timestamp, operation, result, error class/message, network/API/backend context, correlation ID and safe device/app context.
- Exclude secrets, tokens, full payment card data, and unnecessary personal data.
- Full report viewer plus latest-events list.
- Email report delivery to `amiran.khalilov@yandex.com` for BOOKING HOME only.
- Success state only after confirmed provider acceptance; failed delivery stays visible and retryable.
- Openfront's reporting patterns are supplemental only; diagnostics must cover the entire Booking Home client/server operation surface.

## 3. Cross-platform UI assembly

### iOS (iPhone/iPad)
- Preserve the current Flutter app as the iOS touch UI implementation.
- Create reusable theme tokens from the reference: navy/graphite surfaces, restrained translucent cards, blue active/action color, white/grey text, spacing/radii and icon sizing.
- Apply the approved bundled fonts: Plus Jakarta Sans (hero), Manrope (titles/cards), Inter (compact UI).
- Implement the eight screen compositions and route transitions without importing a donor app's visual components.
- Keep bottom navigation order and labels exactly as specified in the design contract.
- Make the iPhone composition the pixel-accuracy target; adapt only for iPad geometry and iOS accessibility.

### Android TV scope
- Android TV work belongs to the separate BOOKING HOME ULTRA project.
- Do not add TV layouts, remote navigation, focus handling or TV assets to BOOKING HOME PREMIUM.

## 4. API/domain contracts to define before wiring screens

The current domain scaffold must be expanded and aligned to one server contract for:
- Identity/session and role-scoped profiles.
- Property/listing/media/amenities/gallery.
- Availability/calendar blocks and atomic booking holds.
- Quotes, reservations, amendments, owner approval and negotiated prices.
- Payment intent/status, 15-minute expiry, receipts and cancellation/no-show transitions.
- Service catalogue, driver requests, guide requests, product orders and inventory/price observations.
- Reviews, moderation and aggregate ratings.
- Conversations, messages and notifications.
- Owner tasks/reminders, cleaning/transport/check-in operations.
- Weather provider adapter/cache.
- Diagnostics events, report assembly, email delivery and retry status.

For each operation specify: input schema, authenticated role, authorization rule, idempotency key, server-side validation, transaction boundary, error codes, audit events, and test cases.

## 5. Security and integration gates

- Inspect every existing Booking Home migration in order; do not apply migrations to a live database during this preparation.
- Resolve known risks already found in the existing source: profile role escalation possibility, broad direct reservation updates, missing atomic overlap protection, migration ordering/table existence issue, profile bootstrap behavior, and market-observation write access.
- OpenStay is a pattern reference, not proof that its policies can be pasted unchanged.
- Openfront's own QA notes include payment-provider configuration and dashboard login-recovery caveats; re-test those exact workflows before borrowing them.
- No secrets in the Flutter/Kotlin clients. Payment, email, provider credentials and privileged database operations stay server-side.
- Add idempotency to booking/payment/service operations to prevent duplicate charges and duplicate requests.
- Log all state-changing server operations with correlation IDs and safe audit context.

## 6. Asset checklist — inspect repository before asking user

| Asset | Required for | Status |
|---|---|---|
| Original transparent logo + wordmark | Home header, branding footer | Not yet verified in this pass |
| Original Bukhara background image | Home background | Not yet verified in this pass |
| Registan cover + full gallery | Catalogue/detail | Not yet verified in this pass |
| Ark cover + full gallery | Catalogue/detail | Not yet verified in this pass |
| Lyabi House cover + full gallery | Catalogue/detail | Not yet verified in this pass |
| Mirzo Ulugbek cover + full gallery | Catalogue/detail | Not yet verified in this pass |
| Black car in Bukhara service image | Service details | Not yet verified in this pass |
| Guide portrait | Service details | Not yet verified in this pass |
| Review avatars | Reviews | Need approved original images or profile avatars |
| Weather backdrop/icons | Weather | Not yet verified in this pass |
| Amenity icons | Apartment detail | Not yet verified in this pass |
| Owner task thumbnails | Owner cabinet | Need approved source assets or listing/service images |

The master composite screenshot is a visual specification, not a source from which production-resolution individual photos or a transparent logo can be extracted without quality loss. Do not use cropped screenshots as substitute assets.

## 7. Work sequence and status gates

1. [x] Read the existing repository README, Flutter manifest, current native TV entry point, and existing foundation docs before planning.
2. [x] Inspect candidate manifests/licenses and selected workflow source paths.
3. [x] Commit immutable eight-screen design contract.
4. [x] Commit expanded candidate source/license review.
5. [ ] Inspect all existing brand/photo assets and record exact repository paths.
6. [ ] Inspect all current Flutter screens/components and map each to the master design.
7. [x] Exclude Android TV adaptation from Premium; it is handled by the separate BOOKING HOME ULTRA project.
8. [ ] Design the donor extraction plan at file/function level, preserving MIT/0BSD notices.
9. [ ] Implement custom theme tokens and eight screen layouts in the isolated working branch.
10. [ ] Implement functional domain/API modules and security controls.
11. [ ] Add tests and verify each screen/flow; no build before all agreed work is ready and user authorizes it.

## 8. Explicitly not done

- No donor repository was cloned or merged into BOOKING HOME.
- No external source code has been copied into the product.
- No current app file was changed by this adaptation plan.
- No backend credentials were connected and no live database was modified.
- No build, release, merge, deployment or publication was started.
- The original uploaded composite image has not yet been archived as a binary asset in GitHub/Library; see the note in the handoff. The text specification remains available in `DESIGN_REFERENCE.md`.


## 9. Existing implementation and asset audit — inspected branch snapshot

The following findings are from direct inspection of `lib/main.dart`, `pubspec.yaml`, and the repository asset directory listings on `foundation/booking-home-platform`. This is a source review only; no application source was changed.

### Current Flutter implementation gaps against the master

- The Flutter client is concentrated in a single `lib/main.dart` file (54,378 bytes in the inspected snapshot), with the screen classes and state mixed together. Refactor only in small, verifiable stages; do not replace the whole file blindly.
- The app currently defines only three demo listings (`Old Town Courtyard`, `Silk Road Residence`, `The Minaret View`) and references external Unsplash photos. The master requires four named Bukhara apartments and local original photo assets.
- Current home content uses “Ваш следующий адрес”, “Узбекистан”, “Почувствуйте атмосферу дома”, a large search form and a large hero card. These are not the master copy/layout; remove or recompose only as part of the approved eight-screen adaptation.
- Current theme defines a lime/gold token (`lime = 0xFFE7C98A`) and terracotta; the master uses blue for active states and primary actions. Gold should remain only for rating stars/natural imagery.
- Current header expects `assets/branding/booking_home_icon.png`, but that exact file was not present in the inspected `assets/branding` directory listing.
- Current guest navigation includes an extra “Диагностика” bottom item; the master guest bottom navigation has exactly five items: Поиск, Погода, Брони, Профиль, Отчёты. Owner navigation also needs to be reconciled with the master cabinet screen.
- Current weather integration in Flutter uses Open-Meteo. The agreed provider preference is Yandex Weather; this requires an explicit adapter decision and verified API credentials before changing provider.
- Current diagnostics recipient in `lib/main.dart` is `dalida0852@gmail.com`; the required BOOKING HOME destination is `amiran.khalilov@yandex.com`. The present implementation opens an email composer and does not automatically send from a server.
- Current reports are local-device logs; the current booking and payment screens remain demo/local. Do not display the master’s “Отчёт отправлен!” success state until server-side delivery is actually confirmed.
- Current owner/guest views and booking/services flows do not yet match all eight reference screens. This must be addressed through explicit component/screen mapping, not by changing the mockup.

### Existing asset paths found

The repository already contains several original images. Their presence is verified by GitHub directory listings, but the two generically named branding images have not yet been visually identified in this review.

- Apartment images:
  - `assets/apartments/apartment-1-main.JPG`
  - `assets/apartments/apartment-1-interior.JPG`
  - `assets/apartments/apartment-2-main.JPG`
  - `assets/apartments/apartment-2-interior.JPG`
  - `assets/apartments/apartment-3-main.JPG`
  - `assets/apartments/apartment-3-interior.JPG`
  - `assets/apartments/apartment-4-main.JPG`
  - `assets/apartments/apartment-4-interior.JPG`
- Backgrounds:
  - `assets/backgrounds/booking-home-background.jpg`
  - `assets/backgrounds/welcome-screen.JPG`
- Branding folder currently contains:
  - `assets/branding/IMG_1146.jpeg`
  - `assets/branding/IMG_1190.PNG`
  - `assets/branding/.gitkeep`
- The original square premium Booking Home mark `assets/branding/IMG_1146.jpeg` is present and is configured for the iOS launcher icon. The separate in-screen transparent house-mark/wordmark remains deferred until explicitly authorized.

### Assets still not located in the inspected directories

- Dedicated black-car/Bukhara transfer image used in Screen 4.
- Guide portrait used in Screen 4.
- Approved review author avatars (unless the product will use real profile photos).
- Dedicated weather background image and weather icon set.
- Amenity icon set matching the detail screen.

- Separate transparent logo/wordmark at a known, confirmed path (the generic PNG must be inspected before treating it as the logo).

Do not ask the user to upload the apartment photos again: their original main/interior files exist at the paths above. The exact clean Bukhara background from the master image is not present as a standalone asset; the current background candidates are not equivalent. Ask only for this genuinely missing source asset and the missing transport/guide imagery after checking all repository folders and existing branding files.
