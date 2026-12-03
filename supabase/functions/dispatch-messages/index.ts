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
import { safeError as redact, sameSecret, usableSecret } from "../_shared/guard.ts";

// Solo en la máquina de desarrollo (la base local se llama kong:8000): Mailpit, sin cuenta, y una clave de prueba. En
// staging y producción la dirección es otra y todo sale de los secretos de la función (si faltan, no manda nada).
const LOCAL = SUPABASE_URL.startsWith("http://kong:8000");
const env = (name: string, local: string) => Deno.env.get(name) ?? (LOCAL ? local : "");
// Fuera de local, una clave corta no vale: todo pedido recibe 401 (guard.ts).
const SECRET = usableSecret(env("DISPATCH_SECRET", "solo-para-desarrollo-local"), LOCAL);
const SMTP_HOST = env("SMTP_HOST", "inbucket");
const SMTP_PORT = Number(env("SMTP_PORT", "1025") || "465");
const SMTP_USER = Deno.env.get("SMTP_USER") ?? "";
const SMTP_PASS = Deno.env.get("SMTP_PASS") ?? "";
const SMTP_FROM = env("SMTP_FROM", "Compras Grupo LF <compras@ejemplo.test>") || SMTP_USER;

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

const safeError = (e: unknown) => redact(e, [SMTP_PASS, SMTP_USER]);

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
    // Gmail va con TLS en el 465. Fuera de local, en otro puerto se exige STARTTLS (si no, la contraseña viajaría sin
    // cifrar). Mailpit (local, sin cuenta) no tiene TLS.
    ignoreTLS: LOCAL && !SMTP_USER,
    requireTLS: !LOCAL,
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
    // El envío y la marca van separados: si el mail salió y falla la marca, no se lo da por fallido (se reenviaría).
    // Se reintenta la marca; si tampoco sale, el mensaje vuelve a la cola al vencer la reserva (la entrega es «al
    // menos una vez», ADR-0072).
    let delivered = false;
    try {
      await transport.sendMail({ from: SMTP_FROM, to: m.target, subject: m.subject, text: m.body });
      delivered = true;
    } catch (e) {
      failed++;
      await rpc("mark_message", { p_id: m.id, p_sent: false, p_error: safeError(e) }).catch(
        () => null,
      );
    }
    if (!delivered) continue;
    sent++;
    for (let attempt = 0; attempt < 3; attempt++) {
      try {
        await rpc("mark_message", { p_id: m.id, p_sent: true });
        break;
      } catch (e) {
        console.error(`dispatch-messages: no se pudo marcar ${m.id} como enviado: ${safeError(e)}`);
      }
    }
  }
  return json(200, { sent, failed });
});
