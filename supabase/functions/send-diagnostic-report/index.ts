const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-report-scheduler-secret",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

type DiagnosticEvent = {
  id: number;
  user_id: string | null;
  session_id: string | null;
  event_name: string;
  event_type: string;
  screen_name: string;
  outcome: string;
  error_code: string | null;
  error_message: string | null;
  device_context: Record<string, unknown>;
  occurred_at: string;
  received_at: string;
};

function json(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), { status, headers: corsHeaders });
}

function escapeHtml(value: unknown): string {
  return String(value ?? "")
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
    .replaceAll("'", "&#39;");
}

Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (request.method !== "POST") {
    return json(405, { error: "Method not allowed" });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const resendApiKey = Deno.env.get("RESEND_API_KEY");
  const reportRecipient = Deno.env.get("REPORT_RECIPIENT");
  const reportFromEmail = Deno.env.get("REPORT_FROM_EMAIL");
  const schedulerSecret = Deno.env.get("REPORT_SCHEDULER_SECRET");

  if (!supabaseUrl || !anonKey || !serviceRoleKey || !resendApiKey ||
      !reportRecipient || !reportFromEmail) {
    return json(503, { error: "Diagnostic report service is not configured" });
  }

  const schedulerHeader = request.headers.get("x-report-scheduler-secret");
  const isScheduledCall = Boolean(schedulerSecret && schedulerHeader &&
    schedulerHeader === schedulerSecret);

  if (!isScheduledCall) {
    const authorization = request.headers.get("authorization");
    if (!authorization?.startsWith("Bearer ")) {
      return json(401, { error: "Authentication required" });
    }

    const userResponse = await fetch(`${supabaseUrl}/auth/v1/user`, {
      headers: {
        apikey: anonKey,
        Authorization: authorization,
      },
    });
    if (!userResponse.ok) {
      return json(401, { error: "Invalid session" });
    }

    const user = await userResponse.json();
    const profileResponse = await fetch(
      `${supabaseUrl}/rest/v1/profiles?id=eq.${encodeURIComponent(user.id)}&select=role&limit=1`,
      {
        headers: {
          apikey: serviceRoleKey,
          Authorization: `Bearer ${serviceRoleKey}`,
        },
      },
    );
    if (!profileResponse.ok) {
      return json(503, { error: "Could not verify report permissions" });
    }
    const profiles = await profileResponse.json();
    if (!Array.isArray(profiles) || profiles[0]?.role !== "admin") {
      return json(403, { error: "Administrator access required" });
    }
  }

  let hours = 24;
  if (!isScheduledCall) {
    try {
      const body = await request.json();
      if (typeof body?.hours === "number" && Number.isFinite(body.hours)) {
        hours = Math.min(168, Math.max(1, Math.floor(body.hours)));
      }
    } catch {
      // An empty request body means the default 24-hour report.
    }
  }

  const since = new Date(Date.now() - hours * 60 * 60 * 1000).toISOString();
  const query = new URLSearchParams({
    select: "id,user_id,session_id,event_name,event_type,screen_name,outcome,error_code,error_message,device_context,occurred_at,received_at",
    received_at: `gte.${since}`,
    order: "received_at.desc",
    limit: "500",
  });

  const eventsResponse = await fetch(
    `${supabaseUrl}/rest/v1/diagnostic_events?${query.toString()}`,
    {
      headers: {
        apikey: serviceRoleKey,
        Authorization: `Bearer ${serviceRoleKey}`,
      },
    },
  );
  if (!eventsResponse.ok) {
    return json(502, { error: "Could not read diagnostic events" });
  }

  const events = await eventsResponse.json() as DiagnosticEvent[];
  const failed = events.filter((event) => event.outcome === "failed");
  const rows = events.map((event) => {
    const device = escapeHtml(JSON.stringify(event.device_context ?? {}));
    return `<tr>
      <td>${escapeHtml(event.received_at)}</td>
      <td>${escapeHtml(event.event_type)} / ${escapeHtml(event.event_name)}</td>
      <td>${escapeHtml(event.screen_name)}</td>
      <td>${escapeHtml(event.outcome)}</td>
      <td>${escapeHtml(event.error_code)} ${escapeHtml(event.error_message)}</td>
      <td>${device}</td>
    </tr>`;
  }).join("");

  const html = `<!doctype html>
  <html><body>
    <h1>Booking Home — диагностический отчёт</h1>
    <p>Период: последние ${hours} ч. Событий: ${events.length}. Ошибок: ${failed.length}.</p>
    <table border="1" cellpadding="5" cellspacing="0">
      <thead><tr><th>Время</th><th>Событие</th><th>Экран</th><th>Результат</th><th>Ошибка</th><th>Устройство</th></tr></thead>
      <tbody>${rows}</tbody>
    </table>
    <p>В письмо включены максимум 500 последних событий. Поля произвольного payload намеренно не отправляются.</p>
  </body></html>`;

  const emailResponse = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${resendApiKey}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      from: reportFromEmail,
      to: [reportRecipient],
      subject: `Booking Home: диагностический отчёт за ${hours} ч.`,
      html,
    }),
  });

  if (!emailResponse.ok) {
    return json(502, { error: "Email provider rejected the diagnostic report" });
  }

  const emailResult = await emailResponse.json();
  return json(200, {
    sent: true,
    period_hours: hours,
    event_count: events.length,
    failed_count: failed.length,
    email_id: emailResult.id ?? null,
  });
});
