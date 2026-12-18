# Booking Home
Private Apartments in Uzbekistan.

Adaptive Android demo for phones, tablets and Android TV / TV boxes. Android TV is detected through native Leanback / Television system features. The APK includes both regular Android launcher and Android TV Leanback launcher entries.

All listings and bookings are demo data. Real payments, accounts, server booking locks, notifications, identity verification, live weather and competitor data are not connected in this visual prototype.

GitHub Actions builds one APK for Android ARM 32-bit and ARM64.

## Demo build variants

The CI workflow produces four separate demo packages:

- Booking Home Guest for Android (ARM32 + ARM64)
- Booking Home Owner for Android (ARM32 + ARM64)
- Booking Home Guest for iOS (unsigned IPA)
- Booking Home Owner for iOS (unsigned IPA)

The Android apps use separate application IDs and fixed role-specific navigation. The iOS IPAs are unsigned and require a supported per-device signing and installation process before they can run on an iPhone.

Build packages are published as prerelease assets in GitHub Releases. These are demo builds: the shared Supabase backend migration exists, but a live Supabase project and Flutter data integration are not yet configured.

Release assets are published directly by the Android and iOS jobs; CI does not depend on GitHub Actions artifact storage.
