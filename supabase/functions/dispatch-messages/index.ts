// Despacha los pedidos de lista de precios por mail desde la cuenta de la empresa (ADR-0072; decisiones 14 de Soy y
// de Joaco: Gmail, y solo los pedidos de lista).
//   1) La llama solo el disparador de la base (purchasing.trigger_dispatch, cada 10 minutos), con su clave propia
//      (DISPATCH_SECRET). Cualquier otra llamada recibe 401.
//   2) Toma hasta 20 mensajes con purchasing.next_messages_to_send (clave de servidor, que solo vive acá).
//   3) Los manda por SMTP (Gmail, puerto 465 con TLS) y marca cada uno con purchasing.mark_message.
// La contraseña de aplicación la carga Soy como secreto de la función (SMTP_PASS): nunca llega al repo, a la app, al
// navegador ni a los errores que se guardan. Sin SMTP_HOST no manda nada y deja todo en cola.
import nodemailer from "npm:nodemailer@10.6.1";

import { SUPABASE_URL, json, serviceHeaders } from "../_shared/http.ts";

const SECRET = Deno.env.get("DISPATCH_SECRET") ?? "";
const SMTP_HOST = Deno.env.get("SMTP_HOST") ?? "";
const SMTP_PORT = Number(Deno.env.get("SMTP_PORT") ?? "465");
const SMTP_USER = Deno.env.get("SMTP_USER") ?? "";
const SMTP_PASS = Deno.env.get("SMTP_PASS") ?? "";
const SMTP_FROM = Deno.env.get("SMTP_FROM") ?? SMTP_USER;

// Compara dos textos en tiempo constante (la clave del disparador no se adivina midiendo cuánto tarda).
export function sameSecret(a: string, b: string): boolean {
  const x = new TextEncoder().encode(a);
  const y = new TextEncoder().encode(b);
  let diff = x.length ^ y.length;
  for (let i = 0; i < Math.max(x.length, y.length); i++) diff |= (x[i] ?? 0) ^ (y[i] ?? 0);
  return diff === 0 && a.length > 0;
}

// El error que se guarda: corto y sin datos de la cuenta (ni el usuario ni la contraseña).
export function safeError(e: unknown): string {
  const raw = e instanceof Error ? e.message : String(e);
  let text = raw;
  for (const s of [SMTP_PASS, SMTP_USER].filter((v) => v.length > 0))
    text = text.split(s).join("[oculto]");
  return text.replace(/\s+/g, " ").trim().slice(0, 300) || "Error de envío";
}

async function rpc(fn: string, args: Record<string, unknown>): Promise<unknown> {
  const res = await fetch(`${SUPABASE_URL}/rest/v1/rpc/${fn}`, {
    method: "POST",
    headers: {
      ...serviceHeaders(),
      "content-type": "application/json",
      "content-profile": "purchasing",
    },
    body: JSON.stringify(args),
  });
  if (!res.ok) throw new Error(`${fn}: ${res.status} ${(await res.text()).slice(0, 160)}`);
  return res.json();
}

type Message = { id: string; target: string; subject: string; body: string };

Deno.serve(async (req) => {
  if (req.method !== "POST") return json(405, { error: "method_not_allowed" });
  if (!sameSecret(req.headers.get("x-dispatch-secret") ?? "", SECRET))
    return json(401, { error: "unauthorized" });
  // Sin el correo configurado (por ejemplo, antes de que Soy cargue los secretos), no se toma nada: queda en cola.
  if (!SMTP_HOST) return json(200, { sent: 0, failed: 0, skipped: "sin correo configurado" });

  const transport = nodemailer.createTransport({
    host: SMTP_HOST,
    port: SMTP_PORT,
    secure: SMTP_PORT === 465,
    auth: SMTP_USER ? { user: SMTP_USER, pass: SMTP_PASS } : undefined,
    // Gmail va con TLS en el 465. Mailpit (local, sin cuenta) no tiene TLS: sin usuario no se intenta.
    ignoreTLS: !SMTP_USER,
    tls: { minVersion: "TLSv1.2" },
  });

  let messages: Message[];
  try {
    messages = (await rpc("next_messages_to_send", { p_limit: 20 })) as Message[];
  } catch (e) {
    return json(500, { error: "no_queue", message: safeError(e) });
  }

  let sent = 0;
  let failed = 0;
  for (const m of messages) {
    try {
      await transport.sendMail({ from: SMTP_FROM, to: m.target, subject: m.subject, text: m.body });
      await rpc("mark_message", { p_id: m.id, p_sent: true });
      sent++;
    } catch (e) {
      failed++;
      await rpc("mark_message", { p_id: m.id, p_sent: false, p_error: safeError(e) }).catch(
        () => null,
      );
    }
  }
  return json(200, { sent, failed });
});
