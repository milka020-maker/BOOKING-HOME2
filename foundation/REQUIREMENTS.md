# Requirement traceability

Status vocabulary:
- **Existing demo** — visible prototype or local-only behavior exists.
- **Foundation contract** — domain/API boundary is scaffolded here, not wired.
- **Not implemented** — no verified working implementation in the inspected source.
- **Blocked** — requires a vendor credential, official API, business decision or live backend.
- **Not runtime-verified** — requires tests/device verification; source code alone is insufficient.

| Product requirement | Current evidence / status | Foundation destination | Acceptance proof still required |
|---|---|---|---|
| Strict pixel-accurate visual reproduction | **NOT ACCEPTED / NOT VERIFIED**. Original mockup is `foundation/mockup-original.PNG`; current screens have not been proven pixel-matched | Existing Flutter + Compose frontends; mandatory gate in `foundation/VISUAL_ACCEPTANCE.md` | Screenshot evidence per screen/platform, same-viewport overlays and diff reports; correct every discrepancy, document only hard platform constraints |
| Original apartment photos / logo assets | Apartment photos exist. In-screen logo placement is **DEFERRED by explicit user instruction**; do not insert logo into the mockup UI until separately authorized. Existing launcher icon config is not approval for in-screen placement. | Existing asset pipeline | Verify exact apartment-photo identity and crops. Logo placement remains pending until explicit user approval, then verify placement against the new instruction |
| Adaptive iPhone/iPad | Flutter iOS presentation | iOS responsive presentation adapters | iPhone screenshot comparisons, safe-area and iPad responsive checks |
| Guest and owner iOS applications | Flutter role builds exist as demo | Role-aware iOS app shell and authorization | Real accounts, role isolation, Guest + Owner IPA install/signing |
| Apartment catalog and filters | Demo/static data | Catalog repository + Postgres schema | Server-backed filters, pagination, active listing permissions |
| Apartment details and photo gallery | Demo/local JSON assets | Apartment/photo entities + Storage | Owner photo upload, ordering, deletion, CDN and RLS checks |
| Availability calendar | Not a server-enforced booking lock | Availability repository + atomic RPC | Concurrent booking tests; no overlapping confirmed/held stays |
| Booking request | Demo/local flow | Booking use cases + reservation RPC | Persistent guest/owner state, correct totals and event history |
| 15-minute deadline | Product rule exists; server enforcement unverified | Server-side hold/payment expiry | Expiry worker and race-condition tests |
| Owner approval and price negotiation | UI concepts/demo only | Quote entity + offer/accept/reject RPC | Guest sees final quote; only owner can issue offer; expiry and audit verified |
| Additional services | Demo cards/prices | Service catalog and request workflow | Owner approval, service state, booking total integration |
| Driver/transfer | Requirement only / demo labels | Transport service request | Pickup/return date/time, location, passenger/contact details |
| Guide woman/man preference | Requirement only / demo labels | Guide request fields | Preference stored and visible only to authorized owner/provider |
| Products / groceries | Migration fragment references a missing table | Product order and quote module | Catalog, stock, price freshness, quote, accept/reject, cancellation |
| Opto Go sourcing and 30% markup | **PARTIAL / NOT VERIFIED**. The price-agent default now checks the public Opto Go Telegram channel first, then falls back to public internet search; this is not an official API integration and does not verify stock or exact store prices. The 30% markup is applied server-side to estimates. | ProductProvider adapter; server pricing policy | Official partner API/permission, SKU mapping, live stock/price verification, source-per-item audit and exact rounding rules |
| Guest sees only final product total | Requirement; not proven end-to-end | Guest-safe product quote projection | API/RLS tests prove base cost and markup are not exposed |
| Payment | Demo only | Click/Payme adapters + callback state machine | Merchant test accounts, callback verification, reconciliation, refunds |
| Reviews and apartment rating | Not verified as persistent backend feature | Reviews repository + aggregate | One review policy, moderation, average/count tests |
| Chat | Not verified as live persistent messaging | Conversation/message repository + Realtime | Delivery/read state, attachments, owner/guest access and push |
| Owner dashboard/tasks | Demo dashboard only | Owner operations and task scheduler | Arrival/departure/cleaning/transport reminders |
| Weather | Flutter uses Open-Meteo live call | Weather adapter with Yandex preferred | API key/plan, Bukhara forecast, cache, failure fallback |
| Competitor price monitor | UI information only; data table exists | Market provider adapters + scheduled jobs | Verified comparable listings, source URL/time, no invented prices |
| Diagnostics for every action/error | Local event list exists in Flutter | Diagnostics port, event schema and ingestion function | End-to-end events, redaction, correlation IDs, failure-path tests |
| “Посмотреть отчёт” journal | Demo report screen | Report query and export service | Persistent searchable journal and event detail |
| Automatic email reports | Not connected; Flutter source still contains old email constant | Server email provider adapter | Successful delivery to amiran.khalilov@yandex.com, retries and delivery log |
| Push notifications | Not connected | FCM/APNs adapter | Device token lifecycle, owner/guest targeting and retry tests |
| iOS app | Workflow can package unsigned IPA; no verified install on iPhone | Flutter iOS target | Signing, permissions, deep links, TestFlight/App Store acceptance |
| Android TV / TV Box | **OUT OF SCOPE for BOOKING HOME PREMIUM**; handled by the separate BOOKING HOME ULTRA project | No Premium implementation work | Do not add TV layouts, remote navigation or TV build targets to Premium |

## Non-negotiable release gates

- BOOKING HOME PREMIUM is iOS-only; Guest and Owner deliverables are IPA packages. Do not generate APKs or add Android TV adaptation to Premium.
- Android TV belongs exclusively to BOOKING HOME ULTRA.
- No IPA build before the complete approved scope is implemented and source/database/security checks pass.
- No release, merge, deployment, live payment activation or data migration without explicit user authorization.
- Preserve the current working version until the replacement is accepted.
