// La puerta de la tablet de cocina (ADR-0101): a quién se puede elegir, entrar con PIN, seguir, salir, leer lo
// pendiente (kitchen_view) y cargar (kitchen_record).
// No hay sesión de Supabase: quien llama se identifica con la llave de la tablet. Todo lo decide
// la base, en funciones que solo esta función puede ejecutar. La tablet nunca recibe un token de la cuenta.
import { SUPABASE_URL, json, serviceHeaders, text } from "../_shared/http.ts";
import { PIN_PATTERN, newToken, pinHash, tokenHash, usablePepper } from "../_shared/pin.ts";

const PEPPER = usablePepper(
  Deno.env.get("PIN_PEPPER"),
  SUPABASE_URL.startsWith("http://kong:8000"),
);
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const ACTIONS = new Set(["people", "open", "touch", "close", "view", "record"]);
// Lo que se puede pedir y cargar: listas cerradas.
const VIEWS = new Set(["home", "checklist", "batches"]);
const RECORDS = new Set([
  "temperature",
  "start_checklist",
  "answer",
  "close_checklist",
  "start_batch",
  "cooling",
  "label",
  "discard",
]);

Deno.serve(async (req) => {
  if (req.method !== "POST") return json(405, { error: "method_not_allowed" });
  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return json(400, { error: "invalid_request" });
  }
  const action = typeof body.action === "string" && ACTIONS.has(body.action) ? body.action : null;
  const device = text(body.device_token, 128);
  if (!action || !device) return json(400, { error: "invalid_request" });

  const args: Record<string, unknown> = {};
  let session: string | null = null;
  if (action === "open") {
    const userId = text(body.user_id, 36);
    const pin = typeof body.pin === "string" ? body.pin : "";
    if (!userId || !UUID.test(userId) || !PIN_PATTERN.test(pin))
      return json(400, { error: "invalid_request" });
    if (!PEPPER) return json(503, { error: "unavailable" });
    session = newToken();
    args.user_id = userId;
    args.pin_hash = await pinHash(PEPPER, userId, pin);
    args.session_hash = await tokenHash(session);
  } else if (action !== "people") {
    const current = text(body.session_token, 128);
    if (!current) return json(400, { error: "invalid_request" });
    args.session_hash = await tokenHash(current);
  }

  const deviceHash = await tokenHash(device);
  let fn = "kitchen_gate";
  let payload: Record<string, unknown> = {
    p_action: action,
    p_device_hash: deviceHash,
    p_args: args,
  };
  if (action === "view" || action === "record") {
    const name = text(body.name, 30) ?? "";
    const extra = body.args ?? {};
    const allowed = action === "view" ? VIEWS : RECORDS;
    if (!allowed.has(name) || typeof extra !== "object" || JSON.stringify(extra).length > 4000)
      return json(400, { error: "invalid_request" });
    fn = action === "view" ? "kitchen_view" : "kitchen_record";
    payload = {
      p_device_hash: deviceHash,
      p_session_hash: args.session_hash,
      [action === "view" ? "p_view" : "p_action"]: name,
      p_args: extra,
    };
  }

  const res = await fetch(`${SUPABASE_URL}/rest/v1/rpc/${fn}`, {
    method: "POST",
    headers: {
      ...serviceHeaders(),
      "content-type": "application/json",
      "content-profile": "production",
    },
    body: JSON.stringify(payload),
  });
  const data = (await res.json().catch(() => null)) as Record<string, unknown> | null;
  // Las validaciones de la base (22023 y 23514) ya vienen en español: se muestran. El choque con una restricción trae
  // el nombre técnico («violates …») y no.
  const code = String(data?.code);
  if (!res.ok && ["22023", "23514"].includes(code) && !String(data?.message).includes("violates"))
    return json(200, { result: "invalid", message: String(data.message) });
  if (!res.ok || !data) {
    console.error(`kitchen: ${action}: ${res.status}`);
    return json(502, { error: "unavailable" });
  }
  if (action === "open" && data.result === "ok")
    return json(200, { ...data, session_token: session });
  return json(200, data);
});
