const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

const conditionCodes: Record<string, number> = {
  clear: 0,
  "partly-cloudy": 2,
  cloudy: 3,
  overcast: 3,
  "light-rain": 61,
  rain: 63,
  "heavy-rain": 65,
  showers: 80,
  drizzle: 51,
  "wet-snow": 66,
  "light-snow": 71,
  snow: 73,
  "snow-showers": 85,
  hail: 77,
  thunderstorm: 95,
  "thunderstorm-with-rain": 95,
  "thunderstorm-with-hail": 96,
  "fog": 45,
};

Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (request.method !== "POST") return json(405, { error: "Method not allowed" });

  const apiKey = Deno.env.get("YANDEX_WEATHER_API_KEY");
  if (!apiKey) return json(503, { error: "Yandex Weather API key is not configured" });

  let body: { latitude?: unknown; longitude?: unknown; days?: unknown };
  try {
    body = await request.json();
  } catch {
    return json(400, { error: "Invalid JSON body" });
  }

  const latitude = Number(body.latitude);
  const longitude = Number(body.longitude);
  const days = Number(body.days ?? 7);
  if (!Number.isFinite(latitude) || latitude < -90 || latitude > 90 ||
      !Number.isFinite(longitude) || longitude < -180 || longitude > 180 ||
      !Number.isInteger(days) || days < 1 || days > 7) {
    return json(400, { error: "Invalid coordinates or forecast length" });
  }

  const url = new URL("https://api.weather.yandex.ru/v2/forecast");
  url.searchParams.set("lat", String(latitude));
  url.searchParams.set("lon", String(longitude));
  url.searchParams.set("limit", String(days));
  url.searchParams.set("hours", "false");
  url.searchParams.set("extra", "false");

  try {
    const response = await fetch(url, {
      headers: { "X-Yandex-Weather-Key": apiKey },
      signal: AbortSignal.timeout(8000),
    });
    if (!response.ok) {
      return json(response.status === 401 || response.status === 403 ? 503 : 502, {
        error: "Yandex Weather provider request failed",
        provider_status: response.status,
      });
    }
    const data = await response.json();
    const fact = data.fact ?? {};
    const forecasts = Array.isArray(data.forecasts) ? data.forecasts : [];
    if (typeof fact.temp !== "number" || forecasts.length === 0) {
      return json(502, { error: "Yandex Weather returned an incomplete forecast" });
    }

    const daysOut = forecasts.slice(0, days).map((forecast: Record<string, any>) => {
      const part = forecast.parts?.day ?? forecast.parts?.day_short ?? {};
      return {
        date: forecast.date,
        high: typeof part.temp_max === "number" ? part.temp_max : part.temp,
        low: typeof part.temp_min === "number" ? part.temp_min : part.temp,
        code: conditionCodes[String(part.condition ?? "")] ?? 3,
      };
    });

    return json(200, {
      source: "yandex",
      current: fact.temp,
      code: conditionCodes[String(fact.condition ?? "")] ?? 3,
      isDay: String(fact.daytime ?? "d") !== "n",
      feelsLike: typeof fact.feels_like === "number" ? fact.feels_like : null,
      humidity: typeof fact.humidity === "number" ? fact.humidity : null,
      windSpeed: typeof fact.wind_speed === "number" ? fact.wind_speed : null,
      pressure: typeof fact.pressure_mm === "number" ? fact.pressure_mm : null,
      days: daysOut,
    });
  } catch {
    return json(502, { error: "Yandex Weather provider timed out or is unavailable" });
  }
});
