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

## Platform adaptation

The iPhone, iPad and Android TV / TV Box versions must preserve the approved design language, visual hierarchy, composition, asset identity and element proportions. Adapt only what is strictly required by screen geometry, safe areas, accessibility or TV remote operation. Record every unavoidable difference with:
- source mockup element/screen;
- platform and reason the original cannot be preserved literally;
- exact adaptation made;
- evidence that no unnecessary redesign or cropping was introduced.

No unrecorded design deviation is acceptable. TV remote focus treatment must remain consistent with the approved appearance and cannot displace or resize unrelated elements.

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
- actual screenshot evidence for every screen, not source-code inspection alone.

Pixel-level image comparison is meaningful only when the reference and implementation are rendered at the same viewport and scale. If the reference does not specify a target viewport, establish and document the matching viewport before asserting pixel-perfect completion. Do not claim universal pixel identity across different physical screens or pixel densities without evidence.

## Current status

**NOT ACCEPTED / NOT VERIFIED.** The mockup is committed at `foundation/mockup-original.PNG`, but this checklist does not claim that the current Flutter or Compose UI has been visually compared or corrected against it. Actual rendered screenshots, aligned overlays and difference reports are still required.

## Release rule

Visual fidelity remains an open release gate until every approved screen has evidence and all discrepancies have been corrected. No build, release, merge or deployment is authorized by this document.
