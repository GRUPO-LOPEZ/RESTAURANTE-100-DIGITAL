import { z } from "zod";

import { getMyScopes } from "@/lib/data";
import type { Threshold } from "@/lib/kitchen";
import { createClient } from "@/lib/supabase/server";

// Lecturas de Cocina (ADR-0100). La base decide qué ve cada uno.

const thresholdRow = z.object({
  parameter: z.string(),
  direction: z.enum(["min", "max", "exact"]),
  unit: z.string(),
  limit_value: z.coerce.number(),
  warn_value: z.coerce.number().nullable(),
  pending_validation: z.boolean(),
  is_default: z.boolean(),
});

export async function getThresholds(restaurantId: string): Promise<Threshold[]> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("production")
    .rpc("thresholds", { p_restaurant_id: restaurantId });
  if (error) throw new Error("No pudimos cargar las temperaturas.");
  return z.array(thresholdRow).parse(data) as Threshold[];
}

// Los locales donde la persona ve la cocina o cambia sus temperaturas, y en cuáles puede cambiarlas.
export async function getKitchenPlaces(): Promise<
  { id: string; name: string; canEdit: boolean }[]
> {
  const supabase = await createClient();
  const [view, settings, scopes] = await Promise.all([
    supabase.schema("core").rpc("permitted_restaurant_ids", { p_permission: "production.view" }),
    supabase
      .schema("core")
      .rpc("permitted_restaurant_ids", { p_permission: "production.manage_settings" }),
    getMyScopes(),
  ]);
  if (view.error || settings.error) throw new Error("No pudimos cargar tus locales.");
  const editable = new Set(z.array(z.string()).parse(settings.data));
  const visible = new Set([...z.array(z.string()).parse(view.data), ...editable]);
  return scopes
    .filter((s) => visible.has(s.restaurant_id))
    .map((s) => ({
      id: s.restaurant_id,
      name: s.restaurant_name,
      canEdit: editable.has(s.restaurant_id),
    }));
}
