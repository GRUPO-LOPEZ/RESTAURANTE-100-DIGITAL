// «Probar conexión» de un correo de salida (P5 de la revisión de Soy, ADR-0086).
//   1) La llama la app con la sesión de la persona. La base decide si puede (org.can_manage_mail_account, con su JWT).
//   2) Con la clave de servidor pide las credenciales (la contraseña sale de Vault) y entra al servidor de correo sin
//      mandar nada (verify).
//   3) Guarda «Conectado» o «No conecta» con la fecha (purchasing.mark_mail_account) y devuelve solo eso y el motivo, sin el
//      usuario ni la contraseña.
import nodemailer from "npm:nodemailer@10.6.1";

import { ANON_KEY, SUPABASE_URL, json, serviceHeaders } from "../_shared/http.ts";
import { safeError } from "../_shared/guard.ts";
import {
  type MailAccount,
  accountSecrets,
  mailErrorLabel,
  serverProblem,
  transportOptions,
} from "../_shared/mail.ts";

const LOCAL = SUPABASE_URL.startsWith("http://kong:8000");
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

// La pregunta del permiso va a org con la sesión de la persona; las credenciales y el estado, a purchasing con la clave
// de servidor (que no entra a org, M5).
async function orgRpc(fn: string, args: Record<string, unknown>, userToken?: string) {
  const headers: Record<string, string> = userToken
    ? { apikey: ANON_KEY, authorization: `Bearer ${userToken}` }
    : serviceHeaders();
  const res = await fetch(`${SUPABASE_URL}/rest/v1/rpc/${fn}`, {
    method: "POST",
    headers: {
      ...headers,
      "content-type": "application/json",
      "content-profile": userToken ? "org" : "purchasing",
    },
    body: JSON.stringify(args),
  });
  if (!res.ok) throw new Error(`${fn}: ${res.status}`);
  return res.status === 204 ? null : res.json().catch(() => null);
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json(405, { error: "method_not_allowed" });
  const token = req.headers.get("authorization")?.replace(/^Bearer\s+/i, "") ?? "";
  if (!token) return json(401, { error: "unauthorized", message: "Tenés que ingresar." });

  let id: unknown;
  try {
    id = (await req.json())?.mail_account_id;
  } catch {
    id = null;
  }
  if (typeof id !== "string" || !UUID.test(id))
    return json(400, { error: "invalid_request", message: "Falta el correo a probar." });

  let allowed = false;
  try {
    allowed = (await orgRpc("can_manage_mail_account", { p_id: id }, token)) === true;
  } catch {
    allowed = false;
  }
  if (!allowed)
    return json(403, { error: "forbidden", message: "No tenés permiso para probar este correo." });

  let account: MailAccount | undefined;
  try {
    account = ((await orgRpc("mail_account_credentials", { p_id: id })) as MailAccount[])[0];
  } catch {
    account = undefined;
  }
  if (!account) return json(404, { error: "not_found", message: "No encontramos ese correo." });

  // Fuera de local, nunca a una dirección interna. El motivo que se guarda es un texto fijo; el error real va al
  // registro de la función, sin datos de la cuenta.
  let detail = await serverProblem(account.smtp_host, LOCAL, (h, t) => Deno.resolveDns(h, t));
  if (!detail) {
    try {
      await nodemailer.createTransport(transportOptions(account, LOCAL)).verify();
    } catch (e) {
      detail = mailErrorLabel(e);
      console.error(`mail-check: ${safeError(e, accountSecrets(account))}`);
    }
  }
  const status: "connected" | "failing" = detail ? "failing" : "connected";
  try {
    await orgRpc("mark_mail_account", { p_id: id, p_status: status, p_detail: detail });
  } catch {
    return json(500, {
      error: "not_saved",
      message: "Probamos el correo pero no pudimos guardar el resultado.",
    });
  }
  return json(200, { status, detail });
});
