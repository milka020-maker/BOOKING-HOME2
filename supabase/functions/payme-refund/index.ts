import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
const cors={"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS"};
const json=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:{...cors,"Content-Type":"application/json"}});
const sha1=async(value:string)=>Array.from(new Uint8Array(await crypto.subtle.digest("SHA-1",new TextEncoder().encode(value)))).map(b=>b.toString(16).padStart(2,"0")).join("");
async function sign(secret:string,params:Record<string,unknown>){
 const values=Object.entries(params).filter(([k,v])=>k!=="signature"&&v!==null&&v!==undefined&&v!=="").sort(([a],[b])=>a.localeCompare(b)).map(([,v])=>String(v));
 return sha1([secret,...values].join("|"));
}
async function sb(url:string,key:string,path:string,init:RequestInit={}){
 const r=await fetch(url+path,{...init,headers:{"apikey":key,"Authorization":`Bearer ${key}`,...(init.headers??{})},signal:AbortSignal.timeout(12000)});
 const body=await r.text();let d:any=null;try{d=body?JSON.parse(body):null;}catch{d=body;}
 if(!r.ok)throw new Error(`Supabase ${r.status}: ${JSON.stringify(d).slice(0,200)}`);
 return d;
}
serve(async(req)=>{
 if(req.method==="OPTIONS")return new Response("ok",{headers:cors});
 if(req.method!=="POST")return json({error:"Method not allowed"},405);
 const url=Deno.env.get("SUPABASE_URL")??"",service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")??"",anon=req.headers.get("apikey")??"";
 const merchant=Deno.env.get("PAYME_MERCHANT_ID")??"",secret=Deno.env.get("PAYME_SECRET_KEY")??"";
 if(!url||!service||!anon||!merchant||!secret)return json({error:"Refund integration is not configured"},503);
 try{
  const token=(req.headers.get("authorization")??"").replace(/^Bearer\s+/i,"");
  if(!token)return json({error:"Authentication required"},401);
  const userResponse=await fetch(`${url}/auth/v1/user`,{headers:{"apikey":anon,"Authorization":`Bearer ${token}`}});
  if(!userResponse.ok)return json({error:"Invalid session"},401);
  const user=await userResponse.json();
  const profiles=await sb(url,service,`/rest/v1/profiles?id=eq.${user.id}&select=role&limit=1`);
  if(profiles?.[0]?.role!=="admin")return json({error:"Administrator access required"},403);
  const body=await req.json();
  const reservationId=String(body.reservation_id??"");
  const reservations=await sb(url,service,`/rest/v1/reservations?id=eq.${reservationId}&select=id,total,currency,payment_status&limit=1`);
  const reservation=reservations?.[0];
  if(!reservation)return json({error:"Reservation not found"},404);
  if(reservation.payment_status!=="paid"||reservation.currency!=="UZS")return json({error:"Only paid UZS reservations can be refunded"},409);
  const payouts=await sb(url,service,`/rest/v1/owner_payouts?reservation_id=eq.${reservationId}&status=not.eq.failed&select=id&limit=1`);
  if(payouts?.length)return json({error:"A payout request already exists for this stay; refund is blocked to prevent double settlement"},409);
  const payments=await sb(url,service,`/rest/v1/payment_transactions?reservation_id=eq.${reservationId}&provider=eq.payme&status=eq.paid&select=id,amount,provider_payment_id&order=created_at.desc&limit=1`);
  const payment=payments?.[0];
  if(!payment||Number(payment.amount)!==Number(reservation.total))return json({error:"Paid Payme transaction not found"},404);
  const amount=Number(payment.amount)*100;
  const params:Record<string,unknown>={order_id:String(payment.id),currency:"UZS",amount,merchant_id:Number(merchant),reverse_id:crypto.randomUUID()};
  params.signature=await sign(secret,params);
  const endpoint=Deno.env.get("PAYME_REVERSE_ENDPOINT")??"https://pay.payme.uz/api/reverse/order_id";
  const response=await fetch(endpoint,{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify({request:params}),signal:AbortSignal.timeout(15000)});
  const result=await response.json();const data=result?.response??{};
  if(!response.ok||data.response_status!=="success"||data.reverse_status!=="approved")return json({error:data.error_message??"Payme reversal was not approved",code:data.error_code??response.status},502);
  await sb(url,service,"/rest/v1/rpc/apply_payme_payment_status",{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify({p_payment_transaction_id:payment.id,p_provider_payment_id:payment.provider_payment_id,p_status:"reversed",p_amount_tiyin:amount})});
  return json({status:"refunded",reservation_id:reservationId,payment_transaction_id:payment.id,amount_uzs:payment.amount});
 }catch(error){return json({error:"Refund request failed",details:String(error).slice(0,220)},500);}
});
