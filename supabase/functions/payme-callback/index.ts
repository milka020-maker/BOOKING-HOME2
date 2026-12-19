import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
const json=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:{"Content-Type":"application/json"}});
const sha1=async(value:string)=>Array.from(new Uint8Array(await crypto.subtle.digest("SHA-1",new TextEncoder().encode(value)))).map(b=>b.toString(16).padStart(2,"0")).join("");
function equal(a:string,b:string){if(a.length!==b.length)return false;let x=0;for(let i=0;i<a.length;i++)x|=a.charCodeAt(i)^b.charCodeAt(i);return x===0;}
async function sign(secret:string,params:Record<string,unknown>){
 const values=Object.entries(params).filter(([k,v])=>k!=="signature"&&k!=="response_signature_string"&&v!==null&&v!==undefined&&v!=="").sort(([a],[b])=>a.localeCompare(b)).map(([,v])=>typeof v==="object"?JSON.stringify(v):String(v));
 return sha1([secret,...values].join("|"));
}
serve(async(req)=>{
 if(req.method!=="POST")return json({error:"Method not allowed"},405);
 const url=Deno.env.get("SUPABASE_URL")??"",service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")??"",secret=Deno.env.get("PAYME_SECRET_KEY")??"",merchant=Deno.env.get("PAYME_MERCHANT_ID")??"";
 if(!url||!service||!secret||!merchant)return json({error:"Payment callback is not configured"},503);
 try{
  const payload=await req.json() as Record<string,unknown>;
  const received=String(payload.signature??"");
  const expected=await sign(secret,payload);
  if(!received||!equal(received,expected))return json({error:"Invalid Payme signature"},401);
  if(String(payload.merchant_id)!==merchant)return json({error:"Invalid merchant"},403);
  if(String(payload.response_status??"")!=="success")return json({error:"Payme did not report successful callback processing"},400);
  if(String(payload.currency??"").toUpperCase()!=="UZS")return json({error:"Unsupported payment currency"},400);
  if(!["purchase","reverse"].includes(String(payload.tran_type??"")))return json({error:"Unsupported transaction type"},400);
  const transactionId=String(payload.order_id??"");
  if(!/^[0-9a-f-]{36}$/i.test(transactionId))return json({error:"Invalid order id"},400);
  const amount=Number(payload.amount);
  if(!Number.isSafeInteger(amount)||amount<=0)return json({error:"Invalid amount"},400);
  const orderStatus=String(payload.order_status??"");
  if(orderStatus==="created"||orderStatus==="processing")return json({status:"pending"});
  const status=Number(payload.reversal_amount??0)>0||String(payload.tran_type)==="reverse"?"reversed":orderStatus;
  if(!["approved","declined","expired","reversed"].includes(status))return json({error:"Unsupported payment status"},400);
  const rpc=await fetch(`${url}/rest/v1/rpc/apply_payme_payment_status`,{
   method:"POST",headers:{"apikey":service,"Authorization":`Bearer ${service}`,"Content-Type":"application/json"},
   body:JSON.stringify({p_payment_transaction_id:transactionId,p_provider_payment_id:payload.payment_id?String(payload.payment_id):null,p_status:status,p_amount_tiyin:amount}),
   signal:AbortSignal.timeout(10000)
  });
  if(!rpc.ok)return json({error:"Could not apply payment status",details:(await rpc.text()).slice(0,200)},500);
  return json({status:"accepted"});
 }catch(error){return json({error:"Callback processing failed",details:String(error).slice(0,200)},500);}
});
