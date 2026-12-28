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


## Owner implementation progress — 2026-12-26

### Source changes made (awaiting current CI result and runtime verification)
- Owner build now routes to Owner Dashboard, paid confirmed Bookings, Services/Products fulfillment, Reports and Profile. Guest route list remains separate; Owner no longer opens the Guest catalogue as its initial/home tab.
- Owner iOS bottom navigation now uses the reference roles/labels: Главная, Брони, Сервисы, Отчёты, Профиль; Owner selected state uses the reference green accent. Guest blue navigation styling is role-isolated.
- Owner dashboard metrics now load real owner inventory, paid confirmed booking timestamps and public apartment review ratings. It shows apartment count, bookings this month and actual review average; no fabricated rating/count fallback.
- Owner dashboard chart changed from a 7-day demo-like chart to a current-month daily booking series with real reservation timestamps.
- Added server-backed recent reservation events and translucent OptoGo / notification header actions. The red unread badge was intentionally omitted because no unread-notification count is available.
- Owner dashboard glass cards, task cards, alert and bottom bar were adjusted toward the supplied reference translucency; quick-action card height reduced. Owner background dark overlay is lighter and role-specific. Guest background/design rules are not changed by these Owner style edits.
- Owner reservation screen displays actual status/payment values and receives only paid confirmed booking states through the owner query/RLS.
- Owner Services screen added for the authenticated owner’s actual service_catalog records: load, create, edit, price, description and enable/disable. Empty/offline states do not invent preset services.
- Owner product fulfillment now displays item-level supplier unit/line prices, selected public source host/link, confidence, approximation warning, supplier subtotal and guest estimate/margin difference. These details remain in owner-only UI; guest projections must not expose supplier cost or source internals.
- Owner screens now check the authenticated profile’s server-granted owner/admin role before loading owner records.
- Added source migration 202612180020_owner_paid_confirmed_visibility.sql to enforce paid + confirmed states in owner reservation/service/product/source views.
- Added source migration 202612180021_owner_role_enforcement.sql to role-gate owner inventory/service writes, media, task operations, market sources and privileged owner RPCs. It has not been applied to any remote database.
- Owner dashboard tests now cover the reference actions/event section and confirm that the service catalog does not display fake offers when backend configuration is missing.

### Still open — not marked complete
- Exact pixel geometry, original logo placement, icon shapes, font sizes/weights, crop and all screen states must be measured against the owner template. Logo placement remains deferred by the current visual-acceptance instruction until explicitly authorized; do not draw or substitute a logo.
- Owner reference screenshot comparison on actual iPhone and iPad; aligned overlay/diff, safe-area, Dynamic Type, VoiceOver, touch target, frame performance and scroll tests.
- Owner apartment data, image ordering/upload/delete and amenities require live Supabase RLS/storage runtime checks and a visual pass; source UI alone is not acceptance.
- Owner calendar source now uses apartment selection, server occupied ranges, owner blocked dates, month navigation and block/unblock RPC actions; still blocked on migration replay, Supabase RLS/runtime and guest-availability regression verification.
- Owner service request fulfillment, transport/guide details and reminder generation must use structured reservation-service/order records, not guest-note keyword heuristics.
- Reservation chat/reports/diagnostic journal/push and automatic email delivery require full end-to-end backend and delivery verification.
- Payment callback, idempotency, reservation confirmation, 15-minute server expiry and owner event notification remain live-integration blockers.
- Market monitor source extraction and twice-daily scheduled execution need source provenance review, migration replay and runtime tests; do not treat GitHub workflow source as proof of deployed Supabase cron.
- Re-run full Flutter analysis/widget tests, PostgreSQL migration-chain replay in an isolated DB, Deno checks, RLS/role-isolation tests and actual iOS screenshots after the current changes stabilize.
- No IPA build, signing, merge, deployment, migration apply or publication has been run or authorized.

This section records source work only. It is not a release-readiness or visual-acceptance claim.


### Additional Owner source pass
- Owner reservation records now include structured reservation_services lines, quantities, unit prices and guest-provided service details; the Owner booking screen shows these and offers forward lifecycle actions (prepare, ready, check-in, check-out) through the server RPC.
- Dashboard transport/guide reminders now use selected structured service records; product reminders use paid grocery orders/agent runs instead of keyword-scanning the free-text guest note.
- Owner calendar replaced its fixed local December demo grid with an apartment selector, live occupied ranges, server-backed blocked dates, month navigation and date open/close actions.
- Migration 202612180022_owner_calendar_blocked_dates.sql adds owner role-scoped date blocks, privacy-safe occupied-range lookup, prevents blocks overlapping active bookings, serializes owner blocking against guest booking holds, and adds blocked ranges to the guest availability RPC. The migration has not been applied remotely.
- Migration 202612180023_owner_photo_order.sql adds a role-checked atomic owner gallery-order RPC; the apartment media editor now provides up/down ordering controls alongside photo upload/delete.
- Owner status transition RPC now checks the server-granted owner/admin role in migration 021.
- Additional widget tests cover offline owner services and calendar states without fixed demo data.

These source additions still require final CI, clean-database migration replay, Supabase RLS/runtime checks and iPhone visual comparison.


## Follow-up source fixes after Owner full audit — 2026-12-26

### Verified in repository source
- [x] Owner app starts at index 0 (Главная / Owner dashboard) instead of opening Reports at index 3.
- [x] Primary Owner navigation item «Сервисы» now opens the actual Owner service catalog, not grocery/product fulfillment. Grocery fulfillment remains reachable through dashboard actions and menu links.
- [x] Owner «Отчёты» navigation and «Посмотреть отчёт» action open DiagnosticsPage, the actual event/technical journal. Report send/export remains available within that journal and the existing report screen.
- [x] Fixed malformed PostgreSQL dollar quote delimiters in migration 202612180021_owner_role_enforcement.sql for owner_update_reservation_status.

### Evidence / validation status
- Repository branch: foundation/booking-home-platform.
- Source commits: dcabd10 (Owner home/services routing), d05f0f1 (SQL function delimiter repair), 733472e (Owner report journal routing).
- The malformed function now opens with `as $$` and closes with `end; $$;` in the fetched file.
- No Flutter tests, static analysis, migration replay, app build, iOS runtime test, live Supabase operation, deployment or publication were run in this follow-up. User will perform device testing; CI/source validation remains a separate outstanding check.

### Remaining Owner blockers — not marked complete
- Payment provider integration/callbacks/idempotency and 15-minute booking expiration are not proven end-to-end.
- Real chat delivery/read state, guest/owner messaging, review submission/moderation, and push notifications are not runtime-verified.
- Product price sourcing/inventory and official OptoGo connectivity are not proven; public-web results are not verified supplier stock.
- Diagnostic server persistence, automatic email provider delivery and retry behavior are not verified end-to-end.
- Supabase RLS/storage role isolation and all migrations require isolated database replay and runtime security tests.
- Exact visual match/accessibility/performance on iPhone/iPad requires user device testing and reference comparison.
- Owner profile/settings placeholders and every remaining TODO/unimplemented route require a continued screen-by-screen code audit.
- No IPA build, production migration apply, deploy, merge or release was performed.

- [x] Owner Profile now omits Guest-only placeholder rows for favorites, language, notifications and support; retains theme/privacy plus account/session and consent controls.
- [x] Privacy disclosures updated to accurately state that Supabase Auth is present when configured, payment integration/push remain unverified or incomplete, and account deletion is not yet implemented.


## Apple visual pass — 2026-12-26
- [x] Removed all 45 custom `Border.all(...)` card/panel/container outlines from the shared Guest + Owner `lib/main.dart` UI source. Source count after change: 0.
- [x] Theme-level card outline removed; outlined-button outline disabled; dialog and snackbar outline removed; input fields use borderless `InputBorder.none` / borderless enabled and focused states.
- [x] Removed remaining report action button outline. Remaining `BorderSide` declarations are subtle separators between navigation/list regions or transparent bar edge, not enclosing card frames.
- [x] Preserved rounded translucent fills, background image treatment, existing font assets (Manrope / Inter / Plus Jakarta Sans), iOS transition and Cupertino controls. No logo/photo assets replaced.
- [ ] This is a source styling pass only, not Apple visual acceptance. Actual iPhone screenshot capture, reference overlay/diff, screen-by-screen review, safe-area/scroll/keyboard checks remain for user's runtime test. User previously reported Guest still looked Android-like; source cannot prove that the current rendered app has reached the target Apple aesthetic.
- [ ] Current push-triggered foundation validation run #457 was cancelled before Flutter setup/tests; no app build/APK/IPA was run. User asked to perform app tests personally.


### Owner reservation UX follow-up — 2026-12-26
- [x] Reservation status and payment status are rendered through Russian user-facing labels rather than raw backend enum strings.
- [x] Owner reservation queue load failures are added to the diagnostic event journal in addition to the integration health state.
- [ ] CI validation for commit 0750b8976bca8b0dd775f5124e8240ed4a412e10 is pending; no app build or live backend verification performed.

- [x] Owner reservation chat load errors are now recorded in the diagnostic journal with reservation context (commit 4554e90). The chat still requires live Supabase/auth and realtime runtime checks.


### Owner reservation action reliability fix — 2026-12-26
- [x] Prevent repeated rapid taps from submitting duplicate reservation lifecycle transitions for the same reservation. Owner queue tracks in-flight reservation IDs, disables that row's transition action and shows an activity indicator while the request is pending.
- [x] Error diagnostics now include the affected reservation ID; existing failure snackbar remains visible.
- Evidence: source commit `49ff5eac59fd346e376998d3804875119d09a1b5`; latest fetched `lib/main.dart` contains the per-reservation in-flight guard and disabled/loading button state.
- [ ] Flutter analyze/widget tests and CI result pending. No IPA/APK build or live Supabase lifecycle test performed.


### Owner service availability action reliability fix — 2026-12-26
- [x] Prevent repeated rapid switch taps from issuing concurrent enabled/disabled updates for the same service. Per-service in-flight IDs disable that switch until the server operation and refresh finish.
- [x] Failed updates log the affected service ID and continue to show user-visible error feedback.
- Evidence: source commit `6528ee508c31a889012e80d5f559d7368135463f`; fetched current `lib/main.dart` SHA `22cbb5a6c02a7a7f851c935474958bd0d48c92f2` confirms guard and disabled switch.
- [ ] Flutter analyze/widget tests and CI result pending. No APK/IPA build or live backend operation test performed.


### Owner calendar blocked-range UX fix — 2026-12-26
- [x] When reopening an owner-blocked date range fails, the error is now logged with the range ID and displayed to the owner in a snackbar instead of failing silently.
- Evidence: source commit `7b37bcaabbbd1fbf6af485365366f755d2afa2c5`; fetched `lib/main.dart` around the blocked-range removal handler confirms the ID-context log and visible failure message.
- [ ] Flutter analyze/widget tests and CI validation pending. No live Supabase calendar operation or app build performed.


## Owner source pass — event journal and paid product context — 2026-12-28

### Implemented in source
- [x] Owner grocery order cards show the linked apartment title, stay dates and guest count from the paid reservation record.
- [x] Product order status is rendered from the persisted backend `status` field; it is no longer hardcoded to «к исполнению».
- [x] Added `ownerGroceryOrderStatusLabel` and unit coverage for requested/cancelled/expired/unknown states.
- [x] Owner Dashboard's «Последние события» now uses `reservation_events` instead of re-labeling reservation rows as events.
- [x] Added `BookingBackend.loadOwnerReservationEvents`, scoped to reservation IDs returned by the owner paid-reservation query; server RLS remains the authoritative access boundary.
- [x] Added OwnerEventsPage with search over event type, message, apartment and reservation ID, plus timestamp/message details and a real offline state.
- [x] «Все события» and the dashboard bell open the event journal. Event-query errors are recorded separately without failing the other dashboard data loads.
- [x] Tests cover event labels and offline behavior without fake server events.

### Evidence
- Source commits: `73953a190fff862da7ed9eb1ec09587311f0742b`, `59e8887862468c232f7cd6610fed30cf7a55834a`, `6a7de4359c53cb638892c095ef607a12103db230`.
- Comprehensive CI: [run 52351230645](https://github.com/amelikhalilova-ux/BOOKING-HOME2/actions/runs/52351230645) — success.
- Flutter analysis passed; 38 Flutter unit/widget tests passed; PostgreSQL migration SQL syntax parsing passed; four Supabase Edge Functions passed Deno type-check; domain package analysis passed with 5 tests; ports package analysis passed.
- No IPA/APK packaging or deployment occurred.

### Remaining / blocked
- Event projection currently returns at most 100 recent events for up to 200 latest paid reservations; pagination/long-term archive is not implemented.
- Supabase project is not connected in the available session; Owner IPA workflow had empty Supabase URL/public key. No live RLS, database, Storage or Realtime operation has been verified.
- No migration was applied or replayed against a live/isolated database.
- Click/Payme provider callbacks, payment idempotency/refund lifecycle and owner notification-outbox dispatcher remain outstanding; do not claim payments or owner notifications work live.
- Push notifications, official Opto Go API, iPhone/iPad visual comparison and runtime acceptance remain blocked/pending.
- No new Owner IPA was built after these source commits.
