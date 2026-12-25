# BOOKING HOME PREMIUM
Private Apartments in Uzbekistan.

BOOKING HOME PREMIUM is the iOS application for iPhone, with a responsive iPad layout. Guest and Owner are separate iOS app variants. The mobile release deliverable is IPA only; APK generation is explicitly out of scope.

Android TV is a separate product: BOOKING HOME ULTRA. Do not use this repository's Premium UI work as an instruction to adapt the iOS app for TV.

The current Flutter client still contains demo/local flows. Real accounts, server-side booking locks, payments, owner approvals, products, chat, reviews and automated diagnostic email delivery are not yet verified as live integrations.

## Build policy

GitHub Actions validation runs Flutter analysis and tests without packaging an app. The IPA packaging workflow is manual and must not be started until all approved requirements, security checks and visual acceptance gates are complete and the user explicitly authorizes the build stage. No APK is generated or published.

## iOS IPA packaging and backend configuration

The manual workflow `.github/workflows/build-apk.yml` produces an **unsigned Guest iOS IPA by default**. The Owner IPA is an optional input and remains disabled by default because the currently requested deliverable is Guest only. It generates the Flutter iOS Runner project during the workflow run; the generated `ios/` directory is not committed to the source branch. The workflow is manual-only and has not been triggered during source validation.

To enable the Supabase client in a future authorized IPA build, configure these GitHub Actions repository secrets:

- `BOOKING_HOME_SUPABASE_URL`
- `BOOKING_HOME_SUPABASE_ANON_KEY`

The workflow passes these values as Dart compile-time defines to both app variants. If either value is absent, the app remains in its clearly labelled demo/offline mode. **Never add a Supabase service-role key, payment secret or Resend API key to the mobile app or these client secrets.** Those belong only in server-side secret storage.

No IPA build, signing, publication or deployment is performed by the foundation validation workflow.
