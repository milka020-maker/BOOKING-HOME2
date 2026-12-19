import { serve } from "https://deno.land/std@0.224.0/http/server.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...corsHeaders, "Content-Type": "application/json" } });

serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const apiKey = Deno.env.get("YANDEX_WEATHER_API_KEY");
  if (!apiKey) return json({ error: "Yandex Weather API key is not configured on the server" }, 503);

  try {
    const input = await req.json();
    const lat = Number(input.lat);
    const lon = Number(input.lon);
    const city = String(input.city ?? "Узбекистан").slice(0, 80);
    if (!Number.isFinite(lat) || !Number.isFinite(lon) || lat < -90 || lat > 90 || lon < -180 || lon > 180) {
      return json({ error: "Invalid coordinates" }, 400);
    }

    const url = new URL("https://api.weather.yandex.ru/v2/forecast");
    url.searchParams.set("lat", String(lat));
    url.searchParams.set("lon", String(lon));
    url.searchParams.set("lang", "ru_RU");
    url.searchParams.set("limit", "7");
    url.searchParams.set("hours", "false");

    const upstream = await fetch(url, {
      headers: { "X-Yandex-Weather-Key": apiKey, "Accept": "application/json" },
      signal: AbortSignal.timeout(12000),
    });
    if (!upstream.ok) {
      const details = await upstream.text();
      return json({ error: "Yandex Weather request failed", status: upstream.status, details: details.slice(0, 300) }, upstream.status === 429 ? 429 : 502);
    }

    const source = await upstream.json();
    const forecasts = (source.forecasts ?? []).map((day: Record<string, any>) => {
      const part = day.parts?.day_short ?? day.parts?.day ?? day.parts?.night ?? {};
      return {
        date: day.date,
        temp_min: part.temp_min ?? day.parts?.night?.temp_min ?? null,
        temp_max: part.temp_max ?? day.parts?.day?.temp_max ?? null,
        condition: part.condition ?? null,
        icon: part.icon ?? null,
        prec_prob: part.prec_prob ?? null,
      };
    });

    return json({
      city,
      provider: "Yandex Weather",
      observed_at: new Date().toISOString(),
      fact: {
        temp: source.fact?.temp ?? null,
        feels_like: source.fact?.feels_like ?? null,
        condition: source.fact?.condition ?? null,
        icon: source.fact?.icon ?? null,
        wind_speed: source.fact?.wind_speed ?? null,
        humidity: source.fact?.humidity ?? null,
        pressure_mm: source.fact?.pressure_mm ?? null,
      },
      forecasts,
    });
  } catch (error) {
    return json({ error: "Weather service error", details: String(error).slice(0, 300) }, 500);
  }
});
