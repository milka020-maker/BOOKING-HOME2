# Server-side function contracts

These are target contracts, not deployed functions. Each function must validate authentication, role, payload, idempotency and authorization before touching data.

| Function / RPC | Caller | Responsibility | Must enforce |
|---|---|---|---|
| `create-booking-hold` | Guest | Create temporary hold | Availability lock, guest count, server price, expiry, no overlap |
| `release-booking-hold` | Guest / expiry worker | Release hold | Owner/guest scope, expiry and state |
| `submit-booking-request` | Guest | Create reservation request | Server totals, policy snapshot, event |
| `owner-confirm-booking` | Owner | Confirm/decline request | Ownership, state machine, event and notifications |
| `owner-create-quote` | Owner | Propose negotiated price | Ownership, valid lines, expiry, server total |
| `guest-respond-to-quote` | Guest | Accept/reject quote | Reservation ownership, quote freshness, atomic state transition |
| `create-payment-session` | Guest | Create Payme/Click checkout | Confirmed amount, provider adapter, idempotency |
| `payment-webhook` | Provider | Verify final payment state | Provider signature/auth, duplicate callback handling, reconciliation |
| `create-service-request` | Guest | Add transfer/driver/guide/cleaning request | Valid service options, price snapshot, approval requirement |
| `create-product-quote` | Guest / scheduled job | Request Opto Go availability/pricing | Provider permission, freshness, server-only cost/markup |
| `guest-select-product-quote` | Guest | Include accepted product order in booking total | Accepted quote, ownership, atomic total update |
| `weather-forecast` | Guest / TV client | Return cached forecast | Server key, cache TTL, provider failure handling |
| `market-price-check` | Scheduled worker | Record comparable public prices | Allowed source, source URL, timestamp, normalized basis |
| `send-diagnostic-report` | Owner/admin | Email a diagnostic report | Authorized recipient, redaction, delivery log and retry |
| `register-device-token` | Authenticated user | Register push token | Device ownership and token rotation |
| `send-notification` | Trusted server | Deliver push/in-app/email event | Recipient authorization, deduplication and delivery log |

## Realtime channels

Use narrowly scoped channels for:
- reservation state changes for the guest and the apartment owner;
- quote/service approval updates;
- conversation messages for members only;
- owner task changes.

Realtime is a notification/refresh mechanism, not the authority for booking correctness. Every update is re-read under RLS or returned from a trusted function.
