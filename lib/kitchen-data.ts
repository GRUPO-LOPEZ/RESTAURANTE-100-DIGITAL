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

// La cocina de un local: partidas, turnos, tablets y quién tiene PIN (tarjeta «Cocina» de su ficha). Nulo si la
// persona no arma la cocina ni administra sus tablets.
export type PlaceKitchen = {
  canManage: boolean;
  canDevices: boolean;
  stations: { id: string; name: string; enabled: boolean }[];
  shifts: {
    id: string;
    name: string;
    startsAt: string;
    endsAt: string;
    active: boolean;
    days: number[];
  }[];
  devices: { id: string; name: string; station: string }[];
  people: { userId: string; name: string; locked: boolean }[];
};

const accessSchema = z.object({
  devices: z.array(z.object({ id: z.string(), name: z.string(), station: z.string() })),
  people: z.array(z.object({ user_id: z.string(), name: z.string(), locked: z.boolean() })),
});

export async function getPlaceKitchen(
  restaurantId: string,
  groupId: string,
): Promise<PlaceKitchen | null> {
  const client = await createClient();
  const can = async (permission: string) =>
    (
      await client
        .schema("core")
        .rpc("has_permission", { p_permission: permission, p_restaurant_id: restaurantId })
    ).data === true;
  const [canManage, canDevices] = await Promise.all([
    can("production.manage_kitchen"),
    can("production.manage_devices"),
  ]);
  if (!canManage && !canDevices) return null;
  const [stations, enabled, shifts, access] = await Promise.all([
    client
      .schema("catalog")
      .from("kitchen_stations")
      .select("id, name, is_active")
      .eq("group_id", groupId)
      .is("deleted_at", null)
      .order("name"),
    client
      .schema("production")
      .from("restaurant_stations")
      .select("station_id, is_enabled")
      .eq("restaurant_id", restaurantId)
      .is("deleted_at", null),
    client
      .schema("production")
      .from("restaurant_shifts")
      .select("id, name, starts_at, ends_at, is_active, weekdays")
      .eq("restaurant_id", restaurantId)
      .is("deleted_at", null)
      .order("starts_at"),
    canDevices
      ? client.schema("production").rpc("kitchen_access", { p_restaurant_id: restaurantId })
      : null,
  ]);
  if (stations.error || enabled.error || shifts.error || access?.error)
    throw new Error("No pudimos cargar la cocina del local.");
  const on = new Set(enabled.data.filter((s) => s.is_enabled).map((s) => s.station_id));
  const parsed = access ? accessSchema.parse(access.data) : { devices: [], people: [] };
  return {
    canManage,
    canDevices,
    // Una partida dada de baja en la lista solo se muestra si el local la tiene habilitada.
    stations: stations.data
      .filter((s) => s.is_active || on.has(s.id))
      .map((s) => ({ id: s.id, name: s.name, enabled: on.has(s.id) })),
    shifts: shifts.data.map((s) => ({
      id: s.id,
      name: s.name,
      startsAt: s.starts_at.slice(0, 5),
      endsAt: s.ends_at.slice(0, 5),
      active: s.is_active,
      days: s.weekdays,
    })),
    devices: parsed.devices,
    people: parsed.people.map((p) => ({ userId: p.user_id, name: p.name, locked: p.locked })),
  };
}
