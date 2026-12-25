# BOOKING HOME — Foundation workspace

This directory is an isolated engineering foundation prepared from the existing `booking-home-ultra` branch. It does not replace the approved BOOKING HOME design, the existing Flutter prototype, or the native Android TV implementation.

## Why this workspace exists

The repository currently contains two different client implementations:
- Flutter prototype for Android/iOS guest and owner variants.
- Native Kotlin + Jetpack Compose guest client for Android TV.

They must share one authoritative backend contract. The foundation therefore starts with platform-independent domain entities and ports, while preserving the two existing UI implementations until feature parity and visual acceptance are proven.

## Structure

- `packages/booking_home_domain` — pure Dart domain entities and invariants; no Flutter or backend dependency.
- `packages/booking_home_ports` — interfaces for repositories and external providers; no concrete credentials or vendor lock-in.
- `ARCHITECTURE.md` — target system architecture and module boundaries.
- `REQUIREMENTS.md` — traceability of the previously agreed product scope.
- `INTEGRATIONS.md` — provider adapters and verification status.
- `SECURITY_AND_DATA.md` — data model, authorization rules and audit findings.
- `EDGE_FUNCTIONS.md` — server-side function contracts.
- `TEST_PLAN.md` — verification gates.

## Important boundary

This is a source-level foundation scaffold, not a production-ready release. It has not been wired into the existing app, connected to a live Supabase project, built, or deployed. No existing application files or assets were changed by this foundation commit.

## Next implementation sequence

1. Approve the target architecture and close the unresolved provider/API questions.
2. Reconcile existing Supabase migrations before applying any database changes.
3. Implement and test the authoritative database schema, RLS and booking RPCs.
4. Connect Flutter repositories to the backend while preserving the approved mobile layout.
5. Connect the Android TV client to the same API contract without changing its accepted composition.
6. Implement payment, products, weather, chat, notifications and diagnostics adapters.
7. Run source-level, database, integration, TV remote and iOS checks.
8. Only after every agreed requirement and acceptance check is complete, request permission for the final build.

No build, release, merge, deployment or data migration is authorized by this scaffold.
