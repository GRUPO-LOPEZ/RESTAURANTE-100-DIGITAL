// Elegir o cambiar el PIN de cocina (ADR-0101), desde «Mi cuenta». Corre con la sesión de la persona: cada uno elige
// solo el suyo y la base decide si su cuenta puede usar PIN. Acá solo se transforma el PIN con el secreto del servidor.
import { ANON_KEY, SUPABASE_URL, json } from "../_shared/http.ts";
import { PIN_PATTERN, pinHash, usablePepper } from "../_shared/pin.ts";

const PEPPER = usablePepper(
  Deno.env.get("PIN_PEPPER"),
  SUPABASE_URL.startsWith("http://kong:8000"),
);

// Quién es, según el token. La firma la valida la puerta de funciones (verify_jwt) y otra vez la base.
function claims(token: string): { sub: string; email: string } | null {
  try {
    const payload = token.split(".")[1].replace(/-/g, "+").replace(/_/g, "/");
    const { sub, email } = JSON.parse(atob(payload));
    return typeof sub === "string" && typeof email === "string" ? { sub, email } : null;
  } catch {
    return null;
  }
}

// La contraseña actual se comprueba por el mismo camino que el ingreso: un error cuenta como intento fallido, y así
// una sesión que quedó abierta no alcanza para ponerle un PIN a otra persona. La sesión de la prueba se cierra.
async function rightPassword(email: string, password: string): Promise<boolean> {
  const res = await fetch(`${SUPABASE_URL}/functions/v1/auth-login`, {
    method: "POST",
    headers: { apikey: ANON_KEY, "content-type": "application/json" },
    body: JSON.stringify({ email, password }),
  });
  if (!res.ok) return false;
  const body = (await res.json().catch(() => null)) as {
    session?: { access_token?: string };
  } | null;
  const opened = body?.session?.access_token;
  if (opened)
    await fetch(`${SUPABASE_URL}/auth/v1/logout?scope=local`, {
      method: "POST",
      headers: { apikey: ANON_KEY, authorization: `Bearer ${opened}` },
    });
  return true;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json(405, { error: "method_not_allowed" });
  const token = req.headers.get("authorization")?.replace(/^Bearer\s+/i, "") ?? "";
  const who = claims(token);
  if (!who) return json(401, { error: "unauthorized", message: "Tenés que ingresar." });

  const body = (await req.json().catch(() => null)) as {
    pin?: unknown;
    password?: unknown;
  } | null;
  const pin = typeof body?.pin === "string" ? body.pin : "";
  if (!PIN_PATTERN.test(pin))
    return json(400, { error: "invalid_request", message: "El PIN son 4 números." });
  if (!PEPPER)
    return json(503, {
      error: "unavailable",
      message: "El PIN de cocina todavía no está configurado.",
    });

  const password = typeof body?.password === "string" ? body.password : "";
  if (!password || !(await rightPassword(who.email, password)))
    return json(403, { error: "wrong_password", message: "La contraseña no es correcta." });

  const res = await fetch(`${SUPABASE_URL}/rest/v1/rpc/set_my_pin`, {
    method: "POST",
    headers: {
      apikey: ANON_KEY,
      authorization: `Bearer ${token}`,
      "content-type": "application/json",
      "content-profile": "production",
    },
    body: JSON.stringify({ p_pin_hash: await pinHash(PEPPER, who.sub, pin) }),
  });
  const data = (await res.json().catch(() => null)) as { result?: string; message?: string } | null;
  if (!res.ok || !data)
    return json(502, { error: "unavailable", message: "No pudimos guardar el PIN." });
  return json(data.result === "applied" ? 200 : 403, {
    result: data.result,
    message: data.message,
  });
});
