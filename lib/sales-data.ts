import { z } from "zod";

import { createClient } from "@/lib/supabase/server";

// Lecturas de Ventas (ADR-0077). Todo pasa por la base con la sesión de la persona: sales.sync_overview devuelve solo
// los locales que ve (sales.view) y dice qué puede cambiar. Si una lectura falla, se corta con un error en lugar de
// mostrar «no hay datos».

function failed(what: string): never {
  throw new Error(`No pudimos cargar ${what}.`);
}

const num = z.coerce.number();

const storeSchema = z.object({
  restaurant_id: z.string(),
  name: z.string(),
  code: z.string().nullable(),
  store_id: z.string().nullable(),
  source: z.enum(["taptapchef", "file"]).nullable(),
  store_code: z.string().nullable(),
  is_active: z.boolean(),
  can_edit: z.boolean(),
  last_sync_at: z.string().nullable(),
  last_ticket_at: z.string().nullable(),
  last_arrival_at: z.string().nullable(),
  queued: num,
  failed: num,
  last_error: z.string().nullable(),
  status: z.enum(["no_store", "inactive", "never", "ok", "failing", "stale"]),
});

const overviewSchema = z.object({
  group_id: z.string(),
  settings: z.object({
    interval_seconds: num,
    day_every_hours: num,
    stale_after_hours: num,
  }),
  can_edit_settings: z.boolean(),
  can_edit_stores: z.boolean(),
  last_request_at: z.string().nullable(),
  stores: z.array(storeSchema),
  queued_total: num,
  channel_map: z.array(
    z.object({
      id: z.string(),
      source: z.enum(["taptapchef", "file"]),
      type_name: z.string(),
      channel_id: z.string().nullable(),
    }),
  ),
  channels: z.array(z.object({ id: z.string(), name: z.string() })),
});

export type SyncOverview = z.infer<typeof overviewSchema>;
export type SyncStore = z.infer<typeof storeSchema>;

// El grupo de la sesión para Ventas (el primero donde ve ventas).
export async function getSalesGroupId(): Promise<string | null> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("core")
    .rpc("visible_group_ids", { p_permission: "sales.view" });
  if (error) failed("tu grupo");
  const ids = Array.isArray(data) ? data.filter((x): x is string => typeof x === "string") : [];
  return ids[0] ?? null;
}

export async function getSyncOverview(groupId: string): Promise<SyncOverview | null> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("sales")
    .rpc("sync_overview", { p_group_id: groupId });
  if (error) failed("la sincronización de ventas");
  return data ? overviewSchema.parse(data) : null;
}
