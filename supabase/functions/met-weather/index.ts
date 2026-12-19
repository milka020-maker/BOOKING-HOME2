import { serve } from "https://deno.land/std@0.224.0/http/server.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200, headers: Record<string, string> = {}) =>
  new Response(JSON.stringify(body), { status, headers: { ...corsHeaders, "Content-Type": "application/json", ...headers } });

const CACHE_TTL_MS = 3 * 60 * 60 * 1000;
const validNumber = (v: unknown) => typeof v === "number" && Number.isFinite(v);

function conditionCode(symbol: string): string {
  const s = symbol.toLowerCase().replace(/_(day|night|polartwilight)$/, "");
  if (s.includes("thunder")) return "thunderstorm";
  if (s.includes("snow") && s.includes("heavy")) return "heavy-snow";
  if (s.includes("snow")) return "snow";
  if (s.includes("sleet")) return "wet-snow";
  if (s.includes("rain") && s.includes("heavy")) return "heavy-rain";
  if (s.includes("rain") && s.includes("light")) return "light-rain";
  if (s.includes("rain") || s.includes("shower")) return "rain";
  if (s.includes("fog")) return "fog";
  if (s.includes("partlycloudy")) return "partly-cloudy";
  if (s.includes("cloudy")) return "cloudy";
  if (s.includes("fair") || s.includes("clearsky")) return "clear";
  return "overcast";
}

function buildPayload(source: any, city: string, fetchedAt: string) {
  const series = Array.isArray(source?.properties?.timeseries) ? source.properties.timeseries : [];
  if (!series.length) throw new Error("MET Norway returned an empty forecast");
  const first = series[0];
  const instant = first.data?.instant?.details ?? {};
  const symbol = first.data?.next_1_hours?.summary?.symbol_code
    ?? first.data?.next_6_hours?.summary?.symbol_code
    ?? first.data?.next_12_hours?.summary?.symbol_code ?? "cloudy";
  const fact = {
    temp: instant.air_temperature ?? null,
    feels_like: null,
    condition: conditionCode(symbol),
    wind_speed: instant.wind_speed ?? null,
    humidity: instant.relative_humidity == null ? null : Math.round(instant.relative_humidity),
    pressure_mm: instant.air_pressure_at_sea_level == null ? null : Math.round(instant.air_pressure_at_sea_level * 0.750062),
  };
  const grouped = new Map<string, any[]>();
  for (const item of series) {
    const date = new Date(item.time);
    if (Number.isNaN(date.getTime())) continue;
    date.setUTCHours(date.getUTCHours() + 5);
    const key = date.toISOString().slice(0, 10);
    if (!grouped.has(key)) grouped.set(key, []);
    grouped.get(key)!.push(item);
  }
  const forecasts = [...grouped.entries()].slice(0, 7).map(([date, items]) => {
    const temps = items.map((x) => x.data?.instant?.details?.air_temperature).filter(validNumber);
    const symbols = items.map((x) => x.data?.next_6_hours?.summary?.symbol_code
      ?? x.data?.next_1_hours?.summary?.symbol_code
      ?? x.data?.next_12_hours?.summary?.symbol_code).filter((x) => typeof x === "string");
    const counts = new Map<string, number>();
    for (const item of symbols) {
      const code = conditionCode(item);
      counts.set(code, (counts.get(code) ?? 0) + 1);
    }
    const condition = [...counts.entries()].sort((a, b) => b[1] - a[1])[0]?.[0] ?? "cloudy";
    const precipitation = items.map((x) => x.data?.next_1_hours?.details?.precipitation_amount
      ?? x.data?.next_6_hours?.details?.precipitation_amount
      ?? x.data?.next_12_hours?.details?.precipitation_amount).filter(validNumber);
    return {
      date,
      temp_min: temps.length ? Math.round(Math.min(...temps)) : null,
      temp_max: temps.length ? Math.round(Math.max(...temps)) : null,
      condition,
      icon: condition,
      precipitation_mm: precipitation.length ? Number(precipitation.reduce((a, b) => a + b, 0).toFixed(1)) : null,
    };
  });
  return { city, provider: "MET Norway · ECMWF", observed_at: fetchedAt, forecasts, fact };
}

serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  try {
    const input = await req.json();
    const lat = Number(input.lat);
    const lon = Number(input.lon);
    const city = String(input.city ?? "Узбекистан").slice(0, 80);
    if (!validNumber(lat) || !validNumber(lon) || lat < -90 || lat > 90 || lon < -180 || lon > 180) return json({ error: "Invalid coordinates" }, 400);

    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!supabaseUrl || !serviceKey) return json({ error: "Weather cache is not configured" }, 503);
    const base = supabaseUrl.replace(/\/+$/, "");
    const authHeaders = { apikey: serviceKey, Authorization: `Bearer ${serviceKey}` };
    const cacheUrl = new URL(`${base}/rest/v1/weather_forecast_cache`);
    cacheUrl.searchParams.set("select", "payload,fetched_at");
    cacheUrl.searchParams.set("lat", `eq.${lat.toFixed(4)}`);
    cacheUrl.searchParams.set("lon", `eq.${lon.toFixed(4)}`);
    const cachedResponse = await fetch(cacheUrl, { headers: authHeaders, signal: AbortSignal.timeout(8000) });
    let cached: any = null;
    if (cachedResponse.ok) {
      const rows = await cachedResponse.json();
      cached = Array.isArray(rows) ? rows[0] : null;
    }
    if (cached?.payload && Date.now() - new Date(cached.fetched_at).getTime() < CACHE_TTL_MS) {
      return json({ ...cached.payload, cache: "hit" }, 200, { "Cache-Control": "public, max-age=1800" });
    }

    const forecastUrl = new URL("https://api.met.no/weatherapi/locationforecast/2.0/compact");
    forecastUrl.searchParams.set("lat", lat.toFixed(4));
    forecastUrl.searchParams.set("lon", lon.toFixed(4));
    const userAgent = Deno.env.get("MET_WEATHER_USER_AGENT");
    if (!userAgent) return json({ error: "MET_WEATHER_USER_AGENT contact is not configured" }, 503);
    try {
      const upstream = await fetch(forecastUrl, {
        headers: { "User-Agent": userAgent, Accept: "application/json" },
        signal: AbortSignal.timeout(12000),
      });
      if (!upstream.ok) throw new Error(`MET Norway HTTP ${upstream.status}`);
      const payload = buildPayload(await upstream.json(), city, new Date().toISOString());
      const saveUrl = new URL(`${base}/rest/v1/weather_forecast_cache`);
      saveUrl.searchParams.set("on_conflict", "lat,lon");
      // The forecast itself is the primary result. A temporary cache-write failure
      // must not turn a successful MET Norway response into a user-visible outage.
      try {
        const saved = await fetch(saveUrl, {
          method: "POST",
          headers: { ...authHeaders, "Content-Type": "application/json", Prefer: "resolution=merge-duplicates,return=minimal" },
          body: JSON.stringify({ lat: Number(lat.toFixed(4)), lon: Number(lon.toFixed(4)), payload, fetched_at: payload.observed_at }),
          signal: AbortSignal.timeout(8000),
        });
        if (!saved.ok) console.error("Unable to save weather cache:", saved.status);
      } catch (cacheError) {
        console.error("Weather cache write failed:", cacheError);
      }
      return json({ ...payload, cache: "miss" }, 200, { "Cache-Control": "public, max-age=1800" });
    } catch (upstreamError) {
      if (cached?.payload) return json({ ...cached.payload, cache: "stale", stale: true }, 200, { "Cache-Control": "no-store" });
      throw upstreamError;
    }
  } catch (error) {
    return json({ error: "Weather service error", details: String(error).slice(0, 240) }, 502);
  }
});
