# BOOKING HOME PREMIUM — Pixel-accurate visual acceptance

**Authority:** `foundation/mockup-original.PNG` is the sole approved visual source of truth. A screen that merely looks similar is not accepted.

## Mandatory fidelity

For every screen and state represented in the approved reference, reproduce and verify:

- element position, bounds, dimensions, spacing, margins, padding, alignment and relative proportions;
- exact colors, opacity/translucency, gradients, background treatment, card and panel surfaces;
- shadows, blur, borders, corner radii and other visual effects;
- font family, weight, style, size, line height, letter spacing, wrapping and baseline alignment;
- exact icons, button shapes, labels, navigation structure, photos, crops, ordering and overlays;
- interaction states that affect appearance: selected, pressed, focused, disabled, loading, error and expanded/collapsed.

Do not substitute assets, icons, fonts, labels, visual effects or layout choices without explicit user approval. Do not treat developer preference, framework defaults or a platform convention as permission to redesign.

## Logo placement — explicitly deferred

The user has expressly instructed that the logo must **not** be inserted into the screen composition shown by the photo template at this stage. Do not add, reposition, scale, overlay, or imitate a logo in the mockup-based UI until the user gives a separate explicit instruction. Existing logo/branding assets and launcher-icon configuration are not permission to place the logo inside app screens. Keep this item pending and do not mark it accepted.

## Platform scope

BOOKING HOME PREMIUM is the iOS application. Pixel-level visual acceptance is performed against the iPhone reference. iPad layout may be checked as an iOS responsive variant, without changing the iPhone composition.

Android TV is explicitly out of scope for BOOKING HOME PREMIUM. Android TV is handled by the separate BOOKING HOME ULTRA project and must not drive layout, navigation, focus or asset decisions in this iOS application.

## Per-screen comparison gate

For each screen, collect and retain:
1. reference image / reference region;
2. screenshot of the actual running implementation at a documented viewport, pixel density, OS, text scale and theme;
3. same-size aligned overlay and difference image;
4. measured geometry/color comparison where applicable;
5. list of differences, fixes and retest result.

Compare at matching viewport and scale. Normalize only platform screenshot framing; do not blur, rescale individual components, recolor or otherwise manipulate the implementation screenshot to hide discrepancies.

Acceptance requires:
- no unexplained positional, size, spacing, color, opacity, typography, asset or effect differences;
- no clipped, cropped, missing, replaced or obscured approved elements;
- all deviations caused by hard platform constraints documented and explicitly accepted;
- actual screenshot evidence for every screen, not source-code inspection alone;
- logo placement remains deferred until the user explicitly authorizes it.

Pixel-level image comparison is meaningful only when the reference and implementation are rendered at the same viewport and scale. If the reference does not specify a target viewport, establish and document the matching viewport before asserting pixel-perfect completion. Do not claim universal pixel identity across different physical screens or pixel densities without evidence.

## Current status

**NOT ACCEPTED / NOT VERIFIED.** Source-level revisions now cover the home, apartment details, booking/calendar, service details, owner cabinet, reviews, weather and reports screens. The latest CI run passed Flutter analysis, widget/unit tests and domain/ports validation, but no iOS runtime screenshot, aligned overlay or pixel-difference report has been captured. Pixel-level fidelity is therefore not established. Logo placement remains deferred.

## Known asset blockers

The repository does not yet contain standalone source assets matching every photo in the master composite:
- Screen 1: the clean Bukhara city background shown in the mockup. `booking-home-background.jpg` is an apartment interior; `welcome-screen.JPG` is a precomposed welcome image with an embedded logo, not a clean background match.
- Screen 4: the black-car/Bukhara transport photo and guide portrait.
- Screen 5: the owner task-row portrait thumbnails.
- Screen 2: only the original main/interior photos are present per apartment; the third gallery thumbnail shown in the mockup is not available as a separate source image.
- A standalone transparent house-mark/wordmark matching the header is not confirmed. In-screen logo placement remains deferred.

Do not replace these with stock, generated, duplicated or guessed images. Exact image matching remains blocked until the original source assets are located or supplied.

## Release rule

Visual fidelity remains an open release gate until every approved screen has evidence and all discrepancies have been corrected. No build, release, merge or deployment is authorized by this document.
