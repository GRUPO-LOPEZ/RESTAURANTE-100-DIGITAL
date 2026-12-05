import { cache } from "react";
import { z } from "zod";

import { createClient } from "@/lib/supabase/server";

// Lecturas de la matriz de ingeniería de menú y de los indicadores con ventas (Prompt 6, ADR-0080). Todo pasa por la
// base con la sesión de la persona: cada función pide sales.view y ver márgenes y costos en el local, y devuelve vacío
// si no. Si una lectura falla, se corta con un error en lugar de mostrar «no hay datos».

function failed(what: string): never {
  throw new Error(`No pudimos cargar ${what}.`);
}

const num = z.coerce.number();
const quadrant = z.enum(["star", "plowhorse", "puzzle", "dog"]);
const status = z.enum([
  "classified",
  "grace",
  "low_availability",
  "no_cost",
  "no_margin",
  "insufficient",
  "blocked",
]);
const categoryStatus = z.enum(["ok", "insufficient", "blocked"]);

const itemSchema = z.object({
  menu_item_id: z.string(),
  code: z.string().nullable(),
  name: z.string(),
  status,
  days_listed: num,
  units: num,
  share: num.nullable(),
  net_sales: num.nullable(),
  cm_unit: num.nullable(),
  cm_total: num.nullable(),
  food_cost_rate: num.nullable(),
  real_price: num.nullable(),
  list_price: num.nullable(),
  listed_real_price: num.nullable(),
  quadrant: quadrant.nullable(),
  previous_quadrant: quadrant.nullable(),
  strategic_dog: z.boolean(),
  pavesic: z.enum(["prime", "standard", "sleeper", "problem"]).nullable(),
  exclusive_ingredient: z.boolean(),
  opportunity_amount: num.nullable(),
  action: z.string().nullable(),
});

const matrixSchema = z.object({
  restaurant: z.object({ id: z.string(), name: z.string() }),
  month: z.string(),
  current_month: z.string(),
  months: z.array(z.object({ month: z.string(), is_closed: z.boolean(), has_run: z.boolean() })),
  run: z
    .object({
      id: z.string(),
      version: num,
      computed_at: z.string(),
      period_from: z.string(),
      period_to: z.string(),
      is_closed: z.boolean(),
      cost_source: z.enum(["month_end", "current", "mixed"]),
      settings: z.object({
        popularity_factor: num,
        min_availability_rate: num,
        min_category_units: num,
      }),
    })
    .nullable(),
  channels: z.array(z.object({ id: z.string(), name: z.string(), units: num })),
  channel_id: z.string().nullable(),
  categories: z.array(
    z.object({ id: z.string(), name: z.string(), items: num, units: num, status: categoryStatus }),
  ),
  category_id: z.string().nullable(),
  cuts: z
    .object({
      n: num.nullable(),
      popularity_cut: num.nullable(),
      margin_cut: num.nullable(),
      units: num.nullable(),
      status: categoryStatus,
    })
    .nullable(),
  items: z.array(itemSchema),
  omnes: z
    .object({
      max: num.nullable(),
      min: num.nullable(),
      amplitude: num.nullable(),
      bands: z.array(num),
      offered_avg: num.nullable(),
      sold_avg: num.nullable(),
    })
    .nullable(),
  complexity: z.object({ active_items: num, exclusive_items: num }).nullable(),
});

export type MatrixData = z.infer<typeof matrixSchema>;
export type MatrixItem = z.infer<typeof itemSchema>;

export const getMatrix = cache(
  async (
    restaurantId: string,
    month: string | null,
    channelId: string | null,
    categoryId: string | null,
  ): Promise<MatrixData | null> => {
    const supabase = await createClient();
    const { data, error } = await supabase.schema("menu").rpc("matrix", {
      p_restaurant_id: restaurantId,
      p_month: month ?? undefined,
      p_channel_id: channelId ?? undefined,
      p_category_id: categoryId ?? undefined,
    });
    if (error) failed("la matriz");
    return data ? matrixSchema.parse(data) : null;
  },
);

const compareSchema = z.object({
  brand: z.object({ id: z.string(), name: z.string() }),
  month: z.string(),
  channel_id: z.string(),
  restaurants: z.array(z.object({ id: z.string(), name: z.string(), has_run: z.boolean() })),
  items: z.array(
    z.object({
      menu_item_id: z.string(),
      name: z.string(),
      differs: z.boolean(),
      cells: z.record(z.string(), z.object({ quadrant: quadrant.nullable(), status, units: num })),
    }),
  ),
});

export type MatrixCompare = z.infer<typeof compareSchema>;

export async function getMatrixCompare(
  brandId: string,
  month: string | null,
): Promise<MatrixCompare | null> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("menu")
    .rpc("matrix_compare", { p_brand_id: brandId, p_month: month ?? undefined });
  if (error) failed("la comparación entre locales");
  return data ? compareSchema.parse(data) : null;
}

const summarySchema = z.object({
  month: z.string(),
  period_from: z.string(),
  period_to: z.string(),
  is_closed: z.boolean(),
  computed_at: z.string(),
  units: num.nullable(),
  net_sales: num.nullable(),
  cm_total: num.nullable(),
  cm_partial: z.boolean(),
  food_cost_rate: num.nullable(),
  real_vs_list_rate: num.nullable(),
  covers: num.nullable(),
  cm_per_cover: num.nullable(),
  target_per_cover: num.nullable(),
});

export const salesKpisSchema = z.object({
  month: z.string(),
  current: summarySchema.nullable(),
  previous: summarySchema.nullable(),
});

export type SalesKpis = z.infer<typeof salesKpisSchema>;
export type SalesSummary = z.infer<typeof summarySchema>;

const itemSalesSchema = z.object({
  month: z.string(),
  from: z.string(),
  to: z.string(),
  closed_month: z.string(),
  channels: z.array(
    z.object({
      channel_id: z.string(),
      channel_name: z.string(),
      units: num,
      real_price: num.nullable(),
      list_price: num.nullable(),
      listed_real_price: num.nullable(),
    }),
  ),
  matrix: z.array(
    z.object({
      channel_id: z.string(),
      channel_name: z.string(),
      status,
      quadrant: quadrant.nullable(),
      previous_quadrant: quadrant.nullable(),
      strategic_dog: z.boolean(),
      units: num,
      share: num.nullable(),
      cm_unit: num.nullable(),
      action: z.string().nullable(),
    }),
  ),
});

export type ItemSales = z.infer<typeof itemSalesSchema>;

export async function getItemSales(
  menuItemId: string,
  restaurantId: string,
): Promise<ItemSales | null> {
  const supabase = await createClient();
  const { data, error } = await supabase.schema("menu").rpc("item_sales_summary", {
    p_menu_item_id: menuItemId,
    p_restaurant_id: restaurantId,
  });
  if (error) failed("las ventas del plato");
  return data ? itemSalesSchema.parse(data) : null;
}

// Las marcas de los locales que se ven (para comparar la matriz de cada marca con «Todos mis locales»).
export async function getBrandsOf(restaurantIds: string[]): Promise<string[]> {
  if (restaurantIds.length === 0) return [];
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("org")
    .from("restaurants")
    .select("brand_id")
    .in("id", restaurantIds);
  if (error) failed("las marcas");
  return [...new Set(data.map((r) => r.brand_id))];
}
