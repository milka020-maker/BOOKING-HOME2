# BOOKING HOME PREMIUM
Private Apartments in Uzbekistan.

BOOKING HOME PREMIUM is the iOS application for iPhone, with a responsive iPad layout. Guest and Owner are separate iOS app variants. The mobile release deliverable is IPA only; APK generation is explicitly out of scope.

Android TV is a separate product: BOOKING HOME ULTRA. Do not use this repository's Premium UI work as an instruction to adapt the iOS app for TV.

The current Flutter client still contains demo/local flows. Real accounts, server-side booking locks, payments, owner approvals, products, chat, reviews and automated diagnostic email delivery are not yet verified as live integrations.

## Build policy

GitHub Actions validation runs Flutter analysis and tests without packaging an app. The IPA packaging workflow is manual and must not be started until all approved requirements, security checks and visual acceptance gates are complete and the user explicitly authorizes the build stage. No APK is generated or published.
