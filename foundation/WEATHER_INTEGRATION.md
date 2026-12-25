# Weather integration — source audit and implementation contract

Branch: `foundation/booking-home-platform`

## Verified source in Booking Home Ultra

Source inspected:
- `android-tv-ultra/app/src/main/java/com/bookinghome/ultra/MainActivity.kt`
- Reference branch: `booking-home-ultra`

The working Ultra implementation uses the public Open-Meteo forecast endpoint directly:
`https://api.open-meteo.com/v1/forecast`

No API key is used. The source requests:
- current: `temperature_2m,weather_code,is_day`
- daily: `weather_code,temperature_2m_max,temperature_2m_min`
- `forecast_days=5`
- `timezone=auto`

City coordinate map verified in Ultra:
- Tashkent: 41.2995, 69.2401
- Samarkand: 39.6542, 66.9597
- Bukhara: 39.7747, 64.4286
- Khiva: 41.3775, 60.3649

Ultra behavior verified:
- 8-second connection and read timeouts.
- Fetch on screen state changes/city changes.
- Refresh on app resume.
- Automatic refresh every 15 minutes.
- In-memory city cache plus persistent SharedPreferences cache.
- Cached values remain visible when a refresh fails; error screen is shown only when no cache exists.
- Manual retry clears the in-memory entry and requests again.
- Weather condition code is converted to localized labels and glyphs.

## Flutter implementation audited on this branch

File: `lib/main.dart`

The Flutter WeatherPage already implements the same provider, endpoint, city coordinate map, five-day forecast and 15-minute refresh. It extends the Ultra request with the fields required by the approved BOOKING HOME weather mockup:
- `apparent_temperature` — feels-like temperature.
- `relative_humidity_2m` — humidity.
- `wind_speed_10m` — wind speed.
- `surface_pressure` — pressure.

It also includes:
- 8-second connection timeout.
- request-generation guard to prevent stale city responses overwriting newer selections.
- per-city SharedPreferences cache.
- cache restore before/after network failure.
- refresh on app resume.
- integration status and error events in AppLog.
- city selector for Tashkent, Samarkand, Bukhara and Khiva.
- weather summary, feels-like line, humidity/wind/pressure metrics and five-day forecast.

No Yandex Weather API key is required for this existing working provider. Do not replace it with an unconfigured Yandex integration.

## Visual contract — must follow approved photo mockup

The data implementation is not permission to redesign the screen. WeatherPage must be visually aligned to the weather screen in `DESIGN_REFERENCE.md`:
1. Large current temperature is the dominant visual element.
2. Weather condition icon and localized condition text are grouped with current temperature.
3. Feels-like temperature is secondary, directly associated with current conditions.
4. Humidity, wind and pressure appear together in a compact metrics row/panel.
5. Five-day forecast follows the exact hierarchy and card treatment in the reference image.
6. Keep the approved dark translucent/matte panels, original background treatment, blue active states, typography and spacing.
7. Preserve responsive behavior for iPhone and iPad. Android TV weather belongs to BOOKING HOME ULTRA.
8. No gold/yellow accent is to be introduced merely because Ultra currently uses a yellow weather glyph.

## Verification status

- [x] Inspected Ultra weather request and parsing code.
- [x] Verified Ultra city coordinates and refresh/cache behavior.
- [x] Inspected Flutter WeatherPage source on foundation branch.
- [x] Verified Flutter requests all current metrics required by the mockup.
- [x] Verified five-day forecast, per-city cache, 15-minute refresh, resume refresh and diagnostics hooks in source.
- [ ] Runtime network request verified on a device during this work session.
- [ ] Offline/cache behavior verified on a device.
- [ ] Weather screen visual geometry compared pixel-by-pixel with the original reference image.
- [ ] iPhone/iPad layout and weather states verified.
- [ ] No build was run as part of this audit.

## Next implementation steps

1. Preserve the already working Open-Meteo data path; consolidate it into the app's weather service/domain boundary without changing the endpoint contract.
2. Align the WeatherPage layout to the approved photo reference, not to the Ultra screen's older layout.
3. Add tests for response parsing, missing optional fields, city switching/stale requests, cache restore and network failure.
4. Run static/unit checks only when permitted by the project workflow; do not trigger APK builds until the user explicitly authorizes that stage.
