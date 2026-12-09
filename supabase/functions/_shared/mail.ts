// Lo común del correo de salida (dispatch-messages y mail-check), sin Deno ni red: se prueba con Vitest
// (tests/unit/mail-accounts.test.ts).

// Lo que devuelve org.mail_account_credentials. La contraseña vive solo en memoria mientras dura la llamada.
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
