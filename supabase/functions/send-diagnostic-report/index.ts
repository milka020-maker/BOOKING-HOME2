import { serve } from "https://deno.land/std@0.224.0/http/server.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const resendKey = Deno.env.get("RESEND_API_KEY");
  const recipient = Deno.env.get("DIAGNOSTICS_EMAIL");
  if (!supabaseUrl || !anonKey || !resendKey || !recipient) {
    return json({ error: "Diagnostic email service is not configured on the server" }, 503);
  }

  const authorization = req.headers.get("authorization") ?? "";
  const token = authorization.replace(/^Bearer\\s+/i, "");
  if (!token) return json({ error: "Authentication required" }, 401);
  const userResponse = await fetch(`${supabaseUrl}/auth/v1/user`, {
    headers: { apikey: req.headers.get("apikey") ?? anonKey, Authorization: `Bearer ${token}` },
    signal: AbortSignal.timeout(10000),
  }).catch(() => null);
  if (!userResponse?.ok) return json({ error: "Invalid user session" }, 401);
  const user = await userResponse.json();

  const payload = await req.json().catch(() => null);
  const report = typeof payload?.report === "string" ? payload.report : "";
  if (!report.trim()) return json({ error: "Report is empty" }, 400);
  if (report.length > 180000) return json({ error: "Report exceeds the 180 KB limit" }, 413);

  const safeUserId = String(user.id ?? "").replace(/[^a-zA-Z0-9-]/g, "").slice(0, 64);
  const generatedAt = new Date().toISOString();
  const response = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: { Authorization: `Bearer ${resendKey}`, "Content-Type": "application/json" },
    body: JSON.stringify({
      from: Deno.env.get("DIAGNOSTICS_FROM") ?? "Booking Home Reports <onboarding@resend.dev>",
      to: [recipient],
      subject: "Booking Home Reports.",
      text: report,
      tags: [{ name: "app", value: "booking-home" }, { name: "report", value: "diagnostics" }],
      headers: { "X-Entity-Ref-ID": `booking-home-${safeUserId}-${Date.now()}` },
    }),
    signal: AbortSignal.timeout(20000),
  }).catch((error) => {
    console.error("Resend request failed", String(error));
    return null;
  });

  if (!response) return json({ error: "Email provider connection failed", retryable: true }, 502);
  const providerBody = await response.json().catch(() => ({}));
  if (!response.ok) {
    console.error("Resend rejected diagnostic report", response.status, JSON.stringify(providerBody).slice(0, 500));
    return json({ error: "Email provider rejected the report", provider_status: response.status, retryable: response.status >= 500 }, 502);
  }

  return json({ status: "accepted", provider_id: providerBody.id ?? null, recipient, generated_at: generatedAt });
});
