import { z } from "zod";

import { createClient } from "@/lib/supabase/server";

// Lecturas de Cartas (Prompt 7, ADR-0078). Todo pasa por la base con la sesión de la persona: menu.menus_overview y
// menu.menu_sheet devuelven solo lo que ve (menu.view) y dicen qué puede hacer; el impacto, solo con márgenes. Si una
// lectura falla, se corta con un error en lugar de mostrar «no hay cartas».

function failed(what: string): never {
  throw new Error(`No pudimos cargar ${what}.`);
}

const num = z.coerce.number();
const numOrNull = z.coerce.number().nullable();
const versionStatus = z.enum(["draft", "in_review", "approved", "published", "archived"]);
export type MenuVersionStatus = z.infer<typeof versionStatus>;

const overviewSchema = z.object({
  group_id: z.string(),
  menus: z.array(
    z.object({
      id: z.string(),
      code: z.string(),
      name: z.string(),
      brand_id: z.string(),
      brand_name: z.string().nullable(),
      restaurant_id: z.string().nullable(),
      restaurant_name: z.string().nullable(),
      channel_name: z.string().nullable(),
      period_name: z.string().nullable(),
      published_number: numOrNull,
      published_at: z.string().nullable(),
      open_number: numOrNull,
      open_status: versionStatus.nullable(),
      status: versionStatus,
      items: num,
      new_prices: z.boolean(),
    }),
  ),
  counts: z.object({ published: num, in_review: num, draft: num, archived: num }),
  brands: z.array(
    z.object({
      id: z.string(),
      name: z.string(),
      restaurants: z.array(z.object({ id: z.string(), name: z.string() })),
    }),
  ),
  channels: z.array(z.object({ id: z.string(), name: z.string() })),
  periods: z.array(z.object({ id: z.string(), name: z.string() })),
});
export type MenusOverview = z.infer<typeof overviewSchema>;
export type MenuRow = MenusOverview["menus"][number];

const lineSchema = z.object({
  menu_item_id: z.string(),
  code: z.string(),
  section: z.string(),
  sort_order: num,
  display_name: z.string(),
  description: z.string().nullable(),
  list_value: numOrNull,
  vat_rate: numOrNull,
  channel_fallback: z.boolean().nullable(),
  allergens: z.array(z.string()).nullable(),
  gluten_free: z.boolean().nullable(),
  item_status: z.enum(["active", "seasonal", "trial", "retired"]),
  description_override: z.string().nullable(),
});
export type MenuLine = z.infer<typeof lineSchema>;

const diffItem = z.object({
  menu_item_id: z.string(),
  display_name: z.string(),
  list_value: numOrNull,
});
const sheetSchema = z.object({
  menu: z.object({
    id: z.string(),
    code: z.string(),
    name: z.string(),
    brand_id: z.string(),
    brand_name: z.string().nullable(),
    restaurant_id: z.string().nullable(),
    restaurant_name: z.string().nullable(),
    channel_name: z.string().nullable(),
    period_name: z.string().nullable(),
  }),
  version: z.object({
    id: z.string(),
    number: num,
    status: versionStatus,
    reason: z.string().nullable(),
    submitted_by_name: z.string().nullable(),
    submitted_at: z.string().nullable(),
    published_by_name: z.string().nullable(),
    published_at: z.string().nullable(),
    archived_at: z.string().nullable(),
    request_id: z.string().nullable(),
  }),
  versions: z.array(
    z.object({
      id: z.string(),
      number: num,
      status: versionStatus,
      reason: z.string().nullable(),
      published_at: z.string().nullable(),
      published_by_name: z.string().nullable(),
      archived_at: z.string().nullable(),
      created_at: z.string(),
    }),
  ),
  lines: z.array(lineSchema),
  diff: z.object({
    against_version: numOrNull,
    added: z.array(diffItem),
    removed: z.array(diffItem),
    changed: z.array(
      z.object({
        menu_item_id: z.string(),
        display_name: z.string(),
        before_name: z.string().nullable(),
        before_value: numOrNull,
        after_value: numOrNull,
        description_changed: z.boolean(),
      }),
    ),
  }),
  impact: z
    .object({
      restaurant_id: z.string(),
      restaurant_name: z.string().nullable(),
      items: num,
      reliable: num,
      avg_net_margin: numOrNull,
      avg_food_cost_rate: numOrNull,
      published_avg_net_margin: numOrNull,
      published_avg_food_cost_rate: numOrNull,
    })
    .nullable(),
  impact_reason: z.string().nullable(),
  trial: z.array(
    z.object({
      menu_item_id: z.string(),
      display_name: z.string(),
      listed_on: z.string().nullable(),
      grace_days: num,
      days_left: numOrNull,
    }),
  ),
  candidates: z.array(
    z.object({
      menu_item_id: z.string(),
      code: z.string(),
      display_name: z.string(),
      section: z.string(),
    }),
  ),
  sections: z.array(z.string()),
  new_prices: z.boolean(),
  can_edit: z.boolean(),
  can_new_version: z.boolean(),
  can_see_margins: z.boolean(),
});
export type MenuSheet = z.infer<typeof sheetSchema>;
export type MenuDiff = MenuSheet["diff"];

const printSchema = z.object({
  menu_id: z.string(),
  code: z.string(),
  name: z.string(),
  brand_name: z.string().nullable(),
  restaurant_name: z.string().nullable(),
  channel_name: z.string().nullable(),
  period_name: z.string().nullable(),
  version_number: num,
  status: versionStatus,
  published_by_name: z.string().nullable(),
  published_at: z.string().nullable(),
  gluten_marked: z.boolean(),
  lines: z.array(
    z.object({
      section: z.string(),
      display_name: z.string(),
      description: z.string().nullable(),
      list_value: numOrNull,
      allergens: z.array(z.string()).nullable(),
      gluten_free: z.boolean().nullable(),
    }),
  ),
});
export type MenuPrint = z.infer<typeof printSchema>;

// El listado (con el local de arriba: las de su marca y las de ese local).
export async function getMenusOverview(restaurantId?: string): Promise<MenusOverview | null> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("menu")
    .rpc("menus_overview", restaurantId ? { p_restaurant_id: restaurantId } : {});
  if (error) failed("las cartas");
  return data ? overviewSchema.parse(data) : null;
}

export async function getMenuSheet(
  menuId: string,
  versionId?: string,
  restaurantId?: string,
): Promise<MenuSheet | null> {
  const supabase = await createClient();
  const { data, error } = await supabase.schema("menu").rpc("menu_sheet", {
    p_menu_id: menuId,
    ...(versionId ? { p_version_id: versionId } : {}),
    ...(restaurantId ? { p_restaurant_id: restaurantId } : {}),
  });
  if (error) failed("la carta");
  return data ? sheetSchema.parse(data) : null;
}

export async function getMenuPrint(versionId: string): Promise<MenuPrint | null> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("menu")
    .rpc("menu_print", { p_version_id: versionId });
  if (error) failed("la carta para imprimir");
  return data ? printSchema.parse(data) : null;
}

// Los horarios de carta del grupo, para Configuración (activos y dados de baja).
export async function getServicePeriods(
  groupId: string,
): Promise<{ id: string; name: string; is_active: boolean }[]> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("menu")
    .from("service_periods")
    .select("id, name, is_active, sort_order")
    .eq("group_id", groupId)
    .is("deleted_at", null)
    .order("sort_order");
  if (error) failed("los horarios de carta");
  return (data ?? []).map((r) => ({ id: r.id, name: r.name, is_active: r.is_active }));
}

/** Si la sesión puede cambiar los horarios de carta: lo mismo que pide la base (menu.manage_policies en el grupo). */
export async function canEditServicePeriods(groupId: string): Promise<boolean> {
  const client = await createClient();
  const { data, error } = await client
    .schema("core")
    .rpc("has_permission_in_group", { p_permission: "menu.manage_policies", p_group_id: groupId });
  if (error) failed("los permisos de los horarios");
  return data === true;
}
