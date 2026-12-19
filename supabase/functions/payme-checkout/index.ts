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
  const prepared=await supabase(url,service,"/rest/v1/rpc/guest_prepare_payme_checkout",{
   method:"POST",headers:{"Content-Type":"application/json"},
   body:JSON.stringify({p_reservation_id:reservationId,p_guest_id:user.id})
  });
  const payment=prepared?.[0];
  if(!payment?.payment_transaction_id)return json({error:"Could not prepare secure payment"},500);
  const paymentId=String(payment.payment_transaction_id);
  const amount=Number(payment.amount);
  const currency=String(payment.currency??"");
  const paymentDeadline=payment.payment_deadline?new Date(payment.payment_deadline).getTime():NaN;
  const remainingSeconds=Math.floor((paymentDeadline-Date.now())/1000);
  if(currency!=="UZS"||!Number.isSafeInteger(amount)||amount<=0||
     !Number.isFinite(paymentDeadline)||remainingSeconds<=0){
   return json({error:"The 15-minute payment window has expired or the payment amount is invalid"},409);
  }

  const callbackUrl=Deno.env.get("PAYME_CALLBACK_URL")??`${url}/functions/v1/payme-callback`;
  const params:Record<string,unknown>={
   order_id:paymentId,merchant_id:Number(merchantId),
   order_desc:`Booking Home reservation ${reservationId}`,
   amount:amount*100,currency,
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
   await supabase(url,service,`/rest/v1/payment_transactions?id=eq.${paymentId}`,{method:"PATCH",headers:{"Content-Type":"application/json"},body:JSON.stringify({status:"failed",updated_at:new Date().toISOString()})});
   return json({error:data.error_message??"Payme checkout could not be created",code:data.error_code??payme.status},502);
  }
  if(data.payment_id)await supabase(url,service,`/rest/v1/payment_transactions?id=eq.${payment.id}`,{method:"PATCH",headers:{"Content-Type":"application/json"},body:JSON.stringify({provider_payment_id:String(data.payment_id),updated_at:new Date().toISOString()})});
  return json({checkout_url:data.checkout_url,payment_transaction_id:paymentId,provider:"Payme"});
 }catch(error){return json({error:"Payment initialization failed",details:String(error).slice(0,250)},500);}
});
