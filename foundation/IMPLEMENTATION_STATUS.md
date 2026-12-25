# BOOKING HOME — implementation status

Updated: 2026-12-25  
Working branch: `foundation/booking-home-platform`  
Production/default branch: unchanged.  
Build status: NOT STARTED — explicitly prohibited until the user authorizes the build stage.

## User's current instruction
Assemble the complete application architecture and begin source implementation on the isolated foundation branch. Use the approved eight-screen master image as the immutable visual reference. Add the existing welcome photo, four apartment photos and Bukhara background. The separate logo will be handled later. All screens and integrations must ultimately work, including weather. Do not send anything to a build.

## Source changes actually committed in this stage
- `lib/main.dart`: changed the four apartment catalogue entries to the original repository images and names Registan, Ark, Lyabi House, Mirzo Ulugbek; removed the remote Unsplash cover references from the catalogue/owner preview; changed the home app background to the original Bukhara background; changed the home welcome panel to the supplied `welcome-screen.JPG`; removed the old logo placeholder from the top bar; changed the diagnostic recipient to `amiran.khalilov@yandex.com`; moved the primary accent from gold to blue.
- `pubspec.yaml`: registered the original background, welcome, apartment and branding asset directories; added the HTTP package dependency.
- `supabase/functions/weather-forecast/index.ts`: added a server-side Yandex Weather adapter for Bukhara. It reads `YANDEX_WEATHER_API_KEY` only from server environment, requests a five-day forecast and normalizes current conditions, feels-like temperature, humidity, wind, pressure and daily forecast.
- `foundation/ASSET_MAP.md`: records confirmed original image paths and assets still missing.
- `foundation/DESIGN_REFERENCE.md`: immutable visual specification of all eight screens and the required appearance choices.
- `foundation/ASSET_MAP.md`: exact paths for the original photos and remaining asset gaps.

## Not yet implemented / not verified
- Welcome image and main background need visual crop/contrast review on actual phone/tablet/TV aspect ratios.
- Separate apartment detail galleries need to bind each interior image.
- The screen compositions still need full alignment with the eight-screen reference; current code remains a demo and contains old flows.
- Theme setting is a required feature with exactly three options: Dark, Light, As on device. It must persist and apply across all screens and TV. This is not yet implemented.
- Weather screen now requests current temperature, apparent temperature, humidity, wind, pressure and a five-day forecast, with a Bukhara-photo hero. It still uses the existing public Open-Meteo endpoint temporarily; the new Yandex server adapter source is committed but not deployed or connected. No Yandex API key or configured server secret was found.
- Supabase is not initialized in the app; backend, auth, real bookings, owner approval/price negotiation, payments, product sourcing, driver/guide, reviews, chat, reports/email and push are not yet wired end-to-end.
- The existing migration set has known security/order gaps documented in `SECURITY_AND_DATA.md`; no database changes have been applied.
- No Flutter analysis/tests/build or Android TV build was run. No runtime behavior is claimed verified.

## External integration blockers
- Yandex Weather: server-side API key/plan and deployed weather function are required for the preferred provider.
- Supabase: project URL and anon key/configuration are not present in the inspected source; server functions and migrations require separate review and authorization.
- Opto Go: no verified public partner API/access.
- Click/Payme: merchant credentials and callback endpoints are not present.
- Email: server-side provider credentials/configuration are not present; correct destination is set in the report contract only.
- Push: FCM/APNs credentials and device registration backend are not connected.

## Safety boundary
No build, release, merge, deployment, production database migration, deletion, or publication. Keep the current working app untouched. Work only on this isolated branch until the owner explicitly authorizes the next stage.
