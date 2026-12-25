# Verification plan and release gates

## Domain tests

- Date-range validation, guest count and booking price snapshots.
- Reservation state machine and quote expiry.
- 30% product markup and UZS rounding rules (after exact rounding policy is approved).
- Guest-safe projection does not contain supplier/base cost or markup.
- Diagnostic redaction removes credentials, tokens and payment data.

## Database/security tests

- Guest cannot assign owner/admin role or update role directly.
- Guest cannot modify reservation total, status or payment status directly.
- Owner cannot access another owner's apartment/reservation/tasks.
- Guest cannot read another guest's reservation, messages or product procurement cost.
- Concurrent holds for overlapping dates result in at most one active hold.
- Expired hold/quote cannot be accepted.
- Duplicate payment callbacks do not double-apply a payment.
- Grocery migration chain succeeds from a clean database and from the known remote migration baseline.

## Flutter tests

- Guest and owner route guards and session restore.
- Responsive layout snapshots at phone/tablet widths.
- Booking flow, calendar, services, product quote and chat state.
- Error/retry/offline behavior and diagnostic event capture.
- iOS-specific permissions, deep links and external checkout return.

## Android TV tests

- D-pad can reach every visible action.
- Focus is always visible and restored after opening details/sections.
- UP/DOWN scroll long content; Back returns to the previous in-app destination.
- No touch-only controls.
- 5% overscan safe area; no cropped text/panels/photos.
- Memory, FPS and jank measured on the actual Android 12 ARMv7 TV Box.

## Operational tests

- Payme/Click test callbacks, invalid signatures, duplicate callbacks, refunds and reconciliation.
- Email delivery to the Booking Home report mailbox and retry behavior.
- Push token registration/rotation and role targeting.
- Weather provider timeout/cache/stale data.
- Product provider unavailable/stock mismatch/price changes.
- Market data source failure and source provenance.

## Build policy

No build has been run as part of this foundation work. Do not run intermediate or release builds until all approved requirements and source-level checks are complete and the user explicitly authorizes the final build stage.
