import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (request.method !== "POST") return json(405, { error: "Method not allowed" });

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const authorization = request.headers.get("Authorization");
  if (!supabaseUrl || !anonKey || !authorization) {
    return json(401, { error: "Authenticated Supabase session required" });
  }

  const supabase = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authorization } },
  });
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError || !user) return json(401, { error: "Invalid or expired session" });

  let payload: { report?: unknown; consent?: unknown };
  try {
    payload = await request.json();
  } catch {
    return json(400, { error: "Invalid JSON body" });
  }
  if (payload.consent !== true) {
    return json(403, { error: "Explicit diagnostic sharing consent is required" });
  }
  if (typeof payload.report !== "string" || payload.report.trim().length === 0 || payload.report.length > 100_000) {
    return json(400, { error: "Report must contain 1 to 100000 characters" });
  }

  const resendKey = Deno.env.get("RESEND_API_KEY");
  const from = Deno.env.get("BOOKING_HOME_REPORT_FROM");
  if (!resendKey || !from) {
    return json(503, { error: "Email provider is not configured on the server" });
  }

  const mail = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${resendKey}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      from,
      to: ["amiran.khalilov@yandex.com"],
      subject: "[BOOKING HOME] Diagnostic report",
      text: payload.report,
    }),
  });

  const result = await mail.json().catch(() => ({}));
  if (!mail.ok) {
    return json(502, { error: "Email provider rejected the report", provider_status: mail.status });
  }

  return json(200, {
    sent: true,
    email_id: typeof result.id === "string" ? result.id : null,
    recipient: "amiran.khalilov@yandex.com",
  });
});
