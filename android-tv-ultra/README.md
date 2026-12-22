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
- All ten listings have photos assigned. Apartments 1–4 use their own supplied main/interior pairs; apartments 5–10 reuse the eight currently available apartment images (one image per listing) for this demo.
- Home layout follows the agreed 1280×720dp composition: no hero plate, Playfair Display two-line headline, 48×2dp accent line, Manrope subtitle and 298×192dp apartment cards.
- Every glass panel samples its own source rectangle from a single pre-blurred background bitmap; no runtime blur or per-panel bitmap crop allocation is used. A 10% dark tint is applied over the matte image.
- Remote navigation supports tab/card movement, focus restoration, long-OK apartment details, left/right photo browsing and return navigation. Back from Details restores the selected card; Back on Home returns focus to the menu, and a second Back exits.
- Extra-services grid includes transfer, tours, food/groceries and cleaning.
- Weather uses Open-Meteo for Tashkent, Samarkand, Bukhara and Khiva, with current conditions, five-day forecast and a 30-minute in-memory cache.
- Guest account stores language and the active local guest-name session in DataStore. Sign-in presets are loaded from `app/src/main/assets/guest_demo.json`; logout removes the saved guest-name session. Services are loaded from `app/src/main/assets/services.json`.
- Playfair Display variable TTF (SemiBold for headings) and Manrope variable TTF (Medium/SemiBold for all other text) are bundled. Both are used directly with no Inter or system Roboto fallback. The Playfair Display OFL license is in `app/src/main/assets/fonts/OFL-Playfair-Display.txt`.
- Background blur is generated once from the supplied background by `scripts/create_blur.py` before Gradle resource processing (18px on the 960×540 source, equivalent to 24dp at the 1280×720 display size).

## Original assets and adding apartment photos
- `app/src/main/res/drawable-nodpi/bg_hero.jpg` — supplied main background. The build workflow creates `bg_hero_blur.jpg` from this source before Gradle compilation; the app uses the original for the desktop and the generated pre-blurred copy beneath glass panels.
- `app/src/main/res/drawable-nodpi/apartment_1_main.jpg` … `apartment_4_main.jpg` — supplied main apartment photos.
- `app/src/main/res/drawable-nodpi/apartment_1_interior.jpg` … `apartment_4_interior.jpg` — supplied interior photos.
- `app/src/main/res/font/playfair_display_variable.ttf` — Playfair Display variable font, SemiBold heading face.
- `app/src/main/res/font/manrope_variable.ttf` — Manrope variable font for all non-heading text.
- `app/src/main/res/drawable-nodpi/booking_home_logo.png` — original Booking Home logo used in the top bar.
- `app/src/main/res/drawable-nodpi/booking_home_icon.jpeg` — original launcher icon.
- `app/src/main/res/drawable-nodpi/welcome_screen.jpg` — supplied welcome artwork.
- `app/src/main/assets/guest_demo.json` — local Russian/English guest sign-in presets.
- `app/src/main/assets/services.json` — local guest service catalogue.

To add new apartment photos:
1. Copy each JPG into `app/src/main/res/drawable-nodpi/` using lowercase resource-safe names, for example `apartment_5_main.jpg` and `apartment_5_interior.jpg`.
2. Add those exact file names to the corresponding apartment's `photos` array in `app/src/main/assets/apartments.json`. The first entry is used on the catalogue card; all entries are available in the apartment gallery.
3. Keep the JSON file names and JPG names identical. Do not put apartment photos in the background or welcome-image slots.

No stock apartment imagery or replacement branding is used.

## Build workflow
GitHub Actions workflow: `.github/workflows/booking-home-ultra.yml`. It supports manual dispatch (`workflow_dispatch`). A narrowly scoped push trigger is also enabled only for changes to this workflow file on `booking-home-ultra`, for an explicitly approved Debug validation run. It creates the Gradle wrapper, generates the pre-blurred background, builds only the non-debuggable Debug APK (R8 minification/resource shrinking enabled, signed with the project Debug key) and uploads it as an artifact.

**The workflow is reserved for the final APK build after source-level acceptance checks.**

## Known scope boundaries
- This is the guest-only Android TV app. No owner mode is included.
- The guest account currently persists a local guest name and language on-device. Sign-in uses local presets; it is not account authentication. There is no live booking/authentication backend endpoint defined in this Ultra specification, so confirmed booking records cannot appear until a backend contract is supplied.
- Service cards are the guest-facing service catalogue; price approval and ordering are not represented as a completed backend workflow. Device-side interaction and TV performance still require validation on a physical Android TV device.

## TV performance validation
- The diagnostic overlay is hidden by default and can be toggled with the remote MENU key. Its frame/jank counters publish at most once per second.
- Image requests use display-sized decode bounds and Coil memory/disk caching.
- Source changes alone do not establish FPS or jank acceptance. Final profiling must be recorded on the target Android 12, ARMv7, 2 GB TV box; the physical-device profile is not inferred from CI.
