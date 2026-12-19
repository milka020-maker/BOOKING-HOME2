# Welcome screen background

The first-launch guest onboarding background is `welcome_bg.jpg`. Keep the Booking Home logo as a separate Flutter asset so the original mark stays crisp.

The Android CI checks that this file exists and that all 13 demo apartment photos are bundled before compiling Guest and Owner APKs.

The image is displayed edge-to-edge with `BoxFit.cover`; the app places the logo and onboarding copy as separate Flutter widgets.
