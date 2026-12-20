# Booking Home — Android TV guest app

Internal engineering workspace name: **Booking Home Ultra**. The public application name remains **Booking Home**.

This native Kotlin / Jetpack Compose project is isolated under `android-tv-ultra/` on branch `booking-home-ultra`. The existing Flutter application, its assets and `main` branch are not changed by this work.

## Platform target
- Android TV / Android 12 (API 31), landscape, Leanback launcher.
- ARMv7 only: `armeabi-v7a`.
- Remote-first navigation; touchscreen is not required.
- Kotlin, Jetpack Compose, Compose for TV dependency, Coil, DataStore.
- Release minification and resource shrinking enabled.

## Implemented guest experience
- Four navigation areas: Home, Extra services, Weather and Guest account.
- Ten bilingual apartment catalogue entries loaded from `app/src/main/assets/apartments.json`.
- The first four listings use the supplied main/interior photo pairs. The remaining six use a neutral placeholder until their real photos are supplied; no apartment photo is misrepresented as another property.
- Home layout follows the agreed 1280×720dp measurements, dark overlay, glass panels, 298×192dp apartment cards and selected-card treatment.
- Remote navigation supports tab/card movement, focus restoration, long-OK apartment details, left/right photo browsing and return navigation. Back on the Home screen does not close the launcher.
- Extra-services grid includes transfer, tours, food/groceries and cleaning.
- Weather uses Open-Meteo for Tashkent, Samarkand, Bukhara and Khiva, with current conditions, five-day forecast and a 30-minute in-memory cache.
- Guest account stores language and local guest name in DataStore; sign-in presets and logout are available.
- Inter variable TTF with Latin/Cyrillic coverage is bundled. Android system Roboto remains the fallback.
- Background blur is generated from the supplied background by `scripts/create_blur.py` before Gradle resource processing.

## Original assets
- `app/src/main/res/drawable-nodpi/bg_hero.jpg` — supplied background.
- `app/src/main/res/drawable-nodpi/apartment_1_main.jpg` … `apartment_4_main.jpg` — supplied apartment photos.
- `app/src/main/res/drawable-nodpi/apartment_1_interior.jpg` … `apartment_4_interior.jpg` — supplied interior photos.
- `app/src/main/res/font/inter_variable.ttf` — Inter variable font.
- `app/src/main/res/drawable-nodpi/booking_home_logo.png` — original Booking Home logo used in the top bar.
- `app/src/main/res/drawable-nodpi/booking_home_icon.jpeg` — original launcher icon.
- `app/src/main/res/drawable-nodpi/welcome_screen.jpg` — supplied welcome artwork, currently stored as an asset; its in-app presentation is not yet verified.

No stock apartment imagery or replacement branding is used.

## Build workflow
GitHub Actions workflow: `.github/workflows/build.yml`. It is manual-only (`workflow_dispatch`); it is not started automatically by commits. It creates the Gradle wrapper, generates the blurred background, builds debug/release APKs and uploads them as an artifact.

**The workflow has intentionally not been run during implementation.** Per project instructions, the final build is a separate authorized stage after the full source review.

## Known scope boundaries
- This is the guest-only Android TV app. No owner mode is included.
- The guest account currently persists a local guest name and language on-device. Sign-in uses local presets; it is not account authentication. There is no live booking/authentication backend endpoint defined in this Ultra specification, so confirmed booking records cannot appear until a backend contract is supplied.
- Service cards are the guest-facing service catalogue; price approval and ordering are not represented as a completed backend workflow. Device-side interaction and TV performance still require validation on a physical Android TV device.
