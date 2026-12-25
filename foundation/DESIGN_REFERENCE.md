# BOOKING HOME — Master Design Reference (immutable)

**Status:** approved visual source of truth supplied by the owner on 2026-12-25.  
**Reference:** one square composite image showing eight iPhone screens and a brand footer.  
**Target:** reproduce this composition and its details; do not substitute a starter-template UI.  
**Build status:** design preparation only. This document and any design assets are not authorization to run a build, publish, deploy, merge, or replace the current working version.

## Non-negotiable design rule

The uploaded BOOKING HOME reference is the master. External projects may contribute reviewed architecture, domain logic, reusable functional modules, and implementation patterns. Their layouts, typography, colors, navigation, imagery, or branding must not override this reference. Existing BOOKING HOME UI and Android TV work must be preserved until a replacement is implemented and accepted. No wholesale template replacement.

## Global visual language

- Premium dark navy / graphite interface, with restrained translucent dark panels.
- White and soft-grey text; saturated electric/royal blue for primary actions, active states, selected dates, toggles, and navigation selection.
- Rounded cards and panels, consistent corner radii, subtle borders/shadows, compact but readable spacing.
- Photography is a major part of the interface. Keep image crops intentional and consistent with the reference; never stretch photos or let cards dominate the page.
- No gold accent theme. Gold/yellow appears only as the rating star and natural sun/weather imagery shown in the reference.
- Keep the approved Booking Home logo, original apartment photography, Bukhara background photography, and actual service photos. Do not substitute generic stock imagery.
- Typography should follow the agreed family plan: Plus Jakarta Sans for large hero headline; Manrope for titles and card headings; Inter for small UI, calendar, prices, labels and buttons. Verify actual font files and weights before marking this implemented.
- Adapt layout to iPhone, tablet, Android phone, and Android TV/TV Box. TV adaptation must preserve the same visual identity while providing visible focus states and complete D-pad navigation. Do not make touch gestures the only way to operate any TV screen.
- The mockup depicts an iPhone status area and home indicator; these are device chrome, not app controls.

## Screen 1 — Home / apartment catalogue

Composition:
1. Full-bleed Bukhara city/architectural photograph behind the page, darkened toward the lower area and edges for legibility.
2. Top row: Booking Home house-mark + wordmark at left; sunny weather glyph, +22°, and “Бухара” at right.
3. Small descriptor: “Private Apartments in Uzbekistan”.
4. Welcome block over the city photo: “Добро пожаловать в Бухару!” followed by “Комфортные апартаменты для вашего отдыха”.
5. Four apartment cards in a two-column grid. Each card has a wide apartment photo, apartment name, star rating, and nightly price. Reference examples: Registan, Ark, Lyabi House, Mirzo Ulugbek. Preserve proportional card sizing and readable text; do not let cards cover the background excessively.
6. Fixed bottom navigation with five items and icons: “Поиск”, “Погода”, “Брони”, “Профиль”, “Отчёты”. Selected item uses blue accent; inactive icons/text are light neutral.

Behavior:
- Tapping a listing opens its apartment detail.
- Weather navigation opens the dedicated weather screen.
- Bookings, profile/owner role, and reports open their corresponding sections.
- The four listings are data-driven, not hardcoded visual tiles.

## Screen 2 — Apartment details

Composition:
1. Large hero apartment photograph at the top, edge-to-edge within the content frame.
2. Overlay controls on the photo: back arrow, favorite heart, share.
3. Apartment title (“Апартаменты Registan”), rating (4.9), review count (124 отзыва), and address (“Бухара, ул. Регистан, 12”).
4. One compact row of amenity icons, matching the symbols shown: Wi-Fi, car/parking or transport, snowflake/climate, display/TV, pet/paw. Exact amenity mapping must be confirmed from the apartment data; do not invent.
5. “Галерея” section with three visible image thumbnails.
6. “Описание” heading and concise apartment description.
7. Bottom booking area: price “от $50 / ночь” at left and blue “Забронировать” action at right. It should remain accessible without obscuring content.

Behavior:
- Back returns to the catalogue and restores position.
- Gallery thumbnails open larger photos / gallery viewer.
- Favorite and share must perform real actions, not decorative taps.
- Booking action opens the date/guest/extra-services flow.
- Ratings and review count derive from actual reviews.

## Screen 3 — Booking and extra services selection

Composition:
1. Dark page with top back arrow and centered “Бронирование”.
2. Calendar panel titled “Выберите даты”; month/year header with previous/next controls; weekday labels Пн–Вс; date grid; selected check-in/check-out dates filled blue.
3. Guest row with “Гости”, minus, guest count, plus.
4. “Дополнительные услуги” section.
5. Three compact selectable rows: “Магазин — Продукты и товары”, “Водитель — Трансфер и поездки”, “Гид — Экскурсии по Бухаре”. Each row has a clear icon and right-side toggle.
6. Full-width blue “Продолжить” button at bottom.

Behavior and rules:
- Date range selection validates availability and prevents overlapping confirmed/held bookings.
- Guest count respects apartment capacity.
- Selected services persist into the booking summary and owner request.
- Do not invent dates, prices, stock, or availability. Display live/server-confirmed values.
- Payment deadline and owner approval rules remain part of the agreed business requirements, even though not all are visible in this screen.

## Screen 4 — Service details

Composition:
1. Top back arrow and title “Детали сервиса”.
2. Wide service/transport photo (the reference shows a black car in Bukhara).
3. Three vertically stacked cards: “Водитель” (transfer around the city and to airport), “Гид” (excursions around Bukhara), “Магазин” (products and goods). Each has a relevant photo/icon, concise subtitle, price at right, and selection control.
4. “Выбранные услуги” summary card with selected item, duration/quantity, and price.
5. Full-width blue “Готово” button.

Behavior:
- Service details must be real selectable products/services with price and availability from configured providers or owner approval.
- Driver choices include airport/rail/bus pickup and return, plus city driver; date/time and AM/PM details are required.
- Guide choice includes woman/man preference.
- Store products show availability; selected goods roll into the booking total.
- Guest sees the final price only; internal supplier base price and markup are not exposed.
- Existing agreed product markup rule is 30%, with Opto Go as first price/availability source and a defined fallback search process. Never pretend a provider is connected when it is not.

## Screen 5 — Owner cabinet

Composition:
1. Top back arrow and centered “Кабинет владельца”.
2. Prominent summary card “Новые брони +2”.
3. Task/event rows with circular photo thumbnails and right chevrons:
   - “Заезд завтра — Апартаменты Registan”
   - “Требуется уборка — Апартаменты Ark”
   - “Транспорт — Встреча в аэропорту”
4. Compact owner menu:
   - “Мои апартаменты”
   - “Календарь”
   - “Отчёты”
   - “Настройки”
5. Persistent bottom navigation remains visible, with “Профиль” selected.

Behavior:
- Owner can manage apartment photos, details, amenities, pricing and availability.
- Booking queue supports new requests, check-ins/check-outs, owner approval and price negotiation.
- Tasks/reminders are generated from booking dates and selected services, not static sample cards.
- Competitor-price monitoring for Bukhara is an owner-facing tool and must identify its data source and last update.

## Screen 6 — Reviews

Composition:
1. Top back arrow and centered “Отзывы”.
2. Aggregate rating “4.8”, explanatory line “на основе 124 отзывов”, and five gold/yellow stars.
3. Review cards with round author photo, author name, date, and review text. Reference examples: Анна Петрова, Игорь Соколов, Мария Иванова.
4. Full-width blue “Оставить отзыв” button.

Behavior:
- Reviews belong to an apartment and are submitted by eligible guests according to booking rules.
- Aggregate score and count are calculated from stored reviews.
- Author avatars and names must come from real user profiles or approved assets, not fabricated production data.

## Screen 7 — Weather in Bukhara

Composition:
1. Top back arrow and centered “Погода в Бухаре”.
2. Large sun icon and temperature “+22°C”.
3. Condition “Ясно” and feels-like temperature.
4. Three metric columns: humidity, wind, pressure.
5. City photo strip / weather backdrop.
6. Five-day forecast card with weekday, weather glyph, and temperature.

Behavior:
- Weather values and forecast must come from the configured live weather provider; show freshness/time and error/empty states.
- The existing product preference is Yandex Weather API. Do not silently replace it with another provider without documenting the reason and approval.
- Use accessible labels and avoid relying on color alone.

## Screen 8 — Diagnostics report

Composition:
1. Top back arrow and centered “Посмотреть отчёт”.
2. Clipboard/check illustration and success state “Отчёт отправлен!”.
3. Text explaining the application report was sent to “amiran.khalilov@yandex.com”.
4. “Открыть отчёт” action.
5. “Последние события” list with green success markers, event title, and timestamp.

Behavior:
- This is a real diagnostics journal, not a mock success screen.
- Record user actions, errors, technical context, network/API/backend context, and operation results.
- Provide a full report viewer and a separate journal view.
- Automatic email delivery is to amiran.khalilov@yandex.com for BOOKING HOME only. Never route BOOKING HOME diagnostics to AMICON recipients.
- A success message is shown only after the mail provider confirms successful delivery/acceptance. Otherwise show the actual failure and preserve the report for retry.

## Shared navigation and interaction rules

- The five bottom destinations are Search, Weather, Bookings, Profile, Reports. Keep labels and order consistent.
- Use consistent back behavior and restore scroll position when returning from detail pages.
- No dead-end scroll states. Long pages must scroll both down and back up, with controls remaining reachable.
- Primary actions are blue and full-width where the reference shows them.
- All controls need loading, disabled, empty, validation, success, and error states appropriate to their function.
- Touch, keyboard, accessibility, and Android TV remote interactions must be tested separately.
- Do not introduce extra top-right role badges, oversized CTA blocks, duplicate backgrounds, heavy liquid-glass effects, or gold accent styling not shown in the reference.

## Asset inventory — must be checked before final design integration

The composite mockup contains rendered examples, not separable original production assets. The following original files must be located in the repository or requested from the owner if absent:

1. Original transparent Booking Home logo/house mark (SVG/PNG) and wordmark.
2. Original full-resolution Bukhara background photograph used on the home screen.
3. Four apartment card cover photos: Registan, Ark, Lyabi House, Mirzo Ulugbek.
4. Full apartment galleries for each listing, not just the four cover images.
5. Service hero photograph of the black car in Bukhara.
6. Guide portrait/avatar.
7. Real review-author avatars, subject to privacy/consent.
8. Weather city/background photo and weather icon set (icons may be vector assets).
9. Amenity icon set matching the apartment detail row.
10. Owner task thumbnails (or approved reusable photo assets).

Do not replace missing originals with stock images. Report exact missing filenames/paths and request only the missing assets.

## Source project and implementation boundary

- Current repository: https://github.com/amirankhalilov020-jpg/BOOKING-HOME2
- Current isolated foundation branch: `foundation/booking-home-platform`
- Existing Flutter and native Android TV implementations must be inspected before edits.
- External candidate projects are evaluated for reusable code and architecture separately from visual design. Review the exact source file and its license before copying code. Missing/restrictive license does not prevent research, but does not grant reuse permission.
- No app build, release, deployment, merge, production database migration, or deletion until the owner explicitly authorizes the relevant step.

## Acceptance checklist

A screen is not complete merely because it resembles the screenshot. Verify:
- [ ] Layout hierarchy and proportions match the master reference.
- [ ] Correct original logo and photographs are used.
- [ ] Correct font families/weights are loaded and visibly applied.
- [ ] Dark navy/graphite surfaces and blue active states match.
- [ ] Text is readable at target phone sizes and scales correctly on tablet/TV.
- [ ] Every control has working behavior and correct state handling.
- [ ] Data shown is real or explicitly labeled as demo; no fake success.
- [ ] Back/scroll/navigation behavior works, including D-pad on TV.
- [ ] Screenshots from the running app are compared against the master reference.
- [ ] No existing working version is removed before the new version is accepted.
- [ ] All eight screens and cross-screen flows are checked.
- [ ] Build remains unstarted until all agreed implementation and verification work is complete and the owner gives the explicit build command.

## Cross-chat handoff

Treat this document as the persistent design contract for every future BOOKING HOME chat. If the user says “continue BOOKING HOME”, first read this file and the foundation status/research documents in the repository. Do not ask the user to resend the master reference or repeat these requirements. If the actual image binary is not accessible in a later session, use this document and the repository's archived reference asset if present; do not claim to have visually inspected an unavailable image.


## Settings — appearance / theme (required)

The Settings screen must expose an appearance selector with exactly these three user-facing choices:
- **Тёмная** — force the approved dark navy/graphite appearance.
- **Светлая** — use a complete light appearance with equivalent hierarchy, spacing, typography, imagery, and blue primary actions.
- **Как на устройстве** — follow the operating system's current light/dark appearance and respond when the system setting changes.

Implementation requirements:
- Persist the user's explicit choice across app restarts and account sessions according to the agreed account/device settings model.
- “Как на устройстве” must remain a real system-following mode, not a one-time copy of the current theme.
- Switching theme must update every screen and component consistently, including dialogs, calendar, cards, navigation, forms, owner cabinet, and diagnostics.
- Do not alter the approved layout or replace the brand palette when implementing the light theme; derive a coherent light counterpart from the same design system.
- Add acceptance checks for all three modes on phone, tablet, and Android TV. Verify contrast, selected/focused states, icons, status/system bars, and persistence.


## iOS platform adaptation — required, without changing the master design

The eight-screen Booking Home mockup remains the visual source of truth. Apple platform conventions are an adaptation and quality gate, not permission to replace the approved composition, brand, colors, typography or content hierarchy.

- **Safe areas:** respect the status bar, Dynamic Island, camera housing and Home indicator. Keep the approved full-bleed background behind system chrome where appropriate, while keeping text, buttons and booking controls inside safe areas.
- **Touch ergonomics:** primary and frequently used controls should have at least a 44 × 44 pt hit region, with adequate spacing. Keep bottom actions reachable by thumb and preserve the native iOS edge-swipe/back behavior.
- **Dynamic Type:** support system text-size changes without clipping, overlap, hidden prices or inaccessible actions. Reflow paired content when the available width becomes compact; do not shrink text to force a fixed mockup into every size.
- **Accessibility:** provide VoiceOver labels and meaningful reading order; expose selected, disabled, loading and error states; do not communicate availability or status by color alone. Maintain readable contrast over the photographic background.
- **Appearance:** implement the approved three settings exactly — Тёмная, Светлая, Как на устройстве — and respond to system appearance changes when the third option is selected.
- **Motion:** keep transitions short, purposeful and interruptible. Respect Reduce Motion; avoid parallax, perpetual animation, excessive blur and motion on repeated routine actions. Preserve native interactive gestures.
- **Materials:** retain Booking Home's restrained dark matte/translucent panels. Do not apply heavy Liquid Glass to content cards or use platform materials in a way that changes the approved visual identity. Any system-native treatment for navigation must remain subtle and legible.
- **Responsive layout:** test portrait and landscape, compact and regular size classes, Display Zoom and larger text. Keep the four-apartment catalogue, detail content and bottom navigation usable without horizontal scrolling or cropped controls.
- **Performance:** keep network, file and image-decoding work off the UI thread where possible; cache and size photographic assets; use lazy lists for long collections; avoid broad rebuilds and expensive full-screen blur. Profile frame hitches on real iPhone hardware before release.
- **iOS release checks:** verify app icon and launch screen, permission prompts only for features actually used, status-bar contrast, keyboard/safe-area behavior, privacy disclosures, supported iOS deployment target and signing/export configuration before the final IPA.

### Apple references used for these gates

- Human Interface Guidelines — [Designing for iOS](https://developer.apple.com/design/human-interface-guidelines/designing-for-ios/).
- Human Interface Guidelines — [Layout and safe areas](https://developer.apple.com/design/human-interface-guidelines/layout).
- Human Interface Guidelines — [Accessibility and control sizing](https://developer.apple.com/design/human-interface-guidelines/accessibility).
- Human Interface Guidelines — [Motion](https://developer.apple.com/design/human-interface-guidelines/motion).
- Human Interface Guidelines — [Materials](https://developer.apple.com/design/human-interface-guidelines/materials).
- Xcode — [Improving app responsiveness](https://developer.apple.com/documentation/xcode/improving-app-responsiveness).
- Xcode — [Improving rendering efficiency](https://developer.apple.com/documentation/xcode/improving-your-app-s-rendering-efficiency).


## App Store review and privacy gates

These are release requirements, separate from visual design:

- Provide an accessible in-app privacy policy and a matching App Store Connect privacy-policy URL. Explain collected data, purposes, third-party processors, retention and deletion.
- Any collection of usage/activity data must be clearly disclosed and explicitly consented to. The app's user-action journal is opt-in; raw touch coordinates and raw key presses must not be collected. Users must be able to turn the journal off.
- Request iOS permissions only when the related feature is used, with accurate purpose strings. Do not request location, photos, camera, microphone, contacts or tracking permission unless a real implemented feature needs it.
- If account creation is enabled, provide an in-app account-deletion flow that deletes associated account data except records that must legally be retained. A temporary deactivation option is not enough.
- If a third-party social login is introduced, review Apple's Sign in with Apple rules before enabling it. Do not add a login provider merely for appearance.
- Submit a complete, stable app with functioning backend services, reviewer access/demo account where needed, accurate screenshots and no placeholder screens or dead controls.
- Use only public iOS APIs and ensure the app runs on supported current iOS versions. Confirm privacy manifests and third-party SDK disclosures for every dependency that requires them.
- Booking Home is a real accommodation booking service, not a repackaged website or a generic template; the final app must provide complete native-feeling booking, account and support workflows.

Apple references:
- [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/), especially completeness, performance, hardware compatibility, user-activity logging and privacy.
- [Account deletion requirement](https://developer.apple.com/help/app-review/guideline-reference/5-1-1-account-deletion/).
- [Managing accounts HIG](https://developer.apple.com/design/human-interface-guidelines/managing-accounts).
