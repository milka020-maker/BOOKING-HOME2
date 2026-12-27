# BOOKING HOME PREMIUM
Private Apartments in Uzbekistan.

BOOKING HOME PREMIUM is the iOS application for iPhone, with a responsive iPad layout. Guest and Owner are separate iOS app variants. The mobile release deliverable is IPA only; APK generation is explicitly out of scope.

Android TV is a separate product: BOOKING HOME ULTRA. Do not use this repository's Premium UI work as an instruction to adapt the iOS app for TV.

The current Flutter client still contains demo/local flows. Real accounts, server-side booking locks, payments, owner approvals, products, chat, reviews and automated diagnostic email delivery are not yet verified as live integrations.

## Build policy

GitHub Actions validation runs Flutter analysis and tests without packaging an app. IPA packaging is manual-only and requires explicit user authorization. No Android APK is generated or published. The IPA workflow does not create a GitHub Release, deploy a server or delete existing artifacts.

## iOS IPA packaging and backend configuration

The manual workflow `.github/workflows/build-apk.yml` is retained under its legacy filename but now builds **both Guest and Owner iOS IPA artifacts by default**. Either variant can be disabled through the workflow inputs. The workflow generates the Flutter iOS Runner project during the run; the generated `ios/` directory is not committed to the source branch.

The workflow packages **unsigned** IPA files (`Booking-Home-Guest-iOS-unsigned.ipa` and `Booking-Home-Owner-iOS-unsigned.ipa`). Unsigned artifacts are build outputs, not App Store-ready or directly installable releases; distribution requires valid Apple signing credentials, provisioning profiles and a separate signing step. No signing credentials are embedded in the repository or workflow.

To enable the Supabase client in an authorized IPA build, configure these GitHub Actions repository secrets:

- `BOOKING_HOME_SUPABASE_URL`
- `BOOKING_HOME_SUPABASE_ANON_KEY`

The workflow passes these values as Dart compile-time defines to both app variants. If either value is absent, the app uses its existing demo/offline behavior. **Never add a Supabase service-role key, payment secret or Resend API key to the mobile app or these client secrets.** Those belong only in server-side secret storage.

The workflow runs Flutter tests and static analysis before packaging. It does not publish or deploy the app.
