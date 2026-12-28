# ECMWF IFS Open Forecast Edge Function

This function requests a seven-day ECMWF IFS forecast through Open-Meteo's API. It requires no provider API key; the ECMWF model data is offered under CC BY 4.0. The proxy keeps the client response shape stable and limits requests to seven forecast days.

## Request

POST JSON:

```json
{"latitude":39.7747,"longitude":64.4286,"days":7}
```

The function validates coordinates and forecast length, uses Asia/Tashkent local dates, and returns current temperature, weather code, apparent temperature, humidity, wind, pressure, and daily high/low/code values.

## Attribution

Weather data: ECMWF IFS via Open-Meteo (CC BY 4.0). The app should retain a concise source attribution where weather data is displayed.

## Deployment

Deploy to the dedicated Booking Home Supabase project. No Yandex key or other weather-provider secret is required.
