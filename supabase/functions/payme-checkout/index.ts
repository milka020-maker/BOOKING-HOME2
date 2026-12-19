import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
const cors={"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS"};
const json=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:{...cors,"Content-Type":"application/json"}});
const sha1=async(value:string)=>Array.from(new Uint8Array(await crypto.subtle.digest("SHA-1",new TextEncoder().encode(value)))).map(b=>b.toString(16).padStart(2,"0")).join("");
function sign(secret:string,params:Record<string,unknown>){
 const values=Object.entries(params).filter(([k,v])=>k!=="signature"&&k!=="response_signature_string"&&v!==null&&v!==undefined&&v!=="").sort(([a],[b])=>a.localeCompare(b)).map(([,v])=>String(v));
 return sha1([secret,...values].join("|"));
}
async function supabase(url:string,key:string,path:string,init:RequestInit={}){
 const r=await fetch(url+path,{...init,headers:{"apikey":key,"Authorization":`Bearer ${key}`,...(init.headers??{})},signal:AbortSignal.timeout(12000)});
 const body=await r.text();let data:any=null;try{data=body?JSON.parse(body):null;}catch{data=body;}
 if(!r.ok)throw new Error(`Supabase ${r.status}: ${JSON.stringify(data).slice(0,250)}`);
 return data;
}
serve(async(req)=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors});
 if(req.method!=="POST")return json({error:"Method not allowed"},405);
 const url=Deno.env.get("SUPABASE_URL")??"",service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")??"",merchantId=Deno.env.get("PAYME_MERCHANT_ID")??"",secret=Deno.env.get("PAYME_SECRET_KEY")??"";
 if(!url||!service||!merchantId||!secret)return json({error:"Payme merchant credentials are not configured"},503);
 try{
  const token=(req.headers.get("authorization")??"").replace(/^Bearer\s+/i,"");
  const anon=req.headers.get("apikey")??"";
  if(!token||!anon)return json({error:"Authentication required"},401);
  const userRes=await fetch(`${url}/auth/v1/user`,{headers:{"apikey":anon,"Authorization":`Bearer ${token}`}});
  if(!userRes.ok)return json({error:"Invalid session"},401);
  const user=await userRes.json();
  const body=await req.json();
  const reservationId=String(body.reservation_id??"");
  if(!/^[0-9a-f-]{36}$/i.test(reservationId))return json({error:"Invalid reservation id"},400);
  const reservations=await supabase(url,service,`/rest/v1/reservations?id=eq.${reservationId}&select=id,guest_id,status,total,currency,payment_status,payment_deadline&limit=1`);
  const reservation=reservations?.[0];
  if(!reservation||reservation.guest_id!==user.id)return json({error:"Reservation not found"},404);
  if(reservation.status!=="confirmed")return json({error:"The owner must confirm the reservation before payment"},409);
  if(reservation.payment_status==="paid")return json({error:"Reservation is already paid"},409);
  const paymentDeadline=reservation.payment_deadline?new Date(reservation.payment_deadline).getTime():NaN;
  const remainingSeconds=Math.floor((paymentDeadline-Date.now())/1000);
  if(!Number.isFinite(paymentDeadline)||remainingSeconds<=0){
   return json({error:"The 15-minute payment window has expired. Contact the owner to request a new reservation."},409);
  }
  if(reservation.currency!=="UZS"||Number(reservation.total)<=0)return json({error:"Only positive UZS payments are supported"},400);

  // Checkout is forbidden until the guest has explicitly confirmed the latest
  // server-generated quote. Recalculate on the server to catch stale snapshots,
  // newly requested services, or changed accepted prices.
  const quotes=await supabase(url,service,
   `/rest/v1/reservation_final_quotes?reservation_id=eq.${reservationId}&guest_id=eq.${user.id}&status=eq.confirmed&select=id,total,currency,customer_line_items,confirmed_at&order=confirmed_at.desc.nullslast&limit=1`);
  const confirmedQuote=quotes?.[0];
  if(!confirmedQuote?.id||!confirmedQuote.confirmed_at){
   return json({error:"Confirm the final order total before payment"},409);
  }
  const currentQuote=await supabase(url,service,"/rest/v1/rpc/calculate_reservation_customer_quote",{
   method:"POST",headers:{"Content-Type":"application/json"},
   body:JSON.stringify({p_reservation_id:reservationId})
  });
  const canonical=(value:any):any=>Array.isArray(value)?value.map(canonical):
   value&&typeof value==="object"?Object.fromEntries(Object.keys(value).sort().map(key=>[key,canonical(value[key])])):value;
  const sameLines=JSON.stringify(canonical(currentQuote?.line_items))===
   JSON.stringify(canonical(confirmedQuote.customer_line_items));
  if(Number(currentQuote?.pending_items??-1)!==0||
     Number(currentQuote?.total)!==Number(confirmedQuote.total)||
     Number(currentQuote?.total)!==Number(reservation.total)||
     confirmedQuote.currency!=="UZS"||!sameLines){
   return json({error:"The order changed after confirmation. Request and confirm a new final total."},409);
  }

  let rows=await supabase(url,service,`/rest/v1/payment_transactions?reservation_id=eq.${reservationId}&provider=eq.payme&status=in.(created,pending)&select=id,amount&limit=1`);
  let payment=rows?.[0];
  if(payment&&Number(payment.amount)!==Number(reservation.total))return json({error:"Pending payment amount does not match the reservation"},409);
  if(!payment){
   const created=await supabase(url,service,"/rest/v1/payment_transactions?select=id,amount",{
    method:"POST",headers:{"Content-Type":"application/json","Prefer":"return=representation"},
    body:JSON.stringify({reservation_id:reservationId,guest_id:user.id,provider:"payme",amount:Number(reservation.total),currency:"UZS",status:"pending",idempotency_key:crypto.randomUUID()})
   });
   payment=created?.[0];
  }
  if(!payment?.id)return json({error:"Could not create payment record"},500);
  const callbackUrl=Deno.env.get("PAYME_CALLBACK_URL")??`${url}/functions/v1/payme-callback`;
  const params:Record<string,unknown>={
   order_id:String(payment.id),merchant_id:Number(merchantId),
   order_desc:`Booking Home reservation ${reservationId}`,
   amount:Number(reservation.total)*100,currency:"UZS",
   server_callback_url:callbackUrl,
   lang:"ru",delayed:"Y",lifetime:Math.min(900,remainingSeconds)
  };
  const responseUrl=Deno.env.get("PAYME_RESPONSE_URL");
  if(responseUrl)params.response_url=responseUrl;
  params.signature=await sign(secret,params);
  const endpoint=Deno.env.get("PAYME_CHECKOUT_ENDPOINT")??"https://pay.payme.uz/api/checkout/url";
  const payme=await fetch(endpoint,{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify({request:params}),signal:AbortSignal.timeout(15000)});
  const result=await payme.json();
  const data=result?.response??{};
  if(!payme.ok||data.response_status!=="success"||!data.checkout_url){
   await supabase(url,service,`/rest/v1/payment_transactions?id=eq.${payment.id}`,{method:"PATCH",headers:{"Content-Type":"application/json"},body:JSON.stringify({status:"failed",updated_at:new Date().toISOString()})});
   return json({error:data.error_message??"Payme checkout could not be created",code:data.error_code??payme.status},502);
  }
  if(data.payment_id)await supabase(url,service,`/rest/v1/payment_transactions?id=eq.${payment.id}`,{method:"PATCH",headers:{"Content-Type":"application/json"},body:JSON.stringify({provider_payment_id:String(data.payment_id),updated_at:new Date().toISOString()})});
  return json({checkout_url:data.checkout_url,payment_transaction_id:payment.id,provider:"Payme"});
 }catch(error){return json({error:"Payment initialization failed",details:String(error).slice(0,250)},500);}
});
