// Despacha los mails de compras desde el correo de cada local (ADR-0072 y ADR-0086; P5 de la revisión de Soy).
//   1) La llama solo el disparador de la base (purchasing.trigger_dispatch, cada 10 minutos), con su clave propia
//      (DISPATCH_SECRET). Cualquier otra llamada recibe 401.
//   2) Toma hasta 20 mensajes con purchasing.next_messages_to_send (clave de servidor, que solo vive acá).
//   3) Pregunta con qué cuenta sale cada uno (purchasing.message_mail_accounts: la del local o la principal del
//      grupo), pide las credenciales de esa cuenta (purchasing.mail_account_credentials, la contraseña sale de Vault) y los
//      manda por SMTP. Marca cada mensaje (purchasing.mark_message) y el estado de la cuenta (purchasing.mark_mail_account).
//   4) Un mensaje sin cuenta vuelve a la cola sin gastar intentos (purchasing.release_messages).
// La contraseña nunca llega al repo, a la app, al navegador ni a los errores que se guardan (se ocultan con safeError).
import nodemailer from "npm:nodemailer@10.6.1";

import { SUPABASE_URL, json, serviceHeaders } from "../_shared/http.ts";
import { safeError as redact, sameSecret, usableSecret } from "../_shared/guard.ts";
import {
  type MailAccount,
  accountSecrets,
  groupByAccount,
  mailErrorLabel,
  serverProblem,
  transportOptions,
} from "../_shared/mail.ts";

// Solo en la máquina de desarrollo (la base local se llama kong:8000): una clave de prueba y, para los mensajes sin
// cuenta, Mailpit. En staging y producción los mensajes sin cuenta quedan en cola hasta que se cargue el correo.
const LOCAL = SUPABASE_URL.startsWith("http://kong:8000");
const SECRET = usableSecret(
  Deno.env.get("DISPATCH_SECRET") ?? (LOCAL ? "solo-para-desarrollo-local" : ""),
  LOCAL,
);
const LOCAL_FALLBACK: MailAccount | null = LOCAL
  ? {
      id: "",
      from_address: "compras@ejemplo.test",
      smtp_host: "inbucket",
      smtp_port: 1025,
      username: "",
      password: "",
    }
  : null;

async function rpc(schema: string, fn: string, args: Record<string, unknown>): Promise<unknown> {
  const res = await fetch(`${SUPABASE_URL}/rest/v1/rpc/${fn}`, {
    method: "POST",
    headers: { ...serviceHeaders(), "content-type": "application/json", "content-profile": schema },
    body: JSON.stringify(args),
  });
  if (!res.ok) throw new Error(`${fn}: ${res.status} ${(await res.text()).slice(0, 160)}`);
  return res.status === 204 ? null : res.json().catch(() => null);
}

type Message = { id: string; target: string; subject: string; body: string };

async function sendAll(account: MailAccount, messages: Message[]) {
  const hide = (e: unknown) => redact(e, accountSecrets(account));
  const transport = nodemailer.createTransport(transportOptions(account, LOCAL));
  let sent = 0;
  let failed = 0;
  // Fuera de local, nunca a una dirección interna (ADR-0086). Lo que se guarda es un texto fijo en español; el error
  // real va al registro de la función, sin datos de la cuenta.
  const problem = await serverProblem(account.smtp_host, LOCAL, (h, t) => Deno.resolveDns(h, t));
  let lastError = problem ?? "";
  for (const m of problem ? [] : messages) {
    // El envío y la marca van separados: si el mail salió y falla la marca, no se lo da por fallido (se reenviaría).
    // La entrega es «al menos una vez» (ADR-0072).
    let delivered = false;
    try {
      await transport.sendMail({
        from: account.from_address,
        to: m.target,
        subject: m.subject,
        text: m.body,
      });
      delivered = true;
    } catch (e) {
      failed++;
      lastError = mailErrorLabel(e);
      console.error(`dispatch-messages: ${m.id}: ${hide(e)}`);
      await rpc("purchasing", "mark_message", {
        p_id: m.id,
        p_sent: false,
        p_error: lastError,
      }).catch(() => null);
    }
    if (!delivered) continue;
    sent++;
    for (let attempt = 0; attempt < 3; attempt++) {
      try {
        await rpc("purchasing", "mark_message", { p_id: m.id, p_sent: true });
        break;
      } catch (e) {
        console.error(`dispatch-messages: no se pudo marcar ${m.id} como enviado: ${hide(e)}`);
      }
    }
  }
  // El estado que ve el Panel: conectado si salió alguno; si fallaron todos, el último motivo.
  if (account.id) {
    await rpc("purchasing", "mark_mail_account", {
      p_id: account.id,
      p_status: sent > 0 ? "connected" : "failing",
      p_detail: sent > 0 ? null : lastError,
    }).catch(() => null);
  }
  // Con un servidor que no se usa, los mensajes vuelven a la cola sin gastar intentos: salen cuando se corrija.
  if (problem)
    await rpc("purchasing", "release_messages", { p_ids: messages.map((m) => m.id) }).catch(
      () => null,
    );
  return { sent, failed };
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json(405, { error: "method_not_allowed" });
  if (!sameSecret(req.headers.get("x-dispatch-secret") ?? "", SECRET))
    return json(401, { error: "unauthorized" });

  let messages: Message[];
  let accounts: { message_id: string; mail_account_id: string | null }[];
  try {
    messages = ((await rpc("purchasing", "next_messages_to_send", { p_limit: 20 })) ??
      []) as Message[];
    if (messages.length === 0) return json(200, { sent: 0, failed: 0 });
    accounts = (await rpc("purchasing", "message_mail_accounts", {
      p_ids: messages.map((m) => m.id),
    })) as typeof accounts;
  } catch (e) {
    return json(500, { error: "no_queue", message: redact(e, []) });
  }

  const { byAccount, withoutAccount } = groupByAccount(messages, accounts);
  let sent = 0;
  let failed = 0;
  let queued = 0;

  for (const [accountId, list] of byAccount) {
    let account: MailAccount | undefined;
    try {
      const rows = (await rpc("purchasing", "mail_account_credentials", {
        p_id: accountId,
      })) as MailAccount[];
      account = rows[0];
    } catch (e) {
      console.error(`dispatch-messages: sin credenciales de ${accountId}: ${redact(e, [])}`);
    }
    if (!account) {
      withoutAccount.push(...list);
      continue;
    }
    const r = await sendAll(account, list);
    sent += r.sent;
    failed += r.failed;
  }

  if (withoutAccount.length > 0) {
    if (LOCAL_FALLBACK) {
      const r = await sendAll(LOCAL_FALLBACK, withoutAccount);
      sent += r.sent;
      failed += r.failed;
    } else {
      queued = withoutAccount.length;
      await rpc("purchasing", "release_messages", { p_ids: withoutAccount.map((m) => m.id) }).catch(
        () => null,
      );
    }
  }
  return json(200, { sent, failed, queued });
});
