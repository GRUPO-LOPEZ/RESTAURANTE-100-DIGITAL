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

// La cocina de un local (tarjeta de su ficha): partidas y turnos se guardan juntos, con motivo.
const hour = z.string().regex(/^([01][0-9]|2[0-3]):[0-5][0-9]$/, "Las horas van como 19:00.");
const kitchenSchema = z.object({
  restaurantId: z.string().uuid(),
  stations: z.array(z.object({ station_id: z.string().uuid(), enabled: z.boolean() })).max(100),
  shifts: z
    .array(
      z.object({
        id: z.union([z.literal(""), z.string().uuid()]),
        name: z.string().trim().min(1, "Cada turno necesita un nombre.").max(60),
        starts_at: hour,
        ends_at: hour,
        active: z.boolean(),
        remove: z.boolean(),
        days: z.array(z.number().int().min(1).max(7)).min(1, "Elegí al menos un día.").max(7),
      }),
    )
    .max(20),
  reason: reasonField,
});

export async function saveKitchenAction(input: unknown): Promise<ActionState> {
  const parsed = kitchenSchema.safeParse(input);
  if (!parsed.success)
    return { status: "bad", message: parsed.error.issues[0]?.message ?? "Revisá los datos." };
  const client = await createClient();
  const { data, error } = await client.schema("production").rpc("save_kitchen", {
    p_restaurant_id: parsed.data.restaurantId,
    p_stations: parsed.data.stations,
    p_shifts: parsed.data.shifts,
    p_reason: parsed.data.reason,
  });
  revalidatePath(`/configuracion/locales/${parsed.data.restaurantId}`);
  return toActionState(data, error);
}

export async function revokeDeviceAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  const parsed = z
    .object({ deviceId: z.string().uuid(), placeId: z.string().uuid(), reason: reasonField })
    .safeParse(Object.fromEntries(formData));
  if (!parsed.success) return { status: "bad", message: "Escribí el motivo de la baja." };
  const client = await createClient();
  const { data, error } = await client
    .schema("production")
    .rpc("revoke_device", { p_device_id: parsed.data.deviceId, p_reason: parsed.data.reason });
  revalidatePath(`/configuracion/locales/${parsed.data.placeId}`);
  return toActionState(data, error);
}

export async function clearPinAction(_prev: ActionState, formData: FormData): Promise<ActionState> {
  const parsed = z
    .object({ userId: z.string().uuid(), placeId: z.string().uuid(), reason: reasonField })
    .safeParse(Object.fromEntries(formData));
  if (!parsed.success) return { status: "bad", message: "Escribí el motivo." };
  const client = await createClient();
  const { data, error } = await client.schema("production").rpc("clear_pin", {
    p_user_id: parsed.data.userId,
    p_restaurant_id: parsed.data.placeId,
    p_reason: parsed.data.reason,
  });
  revalidatePath(`/configuracion/locales/${parsed.data.placeId}`);
  return toActionState(data, error);
}
