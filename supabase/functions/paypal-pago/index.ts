import { serve } from "https://deno.land/std@0.224.0/http/server.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const PLANES: Record<string, { precio: number; dispositivos: number; cajas: number; ecf: boolean }> = {
  basico: { precio: 4.99, dispositivos: 1, cajas: 1, ecf: false },
  simplificado: { precio: 9.99, dispositivos: 3, cajas: 3, ecf: false },
  pro: { precio: 19.99, dispositivos: 99, cajas: 99, ecf: true },
};

type PagoPendiente = {
  paypal_order_id: string;
  negocio_id: string;
  referencia: string;
  plan: string;
  monto: number;
  moneda: string;
  estado: string;
  paypal_capture_id: string | null;
};

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json; charset=utf-8" },
  });
}

function requiredEnv(name: string): string {
  const value = Deno.env.get(name)?.trim();
  if (!value) throw new Error(`server_config_missing:${name}`);
  return value;
}

function restHeaders(serviceKey: string) {
  return {
    apikey: serviceKey,
    Authorization: `Bearer ${serviceKey}`,
    "Content-Type": "application/json",
  };
}

async function currentUser(req: Request) {
  const authorization = req.headers.get("Authorization") ?? "";
  if (!authorization.startsWith("Bearer ")) throw new Error("auth_required");
  const token = authorization.slice(7).trim();
  if (!token) throw new Error("auth_required");

  const url = requiredEnv("SUPABASE_URL");
  const anonKey = requiredEnv("SUPABASE_ANON_KEY");
  const response = await fetch(`${url}/auth/v1/user`, {
    headers: { apikey: anonKey, Authorization: `Bearer ${token}` },
  });
  if (!response.ok) throw new Error("invalid_session");
  const user = await response.json();
  const metadata = user?.app_metadata ?? {};
  const negocioId = String(metadata.negocio_id ?? "").trim();
  const username = String(metadata.username ?? user?.user_metadata?.username ?? "").trim();
  if (!negocioId || !/^[0-9a-f-]{36}$/i.test(negocioId) || !username) {
    throw new Error("business_session_required");
  }

  const serviceKey = requiredEnv("SUPABASE_SERVICE_ROLE_KEY");
  const query = new URLSearchParams({
    select: "id",
    negocio_id: `eq.${negocioId}`,
    username: `eq.${username}`,
    activo: "eq.true",
    limit: "1",
  });
  const activeUser = await fetch(`${url}/rest/v1/usuarios?${query}`, {
    headers: restHeaders(serviceKey),
  });
  if (!activeUser.ok) throw new Error("user_validation_failed");
  const activeRows = await activeUser.json();
  if (!Array.isArray(activeRows) || activeRows.length !== 1) {
    throw new Error("active_business_user_required");
  }

  return { token, negocioId, username, url, anonKey, serviceKey };
}

async function paypalAccessToken() {
  const client = requiredEnv("PAYPAL_CLIENT_ID");
  const secret = requiredEnv("PAYPAL_SECRET");
  const environment = (Deno.env.get("PAYPAL_ENV") ?? "sandbox").toLowerCase();
  if (environment !== "live" && environment !== "sandbox") {
    throw new Error("invalid_paypal_environment");
  }
  const base = environment === "live"
    ? "https://api-m.paypal.com"
    : "https://api-m.sandbox.paypal.com";

  const response = await fetch(`${base}/v1/oauth2/token`, {
    method: "POST",
    headers: {
      Authorization: `Basic ${btoa(`${client}:${secret}`)}`,
      "Content-Type": "application/x-www-form-urlencoded",
    },
    body: "grant_type=client_credentials",
  });
  const result = await response.json();
  if (!response.ok || typeof result.access_token !== "string") {
    console.error("paypal_auth_failed", response.status);
    throw new Error("paypal_auth_failed");
  }
  return { token: result.access_token as string, base };
}

async function readDiscount(
  campaignId: string | null,
  plan: string,
  identity: Awaited<ReturnType<typeof currentUser>>,
) {
  if (!campaignId) return { percent: 0, id: null as string | null };
  if (!/^[0-9a-f-]{36}$/i.test(campaignId)) throw new Error("invalid_campaign");

  const response = await fetch(
    `${identity.url}/rest/v1/rpc/listar_campanas_vigentes`,
    {
      method: "POST",
      headers: {
        apikey: identity.anonKey,
        Authorization: `Bearer ${identity.token}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ p_para_registro: false }),
    },
  );
  if (!response.ok) throw new Error("campaign_validation_failed");
  const rows = await response.json();
  if (!Array.isArray(rows)) throw new Error("campaign_validation_failed");
  const campaign = rows.find((row: Record<string, unknown>) => String(row.id) === campaignId);
  if (!campaign || campaign.activa !== true || campaign.tipo !== "descuento") {
    throw new Error("campaign_not_eligible");
  }
  if (
    campaign.segmento_objetivo === "plan_especifico" &&
    String(campaign.plan_aplicar ?? "").toLowerCase() !== plan
  ) {
    throw new Error("campaign_plan_mismatch");
  }
  const match = String(campaign.valor ?? "").match(/(\d+(?:[.,]\d+)?)/);
  const percent = Number((match?.[1] ?? "").replace(",", "."));
  if (!Number.isFinite(percent) || percent <= 0 || percent > 100) {
    throw new Error("invalid_campaign_discount");
  }
  return { percent, id: campaignId };
}

async function createOrder(req: Request, body: Record<string, unknown>) {
  const identity = await currentUser(req);
  // Compat app: plan_codigo (legacy/deploy) y plan (cliente actual)
  const plan = String(body.plan_codigo ?? body.plan ?? "")
    .toLowerCase()
    .trim();
  if (!plan) throw new Error("plan_codigo requerido");
  const product = PLANES[plan];
  if (!product) throw new Error("unsupported_plan");

  const campaignId = body.campaign_id ? String(body.campaign_id).trim() : null;
  const discount = await readDiscount(campaignId, plan, identity);
  const amount = Math.round(product.precio * (1 - discount.percent / 100) * 100) / 100;
  if (amount <= 0) throw new Error("zero_amount_not_supported");

  const recentQuery = new URLSearchParams({
    select: "paypal_order_id",
    negocio_id: `eq.${identity.negocioId}`,
    estado: "eq.pendiente",
    created_at: `gte.${new Date(Date.now() - 15 * 60_000).toISOString()}`,
    limit: "6",
  });
  const recentResponse = await fetch(
    `${identity.url}/rest/v1/pagos_paypal?${recentQuery}`,
    { headers: restHeaders(identity.serviceKey) },
  );
  if (!recentResponse.ok) throw new Error("payment_limit_check_failed");
  const recent = await recentResponse.json();
  if (Array.isArray(recent) && recent.length >= 5) {
    throw new Error("too_many_pending_orders");
  }

  const reference = `FG-${crypto.randomUUID().replaceAll("-", "").slice(0, 12).toUpperCase()}`;
  const paypal = await paypalAccessToken();
  const orderResponse = await fetch(`${paypal.base}/v2/checkout/orders`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${paypal.token}`,
      "Content-Type": "application/json",
      Prefer: "return=representation",
    },
    body: JSON.stringify({
      intent: "CAPTURE",
      purchase_units: [{
        reference_id: reference,
        custom_id: reference,
        description: `FiscoGest ${plan} mensual`,
        amount: { currency_code: "USD", value: amount.toFixed(2) },
      }],
      payment_source: {
        paypal: {
          experience_context: {
            brand_name: "FiscoGest",
            locale: "es-DO",
            landing_page: "GUEST_CHECKOUT",
            payment_method_preference: "UNRESTRICTED",
            shipping_preference: "NO_SHIPPING",
            user_action: "PAY_NOW",
            return_url: "https://fiscogest.local/paypal/return",
            cancel_url: "https://fiscogest.local/paypal/cancel",
          },
        },
      },
    }),
  });
  const order = await orderResponse.json();
  if (!orderResponse.ok || typeof order.id !== "string") {
    console.error("paypal_create_order_failed", orderResponse.status);
    throw new Error("paypal_create_order_failed");
  }
  const links = Array.isArray(order.links) ? order.links : [];
  const approve = links.find((link: Record<string, unknown>) =>
    link.rel === "payer-action" || link.rel === "approve"
  )?.href;
  if (typeof approve !== "string" || !approve.startsWith("https://")) {
    throw new Error("paypal_approval_url_missing");
  }

  const insertResponse = await fetch(`${identity.url}/rest/v1/pagos_paypal`, {
    method: "POST",
    headers: {
      ...restHeaders(identity.serviceKey),
      Prefer: "return=minimal",
    },
    body: JSON.stringify({
      paypal_order_id: order.id,
      negocio_id: identity.negocioId,
      referencia: reference,
      plan,
      vigencia_tipo: "mensual",
      monto: amount,
      moneda: "USD",
      campana_id: discount.id,
      descuento_pct: discount.percent,
    }),
  });
  if (!insertResponse.ok) {
    console.error("paypal_order_persist_failed", insertResponse.status);
    throw new Error("payment_order_persist_failed");
  }

  return json({
    order_id: order.id,
    approve_url: approve,
    reference,
    amount,
    currency: "USD",
  });
}

async function captureOrder(req: Request, body: Record<string, unknown>) {
  const identity = await currentUser(req);
  const orderId = String(body.order_id ?? "").trim();
  if (!/^[A-Z0-9-]{8,64}$/i.test(orderId)) throw new Error("invalid_order_id");

  const query = new URLSearchParams({
    select: "paypal_order_id,negocio_id,referencia,plan,monto,moneda,estado,paypal_capture_id",
    paypal_order_id: `eq.${orderId}`,
    negocio_id: `eq.${identity.negocioId}`,
    limit: "1",
  });
  const lookup = await fetch(`${identity.url}/rest/v1/pagos_paypal?${query}`, {
    headers: restHeaders(identity.serviceKey),
  });
  if (!lookup.ok) throw new Error("payment_order_lookup_failed");
  const rows = await lookup.json();
  if (!Array.isArray(rows) || rows.length !== 1) throw new Error("payment_order_not_found");
  const payment = rows[0] as PagoPendiente;

  if (payment.estado === "capturado" && payment.paypal_capture_id) {
    return json({
      payment_confirmed: true,
      order_id: orderId,
      capture_id: payment.paypal_capture_id,
      idempotent: true,
    });
  }

  const paypal = await paypalAccessToken();
  let captureResponse = await fetch(`${paypal.base}/v2/checkout/orders/${orderId}/capture`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${paypal.token}`,
      "Content-Type": "application/json",
      Prefer: "return=representation",
    },
    body: "{}",
  });
  let capture = await captureResponse.json();

  // Reintento idempotente: si PayPal ya capturó pero se perdió la respuesta,
  // consultamos la orden para confirmar el capture previo.
  if (!captureResponse.ok) {
    const orderResponse = await fetch(`${paypal.base}/v2/checkout/orders/${orderId}`, {
      headers: { Authorization: `Bearer ${paypal.token}` },
    });
    const order = await orderResponse.json();
    if (!orderResponse.ok || order.status !== "COMPLETED") {
      console.error("paypal_capture_failed", captureResponse.status);
      throw new Error("paypal_capture_not_confirmed");
    }
    capture = order;
  }

  const unit = Array.isArray(capture.purchase_units) ? capture.purchase_units[0] : null;
  const captureData = unit?.payments?.captures?.find(
    (item: Record<string, unknown>) => item.status === "COMPLETED",
  );
  const value = Number(captureData?.amount?.value ?? NaN);
  const currency = String(captureData?.amount?.currency_code ?? "").toUpperCase();
  if (
    capture.status !== "COMPLETED" ||
    !captureData?.id ||
    currency !== payment.moneda ||
    !Number.isFinite(value) ||
    Math.round(value * 100) !== Math.round(Number(payment.monto) * 100) ||
    String(unit?.reference_id ?? "") !== payment.referencia ||
    String(unit?.custom_id ?? "") !== payment.referencia
  ) {
    throw new Error("paypal_capture_verification_failed");
  }

  const confirmResponse = await fetch(
    `${identity.url}/rest/v1/rpc/confirmar_pago_paypal`,
    {
      method: "POST",
      headers: restHeaders(identity.serviceKey),
      body: JSON.stringify({
        p_paypal_order_id: orderId,
        p_capture_id: String(captureData.id),
        p_monto: value,
        p_moneda: currency,
      }),
    },
  );
  if (!confirmResponse.ok) {
    console.error("paypal_license_activation_failed", confirmResponse.status);
    throw new Error("payment_confirmed_but_license_pending");
  }
  const activation = await confirmResponse.json();
  if (activation?.confirmed !== true) throw new Error("license_activation_unconfirmed");

  return json({
    payment_confirmed: true,
    order_id: orderId,
    capture_id: String(captureData.id),
    license: activation,
  });
}

serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  try {
    const body = await req.json();
    if (!body || typeof body !== "object" || Array.isArray(body)) {
      return json({ error: "invalid_request" }, 400);
    }
    const action = String(body.action ?? "").toLowerCase();
    if (action === "create") return await createOrder(req, body);
    if (action === "capture") return await captureOrder(req, body);
    return json({ error: "invalid_action" }, 400);
  } catch (error) {
    const message = error instanceof Error ? error.message : "unexpected_error";
    const statuses: Record<string, number> = {
      auth_required: 401,
      invalid_session: 401,
      business_session_required: 403,
      active_business_user_required: 403,
      unsupported_plan: 400,
      campaign_not_eligible: 409,
      campaign_plan_mismatch: 409,
      too_many_pending_orders: 429,
      payment_order_not_found: 404,
    };
    if (message.startsWith("server_config_missing:")) {
      console.error(message);
      return json({ error: "payment_backend_not_configured" }, 503);
    }
    if (message.includes("paypal_") || message.includes("payment_order_persist")) {
      console.error("paypal_edge_error", message);
    }
    return json({ error: message }, statuses[message] ?? 400);
  }
});
