import { serve } from "https://deno.land/std@0.224.0/http/server.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-market-agent-cron-secret",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

const allowedHosts = new Set([
  "booking.com", "www.booking.com", "agoda.com", "www.agoda.com",
  "hotels.com", "www.hotels.com", "trip.com", "www.trip.com",
  "ostrovok.ru", "www.ostrovok.ru", "yandex.ru", "travel.yandex.ru",
  "101hotels.com", "www.101hotels.com",
]);

function extractOffers(html: string) {
  const offers: Array<{price:number;currency:string;unit:string;name?:string}> = [];
  const scripts = html.match(/<script[^>]*type=["']application\/ld\+json["'][^>]*>[\s\S]*?<\/script>/gi) ?? [];
  for (const script of scripts) {
    const raw = script.replace(/^.*?>/s, "").replace(/<\/script>$/i, "");
    try {
      const root = JSON.parse(raw);
      const queue: unknown[] = Array.isArray(root) ? [...root] : [root];
      while (queue.length) {
        const item = queue.pop();
        if (!item || typeof item !== "object") continue;
        if (Array.isArray(item)) { queue.push(...item); continue; }
        const obj = item as Record<string, any>;
        if (obj["@graph"]) queue.push(obj["@graph"]);
        if (obj.offers) queue.push(obj.offers);
        const rawPrice = obj.price ?? obj.lowPrice ?? obj.highPrice;
        const price = Number(typeof rawPrice === "object" ? rawPrice?.value : rawPrice);
        if (Number.isFinite(price) && price > 0) {
          offers.push({
            price,
            currency: String(obj.priceCurrency ?? obj.offers?.priceCurrency ?? "").toUpperCase(),
            unit: String(obj.priceSpecification?.unitText ?? obj.unitText ?? "unspecified"),
            name: obj.name ? String(obj.name).slice(0,160) : undefined,
          });
        }
      }
    } catch { /* malformed or non-JSON structured data is ignored */ }
  }
  return offers;
}

async function getJson(url: string, serviceKey: string, init?: RequestInit) {
  const response = await fetch(url, {
    ...init,
    headers: { "apikey": serviceKey, "Authorization": `Bearer ${serviceKey}`, ...(init?.headers ?? {}) },
    signal: AbortSignal.timeout(12000),
  });
  if (!response.ok) throw new Error(`Supabase request failed: ${response.status}`);
  return response.status === 204 ? null : await response.json();
}

async function bookingDemandSearch(city: string, checkIn: string, checkOut: string, guests: number, supabaseUrl: string, serviceKey: string) {
  const token = Deno.env.get("BOOKING_API_TOKEN");
  const affiliateId = Deno.env.get("BOOKING_AFFILIATE_ID");
  if (!token || !affiliateId) return { status:"credentials_not_configured", city, sources_checked:0, prices_found:0 };
  const base = Deno.env.get("BOOKING_API_ENV") === "sandbox"
    ? "https://demandapi-sandbox.booking.com/3.3"
    : "https://demandapi.booking.com/3.3";
  const headers = {
    "Authorization": `Bearer ${token}`,
    "X-Affiliate-Id": affiliateId,
    "Content-Type": "application/json",
  };
  const post = async (path:string, body:Record<string,unknown>) => {
    const response = await fetch(`${base}${path}`, {
      method:"POST", headers, body:JSON.stringify(body), signal:AbortSignal.timeout(18000),
    });
    const data = await response.json().catch(()=>({}));
    if (!response.ok) throw new Error(`Booking.com API ${response.status}: ${JSON.stringify(data).slice(0,180)}`);
    return data;
  };
  try {
    const englishCity = ({"Бухара":"Bukhara","Самарканд":"Samarkand","Ташкент":"Tashkent","Хива":"Khiva","Нукус":"Nukus","Фергана":"Fergana","Андижан":"Andijan","Наманган":"Namangan","Карши":"Karshi","Термез":"Termez","Джизак":"Jizzakh","Навои":"Navoi","Гулистан":"Gulistan","Ургенч":"Urgench"} as Record<string,string>)[city] ?? city;
    const autocomplete = await post("/common/autocomplete", {
      query:englishCity, country:"uz", language:"en-gb", filters:{types:["city"]},
    });
    const destinations = Array.isArray(autocomplete.data) ? autocomplete.data : [];
    const destination = destinations.find((d:any)=>d.type==="city") ?? destinations[0];
    const cityId = Number(destination?.location?.city ?? destination?.id);
    if (!Number.isInteger(cityId)) return {status:"city_not_found",city,sources_checked:0,prices_found:0};

    const offers:any[]=[];
    let pageToken:string|undefined;
    let requestId:string|undefined;
    // Demand API paginates with metadata.next_page. Read up to five full pages per city per run.
    for(let pageNo=0;pageNo<5;pageNo++){
      const search = await post("/accommodations/search", {
        city:cityId,
        booker:{country:"uz",platform:"desktop"},
        checkin:checkIn,checkout:checkOut,
        guests:{number_of_adults:guests,number_of_rooms:1},
        currency:"UZS",extras:["extra_charges","products"],rows:100,
        sort:{by:"price",direction:"ascending"},
        ...(pageToken?{page:pageToken}:{})
      });
      requestId=requestId??search.request_id;
      if(Array.isArray(search.data))offers.push(...search.data);
      pageToken=search.metadata?.next_page;
      if(!pageToken)break;
    }
    if (!offers.length) return {status:"no_results",city,request_id:requestId,sources_checked:0,prices_found:0};

    const ids = offers.map((o:any)=>Number(o.id)).filter((id:number)=>Number.isInteger(id));
    const detailMap = new Map<number,any>();
    for(let offset=0;offset<ids.length;offset+=100){
      try {
        const details = await post("/accommodations/details", {
          accommodations:ids.slice(offset,offset+100),extras:["description"],languages:["en-gb"],
        });
        for (const item of (Array.isArray(details.data)?details.data:[])) detailMap.set(Number(item.id),item);
      } catch { /* Search prices remain usable if optional property details are unavailable. */ }
    }

    const nights = Math.max(1,Math.round((new Date(checkOut).getTime()-new Date(checkIn).getTime())/86400000));
    const rows = offers.map((item:any)=>{
      const rawTotal = item.price?.total;
      const total = Number(typeof rawTotal==="object"
        ? (rawTotal?.booker_currency ?? rawTotal?.accommodation_currency)
        : (rawTotal ?? item.price?.book));
      const rawCurrency = item.currency;
      const currency = String(typeof rawCurrency==="string"
        ? rawCurrency
        : (rawCurrency?.booker ?? rawCurrency?.accommodation ?? "UZS")).toUpperCase();
      const sourceUrl = String(item.url ?? "");
      const detail = detailMap.get(Number(item.id));
      const nameObj = detail?.name;
      const name = typeof nameObj==="string" ? nameObj :
        (nameObj?.["en-gb"] ?? nameObj?.fallback ?? Object.values(nameObj ?? {}).find((v:any)=>typeof v==="string")) ??
        `Booking.com accommodation #${item.id}`;
      const product = item.products?.[0];
      const mealPlan = product?.policies?.meal_plan?.plan;
      const cancellation = product?.policies?.cancellation?.type;
      if (!Number.isFinite(total) || total<=0 || currency!=="UZS" || !sourceUrl.startsWith("https://www.booking.com/")) return null;
      return {
        city,source_url:sourceUrl,source_name:String(name).slice(0,160),
        property_key:`booking:${item.id}`,
        property_type:detail?.accommodation_type==null?null:String(detail.accommodation_type),
        room_type:product?.room==null?null:String(product.room),
        breakfast_included:mealPlan==="breakfast_included",
        cancellation_policy:cancellation==null?null:String(cancellation),
        check_in:checkIn,check_out:checkOut,guests,
        listed_price:total,nightly_price:Math.round((total/nights)*100)/100,
        stay_estimate:total,currency,
        price_basis:`Booking.com Demand API total incl. returned extra charges for ${nights} nights; nightly rate = total / nights`,
        observed_at:new Date().toISOString(),
      };
    }).filter((row:any)=>row!==null);
    if (!rows.length) return {status:"prices_unavailable",city,request_id:requestId,sources_checked:offers.length,prices_found:0};
    const saved = await fetch(`${supabaseUrl}/rest/v1/market_price_observations`,{
      method:"POST",
      headers:{"apikey":serviceKey,"Authorization":`Bearer ${serviceKey}`,"Content-Type":"application/json","Prefer":"return=minimal"},
      body:JSON.stringify(rows),
    });
    if (!saved.ok) throw new Error(`Could not save Booking.com prices: ${saved.status}`);
    return {status:"price_found",city,request_id:requestId,sources_checked:offers.length,prices_found:rows.length};
  } catch(error) {
    return {status:"api_error",city,sources_checked:0,prices_found:0,message:String(error).slice(0,220)};
  }
}

serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const cronSecret = Deno.env.get("MARKET_AGENT_CRON_SECRET");
  if (!supabaseUrl || !serviceKey) return json({ error: "Market agent server configuration is incomplete" }, 503);

  const suppliedCronSecret = req.headers.get("x-market-agent-cron-secret");
  const isCron = Boolean(cronSecret && suppliedCronSecret && suppliedCronSecret === cronSecret);
  let ownerId: string | null = null;

  if (!isCron) {
    const authorization = req.headers.get("authorization") ?? "";
    const token = authorization.replace(/^Bearer\s+/i, "");
    if (!token) return json({ error: "Authentication required" }, 401);
    const userResponse = await fetch(`${supabaseUrl}/auth/v1/user`, {
      headers: { "apikey": req.headers.get("apikey") ?? Deno.env.get("SUPABASE_ANON_KEY") ?? "", "Authorization": `Bearer ${token}` },
    });
    if (!userResponse.ok) return json({ error: "Invalid user session" }, 401);
    const user = await userResponse.json();
    ownerId = String(user.id);
    const profiles = await getJson(`${supabaseUrl}/rest/v1/profiles?id=eq.${ownerId}&select=role`, serviceKey);
    if (!Array.isArray(profiles) || !["owner","admin"].includes(profiles[0]?.role)) {
      return json({ error: "Verified owner account required" }, 403);
    }
  }

  const body = await req.json().catch(() => ({}));
  const cityFilter = String(body.city ?? "").slice(0,80);
  const date = new Date();
  const checkIn = String(body.check_in ?? new Date(date.getTime()+86400000).toISOString().slice(0,10));
  const checkOut = String(body.check_out ?? new Date(date.getTime()+8*86400000).toISOString().slice(0,10));
  const guests = Math.max(1,Math.min(20,Number(body.guests ?? 2)));
  if (!(new Date(checkOut) > new Date(checkIn))) return json({error:"Invalid date range"},400);

  const filter = new URLSearchParams({select:"id,owner_id,city,label,source_url",active:"eq.true",order:"created_at.asc",limit:"100"});
  if (ownerId) filter.set("owner_id",`eq.${ownerId}`);
  if (cityFilter) filter.set("city",`eq.${cityFilter}`);
  const sources = await getJson(`${supabaseUrl}/rest/v1/market_competitor_sources?${filter}`,serviceKey) as Array<Record<string,any>>;
  const runInsert = await fetch(`${supabaseUrl}/rest/v1/market_agent_runs`,{
    method:"POST",headers:{"apikey":serviceKey,"Authorization":`Bearer ${serviceKey}`,"Content-Type":"application/json","Prefer":"return=representation"},
    body:JSON.stringify({owner_id:ownerId,city:cityFilter||"Узбекистан",status:"running",sources_checked:0,prices_found:0,errors:[]})
  });
  const runRows = runInsert.ok ? await runInsert.json() : [];
  const runId = runRows[0]?.id ?? null;
  const results = await Promise.all(sources.map(async (source) => {
    try {
      const url = new URL(source.source_url);
      if (url.protocol !== "https:" || !allowedHosts.has(url.hostname.toLowerCase())) {
        return {source_id:source.id,status:"unsupported_source",message:"Only allow-listed public HTTPS sources are supported."};
      }
      for (const key of ["checkin","checkIn","check_in","checkin_date"]) if (!url.searchParams.has(key)) url.searchParams.set(key,checkIn);
      for (const key of ["checkout","checkOut","check_out","checkout_date"]) if (!url.searchParams.has(key)) url.searchParams.set(key,checkOut);
      for (const key of ["group_adults","adults","guests"]) if (!url.searchParams.has(key)) url.searchParams.set(key,String(guests));
      const response = await fetch(url,{redirect:"manual",headers:{"User-Agent":"BookingHomeMarketAgent/1.0","Accept":"text/html,application/xhtml+xml","Accept-Language":"ru-RU,ru;q=0.9,en;q=0.7"},signal:AbortSignal.timeout(12000)});
      if (response.status >= 300 && response.status < 400) return {source_id:source.id,status:"redirect_not_followed",message:"Redirect requires a separate allow-list validation."};
      if (!response.ok) return {source_id:source.id,status:"source_unavailable",http_status:response.status};
      const offers = extractOffers((await response.text()).slice(0,2_000_000));
      if (!offers.length) return {source_id:source.id,status:"price_not_exposed",message:"No structured public price was exposed."};
      const offer = offers.filter(o=>o.currency).sort((a,b)=>a.price-b.price)[0];
      if (!offer) return {source_id:source.id,status:"price_not_exposed",message:"Price currency was not provided by the source."};
      const nights = Math.max(1,Math.round((new Date(checkOut).getTime()-new Date(checkIn).getTime())/86400000));
      const perNight = /night|ноч/i.test(offer.unit);
      const row = {
        source_id:source.id,city:source.city,source_url:source.source_url,source_name:offer.name??source.label,
        check_in:checkIn,check_out:checkOut,guests,listed_price:offer.price,
        nightly_price:perNight?offer.price:null,stay_estimate:perNight?Math.round(offer.price*nights):null,
        currency:offer.currency,price_basis:perNight?"public nightly rate × requested nights":"public structured offer; billing period unspecified",
        observed_at:new Date().toISOString()
      };
      const saved = await fetch(`${supabaseUrl}/rest/v1/market_price_observations`,{
        method:"POST",headers:{"apikey":serviceKey,"Authorization":`Bearer ${serviceKey}`,"Content-Type":"application/json","Prefer":"return=minimal"},
        body:JSON.stringify(row)
      });
      if (!saved.ok) throw new Error(`Observation persistence failed: ${saved.status}`);
      return {source_id:source.id,status:"price_found",name:row.source_name,price:offer.price,currency:offer.currency,unit:offer.unit};
    } catch(error) { return {source_id:source.id,status:"fetch_error",message:String(error).slice(0,180)}; }
  }));

  const targetCities = isCron
    ? [...new Set(sources.map((s:any)=>String(s.city??"").trim()).filter((v:string)=>v.length>=3))].slice(0,10)
    : (cityFilter.length>=3 ? [cityFilter] : []);
  const citiesToScan = targetCities.length ? targetCities : (isCron ? ["Бухара","Самарканд","Ташкент"] : []);
  const bookingApiResults = await Promise.all(citiesToScan.map(city =>
    bookingDemandSearch(city,checkIn,checkOut,guests,supabaseUrl,serviceKey)
  ));
  const bookingPrices = bookingApiResults.reduce((sum,r)=>sum+r.prices_found,0);
  const manualPrices = results.filter(r=>r.status==="price_found").length;
  const pricesFound = manualPrices + bookingPrices;
  const sourcesChecked = sources.length + bookingApiResults.reduce((sum,r)=>sum+r.sources_checked,0);
  const errors = [
    ...results.filter(r=>r.status!=="price_found"),
    ...bookingApiResults.filter(r=>r.status!=="price_found" && r.status!=="credentials_not_configured"),
  ];
  if (runId) {
    await fetch(`${supabaseUrl}/rest/v1/market_agent_runs?id=eq.${runId}`,{
      method:"PATCH",headers:{"apikey":serviceKey,"Authorization":`Bearer ${serviceKey}`,"Content-Type":"application/json"},
      body:JSON.stringify({status:errors.length===0&&pricesFound>0?"completed":pricesFound>0?"partial":"failed",sources_checked:sourcesChecked,prices_found:pricesFound,errors,finished_at:new Date().toISOString()})
    });
  }
  return json({city:cityFilter||"Узбекистан",sources_checked:sourcesChecked,prices_found:pricesFound,results,booking_api:bookingApiResults,run_id:runId,checked_at:new Date().toISOString()});
});
