import { serve } from "https://deno.land/std@0.224.0/http/server.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...corsHeaders, "Content-Type": "application/json" } });
const allowedHosts = new Set([
  "booking.com", "www.booking.com", "agoda.com", "www.agoda.com",
  "hotels.com", "www.hotels.com", "trip.com", "www.trip.com",
  "ostrovok.ru", "www.ostrovok.ru", "yandex.ru", "travel.yandex.ru",
  "101hotels.com", "www.101hotels.com",
]);

function extractOffers(html: string) {
  const found: Array<{ price: number; currency: string; unit: string; name?: string }> = [];
  const blocks = html.match(/<script[^>]*type=["']application\/ld\+json["'][^>]*>[\s\S]*?<\/script>/gi) ?? [];
  for (const block of blocks) {
    const raw = block.replace(/^.*?>/s, "").replace(/<\/script>$/i, "");
    try {
      const parsed = JSON.parse(raw);
      const queue = Array.isArray(parsed) ? [...parsed] : [parsed];
      while (queue.length) {
        const item = queue.pop();
        if (!item || typeof item !== "object") continue;
        if (Array.isArray(item)) { queue.push(...item); continue; }
        if (item["@graph"]) queue.push(...item["@graph"]);
        if (item.offers) queue.push(...(Array.isArray(item.offers) ? item.offers : [item.offers]));
        const rawPrice = item.price ?? item.lowPrice ?? item.highPrice;
        const price = Number(typeof rawPrice === "object" ? rawPrice?.value : rawPrice);
        if (Number.isFinite(price) && price > 0) {
          const currency = String(item.priceCurrency ?? item.offers?.priceCurrency ?? "UZS").toUpperCase();
          const unit = String(item.priceSpecification?.unitText ?? item.unitText ?? "unspecified");
          found.push({ price, currency, unit, name: item.name ? String(item.name).slice(0, 160) : undefined });
        }
      }
    } catch { /* Ignore malformed structured data; never invent a price. */ }
  }
  return found;
}

serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  try {
    const body = await req.json();
    const city = String(body.city ?? "Бухара").slice(0, 80);
    const urls = Array.isArray(body.urls) ? body.urls.slice(0, 12) : [];
    const checkIn = String(body.check_in ?? "");
    const checkOut = String(body.check_out ?? "");
    const guests = Math.max(1, Math.min(20, Number(body.guests ?? 2)));
    const start = new Date(checkIn);
    const end = new Date(checkOut);
    const nights = Math.round((end.getTime() - start.getTime()) / 86400000);
    if (!checkIn || !checkOut || !Number.isFinite(nights) || nights < 1 || nights > 90) {
      return json({ error: "Choose a valid stay period (1–90 nights)." }, 400);
    }
    if (!urls.length) return json({ error: "Add at least one public listing URL." }, 400);

    const results = await Promise.all(urls.map(async (raw: unknown) => {
      try {
        const url = new URL(String(raw));
        if (url.protocol !== "https:" || !allowedHosts.has(url.hostname.toLowerCase())) {
          return { url: String(raw), status: "unsupported_source", message: "Source domain is not in the supported public-source list." };
        }
        // Apply the requested stay dates and party size using common OTA query conventions.
        for (const key of ["checkin", "checkIn", "check_in", "checkin_date"]) if (!url.searchParams.has(key)) url.searchParams.set(key, checkIn);
        for (const key of ["checkout", "checkOut", "check_out", "checkout_date"]) if (!url.searchParams.has(key)) url.searchParams.set(key, checkOut);
        for (const key of ["group_adults", "adults", "guests"]) if (!url.searchParams.has(key)) url.searchParams.set(key, String(guests));
        const headers = {
          "User-Agent": "BookingHomeMarketMonitor/1.0 (+public listing price comparison)",
          "Accept": "text/html,application/xhtml+xml",
          "Accept-Language": "ru-RU,ru;q=0.9,en;q=0.7",
        };
        const response = await fetch(url, { headers, redirect: "follow", signal: AbortSignal.timeout(12000) });
        if (!response.ok) return { url: url.toString(), status: "source_unavailable", http_status: response.status };
        const html = (await response.text()).slice(0, 2_000_000);
        const offers = extractOffers(html);
        if (!offers.length) return { url: url.toString(), status: "price_not_exposed", message: "The page did not expose a structured public price. No estimate was fabricated." };
        const offer = offers.sort((a, b) => a.price - b.price)[0];
        const unitNight = /night|ноч/i.test(offer.unit);
        return {
          url: url.toString(), status: "price_found", name: offer.name ?? url.hostname,
          listed_price: offer.price, currency: offer.currency, unit: offer.unit,
          nightly_price: unitNight ? offer.price : null,
          stay_estimate: unitNight ? Math.round(offer.price * nights) : null,
          nights, guests, city, check_in: checkIn, check_out: checkOut,
          price_basis: unitNight ? "public nightly rate × requested nights" : "public structured offer; billing period not specified",
          observed_at: new Date().toISOString(),
        };
      } catch (error) {
        return { url: String(raw), status: "fetch_error", message: String(error).slice(0, 180) };
      }
    }));
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    if (serviceKey && supabaseUrl) {
      const observations = results.filter((item: any) => item.status === "price_found").map((item: any) => ({
        city, source_url: item.url, source_name: item.name ?? "",
        check_in: checkIn, check_out: checkOut, guests,
        listed_price: item.listed_price, nightly_price: item.nightly_price,
        stay_estimate: item.stay_estimate, currency: item.currency,
        price_basis: item.price_basis, observed_at: item.observed_at,
      }));
      if (observations.length) {
        const saved = await fetch(new URL("/rest/v1/market_price_observations", supabaseUrl), {
          method: "POST",
          headers: {
            "apikey": serviceKey,
            "Authorization": `Bearer ${serviceKey}`,
            "Content-Type": "application/json",
            "Prefer": "return=minimal",
          },
          body: JSON.stringify(observations),
        });
        if (!saved.ok) console.error("Could not persist market observations:", saved.status, await saved.text());
      }
    }
    return json({ city, check_in: checkIn, check_out: checkOut, nights, guests, checked_at: new Date().toISOString(), results });
  } catch (error) {
    return json({ error: "Market monitor error", details: String(error).slice(0, 240) }, 500);
  }
});
