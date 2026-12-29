import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
function json(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), { status, headers: { ...corsHeaders, "Content-Type": "application/json" } });
}
const UZS = "UZS";
const allowedSupplierHosts = new Set(["korzinka.uz", "www.korzinka.uz", "corp.korzinka.uz", "t.me", "google.com", "www.google.com", "bing.com", "www.bing.com"]);
const allowedMarketHosts = new Set(["airbnb.com", "booking.com", "olx.uz", "uybor.uz", "yandex.com", "2gis.uz", "trip.com", "hotels.com", "expedia.com"]);
function cleanText(value: string) {
  return value.replace(/<script[\s\S]*?<\/script>/gi, " ").replace(/<style[\s\S]*?<\/style>/gi, " ")
    .replace(/<\/(?:div|p|article|li|section|h[1-6])\s*>|<br\s*\/?\s*>/gi, "\n")
    .replace(/<[^>]+>/g, " ").replace(/&nbsp;|&#160;/gi, " ").replace(/&amp;/gi, "&")
    .split("\n").map(line=>line.replace(/\s+/g," ").trim()).filter(Boolean).join("\n").slice(0, 250000);
}
function parsePrice(text: string): number | null {
  const labeled = text.match(/(?:💵\s*(?:narx\s*:\s*)?|narx\s*:\s*|нарх\s*:\s*|цена\s*:\s*|price\s*:\s*)([0-9][0-9\s.,]{2,})/i);
  const currency = text.match(/([0-9][0-9\s.,]{2,})\s*(?:сум|UZS|so['’]?m)/i);
  const raw = (labeled?.[1] ?? currency?.[1] ?? "").trim();
  if (!raw) return null;
  const value = Number(raw.replace(/[\s,.]/g, ""));
  return Number.isSafeInteger(value) && value >= 100 && value <= 100000000 ? value : null;
}
function titleFromPage(text: string, url: string) {
  const title = text.match(/<title[^>]*>([\s\S]*?)<\/title>/i)?.[1] ?? "";
  const normalized = cleanText(title);
  return normalized || new URL(url).hostname;
}
function safeHttpsUrl(raw: string, hosts: Set<string>) {
  const url = new URL(raw);
  if (url.protocol !== "https:" || !hosts.has(url.hostname.toLowerCase())) throw new Error("Source host is not allowlisted");
  return url;
}
async function fetchPublicPage(url: URL) {
  const response = await fetch(url, { headers: { "User-Agent": "BookingHomePriceAgent/1.0 (public catalog price observation)", "Accept": "text/html,application/json" }, signal: AbortSignal.timeout(9000) });
  if (!response.ok) throw new Error("Public source returned HTTP " + response.status);
  const contentType = response.headers.get("content-type") ?? "";
  if (!contentType.includes("text/html") && !contentType.includes("application/json")) throw new Error("Source is not public HTML/JSON");
  return await response.text();
}
async function findInternetMarketEstimate(productName: string) {
  const queries = [
    new URL("https://www.google.com/search"),
    new URL("https://www.bing.com/search"),
  ];
  for (const queryUrl of queries) {
    try {
      queryUrl.searchParams.set("q", productName + " цена Узбекистан сум");
      const page = await fetchPublicPage(queryUrl);
      const text = cleanText(page);
      const tokens = productName.toLowerCase().split(/[^\p{L}\p{N}]+/u).filter(token => token.length > 2);
      const lines = text.split(/\n/);
      const relevant = lines.filter(line =>
        tokens.length > 0 && tokens.filter(token => line.toLowerCase().includes(token)).length / tokens.length >= 0.5);
      for (const line of relevant) {
        const price = parsePrice(line);
        if (price !== null) {
          return {
            source: queryUrl.hostname,
            source_url: queryUrl.toString(),
            price,
            currency: UZS,
            availability: "unknown",
            confidence: 15,
            estimate_type: "approximate_market_search",
            evidence: line.slice(0, 450),
          };
        }
      }
    } catch {
      // Continue with the next public search engine; do not expose raw source errors to guests.
    }
  }
  return null;
}
Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (request.method !== "POST") return json(405, { error: "Method not allowed" });
  const supabaseUrl = Deno.env.get("SUPABASE_URL"), anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY"), authorization = request.headers.get("Authorization");
  if (!supabaseUrl || !anonKey || !serviceKey || !authorization) return json(401, { error: "Authenticated session and server config required" });
  let payload: { mode?: unknown; reservation_id?: unknown; grocery_order_id?: unknown; run_id?: unknown; source_id?: unknown; items?: unknown };
  try { payload = await request.json(); } catch { return json(400, { error: "Invalid JSON" }); }
  const scheduledSecret = Deno.env.get("BOOKING_HOME_MARKET_MONITOR_SECRET");
  const isScheduledMonitor = payload.mode === "scheduled-monitor" &&
    !!scheduledSecret && request.headers.get("x-market-monitor-secret") === scheduledSecret;
  const userClient = createClient(supabaseUrl, anonKey, { global: { headers: { Authorization: authorization } } });
  const { data: { user }, error: authError } = await userClient.auth.getUser();
  if (!isScheduledMonitor && (authError || !user)) return json(401, { error: "Invalid or expired session" });
  const admin = createClient(supabaseUrl, serviceKey);
  if (payload.mode === "shopping") {
    if (!user) return json(401,{error:"Guest session required"});
    if (typeof payload.reservation_id !== "string") return json(400, { error: "reservation_id required" });
    const { data: reservation, error } = await userClient.from("reservations").select("id,guest_id,status,payment_status")
      .eq("id",payload.reservation_id).eq("guest_id",user.id).maybeSingle();
    if (error || !reservation || ["cancelled","declined","checked_out"].includes(reservation.status) || ["paid","refunded"].includes(reservation.payment_status))
      return json(403, { error: "Reservation is not eligible for product sourcing" });
    let run: Record<string, any> | null = null;
    if (typeof payload.run_id === "string") {
      const { data, error: runError } = await admin.from("shopping_agent_runs").select("*")
        .eq("id",payload.run_id).eq("reservation_id",reservation.id).eq("guest_id",user.id).maybeSingle();
      if (runError || !data) return json(404, { error: "Shopping agent request not found" });
      run = data;
    } else {
      if (!Array.isArray(payload.items) || payload.items.length < 1 || payload.items.length > 30)
        return json(400,{error:"items must contain 1 to 30 product requests"});
      const valid = payload.items.every((item:any)=>item && typeof item.name==="string" && item.name.trim().length>0
        && item.name.length<=120 && Number.isInteger(item.quantity) && item.quantity>=1 && item.quantity<=99);
      if (!valid) return json(400,{error:"Invalid product item names or quantities"});
      const {data,error:insertError}=await admin.from("shopping_agent_runs").insert({
        reservation_id:reservation.id,guest_id:user.id,request_items:payload.items,status:"running"
      }).select("*").single();
      if(insertError || !data) return json(500,{error:"Could not create shopping-agent run"});
      run=data;
    }
    if (!run) return json(500, { error: "Shopping agent run could not be initialized" });
    if (typeof payload.grocery_order_id !== "string")
      return json(400,{error:"grocery_order_id is required to bind this estimate to its product order"});
    const {data: groceryOrder,error:orderReadError}=await admin.from("reservation_grocery_orders")
      .select("id,reservation_id,guest_id,items")
      .eq("id",payload.grocery_order_id).eq("reservation_id",reservation.id).eq("guest_id",user.id).maybeSingle();
    if(orderReadError || !groceryOrder) return json(404,{error:"Guest product order not found"});
    const normalizeItems=(items:any[])=>items.map(item=>({name:String(item.name??"").trim(),quantity:Number(item.quantity)}));
    const savedItems=normalizeItems(Array.isArray(groceryOrder.items)?groceryOrder.items:[]);
    const agentItems=normalizeItems(Array.isArray(run.request_items)?run.request_items:[]);
    if(JSON.stringify(savedItems)!==JSON.stringify(agentItems))
      return json(409,{error:"Price-agent items do not match the saved product order"});
    const sources = (Deno.env.get("BOOKING_HOME_PUBLIC_SHOPPING_SOURCES") ?? "https://www.korzinka.uz/ru/catalog/,https://t.me/s/OptoGo")
      .split(",").map(s=>s.trim()).filter(Boolean);
    const findings: Array<Record<string, unknown>> = [];
    for (const item of run.request_items as Array<{name:string;quantity:number}>) {
      const candidates: Array<Record<string, unknown>> = [];
      for (const base of sources.slice(0,4)) {
        try {
          const baseUrl = safeHttpsUrl(base, allowedSupplierHosts);
          const searchUrl = new URL(baseUrl.toString());
          if (baseUrl.hostname.includes("korzinka")) searchUrl.searchParams.set("q", item.name);
          const page = await fetchPublicPage(searchUrl);
          const text = cleanText(page);
          const tokens = item.name.toLowerCase().split(/[^\p{L}\p{N}]+/u).filter(token=>token.length>2);
          const sourceLines = text.split(/\n/);
          const matchIndex = sourceLines.findIndex(line => tokens.length>0 &&
            tokens.filter(token=>line.toLowerCase().includes(token)).length/tokens.length>=0.6);
          const evidence = matchIndex < 0 ? "" : sourceLines.slice(Math.max(0,matchIndex-1),Math.min(sourceLines.length,matchIndex+3)).join(" · ");
          const price = evidence ? parsePrice(evidence) : null;
          candidates.push({ source: baseUrl.hostname, source_url: searchUrl.toString(), match: evidence.slice(0,180), price, currency: UZS,
            availability: /нет в наличии|out of stock|sold out/i.test(evidence) ? "unavailable" : "unknown",
            confidence: price === null ? 0 : (baseUrl.hostname==="t.me" ? 65 : 50), evidence: evidence.slice(0,450) });
        } catch (e) { candidates.push({ source: base, error: String(e).slice(0,180), confidence: 0 }); }
      }
      const priced = candidates.filter(c=>typeof c.price==="number" && c.availability!=="unavailable") as Array<{price:number;confidence:number}>;
      let best = priced.sort((a,b)=>a.price-b.price)[0] ?? null;
      let estimateType = "source_price_estimate";
      if (!best) {
        const fallback = await findInternetMarketEstimate(item.name);
        if (fallback) {
          candidates.push(fallback);
          best = { price: fallback.price, confidence: fallback.confidence };
          estimateType = "approximate_market_search";
        }
      }
      findings.push({ requested_name:item.name, quantity:item.quantity, candidates, estimate_type:estimateType,
        selected:best ? {unit_price:best.price, line_total:best.price*item.quantity, confidence:best.confidence, estimate_type:estimateType} : null });
    }
    const pricedLines = findings.map(f=>f.selected as {line_total:number;confidence:number}|null);
    const subtotal = pricedLines.every(Boolean) ? pricedLines.reduce((sum,line)=>sum+(line?.line_total ?? 0),0) : null;
    const confidence = pricedLines.length ? pricedLines.reduce((sum,line)=>sum+(line?.confidence ?? 0),0)/pricedLines.length : 0;
    const total = subtotal === null ? null : Math.ceil(subtotal*1.30);
    const status = subtotal === null ? "partial" : "estimated";
    const { error: updateError } = await admin.from("shopping_agent_runs").update({ status, supplier_subtotal:subtotal, customer_estimate_total:total, confidence, source_summary:findings, agent_notes:"Public catalog prices and general internet search fallbacks are estimates, not verified stock/region prices. A low-confidence market-search approximation may be used when exact product pricing is unavailable; owner fulfillment starts only after reservation payment.", completed_at:new Date().toISOString() }).eq("id",run.id);
    if (updateError) return json(500,{error:"Could not save agent result"});
    if (total !== null) {
      const { data: currentReservation, error: reservationReadError } = await admin.from("reservations")
        .select("id,guest_id,accommodation_total,services_total,payment_status,status")
        .eq("id",reservation.id).eq("guest_id",user.id).maybeSingle();
      if (reservationReadError || !currentReservation) return json(500,{error:"Could not reload reservation for final price"});
      if (["paid","refunded"].includes(currentReservation.payment_status) ||
          ["cancelled","declined","checked_out"].includes(currentReservation.status))
        return json(409,{error:"Reservation is no longer editable; price estimate saved but booking total not changed"});
      const {data: finalTotal, error: reservationUpdateError} = await admin.rpc("apply_shopping_estimate_to_booking_order",{
        p_reservation_id:reservation.id,p_guest_id:user.id,p_grocery_order_id:groceryOrder.id,
        p_supplier_subtotal:subtotal,p_product_total:total
      });
      if (reservationUpdateError || typeof finalTotal !== "number")
        return json(409,{error:"Could not atomically apply estimate to the exact product order and booking total"});
    }
    return json(200,{run_id:run.id,status,items:findings.map(f=>({requested_name:f.requested_name,quantity:f.quantity,priced:f.selected!==null})),estimated_customer_total:total,confidence,requires_owner_confirmation:false, final_booking_total:total===null?null:"server-calculated accommodation + selected services + products", price_note:"Prices are market estimates; availability and exact store price are not guaranteed."});
  }
  if (payload.mode === "monitor") {
    if (!user) return json(401,{error:"Owner session required"});
    const { data: source, error } = await userClient.from("market_listing_sources").select("id,owner_id,source_name,listing_url,apartment_id")
      .eq("id",payload.source_id).eq("owner_id",user.id).eq("enabled",true).maybeSingle();
    if (error || !source) return json(404,{error:"Market source not found or not owned"});
    let url: URL;
    try {
      const host=new URL(source.listing_url).hostname.toLowerCase();
      if (![...allowedMarketHosts].some(domain=>host===domain || host.endsWith("."+domain))) return json(400,{error:"Listing host is not in the approved public-source allowlist"});
      url = safeHttpsUrl(source.listing_url, new Set([host]));
    }
    catch { return json(400,{error:"Only HTTPS listing URLs are allowed"}); }
    try {
      const page=await fetchPublicPage(url), text=cleanText(page);
      const price=parsePrice(text), title=titleFromPage(page,url.toString());
      const evidence=text.match(/.{0,80}(?:цена|price|сум|UZS).{0,120}/i)?.[0] ?? text.slice(0,250);
      const row={source_id:source.id,owner_id:user.id,listing_title:title,observed_price:price,currency:UZS,price_period:"unknown",source_url:url.toString(),evidence_text:evidence,confidence:price===null?0:25,observation_status:price===null?"price_missing":"observed"};
      const {data:observation,error:saveError}=await admin.from("market_price_observations").insert(row).select("id,listing_title,observed_price,currency,source_url,confidence,observation_status,observed_at").single();
      if(saveError) return json(500,{error:"Could not store market observation"});
      return json(200,{observation,notice:"Raw public listing extraction. Confirm rental period, availability, location and guest capacity manually; price may not be nightly."});
    } catch(e) { return json(502,{error:"Listing fetch/parse failed",detail:String(e).slice(0,220)}); }
  }
  if (payload.mode === "scheduled-monitor") {
    const secret = Deno.env.get("BOOKING_HOME_MARKET_MONITOR_SECRET");
    if (!secret || request.headers.get("x-market-monitor-secret") !== secret)
      return json(401,{error:"Scheduled monitor secret is missing or invalid"});
    const {data:sources,error:sourceError}=await admin.from("market_listing_sources")
      .select("id,owner_id,source_name,listing_url").eq("enabled",true).limit(100);
    if(sourceError || !sources) return json(500,{error:"Could not load enabled market sources"});
    const outcomes:Array<Record<string,unknown>>=[];
    for(const source of sources) {
      try {
        const host=new URL(source.listing_url).hostname.toLowerCase();
        if (![...allowedMarketHosts].some(domain=>host===domain || host.endsWith("."+domain))) {
          outcomes.push({source_id:source.id,status:"blocked_host"});
          continue;
        }
        const url=safeHttpsUrl(source.listing_url,new Set([host]));
        const page=await fetchPublicPage(url), text=cleanText(page);
        const price=parsePrice(text), title=titleFromPage(page,url.toString());
        const evidence=text.match(/.{0,80}(?:цена|price|сум|UZS).{0,120}/i)?.[0] ?? text.slice(0,250);
        const row={source_id:source.id,owner_id:source.owner_id,listing_title:title,observed_price:price,
          currency:UZS,price_period:"unknown",source_url:url.toString(),evidence_text:evidence,
          confidence:price===null?0:25,observation_status:price===null?"price_missing":"observed"};
        const {data:observation,error:saveError}=await admin.from("market_price_observations")
          .insert(row).select("id,observed_price,observation_status,observed_at").single();
        outcomes.push(saveError?{source_id:source.id,status:"save_error"}:{source_id:source.id,status:"checked",observation});
      } catch(e) { outcomes.push({source_id:source.id,status:"fetch_error",detail:String(e).slice(0,160)}); }
    }
    return json(200,{checked:outcomes.length,outcomes});
  }
  return json(400,{error:"mode must be shopping, monitor, or scheduled-monitor"});
});
