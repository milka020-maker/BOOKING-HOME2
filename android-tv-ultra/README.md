# Booking Home Ultra (internal project name)

Native Android TV guest app, isolated in this directory and on branch `booking-home-ultra`. The existing Flutter application and `main` branch remain unchanged.

## User assets to add
- `app/src/main/res/drawable-nodpi/bg_hero.jpg`: supplied Registan terrace background.
- `app/src/main/res/drawable-nodpi/bg_hero_blur.jpg`: pre-blurred copy (generator script to be added).
- Apartment photos in `app/src/main/assets/apartments/`, then reference them in `apartments.json`.
- Inter Latin/Cyrillic and Roboto TTF files in `app/src/main/res/font/`.

No stock imagery is substituted for user assets. The initial screen uses a dark navy fallback until the supplied background is installed.

Device target: Android 12/API 31, ARMv7, remote-only navigation.