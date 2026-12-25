# BOOKING HOME PREMIUM — Foundation workspace

This directory contains the source-level engineering foundation for the iOS-only BOOKING HOME PREMIUM app. The approved eight-screen iPhone mockup remains the visual source of truth.

Android TV is a separate product, BOOKING HOME ULTRA. Its interface, remote-navigation work and release process are outside Premium scope.

The foundation starts with platform-independent domain entities and ports while the iOS Guest and Owner variants are developed against one authoritative backend contract.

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

This is a source-level foundation scaffold, not a production-ready release. It has not been wired into a live Supabase project, built or deployed. The current Flutter client still has demo/local flows. No IPA build is authorized until the full approved scope and acceptance checks are complete.

## Next implementation sequence

1. Reconcile existing Supabase migrations before applying any database changes.
2. Implement and test the authoritative database schema, RLS and booking RPCs.
3. Connect the iOS Flutter repositories to the backend while preserving the approved iPhone layout.
4. Implement payment, products, weather, chat, notifications and diagnostics adapters.
5. Run source-level, database, integration and iOS checks.
6. Only after every agreed requirement and acceptance check is complete, request permission for the final IPA build.

No build, release, merge, deployment or data migration is authorized by this scaffold.
