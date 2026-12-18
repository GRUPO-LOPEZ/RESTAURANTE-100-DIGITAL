import { createClient } from "@/lib/supabase/server";
import type { BadgeStatus } from "@/components/ui/badge";

// Los correos de salida del grupo (ADR-0086). La tabla no deja leer el id del secreto de Vault: acá se piden solo las
// columnas que se muestran. La contraseña no sale nunca de la base hacia la app.
export type MailStatus = "untested" | "connected" | "failing";

export type MailAccountRow = {
  id: string;
  name: string;
  fromAddress: string;
  smtpHost: string;
  smtpPort: number;
  username: string;
  isPrimary: boolean;
  status: MailStatus;
  statusCheckedAt: string | null;
  statusDetail: string | null;
  restaurants: string[];
};

export const MAIL_STATUS: Record<MailStatus, { label: string; status: BadgeStatus }> = {
  connected: { label: "Conectado", status: "ok" },
  failing: { label: "No conecta", status: "bad" },
  untested: { label: "Sin probar", status: "none" },
};

export async function getMailAccounts(groupId: string): Promise<MailAccountRow[]> {
  const supabase = await createClient();
  const [accounts, restaurants] = await Promise.all([
    supabase
      .schema("org")
      .from("mail_accounts")
      .select(
        "id, name, from_address, smtp_host, smtp_port, username, is_primary, status, status_checked_at, status_detail",
      )
      .eq("group_id", groupId)
      .is("deleted_at", null)
      .order("is_primary", { ascending: false })
      .order("name"),
    supabase
      .schema("org")
      .from("restaurants")
      .select("name, mail_account_id")
      .eq("group_id", groupId)
      .is("deleted_at", null)
      .not("mail_account_id", "is", null)
      .order("name"),
  ]);
  if (accounts.error || restaurants.error) throw new Error("No pudimos cargar los correos.");
  const usedBy = new Map<string, string[]>();
  for (const r of restaurants.data ?? []) {
    if (r.mail_account_id)
      usedBy.set(r.mail_account_id, [...(usedBy.get(r.mail_account_id) ?? []), r.name]);
  }
  return (accounts.data ?? []).map((a) => ({
    id: a.id,
    name: a.name,
    fromAddress: a.from_address,
    smtpHost: a.smtp_host,
    smtpPort: a.smtp_port,
    username: a.username,
    isPrimary: a.is_primary,
    status: a.status,
    statusCheckedAt: a.status_checked_at,
    statusDetail: a.status_detail,
    restaurants: usedBy.get(a.id) ?? [],
  }));
}

// Las cuentas que puede elegir quien edita un local (las ve por la política de la tabla) y la principal.
export async function getMailChoices(
  groupId: string,
): Promise<
  { id: string; name: string; fromAddress: string; isPrimary: boolean; status: MailStatus }[]
> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("org")
    .from("mail_accounts")
    .select("id, name, from_address, is_primary, status")
    .eq("group_id", groupId)
    .is("deleted_at", null)
    .order("name");
  if (error) return [];
  return (data ?? []).map((a) => ({
    id: a.id,
    name: a.name,
    fromAddress: a.from_address,
    isPrimary: a.is_primary,
    status: a.status,
  }));
}
