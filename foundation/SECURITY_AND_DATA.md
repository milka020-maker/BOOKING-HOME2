# Security and data foundation

## Critical findings in existing SQL

The current migration set is not safe to apply as a production schema without remediation:

1. **Role escalation risk:** the profile update policy allows a user to update their own profile row, but does not prevent changing `role` from guest to owner/admin. Role changes must be performed only by a trusted server/admin function.
2. **Reservation tampering risk:** the current reservation update policy lets guest or owner update the reservation row without column-level/state-machine restrictions. A client may attempt to alter total, status or payment status. Price/status/payment transitions must be server-owned RPCs.
3. **Double booking not prevented:** the first migration explicitly leaves overlapping reservation exclusion as a future hardening step. This is a release blocker. Enforce atomic holds and non-overlap in PostgreSQL.
4. **Reservation authorization and concurrency — source hardening added, replay unverified:** `202612180008_backend_security_and_booking_rpcs.sql` removes direct profile-role updates, disables direct client reservation insert/update/delete, adds a GiST exclusion constraint for overlapping active stays, and exposes narrowly scoped guest-create and owner-status RPCs. A migration preflight must check existing overlaps before applying the exclusion constraint; no remote database was touched.

5. **Migration dependency gap — source fix added, replay unverified:** `202612180006_grocery_orders_base.sql` now creates `public.reservation_grocery_orders` immediately before `202612180007_guest_cart_selection.sql`. The table is RLS-enabled and denies direct anon/authenticated table access so supplier-side values remain behind the guest-safe RPC. A clean-database migration replay and remote migration-history comparison are still required.
6. **Profile bootstrap — source fix added, replay unverified:** migration 008 creates a `guest` profile from the Supabase Auth signup trigger. Role assignment remains outside client control.
7. **Market observations need write restrictions:** client roles must not insert or edit competitor observations; only trusted scheduled functions may write them.

8. **Forged event/service records — source hardening added, replay unverified:** migration 008 now revokes direct client writes to `reservation_events` and `reservation_services`. Event history is written by checked server RPCs; service selection must be implemented through a server-side quote/selection RPC so clients cannot forge prices or approval states. This intentionally blocks direct client service inserts until that RPC is delivered.

9. **Owner task isolation — source hardening added, replay unverified:** migration 008 now checks both `owner_id` and the reservation→apartment ownership relationship for task reads and writes. An owner cannot attach tasks to another owner's reservation by supplying a foreign reservation ID.

These are source-level findings from repository inspection. The live Supabase migration history and database policies were not accessible, so no claim is made about the current remote database state. Do not edit or apply migration history until that state is inspected.

## Required data domains

- Identity: profiles, role grants, user devices, notification preferences.
- Inventory: apartments, photos, amenities, apartment amenities, blocked dates, price history.
- Booking: holds, reservations, reservation events, cancellation-policy snapshots.
- Price negotiation: owner quotes, quote line items, quote expiry/acceptance events.
- Services: catalog, requests, approval status, transport/guide-specific details.
- Products: provider products, price/stock observations, grocery orders, quote totals, booking inclusion flag.
- Payments: payment attempts, provider references, verified callbacks, refunds and reconciliation.
- Reviews: apartment reviews, moderation state and aggregate rating.
- Messaging: conversations, participants, messages, attachments, read receipts.
- Owner operations: tasks, due times, completion status and reminder delivery.
- Diagnostics: event journal, app/device/network context, operation outcomes, report delivery log.
- Market data: source, observation time, check-in/out, guests, normalized nightly price and comparability metadata.

## Authorization rules

- Guest can read public active listings; owner can manage only owned listings.
- Guest can read/create their own reservations; owner can read reservations for owned apartments.
- Role is immutable to the user. Owner status is granted by trusted workflow.
- Every booking/quote/payment transition is validated server-side and emits an event.
- Product procurement cost, supplier discount and markup calculation are never exposed in guest-safe views.
- Chat access requires conversation membership.
- Diagnostic reports are visible only to the authorized owner/admin; secrets, tokens, card data and unnecessary personal data are redacted.
- Storage paths are scoped to owner/apartment or reservation membership with matching RLS policies.
- Edge Functions validate JWT, role, input schema, idempotency key and provider signature as appropriate.

## Booking invariants

- A hold has an expiry timestamp and cannot be renewed indefinitely by client-side calls.
- No two active holds/confirmed reservations may overlap for the same apartment.
- Owner quotes are immutable snapshots with expiry; acceptance is atomic.
- Client-supplied totals are ignored; server recalculates all amounts.
- Payment callbacks are authenticated, idempotent and reconciled against provider transaction state.
- Payment deadline and no-show policy are stored as policy snapshots; refund/forfeit decisions are applied only according to the approved policy and applicable law.
