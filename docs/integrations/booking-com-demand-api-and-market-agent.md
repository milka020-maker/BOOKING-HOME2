# Booking.com Demand API and Booking Home Market Agent

## Two different integrations

Booking Home has two separate needs:

1. **Guest discovery/booking via Booking.com inventory.** The official Booking.com Demand API provides accommodation content, search, live availability/pricing and supported booking flows to approved Demand/Affiliate partners.
2. **Owner market intelligence.** The Market Agent compares publicly observable competitor offers for the owner's own apartment. The Demand API is not a general competitor-price scraping API and must not be represented as one.

## Official Booking.com integration prerequisites

Production Demand API access requires a registered Managed Affiliate Partner relationship, Partner Centre access after the relevant agreement, an API token and an Affiliate ID. Requests use HTTPS with `Authorization: Bearer <token>` and `X-Affiliate-Id: <id>`. Keep both credentials in Supabase Edge Function secrets, never in Flutter or Git.

The Market Agent now contains a server-side Demand API v3.3 adapter. When `BOOKING_API_TOKEN` and `BOOKING_AFFILIATE_ID` are configured, it resolves the city through `/common/autocomplete`, queries `/accommodations/search`, optionally enriches names through `/accommodations/details`, and stores returned public offer totals, currency, dates, guest count, property key and Booking.com URL. Daily runs scan cities found in saved owner sources, falling back to Bukhara, Samarkand and Tashkent. The adapter remains dormant until approved partner credentials are configured. The same API can later power Guest-side search/availability and supported booking flows, subject to the approved partner account and API version.

## Owner Market Agent

The current agent supports saved, owner-managed public HTTPS listing sources from the allow-list and extracts only structured public prices. It records source URL, city, stay dates, guest count, currency, observation time and price basis. If the source blocks access, redirects outside the allow-list, or does not expose a verifiable price, the result is recorded as unavailable rather than guessed.

Recommendations require at least three independent observations matching city, dates, guest count and currency. The rules are transparent and conservative: compare the owner's nightly price with the market median using an 8% band. The agent writes a recommendation only. It never edits an apartment price.

## Deployment

1. Apply migrations in order, including `202612170004_market_agent.sql`.
2. Deploy `market-agent` and `yandex-weather` Edge Functions.
3. Set Edge Function secrets: `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `MARKET_AGENT_CRON_SECRET`, `YANDEX_WEATHER_API_KEY`, and, after affiliate approval, `BOOKING_API_TOKEN` plus `BOOKING_AFFILIATE_ID`.
4. Store `project_url` and `market_agent_cron_secret` in Supabase Vault, then run `supabase/cron/market-agent-daily.sql`.
5. If Booking.com partner access is approved, set `BOOKING_AFFILIATE_ID` and `BOOKING_API_TOKEN` as server secrets and implement only the API capabilities granted to that account.


Official Demand API v3.3 references:
- https://developers.booking.com/demand/docs/open-api/3.3/demand-api/commonautocomplete
- https://developers.booking.com/demand/docs/open-api/3.3/demand-api/accommodations/accommodations/search
- https://developers.booking.com/demand/docs/accommodations/search-for-available-properties
