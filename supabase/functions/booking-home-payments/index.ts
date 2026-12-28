import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
import md5 from "npm:md5@2.3.0";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function response(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}
function same(a: string, b: string) {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}
function minorFromClick(raw: string): number | null {
  if (!/^\d+(?:\.\d{1,2})?$/.test(raw)) return null;
  const [whole, fraction = ""] = raw.split(".");
  const value = Number(whole) * 100 + Number((fraction + "00").slice(0, 2));
  return Number.isSafeInteger(value) && value > 0 ? value : null;
}
function paymeError(id: unknown, code: number, ru: string, data?: string) {
  return {
    jsonrpc: "2.0",
    id: id ?? null,
    error: {
      code,
      message: { ru, uz: ru, en: ru },
      ...(data ? { data } : {}),
    },
  };
}
function paymeOk(id: unknown, result: Record<string, unknown>) {
  return { jsonrpc: "2.0", id: id ?? null, result };
}
function encodeBase64Utf8(value: string) {
  const bytes = new TextEncoder().encode(value);
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary);
}

Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (request.method !== "POST") return response(405, { error: "Method not allowed" });

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceKey) return response(503, { error: "Server database credentials are unavailable" });
  const admin = createClient(supabaseUrl, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });

  // Authenticated app request: create a provider checkout URL from the server-calculated booking total.
  if ((request.headers.get("content-type") ?? "").includes("application/json")) {
    let payload: Record<string, unknown>;
    try { payload = await request.json(); } catch { return response(400, { error: "Invalid JSON" }); }
    if (payload.action === "create-checkout") {
      const authorization = request.headers.get("Authorization");
      if (!anonKey || !authorization) return response(401, { error: "Authenticated guest session required" });
      const userClient = createClient(supabaseUrl, anonKey, { global: { headers: { Authorization: authorization } } });
      const { data: { user }, error: authError } = await userClient.auth.getUser();
      if (authError || !user) return response(401, { error: "Invalid or expired session" });
      if (typeof payload.reservation_id !== "string" || !["click", "payme"].includes(String(payload.provider))) {
        return response(400, { error: "reservation_id and provider=click|payme are required" });
      }
      const { data: reservation, error } = await userClient.from("reservations")
        .select("id,guest_id,total,currency,payment_status,status,payment_deadline_at")
        .eq("id", payload.reservation_id).eq("guest_id", user.id).maybeSingle();
      if (error || !reservation) return response(404, { error: "Reservation not found" });
      if (reservation.currency !== "UZS" || Number(reservation.total) <= 0) return response(409, { error: "Only positive UZS bookings can be paid online" });
      if (["paid", "refunded"].includes(reservation.payment_status) ||
          ["cancelled", "declined", "checked_out"].includes(reservation.status) ||
          (reservation.payment_deadline_at && Date.parse(reservation.payment_deadline_at) <= Date.now())) {
        return response(409, { error: "Reservation is not payable or its payment deadline expired" });
      }
      const amountMinor = Number(reservation.total) * 100;
      if (!Number.isSafeInteger(amountMinor)) return response(409, { error: "Booking total is outside the supported payment range" });

      if (payload.provider === "click") {
        const merchantId = Deno.env.get("CLICK_MERCHANT_ID");
        const serviceId = Deno.env.get("CLICK_SERVICE_ID");
        if (!merchantId || !serviceId) return response(503, { error: "Click merchant credentials are not configured" });
        const url = new URL("https://my.click.uz/services/pay");
        url.searchParams.set("service_id", serviceId);
        url.searchParams.set("merchant_id", merchantId);
        url.searchParams.set("amount", Number(reservation.total).toFixed(2));
        url.searchParams.set("transaction_param", reservation.id);
        const returnUrl = Deno.env.get("CLICK_RETURN_URL");
        if (returnUrl) url.searchParams.set("return_url", returnUrl);
        return response(200, { provider: "click", checkout_url: url.toString(), amount: reservation.total, currency: "UZS" });
      }

      const merchantId = Deno.env.get("PAYME_MERCHANT_ID");
      if (!merchantId) return response(503, { error: "Payme merchant ID is not configured" });
      const accountField = Deno.env.get("PAYME_ACCOUNT_FIELD") ?? "reservation_id";
      const params = [
        "m=" + merchantId,
        "ac." + accountField + "=" + reservation.id,
        "a=" + String(amountMinor),
        "l=ru",
      ];
      const returnUrl = Deno.env.get("PAYME_RETURN_URL");
      if (returnUrl) params.push("c=" + returnUrl);
      const base = Deno.env.get("PAYME_CHECKOUT_URL") ?? "https://checkout.paycom.uz";
      return response(200, {
        provider: "payme",
        checkout_url: base.replace(/\/$/, "") + "/" + encodeBase64Utf8(params.join(";")),
        amount: reservation.total,
        amount_tiyin: amountMinor,
        currency: "UZS",
      });
    }

    // Payme Business Merchant API uses JSON-RPC 2.0 and HTTP Basic authentication.
    const paymeKey = Deno.env.get("PAYME_MERCHANT_KEY");
    const expectedAuth = paymeKey ? "Basic " + btoa((Deno.env.get("PAYME_MERCHANT_LOGIN") ?? "Paycom") + ":" + paymeKey) : "";
    if (!paymeKey || !same(request.headers.get("Authorization") ?? "", expectedAuth)) {
      return response(200, paymeError(payload.id, -32504, "Недостаточно привилегий для выполнения метода"));
    }
    const method = String(payload.method ?? "");
    const params = (payload.params && typeof payload.params === "object" ? payload.params : {}) as Record<string, any>;
    const transactionId = typeof params.id === "string" ? params.id : "";
    const now = Date.now();

    async function getReservation(reservationId: unknown) {
      if (typeof reservationId !== "string") return null;
      const { data } = await admin.from("reservations")
        .select("id,guest_id,total,currency,payment_status,status,payment_deadline_at")
        .eq("id", reservationId).maybeSingle();
      return data;
    }
    function payable(row: any, amount: number) {
      return !!row && row.currency === "UZS" && Number(row.total) * 100 === amount &&
        !["paid", "refunded"].includes(row.payment_status) &&
        !["cancelled", "declined", "checked_out"].includes(row.status) &&
        (!row.payment_deadline_at || Date.parse(row.payment_deadline_at) > now);
    }
    async function loadPaymeAttempt() {
      if (!transactionId) return null;
      const { data } = await admin.from("booking_payment_attempts").select("*")
        .eq("provider", "payme").eq("provider_transaction_id", transactionId).maybeSingle();
      return data;
    }
    if (method === "CheckPerformTransaction") {
      const reservationId = params.account?.reservation_id;
      const reservation = await getReservation(reservationId);
      if (!reservation) return response(200, paymeError(payload.id, -31050, "Бронирование не найдено", "account"));
      if (!Number.isSafeInteger(Number(params.amount)) || !payable(reservation, Number(params.amount))) {
        return response(200, paymeError(payload.id, -31001, "Неверная сумма или бронирование недоступно"));
      }
      const { data: activeAttempt } = await admin.from("booking_payment_attempts").select("id")
        .eq("reservation_id", reservation.id).eq("state", 1).maybeSingle();
      if (activeAttempt) return response(200, paymeError(payload.id, -31008, "Для бронирования уже создана ожидающая транзакция"));
      return response(200, paymeOk(payload.id, { allow: true }));
    }
    if (method === "CreateTransaction") {
      const reservationId = params.account?.reservation_id;
      const amount = Number(params.amount);
      const providerTime = Number(params.time);
      const reservation = await getReservation(reservationId);
      if (!reservation) return response(200, paymeError(payload.id, -31050, "Бронирование не найдено", "account"));
      if (!Number.isSafeInteger(amount) || !payable(reservation, amount)) {
        return response(200, paymeError(payload.id, -31001, "Неверная сумма или бронирование недоступно"));
      }
      if (!transactionId || !Number.isSafeInteger(providerTime) || providerTime <= 0) {
        return response(200, paymeError(payload.id, -31008, "Невозможно выполнить операцию"));
      }
      const existing = await loadPaymeAttempt();
      if (existing) {
        if (existing.reservation_id !== reservation.id || Number(existing.amount_minor) !== amount) {
          return response(200, paymeError(payload.id, -31008, "Идентификатор транзакции уже используется"));
        }
        if (Number(existing.state) < 0) return response(200, paymeError(payload.id, -31008, "Транзакция отменена"));
        return response(200, paymeOk(payload.id, { create_time: Number(existing.provider_created_at), transaction: String(existing.id), state: Number(existing.state) }));
      }
      const { data: activeAttempt } = await admin.from("booking_payment_attempts").select("id")
        .eq("reservation_id", reservation.id).eq("state", 1).maybeSingle();
      if (activeAttempt) return response(200, paymeError(payload.id, -31008, "Для бронирования уже создана ожидающая транзакция"));
      const { data: attempt, error: insertError } = await admin.from("booking_payment_attempts").insert({
        provider: "payme",
        provider_transaction_id: transactionId,
        reservation_id: reservation.id,
        amount_minor: amount,
        provider_created_at: providerTime,
        state: 1,
        provider_payload: { account: { reservation_id: reservation.id } },
      }).select("id,provider_created_at,state").single();
      if (insertError || !attempt) {
        const duplicate = await loadPaymeAttempt();
        if (duplicate && duplicate.reservation_id === reservation.id && Number(duplicate.amount_minor) === amount && Number(duplicate.state) > 0) {
          return response(200, paymeOk(payload.id, { create_time: Number(duplicate.provider_created_at), transaction: String(duplicate.id), state: Number(duplicate.state) }));
        }
        return response(200, paymeError(payload.id, -31008, "Не удалось сохранить транзакцию"));
      }
      return response(200, paymeOk(payload.id, { create_time: Number(attempt.provider_created_at), transaction: String(attempt.id), state: 1 }));
    }
    if (method === "PerformTransaction") {
      const attempt = await loadPaymeAttempt();
      if (!attempt) return response(200, paymeError(payload.id, -31003, "Транзакция не найдена"));
      if (Number(attempt.state) === 2) return response(200, paymeOk(payload.id, { transaction: String(attempt.id), perform_time: Number(attempt.perform_time), state: 2 }));
      if (Number(attempt.state) !== 1) return response(200, paymeError(payload.id, -31008, "Транзакция отменена"));
      if (now - Number(attempt.provider_created_at) > 43_200_000) {
        await admin.from("booking_payment_attempts").update({ state: -1, cancel_time: now, reason: 4, updated_at: new Date().toISOString() }).eq("id", attempt.id);
        return response(200, paymeError(payload.id, -31008, "Истекло время оплаты"));
      }
      const { error: confirmError } = await admin.rpc("confirm_booking_payment", {
        p_reservation_id: attempt.reservation_id,
        p_provider: "payme",
        p_provider_transaction_id: transactionId,
        p_amount: Number(attempt.amount_minor) / 100,
      });
      if (confirmError) return response(200, paymeError(payload.id, -31008, "Не удалось подтвердить оплату"));
      const performTime = Date.now();
      const { error: updateError } = await admin.from("booking_payment_attempts").update({
        state: 2, perform_time: performTime, updated_at: new Date().toISOString(),
      }).eq("id", attempt.id).eq("state", 1);
      if (updateError) return response(200, paymeError(payload.id, -31008, "Не удалось сохранить результат оплаты"));
      return response(200, paymeOk(payload.id, { transaction: String(attempt.id), perform_time: performTime, state: 2 }));
    }
    if (method === "CancelTransaction") {
      const attempt = await loadPaymeAttempt();
      if (!attempt) return response(200, paymeError(payload.id, -31003, "Транзакция не найдена"));
      const state = Number(attempt.state);
      if (state === -1 || state === -2) {
        return response(200, paymeOk(payload.id, { transaction: String(attempt.id), cancel_time: Number(attempt.cancel_time), state }));
      }
      const cancelTime = Date.now();
      const reason = Number.isInteger(Number(params.reason)) ? Number(params.reason) : null;
      if (state === 1) {
        await admin.from("booking_payment_attempts").update({ state: -1, cancel_time: cancelTime, reason, updated_at: new Date().toISOString() }).eq("id", attempt.id);
        return response(200, paymeOk(payload.id, { transaction: String(attempt.id), cancel_time: cancelTime, state: -1 }));
      }
      const { data: reservation } = await admin.from("reservations").select("status").eq("id", attempt.reservation_id).maybeSingle();
      if (reservation?.status === "checked_out") return response(200, paymeError(payload.id, -31007, "Услуга уже предоставлена полностью"));
      const { error: cancelError } = await admin.rpc("cancel_booking_payment", {
        p_provider: "payme",
        p_provider_transaction_id: transactionId,
        p_reason: "Payme cancellation reason " + String(reason ?? "unknown"),
      });
      if (cancelError) return response(200, paymeError(payload.id, -31008, "Не удалось отменить оплаченное бронирование"));
      await admin.from("booking_payment_attempts").update({ state: -2, cancel_time: cancelTime, reason, updated_at: new Date().toISOString() }).eq("id", attempt.id);
      return response(200, paymeOk(payload.id, { transaction: String(attempt.id), cancel_time: cancelTime, state: -2 }));
    }
    if (method === "CheckTransaction") {
      const attempt = await loadPaymeAttempt();
      if (!attempt) return response(200, paymeError(payload.id, -31003, "Транзакция не найдена"));
      return response(200, paymeOk(payload.id, {
        create_time: Number(attempt.provider_created_at),
        perform_time: Number(attempt.perform_time ?? 0),
        cancel_time: Number(attempt.cancel_time ?? 0),
        transaction: String(attempt.id),
        state: Number(attempt.state),
        reason: attempt.reason ?? null,
      }));
    }
    if (method === "GetStatement") {
      const from = Number(params.from), to = Number(params.to);
      if (!Number.isSafeInteger(from) || !Number.isSafeInteger(to) || from <= 0 || to < from) {
        return response(200, paymeError(payload.id, -31008, "Неверный период"));
      }
      const { data: attempts, error: statementError } = await admin.from("booking_payment_attempts")
        .select("id,provider_transaction_id,reservation_id,amount_minor,provider_created_at,state,perform_time,cancel_time,reason")
        .eq("provider", "payme").gte("provider_created_at", from).lte("provider_created_at", to)
        .order("provider_created_at", { ascending: true }).limit(1000);
      if (statementError) return response(200, paymeError(payload.id, -32400, "Системная ошибка"));
      return response(200, paymeOk(payload.id, {
        transactions: (attempts ?? []).map((a: any) => ({
          id: a.provider_transaction_id,
          time: Number(a.provider_created_at),
          amount: Number(a.amount_minor),
          account: { reservation_id: a.reservation_id },
          create_time: Number(a.provider_created_at),
          perform_time: Number(a.perform_time ?? 0),
          cancel_time: Number(a.cancel_time ?? 0),
          transaction: String(a.id),
          state: Number(a.state),
          reason: a.reason ?? null,
        })),
      }));
    }
    return response(200, paymeError(payload.id, -32601, "Метод не найден"));
  }

  // Click SHOP API uses form-urlencoded callbacks with MD5 signatures.
  const form = new URLSearchParams(await request.text());
  const get = (key: string) => form.get(key) ?? "";
  const clickTransId = get("click_trans_id");
  const serviceId = get("service_id");
  const merchantTransId = get("merchant_trans_id");
  const amountRaw = get("amount");
  const action = get("action");
  const signTime = get("sign_time");
  const sign = get("sign_string");
  const clickSecret = Deno.env.get("CLICK_SECRET_KEY");
  const configuredServiceId = Deno.env.get("CLICK_SERVICE_ID");
  const clickId = Number(clickTransId);
  const amountMinor = minorFromClick(amountRaw);
  const actionNumber = Number(action);

  function clickError(code: number, note: string, prepareId?: number) {
    return response(200, {
      click_trans_id: Number.isFinite(clickId) ? clickId : clickTransId,
      merchant_trans_id: merchantTransId,
      ...(actionNumber === 1
        ? { merchant_confirm_id: code === 0 ? prepareId ?? null : null }
        : (prepareId ? { merchant_prepare_id: prepareId } : {})),
      error: code,
      error_note: note,
    });
  }
  if (!clickSecret || !configuredServiceId) return clickError(-1, "Click merchant is not configured");
  if (serviceId !== configuredServiceId) return clickError(-1, "Invalid service_id");
  if (!clickTransId || !merchantTransId || !amountRaw || !action || amountMinor === null || !signTime || !sign) return clickError(-2, "Invalid request parameters");
  if (![0, 1].includes(actionNumber)) return clickError(-3, "Invalid action");
  const signatureParts = [clickTransId, serviceId, clickSecret, merchantTransId];
  if (actionNumber === 1) signatureParts.push(get("merchant_prepare_id"));
  signatureParts.push(amountRaw, action, signTime);
  const expectedSignature = md5(signatureParts.join(""));
  if (!same(expectedSignature.toLowerCase(), sign.toLowerCase())) return clickError(-1, "SIGN CHECK FAILED");

  const { data: reservation } = await admin.from("reservations")
    .select("id,total,currency,payment_status,status,payment_deadline_at")
    .eq("id", merchantTransId).maybeSingle();
  if (!reservation) return clickError(-5, "Reservation not found");
  if (reservation.currency !== "UZS" || amountMinor !== Number(reservation.total) * 100) return clickError(-2, "Incorrect amount");

  if (actionNumber === 0) {
    if (["paid", "refunded"].includes(reservation.payment_status)) return clickError(-4, "Already paid");
    if (["cancelled", "declined", "checked_out"].includes(reservation.status) ||
        (reservation.payment_deadline_at && Date.parse(reservation.payment_deadline_at) <= Date.now())) {
      return clickError(-9, "Reservation is not payable");
    }
    const { data: existing } = await admin.from("booking_payment_attempts").select("id,reservation_id,amount_minor,state")
      .eq("provider", "click").eq("provider_transaction_id", clickTransId).maybeSingle();
    if (existing) {
      if (existing.reservation_id !== reservation.id || Number(existing.amount_minor) !== amountMinor) return clickError(-1, "Transaction ID conflict");
      if (Number(existing.state) === 2) return clickError(-4, "Already paid");
      if (Number(existing.state) < 0) return clickError(-9, "Transaction cancelled");
      return clickError(0, "Success", Number(existing.id));
    }
    const { data: activeAttempt } = await admin.from("booking_payment_attempts").select("id")
      .eq("reservation_id", reservation.id).eq("state", 1).maybeSingle();
    if (activeAttempt) return clickError(-9, "Another payment attempt is already pending");
    const { data: attempt, error: insertError } = await admin.from("booking_payment_attempts").insert({
      provider: "click",
      provider_transaction_id: clickTransId,
      reservation_id: reservation.id,
      amount_minor: amountMinor,
      provider_created_at: Date.now(),
      state: 1,
      provider_payload: { click_paydoc_id: get("click_paydoc_id"), sign_time: signTime },
    }).select("id").single();
    if (insertError || !attempt) return clickError(-8, "Could not prepare payment");
    return clickError(0, "Success", Number(attempt.id));
  }

  const prepareId = Number(get("merchant_prepare_id"));
  const { data: attempt } = await admin.from("booking_payment_attempts").select("*")
    .eq("id", prepareId).eq("provider", "click").eq("provider_transaction_id", clickTransId)
    .eq("reservation_id", reservation.id).maybeSingle();
  if (!attempt || Number(attempt.amount_minor) !== amountMinor) return clickError(-6, "Prepare transaction not found", prepareId || undefined);
  if (Number(attempt.state) === 2) return clickError(-4, "Already paid", prepareId);
  if (Number(attempt.state) < 0) return clickError(-9, "Transaction cancelled", prepareId);
  if (Number(get("error")) < 0) {
    await admin.from("booking_payment_attempts").update({ state: -1, cancel_time: Date.now(), reason: Number(get("error")), updated_at: new Date().toISOString() }).eq("id", prepareId);
    return clickError(-9, "Click transaction cancelled", prepareId);
  }
  const { error: confirmError } = await admin.rpc("confirm_booking_payment", {
    p_reservation_id: reservation.id,
    p_provider: "click",
    p_provider_transaction_id: clickTransId,
    p_amount: Number(reservation.total),
  });
  if (confirmError) return clickError(-8, "Payment confirmation failed", prepareId);
  await admin.from("booking_payment_attempts").update({ state: 2, perform_time: Date.now(), updated_at: new Date().toISOString() }).eq("id", prepareId);
  return clickError(0, "Success", prepareId);
});
