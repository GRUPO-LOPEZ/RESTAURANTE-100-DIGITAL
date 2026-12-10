import type { ProposedImpactRow } from "@/lib/price-impact";
import { createClient } from "@/lib/supabase/server";

const num = (v: number | null) => (v === null ? null : Number(v));

// Aprobaciones: el impacto de una solicitud de precio pendiente (costing.approval_price_impact). La base decide qué ve
// la persona: sin ver la solicitud o sin ver costos, no hay filas. Un error se informa como error, no como «no cambia».
export async function getApprovalPriceImpact(
  requestId: string,
): Promise<{ status: "ok"; rows: ProposedImpactRow[] } | { status: "error" }> {
  const db = await createClient();
  const { data, error } = await db
    .schema("costing")
    .rpc("approval_price_impact", { p_request_id: requestId });
  if (error) return { status: "error" };
  return {
    status: "ok",
    rows: data.map((r) => ({
      restaurantId: r.restaurant_id,
      restaurant: r.restaurant,
      recipeId: r.recipe_id,
      recipe: r.recipe,
      before: num(r.cost_before),
      after: num(r.cost_after),
      difference: num(r.difference),
      differencePct: num(r.difference_pct),
    })),
  };
}
