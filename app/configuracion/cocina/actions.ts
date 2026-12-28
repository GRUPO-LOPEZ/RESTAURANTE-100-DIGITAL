"use server";

import { revalidatePath } from "next/cache";
import { z } from "zod";

import { toActionState, type ActionState } from "@/lib/auth/results";
import { reasonField } from "@/lib/forms/schemas";
import { createClient } from "@/lib/supabase/server";

// Cambios de Cocina (ADR-0100). La base valida el permiso, los números y el motivo, y guarda todo o nada.
const thresholdsSchema = z.object({
  restaurantId: z.string().uuid(),
  changes: z
    .array(
      z.object({
        parameter: z.string().max(40),
        limit_value: z.number().finite(),
        warn_value: z.number().finite().nullable(),
        validated: z.boolean(),
      }),
    )
    .min(1)
    .max(32),
  reason: reasonField,
});

export async function saveThresholdsAction(input: unknown): Promise<ActionState> {
  const parsed = thresholdsSchema.safeParse(input);
  if (!parsed.success) return { status: "bad", message: "Revisá los datos." };
  const supabase = await createClient();
  const { data, error } = await supabase.schema("production").rpc("save_thresholds", {
    p_restaurant_id: parsed.data.restaurantId,
    p_changes: parsed.data.changes,
    p_reason: parsed.data.reason,
  });
  revalidatePath("/configuracion/cocina");
  return toActionState(data, error);
}
