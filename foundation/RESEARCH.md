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
