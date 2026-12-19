# Booking Home diagnostic email delivery

The app no longer treats opening a mail composer as a successful send. It calls the authenticated Supabase Edge Function `send-diagnostic-report`, which submits the report to Resend and records the provider result in the local diagnostics journal.

## Required deployment configuration

Configure these GitHub Actions repository secrets before running **Deploy Booking Home backend**:

- `RESEND_API_KEY`: API key from Resend.
- `DIAGNOSTICS_FROM`: sender identity on a domain verified in Resend, for example `Booking Home Reports <reports@example.com>`.

The recipient is fixed server-side to the Booking Home diagnostics address configured in the Edge Function. It is not accepted from the mobile client.

The deployment workflow transfers the secrets to Supabase Edge Function secrets and deploys `send-diagnostic-report`. The function requires a valid signed-in Supabase user, limits report size, and never exposes the Resend API key to the app.

## Runtime behavior

- A successful provider response is logged as `ОТЧЁТ · ОТПРАВЛЕН` and the provider message ID is recorded.
- Authentication, configuration, network, and provider errors are logged as `ОТЧЁТ · ОШИБКА ОТПРАВКИ`.
- A provider acceptance confirms that Resend accepted the message for delivery. It is not proof that the recipient mailbox placed it in the inbox.

## Remaining activation step

The backend deployment must be run after the two secrets above are configured. Until then, the function returns a configuration error and the app must show the report as not sent.
