# Yandex Weather Edge Function

The function proxies the Yandex Weather forecast API so the provider key remains server-side.

## Required Supabase Edge Function secret

- `YANDEX_WEATHER_API_KEY` — API key for a Yandex Weather plan that supports the requested forecast.

## Request

POST JSON:

```json
{"latitude":39.7747,"longitude":64.4286,"days":7}
```

The function validates coordinates and caps the forecast at seven days. It returns a normalized payload used by the Flutter weather screen. The client falls back to Open-Meteo if the function or key is unavailable.

## Deployment

Deploy only to the dedicated Booking Home Supabase project after the user authorizes backend deployment. Do not put the Yandex key in the iOS app, repository, or GitHub client build secrets.
