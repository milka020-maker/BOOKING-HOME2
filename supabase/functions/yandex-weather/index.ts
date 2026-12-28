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

Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (request.method !== "POST") return json(405, { error: "Method not allowed" });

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

  const url = new URL("https://api.open-meteo.com/v1/forecast");
  url.searchParams.set("latitude", String(latitude));
  url.searchParams.set("longitude", String(longitude));
  url.searchParams.set("models", "ecmwf_ifs");
  url.searchParams.set("current", "temperature_2m,relative_humidity_2m,apparent_temperature,is_day,weather_code,wind_speed_10m,pressure_msl");
  url.searchParams.set("daily", "weather_code,temperature_2m_max,temperature_2m_min");
  url.searchParams.set("forecast_days", String(days));
  url.searchParams.set("timezone", "Asia/Tashkent");
  url.searchParams.set("temperature_unit", "celsius");
  url.searchParams.set("wind_speed_unit", "kmh");

  try {
    const response = await fetch(url, { signal: AbortSignal.timeout(12000) });
    if (!response.ok) {
      return json(502, { error: "ECMWF Open-Meteo provider request failed", provider_status: response.status });
    }
    const data = await response.json();
    const current = data.current ?? {};
    const daily = data.daily ?? {};
    const dates = Array.isArray(daily.time) ? daily.time : [];
    const highs = Array.isArray(daily.temperature_2m_max) ? daily.temperature_2m_max : [];
    const lows = Array.isArray(daily.temperature_2m_min) ? daily.temperature_2m_min : [];
    const codes = Array.isArray(daily.weather_code) ? daily.weather_code : [];
    if (typeof current.temperature_2m !== "number" || dates.length === 0 ||
        highs.length !== dates.length || lows.length !== dates.length || codes.length !== dates.length) {
      return json(502, { error: "ECMWF provider returned an incomplete forecast" });
    }

    return json(200, {
      source: "ecmwf",
      current: current.temperature_2m,
      code: typeof current.weather_code === "number" ? current.weather_code : 3,
      isDay: current.is_day === 1,
      feelsLike: typeof current.apparent_temperature === "number" ? current.apparent_temperature : null,
      humidity: typeof current.relative_humidity_2m === "number" ? current.relative_humidity_2m : null,
      windSpeed: typeof current.wind_speed_10m === "number" ? current.wind_speed_10m : null,
      pressure: typeof current.pressure_msl === "number" ? current.pressure_msl : null,
      days: dates.map((date: string, index: number) => ({
        date,
        high: highs[index],
        low: lows[index],
        code: codes[index],
      })),
      attribution: "Weather data: ECMWF IFS via Open-Meteo (CC BY 4.0)",
      provider: "Open-Meteo",
    });
  } catch {
    return json(502, { error: "ECMWF forecast provider timed out or is unavailable" });
  }
});
