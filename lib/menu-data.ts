import { z } from "zod";

import { createClient } from "@/lib/supabase/server";

// Lecturas de Precios y Carta (Fase 4, ADR-0074 y ADR-0075). Todo pasa por la base con la sesión de la persona: el
// motor decide qué ve cada una (Compras recibe el precio y nada de costos). Si una lectura falla, se corta con un
// error en lugar de mostrar «no hay datos».

function failed(what: string): never {
  throw new Error(`No pudimos cargar ${what}.`);
}

const num = z.coerce.number();
const numOrNull = z.union([z.null(), z.coerce.number()]);

const marginRow = z.object({
  menu_item_id: z.string(),
  code: z.string(),
  display_name: z.string(),
  status: z.enum(["active", "seasonal", "trial", "retired"]),
  category_id: z.string().nullable(),
  category_name: z.string().nullable(),
  recipe_id: z.string(),
  recipe_name: z.string(),
  list_value: numOrNull,
  vat_rate: numOrNull,
  price_level: z.enum(["brand", "restaurant"]).nullable(),
  price_valid_from: z.string().nullable(),
  channel_fallback: z.boolean().nullable(),
  next_list_value: numOrNull,
  next_valid_from: z.string().nullable(),
  net_value: numOrNull,
  cost_value: numOrNull,
  reliability: z.enum(["verified", "estimated", "stale", "incomplete"]).nullable(),
  variable_costs: numOrNull,
  gross_margin: numOrNull,
  net_margin: numOrNull,
  food_cost_rate: numOrNull,
  markup: numOrNull,
  drift_rate: numOrNull,
  target_food_cost_rate: numOrNull,
  max_food_cost_rate: numOrNull,
  min_margin_amount: numOrNull,
  max_drift_rate: numOrNull,
  has_policy: z.boolean().nullable(),
  suggested_by_food_cost: numOrNull,
  suggested_by_margin: numOrNull,
  suggested_to_recover: numOrNull,
  suggested_list_value: numOrNull,
  suggestion_conflict: z.string().nullable(),
  missing: z
    .array(z.string())
    .nullable()
    .transform((v) => v ?? []),
  pending_request: z.boolean(),
});
export type MarginRow = z.infer<typeof marginRow>;

// Los platos de un local con su precio y, a quien ve márgenes, todo lo económico (pestaña Platos).
export async function getItemMargins(
  restaurantId: string,
  channelId?: string,
  categoryId?: string,
  search?: string,
): Promise<MarginRow[]> {
  const supabase = await createClient();
  const { data, error } = await supabase.schema("menu").rpc("item_margins", {
    p_restaurant_id: restaurantId,
    p_channel_id: channelId,
    p_category_id: categoryId,
    p_search: search || undefined,
  });
  if (error) failed("los platos");
  return z.array(marginRow).parse(data ?? []);
}

const categoryCount = z.object({
  category_id: z.string(),
  code: z.string().nullable(),
  name: z.string(),
  item_count: num,
});
export async function getCategoryCounts(restaurantId: string) {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("menu")
    .rpc("category_counts", { p_restaurant_id: restaurantId });
  if (error) failed("los rubros");
  return z.array(categoryCount).parse(data ?? []);
}

const channelRow = z.object({
  channel_id: z.string(),
  code: z.string(),
  name: z.string(),
  is_base: z.boolean(),
});
export type MenuChannel = z.infer<typeof channelRow>;
export async function getRestaurantChannels(restaurantId: string): Promise<MenuChannel[]> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("menu")
    .rpc("restaurant_channels", { p_restaurant_id: restaurantId });
  if (error) failed("los canales");
  return z.array(channelRow).parse(data ?? []);
}

export async function canSeeMargins(restaurantId: string): Promise<boolean> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("menu")
    .rpc("can_see_margins", { p_restaurant_id: restaurantId });
  if (error) failed("tus permisos");
  return data === true;
}

// ---------------------------------------------------------------------------
// Ficha del plato
// ---------------------------------------------------------------------------
const itemSheet = z.object({
  id: z.string(),
  code: z.string(),
  display_name: z.string(),
  menu_description: z.string().nullable(),
  status: z.enum(["active", "seasonal", "trial", "retired"]),
  listed_on: z.string(),
  portion_factor: num,
  brand_id: z.string(),
  recipe: z
    .object({
      id: z.string(),
      code: z.string(),
      name: z.string(),
      version_number: numOrNull,
      portion_grams: numOrNull,
      category_name: z.string().nullable(),
    })
    .nullable(),
  tags: z.array(
    z.object({ tag: z.string(), reason: z.string().nullable(), valid_from: z.string() }),
  ),
  // Nulo: no se pudo verificar (la sesión no ve la receta). Nunca se toma como «sin alérgenos».
  allergens: z.array(z.object({ name: z.string(), status: z.string() })).nullable(),
  pending_count: z.coerce.number().optional(),
  gluten_free: z.boolean().nullable(),
  gluten_marked: z.boolean(),
  photo_path: z.string().nullable(),
  local_exception: numOrNull,
  pending: z.array(
    z.object({
      request_id: z.string(),
      list_value: numOrNull,
      follow_brand: z.boolean(),
      restaurant_id: z.string().nullable(),
      requested_by_name: z.string().nullable(),
      requested_at: z.string(),
    }),
  ),
  can_edit: z.boolean(),
  can_propose_brand: z.boolean(),
  can_propose_local: z.boolean(),
  can_see_margins: z.boolean(),
});
export type ItemSheet = z.infer<typeof itemSheet>;

export async function getItemSheet(
  itemId: string,
  restaurantId: string,
): Promise<ItemSheet | null> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("menu")
    .rpc("item_sheet", { p_menu_item_id: itemId, p_restaurant_id: restaurantId });
  if (error) failed("el plato");
  return data ? itemSheet.parse(data) : null;
}

const channelMargin = z.object({
  channel_id: z.string(),
  channel_name: z.string(),
  is_base: z.boolean(),
  list_value: numOrNull,
  channel_fallback: z.boolean().nullable(),
  net_value: numOrNull,
  variable_costs: numOrNull,
  gross_margin: numOrNull,
  net_margin: numOrNull,
  food_cost_rate: numOrNull,
  suggested_list_value: numOrNull,
  suggestion_conflict: z.string().nullable(),
  missing: z
    .array(z.string())
    .nullable()
    .transform((v) => v ?? []),
});
export type ChannelMargin = z.infer<typeof channelMargin>;
export async function getItemChannels(
  itemId: string,
  restaurantId: string,
): Promise<ChannelMargin[]> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("menu")
    .rpc("item_channel_margins", { p_menu_item_id: itemId, p_restaurant_id: restaurantId });
  if (error) failed("los canales del plato");
  return z.array(channelMargin).parse(data ?? []);
}

const historyRow = z.object({
  sale_price_id: z.string(),
  channel_name: z.string(),
  price_level: z.enum(["brand", "restaurant"]),
  list_value: numOrNull,
  vat_rate: numOrNull,
  valid_from: z.string(),
  follows_brand: z.boolean(),
  approved_at: z.string(),
  approved_by_name: z.string().nullable(),
  proposed_by_name: z.string().nullable(),
  reason: z.string().nullable(),
  cost_at_set: numOrNull,
});
export type HistoryRow = z.infer<typeof historyRow>;
export async function getItemHistory(itemId: string, restaurantId: string): Promise<HistoryRow[]> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("menu")
    .rpc("item_price_history", { p_menu_item_id: itemId, p_restaurant_id: restaurantId });
  if (error) failed("la historia del precio");
  return z.array(historyRow).parse(data ?? []);
}

// ---------------------------------------------------------------------------
// Alta y Configuración
// ---------------------------------------------------------------------------
const candidate = z.object({
  recipe_id: z.string(),
  recipe_name: z.string(),
  version_number: numOrNull,
  category_id: z.string().nullable(),
  category_name: z.string().nullable(),
  cost_value: numOrNull,
  reliability: z.enum(["verified", "estimated", "stale", "incomplete"]).nullable(),
  suggested_list_value: numOrNull,
  menu_items: num,
});
export type NewItemCandidate = z.infer<typeof candidate>;
export async function getNewItemCandidates(restaurantId: string): Promise<NewItemCandidate[]> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("menu")
    .rpc("new_item_candidates", { p_restaurant_id: restaurantId });
  if (error) failed("las recetas");
  return z.array(candidate).parse(data ?? []);
}

const settingsSchema = z.object({
  group_id: z.string(),
  can_edit: z.boolean(),
  can_edit_local: z.boolean(),
  group_policy: z
    .object({
      rounding: z.enum(["00", "50"]).nullable(),
      grace_days: numOrNull,
      max_drift_rate: numOrNull,
    })
    .nullable(),
  categories: z.array(
    z.object({
      id: z.string(),
      code: z.string().nullable(),
      name: z.string(),
      target_food_cost_rate: numOrNull,
      max_food_cost_rate: numOrNull,
      min_margin_amount: numOrNull,
      max_drift_rate: numOrNull,
    }),
  ),
  channels: z
    .array(
      z.object({
        id: z.string(),
        code: z.string(),
        name: z.string(),
        is_base: z.boolean(),
        in_use: z.boolean().nullable(),
        has_terms: z.boolean(),
        iibb_rate: numOrNull,
        payment_fee_rate: numOrNull,
        channel_fee_rate: numOrNull,
        packaging_amount: numOrNull,
        valid_from: z.string().nullable(),
      }),
    )
    .nullable(),
  brands: z.array(
    z.object({
      id: z.string(),
      name: z.string(),
      can_edit: z.boolean(),
      items: z.array(z.object({ id: z.string(), name: z.string(), flagship: z.boolean() })),
    }),
  ),
});
export type MenuSettings = z.infer<typeof settingsSchema>;
export async function getMenuSettings(
  groupId: string,
  restaurantId?: string,
): Promise<MenuSettings | null> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("menu")
    .rpc("settings", { p_group_id: groupId, p_restaurant_id: restaurantId });
  if (error) failed("la configuración");
  return data ? settingsSchema.parse(data) : null;
}

// El grupo de la sesión para Configuración (el primero donde ve márgenes).
export async function getMenuGroupId(): Promise<string | null> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("core")
    .rpc("visible_group_ids", { p_permission: "menu.view_margins" });
  if (error) failed("tu grupo");
  const ids = Array.isArray(data) ? data.filter((x): x is string => typeof x === "string") : [];
  return ids[0] ?? null;
}

// Las etiquetas abiertas de los platos (para «Emblema» en la lista). La RLS deja ver solo las de la carta que se ve.
export async function getOpenTags(itemIds: string[]): Promise<Map<string, string[]>> {
  const out = new Map<string, string[]>();
  if (itemIds.length === 0) return out;
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("menu")
    .from("menu_item_tags")
    .select("menu_item_id, tag")
    .in("menu_item_id", itemIds)
    .is("valid_to", null);
  if (error) failed("las etiquetas");
  for (const r of data ?? []) out.set(r.menu_item_id, [...(out.get(r.menu_item_id) ?? []), r.tag]);
  return out;
}

// Qué precio propone la sesión en un local: el de la marca (en toda la marca) o la excepción del local.
export async function proposeScope(
  restaurantId: string,
  brandId: string,
): Promise<"brand" | "local" | null> {
  const supabase = await createClient();
  const [brand, local] = await Promise.all([
    supabase
      .schema("core")
      .rpc("has_permission_in_brand", { p_permission: "menu.propose_prices", p_brand_id: brandId }),
    supabase.schema("core").rpc("has_permission", {
      p_permission: "menu.propose_prices",
      p_restaurant_id: restaurantId,
    }),
  ]);
  if (brand.error || local.error) failed("tus permisos");
  return brand.data === true ? "brand" : local.data === true ? "local" : null;
}

// El local con su marca y su grupo (la RLS de org deja ver los locales del alcance).
export async function getPlaceInfo(
  restaurantId: string,
): Promise<{ brandId: string; groupId: string; name: string } | null> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("org")
    .from("restaurants")
    .select("brand_id, group_id, name")
    .eq("id", restaurantId)
    .maybeSingle();
  if (error) failed("el local");
  return data ? { brandId: data.brand_id, groupId: data.group_id, name: data.name } : null;
}
