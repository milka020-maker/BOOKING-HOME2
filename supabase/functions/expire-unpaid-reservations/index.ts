const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-reservation-scheduler-secret",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

function json(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), { status, headers: corsHeaders });
}

Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (request.method !== "POST") {
    return json(405, { error: "Method not allowed" });
  }

  const schedulerSecret = Deno.env.get("RESERVATION_SCHEDULER_SECRET");
  const suppliedSecret = request.headers.get("x-reservation-scheduler-secret");
  if (!schedulerSecret || !suppliedSecret || suppliedSecret !== schedulerSecret) {
    return json(401, { error: "Scheduler authentication required" });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceRoleKey) {
    return json(503, { error: "Reservation expiry service is not configured" });
  }

  const rpcResponse = await fetch(
    `${supabaseUrl}/rest/v1/rpc/expire_unpaid_reservations`,
    {
      method: "POST",
      headers: {
        apikey: serviceRoleKey,
        Authorization: `Bearer ${serviceRoleKey}`,
        "Content-Type": "application/json",
      },
      body: "{}",
    },
  );

  if (!rpcResponse.ok) {
    return json(502, { error: "Could not expire overdue reservations" });
  }

  const expiredCount = await rpcResponse.json();
  return json(200, {
    success: true,
    expired_reservations: Number(expiredCount) || 0,
  });
});
