import { serve } from "https://deno.land/std@0.224.0/http/server.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, x-client-info, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

async function db(url: string, key: string, path: string, init: RequestInit = {}) {
  const response = await fetch(url + path, {
    ...init,
    headers: {
      apikey: key,
      Authorization: `Bearer ${key}`,
      ...(init.headers ?? {}),
    },
    signal: AbortSignal.timeout(12000),
  });
  const raw = await response.text();
  let data: any = null;
  try { data = raw ? JSON.parse(raw) : null; } catch { data = raw; }
  if (!response.ok) throw new Error(`Supabase ${response.status}: ${JSON.stringify(data).slice(0, 220)}`);
  return data;
}

function sanitizeReport(value: string) {
  return value
    .replace(/(authorization|apikey|access_token|refresh_token|password|passwd|token)(\s*[:=]\s*)[^,;\s]+/gi, "$1$2[REDACTED]")
    .replace(/[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}/gi, "[EMAIL]")
    .replace(/\+?\d[\d ()-]{7,}\d/g, "[PHONE]");
}

serve(async (request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (request.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  const resendKey = Deno.env.get("RESEND_API_KEY") ?? "";
  const recipient = Deno.env.get("BOOKING_HOME_REPORTS_TO") ?? "";
  const sender = Deno.env.get("BOOKING_HOME_REPORTS_FROM") ?? "";
  if (!supabaseUrl || !serviceKey || !resendKey || !recipient || !sender) {
    return json({ error: "Diagnostic email delivery is not configured on the server" }, 503);
  }

  let reportId: string | null = null;
  try {
    const token = (request.headers.get("authorization") ?? "").replace(/^Bearer\s+/i, "");
    const anonKey = request.headers.get("apikey") ?? "";
    if (!token || !anonKey) return json({ error: "Authentication required" }, 401);
    const userResponse = await fetch(`${supabaseUrl}/auth/v1/user`, {
      headers: { apikey: anonKey, Authorization: `Bearer ${token}` },
      signal: AbortSignal.timeout(10000),
    });
    if (!userResponse.ok) return json({ error: "Invalid session" }, 401);
    const user = await userResponse.json();

    const body = await request.json();
    const rawReport = typeof body.report === "string" ? body.report : "";
    const sessionId = String(body.session_id ?? "").slice(0, 120);
    if (!rawReport.trim() || rawReport.length > 100000 || !sessionId) {
      return json({ error: "Invalid diagnostic report payload" }, 400);
    }
    const profiles = await db(supabaseUrl, serviceKey,
      `/rest/v1/profiles?id=eq.${encodeURIComponent(user.id)}&select=role&limit=1`);
    const role = profiles?.[0]?.role;
    if (!["guest", "owner", "admin"].includes(role)) return json({ error: "Profile not found" }, 403);

    const since = encodeURIComponent(new Date(Date.now() - 15 * 60 * 1000).toISOString());
    const recent = await db(supabaseUrl, serviceKey,
      `/rest/v1/diagnostic_reports?user_id=eq.${encodeURIComponent(user.id)}&created_at=gte.${since}&select=id&limit=5`);
    if (Array.isArray(recent) && recent.length >= 5) {
      return json({ error: "Report limit reached. Try again in 15 minutes." }, 429);
    }

    const report = sanitizeReport(rawReport);
    const rawContext = body.device_context && typeof body.device_context === "object" ? body.device_context : {};
    const allowedContextKeys = [
      "manufacturer", "model", "androidVersion", "sdkInt", "supportedAbis",
      "screenWidthPx", "screenHeightPx", "density", "isTv", "screenWidth", "screenHeight",
    ];
    const deviceContext = Object.fromEntries(allowedContextKeys
      .filter((key) => rawContext[key] !== undefined)
      .map((key) => [key, typeof rawContext[key] === "string"
        ? sanitizeReport(String(rawContext[key])).slice(0, 120)
        : rawContext[key]]));
    const inserted = await db(supabaseUrl, serviceKey, "/rest/v1/diagnostic_reports?select=id", {
      method: "POST",
      headers: { "Content-Type": "application/json", Prefer: "return=representation" },
      body: JSON.stringify({
        user_id: user.id,
        user_role: role,
        session_id: sessionId,
        device_context: deviceContext,
        report_text: report,
        delivery_status: "queued",
      }),
    });
    reportId = inserted?.[0]?.id ?? null;
    if (!reportId) throw new Error("Could not create diagnostic report record");

    const email = await fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: { Authorization: `Bearer ${resendKey}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        from: sender,
        to: [recipient],
        subject: `[BOOKING HOME REPORTS] ${String(role).toUpperCase()} · ${sessionId}`,
        text: report,
      }),
      signal: AbortSignal.timeout(15000),
    });
    const emailBody = await email.text();
    let emailData: any = null;
    try { emailData = emailBody ? JSON.parse(emailBody) : null; } catch { emailData = emailBody; }
    if (!email.ok) {
      await db(supabaseUrl, serviceKey, `/rest/v1/diagnostic_reports?id=eq.${reportId}`, {
        method: "PATCH", headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ delivery_status: "failed", error_summary: `Resend HTTP ${email.status}` }),
      });
      return json({ error: "Email provider rejected the diagnostic report", report_id: reportId }, 502);
    }

    await db(supabaseUrl, serviceKey, `/rest/v1/diagnostic_reports?id=eq.${reportId}`, {
      method: "PATCH", headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        delivery_status: "sent",
        provider_message_id: emailData?.id ? String(emailData.id) : null,
        sent_at: new Date().toISOString(),
      }),
    });
    return json({ status: "sent", report_id: reportId, provider_message_id: emailData?.id ?? null });
  } catch (error) {
    if (reportId) {
      try {
        await db(supabaseUrl, serviceKey, `/rest/v1/diagnostic_reports?id=eq.${reportId}`, {
          method: "PATCH", headers: { "Content-Type": "application/json" },
          body: JSON.stringify({ delivery_status: "failed", error_summary: sanitizeReport(String(error)).slice(0, 220) }),
        });
      } catch { /* Keep the original delivery failure. */ }
    }
    return json({ error: "Diagnostic report delivery failed", details: String(error).slice(0, 220) }, 500);
  }
});
