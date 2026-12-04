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
  shifts_mismatch: num,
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
  daily_limit: num.nullable(),
  daily_reserve: num,
  daily_used: num,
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

// ---------------------------------------------------------------------------
// Prompt 5B (ADR-0079): el mapeo y la cobertura
// ---------------------------------------------------------------------------

// La cobertura de un local (sales.coverage; llega dentro de menu.home_panel).
export const coverageSchema = z.object({
  from: z.string(),
  to: z.string(),
  has_store: z.boolean(),
  total_amount: num,
  mapped_amount: num,
  rate: num.nullable(),
  unmapped_count: num,
  last_sync_at: z.string().nullable(),
  categories: z.array(
    z.object({
      name: z.string(),
      amount: num,
      unmapped_amount: num,
      unmapped: num,
      blocked: z.boolean(),
    }),
  ),
});
export type Coverage = z.infer<typeof coverageSchema>;

const unmappedSchema = z.object({
  can_map: z.boolean(),
  can_create: z.boolean(),
  total: num,
  items: z.array(z.object({ id: z.string(), code: z.string(), name: z.string() })),
  products: z.array(
    z.object({
      id: z.string(),
      code: z.string(),
      name: z.string(),
      category: z.string().nullable(),
      units: num,
      amount: num,
      last_sold_at: z.string(),
      suggestions: z.array(
        z.object({
          menu_item_id: z.string(),
          code: z.string(),
          name: z.string(),
          reason: z.enum(["other_place", "name"]),
        }),
      ),
    }),
  ),
});
export type Unmapped = z.infer<typeof unmappedSchema>;
export type UnmappedProduct = Unmapped["products"][number];

// El panel «Sin mapear en TapTapChef» de un local: null si la persona no ve ventas ahí.
export async function getUnmappedProducts(restaurantId: string): Promise<Unmapped | null> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("sales")
    .rpc("unmapped_products", { p_restaurant_id: restaurantId });
  if (error) failed("los productos sin mapear");
  return data ? unmappedSchema.parse(data) : null;
}

const itemProductsSchema = z.object({
  can_map: z.boolean(),
  products: z.array(
    z.object({
      pos_product_id: z.string(),
      code: z.string(),
      name: z.string(),
      confirmed_name: z.string(),
      renamed: z.boolean(),
    }),
  ),
});
export type ItemPosProducts = z.infer<typeof itemProductsSchema>;

// Los productos de TapTapChef mapeados a un plato en un local (la ficha), y si la sesión mapea ahí. null si no ve
// ventas ahí.
export async function getItemPosProducts(
  menuItemId: string,
  restaurantId: string,
): Promise<ItemPosProducts | null> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("sales")
    .rpc("item_pos_products", { p_menu_item_id: menuItemId, p_restaurant_id: restaurantId });
  if (error) failed("el mapeo de TapTapChef del plato");
  return data ? itemProductsSchema.parse(data) : null;
}
