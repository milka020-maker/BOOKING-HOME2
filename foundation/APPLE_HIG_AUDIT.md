# BOOKING HOME PREMIUM — Apple HIG screen audit and accessibility verification plan

Date: 2026-12-26  
Branch: `foundation/booking-home-platform`  
Release target: iOS/iPhone; iPad responsive behavior is included. Android TV is a separate BOOKING HOME ULTRA project.

## Source inspection findings

- Global Flutter Material theme is retained for mixed Flutter controls; a Cupertino theme and Cupertino page-transition builder are present. This is an iOS-inspired hybrid, not yet a fully native Cupertino conversion.
- App-wide font registration is configured for bundled Manrope, Inter and Plus Jakarta Sans variable TTF assets. Runtime glyph/weight rendering on iOS remains unverified.
- The home shell uses a width breakpoint at 850 px for a rail layout and otherwise a bottom navigation bar; the content is wrapped in SafeArea and constrained to a maximum width.
- The welcome page and apartment detail use SafeArea. The apartment detail has a swipeable image PageView and tap-to-open full-screen gallery route.
- Existing tests set viewport sizes to 390×844, 430×932 and 1024×1366 and check startup/navigation without framework exceptions. This is a widget-layout smoke test only; it does not validate all screens, actual iPad split-view, Dynamic Type, VoiceOver, Reduce Motion or visual fidelity.
- A labeled Semantics button is present for the home weather chip. A complete semantic audit of the rest of the interactive elements is still needed.
- The project does not contain an available iOS simulator/Xcode runtime or physical device automation in this session. No actual iPhone/iPad screenshot, VoiceOver run, accessibility inspector, gesture test or frame-time profile is claimed.

## Screen-by-screen audit matrix

| Screen / flow | Source-level review | Remaining acceptance evidence |
|---|---|---|
| Welcome / start | SafeArea; bundled welcome artwork; Cupertino CTA | iPhone/iPad screenshots, large text, VoiceOver focus and button target |
| Apartment catalogue / search | Responsive width branch, list/card layout, bundled original apartment photos | Long titles, 200% text, landscape, dynamic card height, accessibility descriptions |
| Apartment details / photo gallery | SafeArea, responsive hero height, PageView, full-screen gallery route | Back-swipe + nested gallery exit, VoiceOver image/index labels, no clipped CTA at large text |
| Booking dates / guests / services | Source-level controls exist; selected service prices now intended to be fixed catalog prices | Calendar accessibility, text scaling, keyboard avoidance, date/price total widget tests |
| Product basket / price agent | Guest basket and price-agent request methods exist; server estimate is intended to update reservation total atomically | Live backend test, partial/unavailable pricing cases, retry/idempotency, final amount consistency |
| Weather | Existing weather chip semantics and cached forecast source | VoiceOver forecast order, dynamic text, offline/refresh states |
| Booking list / booking details / chat | Paid booking client presentation and reservation chat code exist | Backend RLS test, paid-only access, keyboard focus, message semantics, iOS swipe-back |
| Profile / appearance settings | Dark/Light/As on device choices; Cupertino chooser source | VoiceOver selected-state announcement, light/dark contrast, system appearance live switch |
| Reports / diagnostic journal | Separate reports page and user-consent diagnostics source exist | Accessibility labels for report actions, scroll/read order, report-send result announcement |
| Owner cabinet / paid fulfillment | Client filter for paid bookings and product orders | Server-side RLS/RPC proof, paid callback/outbox test, large-text and iPad layout |

## Required test protocol

1. Compare every screen against the approved eight-screen master and original supplied assets. The composite master image is not currently present in this repository snapshot; exact visual acceptance is blocked.
2. Test 320–430 px iPhone widths, portrait/landscape, 768–1366 px iPad widths, split/compact size classes and safe-area insets.
3. Test iOS text scaling at default and accessibility-large settings, with no clipped labels/buttons or fixed-height text containers.
4. Run VoiceOver through every screen and flow: logical reading order, controls announced as buttons/fields, selected and disabled state, gallery image descriptions and dynamic status announcements.
5. Test Reduce Motion with animations/transitions disabled; remove or simplify custom motion where the system preference is not respected.
6. Verify minimum 44×44 pt interactive targets, keyboard focus, text-field keyboard avoidance and home-indicator/status-bar clearance.
7. Test iOS back-swipe, modal dismissal, scroll restoration, nested gallery navigation and chat keyboard dismissal.
8. Check dark, light and system appearance for contrast and hardcoded colors.
9. Profile image decode, scroll smoothness and frame times on real iPhone/iPad; CI/widget layout tests are not a substitute.
10. Capture screenshots and accessibility results for the acceptance record; fix issues and rerun tests before any final IPA stage.

## Current status

**Audit started; not passed.** Source findings above are documented. Full Apple HIG acceptance and iPhone/iPad verification remain pending actual simulator/device evidence and the complete visual master reference.
