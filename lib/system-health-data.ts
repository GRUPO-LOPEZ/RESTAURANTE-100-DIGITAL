import { z } from "zod";

import type { HealthRow } from "@/lib/system-health";
import { createClient } from "@/lib/supabase/server";

// Lo que devuelve core.system_health(): la base pide el permiso ops.view_health y no deja leer las tablas directo.
const rowSchema = z.object({
  code: z.string(),
  name: z.string(),
  every_seconds: z.number(),
  last_ok_at: z.string().nullable(),
  last_failed_at: z.string().nullable(),
  last_message: z.string().nullable(),
  backlog_count: z.number(),
  backlog_since: z.string().nullable(),
  state: z.enum(["ok", "warn", "bad", "none"]),
  registered: z.boolean(),
});

export type SystemHealth = { ok: true; rows: HealthRow[] } | { ok: false };

// Sin guardar: es lo que la base sabe ahora (se revisa cada 5 minutos). Si la consulta falla, no se inventa nada.
export async function getSystemHealth(): Promise<SystemHealth> {
  const supabase = await createClient();
  const { data, error } = await supabase.schema("core").rpc("system_health");
  const parsed = error ? null : z.array(rowSchema).safeParse(data);
  if (!parsed?.success) return { ok: false };
  return {
    ok: true,
    rows: parsed.data.map((r) => ({
      code: r.code,
      name: r.name,
      everySeconds: r.every_seconds,
      lastOkAt: r.last_ok_at,
      lastFailedAt: r.last_failed_at,
      lastMessage: r.last_message,
      backlogCount: r.backlog_count,
      backlogSince: r.backlog_since,
      state: r.state,
      registered: r.registered,
    })),
  };
}
