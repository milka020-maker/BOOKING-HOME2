# Target architecture

## Product surfaces

| Surface | Technology | Responsibility | Boundary |
|---|---|---|---|
| Guest mobile | Existing Flutter app | Search, apartment details, booking, services/products, chat, reviews, profile | Android + iOS |
| Owner mobile | Existing Flutter app, owner flavor | Inventory, booking approval, quote negotiation, tasks, pricing, chat, reports | Android + iOS |
| Guest TV | Existing native Kotlin / Jetpack Compose app | Remote-first discovery, apartment details, booking entry points, services, weather, guest account | Android TV / TV Box |
| Owner TV | Not yet established | Do not assume a new TV owner UI until product scope is explicitly confirmed | Blocked |
| Backend | Supabase PostgreSQL + Auth + Storage + Realtime + Edge Functions | One source of truth for every client | Server-side security |
| External integrations | Provider adapters behind Edge Functions | Payments, products, weather, email, push, market data | Secrets never in clients |

The mobile and TV frontends remain separate for now because the current TV client is native Compose and has already accumulated remote-navigation, focus-restoration and performance work. The shared domain rules and backend contracts prevent the two clients from inventing different booking or pricing behavior. Replacing the TV frontend with Flutter is not part of this scaffold.

## Dependency direction

```text
Flutter Guest / Flutter Owner / Android TV Compose
                    |
           typed repository ports
                    |
       Supabase Auth + REST/RPC + Realtime
                    |
 PostgreSQL + RLS + Storage + Edge Functions
                    |
  Click / Payme / Opto Go* / Yandex Weather /
  email provider / FCM-APNs / market sources
```

`* Opto Go partner API availability is unverified. The integration remains an adapter contract until official documentation and access are supplied.

## Core modules

1. Identity and access: guest, owner, admin; server-controlled role assignment.
2. Catalog: apartments, photos, amenities, location, listing status and owner.
3. Availability: blocked dates, booking holds, reservation overlap protection.
4. Booking: 15-minute payment/confirmation window, state machine, immutable price snapshots.
5. Price negotiation: owner offer, guest accept/reject, expiry and event history.
6. Services: transfer, driver, guide (woman/man preference), cleaning and other owner-configured services.
7. Products: provider catalog, stock/price observation, guest basket, server-calculated markup, owner quote.
8. Payments: provider checkout, callback verification, idempotency, refunds and reconciliation.
9. Reviews: apartment-specific rating/comment and server-maintained aggregates.
10. Chat: reservation-linked guest/owner conversations, message history and attachments.
11. Owner operations: arrival/departure, next-day checkout, transport and cleaning tasks.
12. Weather: location-based forecast with server cache.
13. Market intelligence: comparable public listings, source URL, observation time and normalized nightly price.
14. Diagnostics: user actions, failures, operation outcome, screen/device/network context and report journal.
15. Notifications: in-app realtime plus push/email delivery.

## Frontend architecture

### Flutter

The current single-file demo must be decomposed incrementally into:
- app shell, route map, role guards and responsive breakpoints;
- design tokens and reusable components;
- feature modules (auth, catalog, booking, services, products, chat, reviews, profile, reports, owner);
- domain use cases;
- repository interfaces and Supabase implementations;
- diagnostics middleware/interceptors.

The agreed premium dark translucent design remains the visual source of truth. Do not copy the visual design of any starter kit. Use only the user's supplied brand assets and apartment photographs. The design token layer must preserve transparent/matte panels, legible contrast, safe spacing and the approved font system.

### Android TV

Keep the existing Compose TV screen composition, assets, focus behavior and remote navigation. Add typed API/data repositories and map the same backend states into TV UI. Do not replace the existing TV design with a mobile template. All interactive controls must be D-pad reachable, focus must be visible, Back must return to the previous app destination, and long lists must restore scroll/focus.

## Backend boundary

Simple authorized reads may use Supabase client APIs under RLS. Any operation that changes booking state, price, payment state, role, inventory, quote acceptance or provider data must go through a validated SQL RPC or Edge Function. Client-supplied totals are never authoritative.

## Source of truth and time

- Money: integer UZS units in the domain; provider-specific conversion belongs in the payment adapter.
- Dates: store timestamps in UTC; booking calendar displays the property timezone (Asia/Tashkent for current Bukhara demo).
- Booking price: preserve a snapshot of nightly price, nights, services, discounts/adjustments and total at the time of offer/acceptance.
- State changes: append an immutable event/audit record.
- All expiring holds, quotes and payment windows are enforced server-side, not by client timers alone.
