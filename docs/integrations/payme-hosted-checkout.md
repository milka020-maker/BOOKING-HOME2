# Payme hosted checkout for Booking Home

## Flow

- A guest can request payment only after the owner confirms the reservation.
- The mobile app calls the authenticated `payme-checkout` Edge Function with the reservation ID.
- The function reloads the reservation with the service role, verifies the guest owns it, confirms status and amount, creates/reuses one pending ledger row, signs a Payme checkout request on the server, and returns the hosted checkout URL.
- Payme sends a server-to-server callback to `payme-callback`. The callback verifies the SHA-1 signature and merchant ID, then calls the service-role-only `apply_payme_payment_status` RPC. The browser return is never treated as proof of payment. Admins can initiate a full reversal for a paid Payme transaction; the reversal is verified with Payme and the payment ledger is updated server-side.
- Reservation and payment rows contain provider references and status only. No card number, CVV, PIN or bank credentials are stored by Booking Home.

## Required Supabase Edge Function secrets

- `SUPABASE_URL`
- `SUPABASE_SERVICE_ROLE_KEY`
- `PAYME_MERCHANT_ID`
- `PAYME_SECRET_KEY`
- `PAYME_CHECKOUT_ENDPOINT` (optional; defaults to the official Payme checkout URL)
- `PAYME_CALLBACK_URL` (optional; defaults to the Supabase `payme-callback` function URL)
- `PAYME_RESPONSE_URL` (optional browser return URL configured for the deployed app/site)\n- `PAYME_REVERSE_ENDPOINT` (optional reversal endpoint override)

The `payme-callback` function has JWT verification disabled at the gateway because Payme does not send a Supabase user JWT. It authenticates callbacks using the merchant signature and merchant ID. The `payme-checkout` function keeps normal Supabase JWT verification enabled and independently checks the user session and reservation ownership.

## Amount handling

Booking Home stores reservation totals in whole UZS. Payme's UZS API amount is expressed in the smallest unit (tiyin): 1 UZS = 100 tiyin. The server converts `reservation.total` to `amount * 100` for checkout and verifies the callback amount against the same value. This conversion is based on Payme's official parameter documentation.

## Activation checklist

1. Register the operator with Payme Business and obtain the merchant ID and secret key.
2. Configure the credentials as Supabase Edge Function secrets. Never commit them to Git or put them in the app.
3. Deploy the migration and both Edge Functions.
4. Configure the Payme callback URL in the merchant dashboard if required by the account.
5. Test approved, declined, expired, duplicate callback and full-reversal flows in Payme's test environment before enabling production merchant credentials.
6. Complete reconciliation and legal/accounting review before accepting real guest payments.

Official references:
- https://docs.payme.uz/api/create-order/
- https://docs.payme.uz/api/order-parameters/
- https://docs.payme.uz/api/building-signature/
- https://docs.payme.uz/api/callbacks/
\n\nOwner payout requests are accounted for separately in `owner_payouts`. The platform commission must be configured by an admin before requests can be created. The current payout admin flow records approval and the bank transfer reference after the operator makes the transfer; automated split settlements require a separate Payme partner/merchant arrangement and are not claimed as live.\n