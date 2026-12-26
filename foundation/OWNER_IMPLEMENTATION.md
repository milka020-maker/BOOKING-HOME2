# BOOKING HOME PREMIUM — Owner iOS implementation kickoff

Updated: 2026-12-26
Branch: `foundation/booking-home-platform`

## Authority and scope
- Owner app is an iPhone/iOS experience; Android TV and APK work are excluded.
- Owner UI must be implemented against the approved owner photo template at `assets/design-references/owner/booking-home-template.PNG`.
- Owner background is `assets/branding/owner-background/owner-background.PNG`.
- The reference composition is authoritative. Do not improvise or redesign panels, card sizes, typography, navigation, photo crops, iconography or spacing.
- In-screen logo placement remains deferred unless the user explicitly authorizes it.
- Keep existing owner operations/backend contracts and wire the approved visual design to real data; do not replace operational functionality with static mock data.

## Guest Apple-style iteration lessons to prevent repeating
- Do not move, resize, overlay or invent logo placement.
- Do not replace the approved background/banner treatment with a different crop or composition.
- Do not make apartment/owner cards oversized or let them obscure the background/reference balance.
- Do not substitute a generic opaque bottom bar for the approved translucent/glass navigation.
- Do not declare visual fidelity from source inspection alone; capture actual iOS screenshots and compare against the reference.
- Avoid broad global styling edits that silently alter the other role; Owner and Guest need role-aware visual checks.

## Initial source audit
- `lib/main.dart` currently contains both role builds and a large single-file UI.
- `OwnerPage` already loads owner reservations/tasks through `BookingBackend`, filters task rows to paid reservation IDs, and exposes completion actions.
- Current Owner dashboard contains custom glass-stat cards, chart, gradient callout and menu/task cards. These are not accepted as reference-matched until compared against the owner template.
- Existing `test/owner_dashboard_test.dart` verifies empty-server behavior and prevents fabricated booking/task data.
- Existing source currently reports backend-not-configured / owner-login-required states instead of inventing live tasks; preserve this safety behavior.
- No build or release is part of this implementation phase.

## Implementation sequence
1. Inspect the owner reference asset and map its screen regions, content hierarchy, navigation and required imagery.
2. Extract role-safe Apple/iOS visual tokens and build the owner shell to match the reference; keep guest composition unchanged.
3. Bind dashboard metrics, reservations, arrival/departure queue, approvals and task list to existing backend contracts; clearly show loading, empty, offline and error states.
4. Implement owner listing/photo/amenity management, service/product approval and pricing workflows, chat, reviews, reports and diagnostics in the agreed order.
5. Add tests for each interaction and authorization boundary; preserve real-data-only behavior.
6. Run source validation/tests only when appropriate; no IPA build until user explicitly requests it and all approved requirements are complete.
7. Visual acceptance requires actual iPhone screenshots, aligned comparison against the reference and a discrepancy/fix/retest record.

## Iteration status
- [x] Repository and current branch inspected.
- [x] Owner dashboard source and existing owner test inspected.
- [x] Owner reference and background asset paths confirmed in repository tree.
- [x] Guest visual failure modes recorded as owner guardrails.
- [ ] Owner reference image regions fully mapped.
- [ ] Owner screen implemented to reference.
- [ ] Owner feature flows wired and verified.
- [ ] iPhone visual comparison completed.
- [ ] Full owner requirement traceability and tests completed.

This is a working progress ledger. It does not claim the Owner app is complete or visually accepted.
