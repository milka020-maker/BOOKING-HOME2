# BOOKING HOME PREMIUM — Apple/iOS design adaptation checklist
Updated: 2026-12-26
Branch: foundation/booking-home-platform
Master design: foundation/DESIGN_REFERENCE.md remains authoritative. Apple adaptation must not replace the approved Booking Home visual identity or layout.

## Source changes committed in this pass
- Added a global Cupertino theme alongside the existing Flutter theme: Apple blue primary color, iOS dark/light surfaces, Inter body text, Manrope navigation titles and Plus Jakarta Sans large titles.
- Restyled global app bars, dialogs and form fields to a consistent iOS-inspired hierarchy with centered titles, soft matte surfaces, restrained borders and rounded field/dialog corners.
- Replaced the appearance chooser's Material AlertDialog/RadioListTile stack with a CupertinoAlertDialog and compact selectable rows. The exact three approved options remain Dark, Light, and As on device.
- Existing Cupertino page transitions, Cupertino scroll behavior, Cupertino welcome CTA and SF/Cupertino navigation icons remain in place.

## Remaining implementation and verification gates — not marked complete
- Replace remaining Material interaction patterns (menus, snackbars, date/calendar controls, selection sheets, confirmation dialogs) with consistent Cupertino-style equivalents where appropriate; keep complex content accessible and avoid gratuitous native-widget duplication.
- Audit every screen against the approved eight-screen master, including welcome/catalogue, apartment details/gallery, booking/date/guest/services, service details/products, weather, booking list, profile/settings, reports and owner cabinet.
- Verify the original logo/background/apartment/service imagery and crop positions against the actual master composite. The composite image itself is not present in the repository snapshot; pixel/visual acceptance is blocked until it is attached.
- Confirm bundled variable font files and weights load on iOS; use Plus Jakarta Sans for hero, Manrope for page/card titles, Inter for UI/price/calendar/button text.
- Implement and test Dynamic Type / text scaling without clipping or broken card geometry.
- Implement VoiceOver labels, semantic order, selected-state announcements and meaningful image descriptions.
- Verify minimum touch target sizes, keyboard focus and text-field keyboard avoidance.
- Respect iOS Reduce Motion and ensure animation/transition preferences do not create disorienting effects.
- Audit safe areas, status bar, home-indicator clearance, landscape and split-view iPad behavior.
- Review iOS back-swipe gestures, scroll restoration and nested gallery navigation.
- Review dark/light/system theme colors on all surfaces; eliminate hardcoded white text or dark backgrounds that fail in light mode.
- Profile scrolling, image decoding and frame times on actual iPhone/iPad hardware; code-only optimization is not proof of smoothness.
- Run Flutter analyze, unit/widget tests and iOS-targeted CI; then compare screenshots on physical/simulator iPhone and iPad. No IPA build or release is authorized at this stage.

## Acceptance rule
A source-level style change is not visual acceptance. Each item stays pending until automated checks and/or a device screenshot or interaction test proves it. No build, deploy, merge or publication is implied by this checklist.
