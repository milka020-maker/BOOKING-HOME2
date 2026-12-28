# BOOKING HOME PREMIUM — server configuration

## Payment endpoint

Deploy name: `booking-home-payments`

Single HTTPS endpoint for:
- Click SHOP API Prepare and Complete callbacks.
- Payme Business Merchant API JSON-RPC callbacks.
- Authenticated app requests that create a checkout URL.

Endpoint:
`https://qgzgihycyvqgltnbfyte.supabase.co/functions/v1/booking-home-payments`

Configure this same endpoint as Click Prepare URL, Click Complete URL, and Payme Merchant API endpoint.

### Required Edge Function secrets

Set these in Supabase Dashboard → Project Settings → Edge Functions → Secrets. Do not commit them to GitHub or put them in the iOS app.

| Secret | Purpose |
|---|---|
| `CLICK_MERCHANT_ID` | Click checkout link |
| `CLICK_SERVICE_ID` | Click callback identity and checkout link |
| `CLICK_SECRET_KEY` | Click SHOP API signature verification |
| `PAYME_MERCHANT_ID` | Payme checkout link |
| `PAYME_MERCHANT_KEY` | Payme Merchant API Basic authentication |
| `PAYME_ACCOUNT_FIELD` | Optional; defaults to `reservation_id`. Configure the Payme cashier account field with this exact name. |

Optional:
- `CLICK_RETURN_URL`
- `PAYME_RETURN_URL`
- `PAYME_MERCHANT_LOGIN` (defaults to `Paycom`)
- `PAYME_CHECKOUT_URL` (defaults to `https://checkout.paycom.uz`; use the provider's sandbox URL for test credentials)

### App checkout request

The signed-in app calls the function with its Supabase session:
```json
{
  "action": "create-checkout",
  "provider": "click",
  "reservation_id": "<reservation UUID>"
}
```
Use `provider: "payme"` for Payme. The server reads the booking total from Postgres and returns `checkout_url`; never send a client-calculated amount.

The app must not mark a reservation as paid when the user returns from the provider. Only a verified provider callback can confirm payment.

### Provider transaction handling

- Click signatures are verified with the SHOP API MD5 Prepare/Complete formula.
- Payme callbacks require HTTP Basic authentication and implement CheckPerformTransaction, CreateTransaction, PerformTransaction, CancelTransaction, CheckTransaction, and GetStatement.
- Provider attempts are stored in `public.booking_payment_attempts`, inaccessible to anon/authenticated roles.
- Payment confirmation and refund transitions run through server-only RPCs.
- A partial unique index permits only one pending provider attempt per reservation.
- All amounts are checked against the database total. Click amounts are converted from UZS decimal values to tiyin for the shared internal attempt ledger; Payme amounts arrive in tiyin.
- The user's browser/app redirect is not treated as proof of payment.

## Other server integrations

Set these secrets when the corresponding service is ready:

| Secret | Used by |
|---|---|
| `YANDEX_WEATHER_API_KEY` | `yandex-weather` |
| `RESEND_API_KEY` | `send-diagnostic-report` |
| `BOOKING_HOME_REPORT_FROM` | Verified sender address for diagnostic email |

## Scheduled competitor monitoring

The GitHub Actions workflow `.github/workflows/booking-home-market-monitor.yml` also requires repository Actions secrets:
- `SUPABASE_URL`
- `SUPABASE_SERVICE_ROLE_KEY`
- `BOOKING_HOME_MARKET_MONITOR_SECRET`

The same `BOOKING_HOME_MARKET_MONITOR_SECRET` must be configured as a Supabase Edge Function secret. The workflow is separate from the database expiry job.

## Automatic reservation expiry

The database cron job `booking-home-expire-unpaid-reservations` runs every five minutes. It expires both `demo_unpaid` and `pending` reservations after their server-set payment deadline.

## Verification status and remaining external setup

The payment Edge Function is deployed and its source compiles in Supabase Edge Runtime. End-to-end payment verification still requires Click and Payme merchant test credentials, their merchant dashboards configured to the endpoint above, and provider test callbacks. Weather and diagnostic email functions are deployed but require their API/sender secrets before they can call the external providers.
