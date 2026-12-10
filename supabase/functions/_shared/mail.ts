// Lo común del correo de salida (dispatch-messages y mail-check), sin Deno ni red: se prueba con Vitest
// (tests/unit/mail-accounts.test.ts).

// Lo que devuelve purchasing.mail_account_credentials. La contraseña vive solo en memoria mientras dura la llamada.
export type MailAccount = {
  id: string;
  from_address: string;
  smtp_host: string;
  smtp_port: number;
  username: string;
  password: string;
};

// Cómo se conecta: TLS directo en el 465 (Gmail); en otro puerto, fuera de local, STARTTLS obligatorio (si no, la
// contraseña viajaría sin cifrar). Mailpit (local, sin cuenta) no tiene TLS.
export function transportOptions(account: MailAccount, local: boolean) {
  return {
    host: account.smtp_host,
    port: account.smtp_port,
    secure: account.smtp_port === 465,
    auth: account.username ? { user: account.username, pass: account.password } : undefined,
    ignoreTLS: local && !account.username,
    requireTLS: !local,
    tls: { minVersion: "TLSv1.2" as const },
    connectionTimeout: 15_000,
  };
}

// Junta los mensajes por la cuenta con la que salen. Los que no tienen cuenta quedan aparte (vuelven a la cola).
export function groupByAccount<M extends { id: string }>(
  messages: M[],
  accounts: { message_id: string; mail_account_id: string | null }[],
): { byAccount: Map<string, M[]>; withoutAccount: M[] } {
  const accountOf = new Map(accounts.map((a) => [a.message_id, a.mail_account_id]));
  const byAccount = new Map<string, M[]>();
  const withoutAccount: M[] = [];
  for (const m of messages) {
    const id = accountOf.get(m.id);
    if (!id) {
      withoutAccount.push(m);
      continue;
    }
    byAccount.set(id, [...(byAccount.get(id) ?? []), m]);
  }
  return { byAccount, withoutAccount };
}

// El motivo que se guarda y se muestra: un texto fijo en español, nunca la respuesta cruda del servidor (que puede
// traer datos de la red o de la cuenta). Lo ven el Panel y quien elige el correo de un local.
export function mailErrorLabel(e: unknown): string {
  const code = typeof e === "object" && e !== null && "code" in e ? String(e.code) : "";
  const text = e instanceof Error ? e.message : String(e);
  if (code === "EAUTH" || /\b535\b|Username and Password not accepted|Invalid login/i.test(text))
    return "El correo no aceptó el usuario o la contraseña de aplicación.";
  if (code === "ETLS" || /certificate|TLS|SSL/i.test(text))
    return "No se pudo abrir una conexión segura con el servidor.";
  if (code === "EDNS" || /ENOTFOUND|EAI_AGAIN|getaddrinfo/i.test(text))
    return "No existe ese servidor de correo: revisá el nombre.";
  if (
    code === "ETIMEDOUT" ||
    code === "ECONNECTION" ||
    /timeout|ECONNREFUSED|ECONNRESET/i.test(text)
  )
    return "El servidor de correo no responde.";
  if (code === "EENVELOPE" || /\b55[0-4]\b/.test(text))
    return "El servidor rechazó el mail (el destinatario o el remitente).";
  return "No se pudo usar el correo.";
}

export const PRIVATE_SERVER =
  "Ese servidor es una dirección interna: usá el de tu proveedor de correo.";

// Una dirección de la red interna (loopback, privada, link-local o del propio servidor): la función no se conecta.
export function isPrivateAddress(ip: string): boolean {
  const v4 = /^(\d+)\.(\d+)\.(\d+)\.(\d+)$/.exec(ip);
  if (v4) {
    const [a, b] = [Number(v4[1]), Number(v4[2])];
    return (
      a === 0 ||
      a === 10 ||
      a === 127 ||
      (a === 100 && b >= 64 && b <= 127) ||
      (a === 169 && b === 254) ||
      (a === 172 && b >= 16 && b <= 31) ||
      (a === 192 && b === 168) ||
      a >= 224
    );
  }
  const v6 = ip.toLowerCase();
  return (
    v6 === "::" ||
    v6 === "::1" ||
    v6.startsWith("fc") ||
    v6.startsWith("fd") ||
    v6.startsWith("fe8") ||
    v6.startsWith("fe9") ||
    v6.startsWith("fea") ||
    v6.startsWith("feb") ||
    v6.startsWith("::ffff:")
  );
}

// Dónde queda el servidor: «missing» si no existe, «private» si alguna de sus direcciones es interna (no se intenta) y
// «public» si se puede usar. `resolve` es Deno.resolveDns en la función; en las pruebas, uno inventado.
export async function serverReach(
  host: string,
  resolve: (host: string, type: "A" | "AAAA") => Promise<string[]>,
): Promise<"missing" | "private" | "public"> {
  const found = (
    await Promise.all([resolve(host, "A").catch(() => []), resolve(host, "AAAA").catch(() => [])])
  ).flat();
  if (found.length === 0) return "missing";
  return found.some(isPrivateAddress) ? "private" : "public";
}

// Todo lo que puede delatar la cuenta en un error: el usuario, la contraseña y el AUTH PLAIN (\0usuario\0contraseña),
// que safeError también busca en base64.
export function accountSecrets(account: MailAccount): string[] {
  return [
    account.password,
    account.username,
    `\0${account.username}\0${account.password}`,
    `${account.username}\0${account.password}`,
  ];
}

// Antes de conectarse, fuera de la máquina local: el motivo por el que no se intenta, o null si se puede.
export async function serverProblem(
  host: string,
  local: boolean,
  resolve: (host: string, type: "A" | "AAAA") => Promise<string[]>,
): Promise<string | null> {
  if (local) return null;
  const reach = await serverReach(host, resolve);
  if (reach === "private") return PRIVATE_SERVER;
  if (reach === "missing") return "No existe ese servidor de correo: revisá el nombre.";
  return null;
}
