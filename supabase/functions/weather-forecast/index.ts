// BOOKING HOME — Yandex Weather server adapter
// Deploy only after the user authorizes backend deployment and configures YANDEX_WEATHER_API_KEY.
// Never put this key in Flutter, Android TV, or any other client.

const BUKHARA = { lat: 39.7747, lon: 64.4286 };

Deno.serve(async (request) => {
  if (request.method !== "GET") {
    return new Response(JSON.stringify({ error: "method_not_allowed" }), {
      status: 405, headers: { "content-type": "application/json" },
    });
  }

  const apiKey = Deno.env.get("YANDEX_WEATHER_API_KEY");
  if (!apiKey) {
    return new Response(JSON.stringify({
      error: "weather_provider_not_configured",
      message: "YANDEX_WEATHER_API_KEY is not configured on the server.",
    }), {
      status: 503, headers: { "content-type": "application/json" },
    });
  }

  const upstream = new URL("https://api.weather.yandex.ru/v2/forecast");
  upstream.searchParams.set("lat", String(BUKHARA.lat));
  upstream.searchParams.set("lon", String(BUKHARA.lon));
  upstream.searchParams.set("lang", "ru_RU");
  upstream.searchParams.set("limit", "5");
  upstream.searchParams.set("hours", "false");
  upstream.searchParams.set("extra", "false");

  try {
    const response = await fetch(upstream, {
      headers: { "X-Yandex-Weather-Key": apiKey },
    });
    const body = await response.text();
    if (!response.ok) {
      return new Response(JSON.stringify({
        error: "weather_provider_error",
        upstream_status: response.status,
      }), {
        status: response.status === 429 ? 503 : 502,
        headers: { "content-type": "application/json" },
      });
    }

    const data = JSON.parse(body);
    const fact = data.fact ?? {};
    const forecast = data.forecasts ?? [];
    const normalized = {
      provider: "yandex_weather",
      location: { name: "Бухара", ...BUKHARA },
      updated_at: new Date().toISOString(),
      current: {
        temperature_c: fact.temp ?? null,
        feels_like_c: fact.feels_like ?? null,
        condition: fact.condition ?? null,
        humidity_percent: fact.humidity ?? null,
        wind_speed_mps: fact.wind_speed ?? null,
        pressure_mmhg: fact.pressure_mm ?? null,
        icon: fact.icon ?? null,
      },
      forecast: forecast.map((day: any) => ({
        date: day.date ?? null,
        temperature_min_c: day.parts?.day?.temp_min ?? null,
        temperature_max_c: day.parts?.day?.temp_max ?? null,
        condition: day.parts?.day?.condition ?? null,
        icon: day.parts?.day?.icon ?? null,
        precipitation_probability: day.parts?.day?.prec_prob ?? null,
      })),
    };

    return new Response(JSON.stringify(normalized), {
      headers: {
        "content-type": "application/json",
        "cache-control": "public, max-age=900",
      },
    });
  } catch (_error) {
    return new Response(JSON.stringify({ error: "weather_upstream_unavailable" }), {
      status: 502, headers: { "content-type": "application/json" },
    });
  }
});
