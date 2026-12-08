"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { z } from "zod";

import { toActionState, type ActionState } from "@/lib/auth/results";
import { formValues } from "@/lib/forms/schemas";
import { parseListValue } from "@/lib/menu";
import { createClient } from "@/lib/supabase/server";

// Acciones de Precios y Carta (Fase 4, ADR-0075). Cada una llama a una función de la base que valida el permiso, pide
// el motivo y deja la auditoría (en una sola transacción): la pantalla solo valida la forma y traduce la respuesta.
const uuid = z.string().uuid();
const reason = z
  .string()
  .trim()
  .min(3, "Escribí el motivo (al menos 3 letras).")
  .max(500, "El motivo puede tener hasta 500 caracteres.");

// Un monto de pantalla: positivo y con el mismo tope que los precios.
const MAX_AMOUNT = 99_999_999;
const amount = (raw: string | undefined): number | null => {
  const v = parseListValue(raw ?? "");
  return v !== null && v <= MAX_AMOUNT ? v : null;
};
const TAG = z.enum([
  "flagship",
  "traffic_builder",
  "margin_maker",
  "complement",
  "starter",
  "seasonal",
  "experimental",
  "retire_candidate",
]);

type DbResult = { result?: string; message?: string; decided?: number; skipped?: number } | null;

const revalidateMenu = (itemId?: string) => {
  revalidatePath("/precios-y-carta");
  revalidatePath("/precios-y-carta/alarmas");
  revalidatePath("/precios-y-carta/platos");
  if (itemId) revalidatePath(`/precios-y-carta/platos/${itemId}`);
  revalidatePath("/aprobaciones");
};

// Repreciación en planilla (mejora 1): los precios cambiados van juntos a aprobación de Dirección General.
const proposeSchema = z.object({
  items: z
    .array(
      z.object({
        menu_item_id: uuid,
        restaurant_id: uuid.nullable(),
        channel_id: uuid.nullable(),
        list_value: z.number().positive().max(99_999_999),
      }),
    )
    .min(1, "No hay precios cambiados.")
    .max(200, "Hasta 200 precios por envío."),
  reason,
});
export async function proposePricesAction(
  payload: z.input<typeof proposeSchema>,
): Promise<ActionState> {
  const parsed = proposeSchema.safeParse(payload);
  if (!parsed.success)
    return { status: "bad", message: parsed.error.issues[0]?.message ?? "Revisá los precios." };
  const client = await createClient();
  const { data, error } = await client.schema("menu").rpc("propose_prices", {
    p_items: parsed.data.items,
    p_reason: parsed.data.reason,
  });
  revalidateMenu();
  const result = data as DbResult;
  if (error || result?.result !== "applied") return toActionState(result, error);
  const n = parsed.data.items.length;
  return {
    status: "ok",
    message:
      n === 1
        ? "Se envió el precio a aprobación de Dirección General."
        : `Se enviaron ${n} precios a aprobación de Dirección General.`,
  };
}

// La ficha del plato, todo junto: nombre de fantasía, descripción, estado y etiquetas.
const sheetSchema = z.object({
  id: uuid,
  changes: z.object({
    display_name: z.string().trim().min(1, "Falta el nombre de fantasía.").max(120).optional(),
    menu_description: z
      .string()
      .max(600, "La descripción puede tener hasta 600 caracteres.")
      .optional(),
    status: z.enum(["active", "seasonal", "trial", "retired"]).optional(),
    tags_on: z.array(TAG).max(8).optional(),
    tags_off: z.array(TAG).max(8).optional(),
  }),
  reason,
});
export async function saveItemSheetAction(
  payload: z.input<typeof sheetSchema>,
): Promise<ActionState> {
  const parsed = sheetSchema.safeParse(payload);
  if (!parsed.success)
    return { status: "bad", message: parsed.error.issues[0]?.message ?? "Revisá los datos." };
  const client = await createClient();
  const { data, error } = await client.schema("menu").rpc("save_item_sheet", {
    p_id: parsed.data.id,
    p_changes: parsed.data.changes,
    p_reason: parsed.data.reason,
  });
  revalidateMenu(parsed.data.id);
  const result = data as DbResult;
  if (error || result?.result !== "applied") return toActionState(result, error);
  return { status: "ok", message: "Cambios guardados." };
}

// Dar de baja un plato (con motivo): no se borra, deja de estar en la carta.
export async function retireItemAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  const v = formValues(formData);
  const id = uuid.safeParse(v.id);
  const why = reason.safeParse(v.reason);
  if (!id.success) return { status: "bad", message: "No encontramos el plato." };
  if (!why.success)
    return {
      status: "bad",
      message: "Revisá los campos marcados.",
      fieldErrors: { reason: why.error.issues[0]?.message ?? "Escribí el motivo." },
    };
  const client = await createClient();
  const { data, error } = await client.schema("menu").rpc("save_item_sheet", {
    p_id: id.data,
    p_changes: { status: "retired" },
    p_reason: why.data,
  });
  revalidateMenu(id.data);
  const result = data as DbResult;
  if (error || result?.result !== "applied") return toActionState(result, error);
  redirect(`/precios-y-carta/platos?aviso=baja`);
}

// Alta en el modal: crea el plato y, si viene precio, lo propone a Dirección en el mismo paso; abre la ficha.
export async function createMenuItemAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  const v = formValues(formData);
  const errors: Record<string, string> = {};
  const restaurant = uuid.safeParse(v.restaurantId);
  const recipe = uuid.safeParse(v.recipeId);
  // Desde el panel «Sin mapear en TapTapChef» (ADR-0079): el plato se crea y queda mapeado a ese producto.
  const product = v.posProductId ? uuid.safeParse(v.posProductId) : null;
  const name = (v.displayName ?? "").trim();
  if (!recipe.success) errors.recipeId = "Elegí la receta.";
  if (name.length === 0) errors.displayName = "Falta el nombre de fantasía.";
  if (name.length > 120) errors.displayName = "Hasta 120 caracteres.";
  const raw = (v.listValue ?? "").trim();
  const listValue = raw ? amount(raw) : null;
  if (raw && listValue === null)
    errors.listValue = "Escribí un precio en pesos, por ejemplo 12.100.";
  if (!restaurant.success) return { status: "bad", message: "Elegí el local arriba." };
  if (Object.keys(errors).length > 0)
    return { status: "bad", message: "Revisá los campos marcados.", fieldErrors: errors };
  if (product && !product.success) return { status: "bad", message: "Ese producto no existe." };
  const client = await createClient();
  const { data, error } = product
    ? await client.schema("sales").rpc("create_item_from_product", {
        p_pos_product_id: product.data,
        p_recipe_id: recipe.data!,
        p_display_name: name,
        p_list_value: listValue as number,
        p_reason: `Plato nuevo «${name}» desde TapTapChef`,
      })
    : await client.schema("menu").rpc("create_menu_item_with_price", {
        p_restaurant_id: restaurant.data,
        p_recipe_id: recipe.data!,
        p_display_name: name,
        // Sin precio, el plato se crea sin proponer nada (la base acepta null).
        p_list_value: listValue as number,
        p_reason: `Precio del plato nuevo «${name}»`,
      });
  const result = data as (DbResult & { id?: string }) | null;
  if (error || result?.result !== "applied" || !result.id) return toActionState(result, error);
  revalidateMenu();
  redirect(`/precios-y-carta/platos/${result.id}?local=${restaurant.data}&aviso=creado`);
}

// Precio propio de un local, o volver al precio de la marca: una propuesta a Dirección.
export async function proposeLocalPriceAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  const v = formValues(formData);
  const item = uuid.safeParse(v.itemId);
  const restaurant = uuid.safeParse(v.restaurantId);
  const why = reason.safeParse(v.reason);
  const follow = v.followBrand === "true";
  const listValue = follow ? null : amount(v.listValue);
  const errors: Record<string, string> = {};
  if (!follow && listValue === null)
    errors.listValue = "Escribí un precio en pesos, por ejemplo 12.100.";
  if (!why.success) errors.reason = why.error.issues[0]?.message ?? "Escribí el motivo.";
  if (!item.success || !restaurant.success)
    return { status: "bad", message: "Elegí el local arriba." };
  if (Object.keys(errors).length > 0)
    return { status: "bad", message: "Revisá los campos marcados.", fieldErrors: errors };
  const client = await createClient();
  const { data, error } = await client.schema("menu").rpc("propose_prices", {
    p_items: [
      follow
        ? { menu_item_id: item.data, restaurant_id: restaurant.data, follow_brand: true }
        : { menu_item_id: item.data, restaurant_id: restaurant.data, list_value: listValue },
    ],
    p_reason: why.data!,
  });
  revalidateMenu(item.data);
  const result = data as DbResult;
  if (error || result?.result !== "applied") return toActionState(result, error);
  return {
    status: "ok",
    message: follow
      ? "Se envió a Dirección: el local vuelve al precio de la marca cuando lo aprueben."
      : "Se envió el precio del local a aprobación de Dirección General.",
  };
}

// Configuración en una transacción: políticas, condiciones de los canales del local y emblemas.
// Lo mismo que valida la base, también acá (mismo esquema en el navegador y en el servidor): tasas entre 0 y 1,
// montos con tope.
const rate = z.number().min(0).lt(1).nullable();
const money = z.number().min(0).max(MAX_AMOUNT).nullable();
const ENG_MESSAGE =
  "Revisá la metodología: el factor, la disponibilidad y la fuga van entre 50 y 100 %; las unidades, entre 1 y 10.000; los meses de caída, entre 2 y 6.";
const engRate = z.number().min(0.5, ENG_MESSAGE).max(1, ENG_MESSAGE);
const engUnits = z.number().int(ENG_MESSAGE).min(1, ENG_MESSAGE).max(10000, ENG_MESSAGE);
const BAND_MESSAGE =
  "Revisá los «Atención desde»: van mayores que 0 y antes de su límite (menores que un máximo, mayores que un mínimo).";
const warnRate = rate.refine((v) => v === null || v > 0, BAND_MESSAGE);
const settingsSchema = z.object({
  groupId: uuid,
  restaurantId: uuid.nullable(),
  changes: z
    .object({
      group: z
        .object({ rounding: z.enum(["00", "50"]).nullable() })
        .strict()
        .optional(),
      categories: z
        .array(
          z
            .object({
              category_id: uuid,
              target_food_cost_rate: rate.optional(),
              max_food_cost_rate: rate.optional(),
              min_margin_amount: money.optional(),
              max_drift_rate: rate.optional(),
              max_channel_spread_rate: rate
                .refine(
                  (v) => v === null || v > 0,
                  "La diferencia entre canales va de 0,01 % para arriba.",
                )
                .optional(),
              // «Atención desde» de cada límite (ADR-0083): vacío, sin banda.
              warn_food_cost_rate: warnRate.optional(),
              warn_margin_amount: money.refine((v) => v === null || v > 0, BAND_MESSAGE).optional(),
              warn_drift_rate: warnRate.optional(),
              warn_channel_spread_rate: warnRate.optional(),
            })
            .strict()
            // La banda va antes de su límite, como en el navegador (bandClash) y en la base.
            .refine(
              (c) =>
                (
                  [
                    [c.warn_food_cost_rate, c.max_food_cost_rate, "max"],
                    [c.warn_margin_amount, c.min_margin_amount, "min"],
                    [c.warn_drift_rate, c.max_drift_rate, "max"],
                    [c.warn_channel_spread_rate, c.max_channel_spread_rate, "max"],
                  ] as [number | null | undefined, number | null | undefined, "max" | "min"][]
                ).every(([w, l, d]) =>
                  w == null || l == null ? true : d === "max" ? w < l : w > l,
                ),
              BAND_MESSAGE,
            ),
        )
        .max(50)
        .optional(),
      local: z
        .object({
          iibb_rate: z.number().min(0).lt(1).optional(),
          payment_fee_rate: z.number().min(0).lt(1).optional(),
        })
        .strict()
        .optional(),
      channels: z
        .array(
          z
            .object({
              channel_id: uuid,
              in_use: z.boolean(),
              channel_fee_rate: z.number().min(0).lt(1),
              packaging_amount: z.number().min(0).max(MAX_AMOUNT),
            })
            .strict(),
        )
        .max(30)
        .optional(),
      flagships: z
        .object({ on: z.array(uuid).max(200), off: z.array(uuid).max(200) })
        .strict()
        .optional(),
      // La metodología de la matriz (ADR-0080): los mismos límites que la base.
      engineering: z
        .object({
          popularity_factor: engRate.optional(),
          min_availability_rate: engRate.optional(),
          min_category_units: engUnits.optional(),
          popularity_drop_periods: z
            .number()
            .int(ENG_MESSAGE)
            .min(2, ENG_MESSAGE)
            .max(6, ENG_MESSAGE)
            .optional(),
          discount_leak_rate: engRate.optional(),
          discount_leak_min_units: engUnits.optional(),
        })
        .strict()
        .optional(),
    })
    .strict(),
  reason,
});
export async function saveSettingsAction(
  payload: z.input<typeof settingsSchema>,
): Promise<ActionState> {
  const parsed = settingsSchema.safeParse(payload);
  if (!parsed.success)
    return { status: "bad", message: parsed.error.issues[0]?.message ?? "Revisá los datos." };
  const client = await createClient();
  const { data, error } = await client.schema("menu").rpc("save_settings", {
    p_group_id: parsed.data.groupId,
    // Sin local, solo se guardan las políticas del grupo (la base acepta null).
    p_restaurant_id: parsed.data.restaurantId as string,
    p_changes: parsed.data.changes,
    p_reason: parsed.data.reason,
  });
  revalidatePath("/precios-y-carta/configuracion");
  revalidateMenu();
  const result = data as DbResult;
  // Una banda del lado equivocado de su límite (por ejemplo, contra el límite de otro nivel) choca con un control de la tabla.
  if (error?.code === "23514" && error.message?.includes("_warn_"))
    return { status: "bad", message: BAND_MESSAGE };
  if (error || result?.result !== "applied") return toActionState(result, error);
  return { status: "ok", message: "Cambios guardados." };
}

// Un canal de venta nuevo del grupo (criterio 9: la lista sale del catálogo, con «+ Agregar»).
export async function createChannelAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  const v = formValues(formData);
  const group = uuid.safeParse(v.groupId);
  const name = (v.name ?? "").trim();
  if (!group.success) return { status: "bad", message: "No encontramos el grupo." };
  if (name.length === 0 || name.length > 60)
    return {
      status: "bad",
      message: "Revisá los campos marcados.",
      fieldErrors: { name: "Escribí el nombre del canal (hasta 60 caracteres)." },
    };
  // El código sale del nombre, sin acentos ni espacios («Take away» → TAKE_AWAY).
  const code = name
    .normalize("NFD")
    .replace(/[̀-ͯ]/g, "")
    .toUpperCase()
    .replace(/[^A-Z0-9]+/g, "_")
    .replace(/^_+|_+$/g, "")
    .slice(0, 20);
  if (!/^[A-Z][A-Z0-9_]{1,19}$/.test(code))
    return {
      status: "bad",
      message: "Revisá los campos marcados.",
      fieldErrors: { name: "El nombre tiene que empezar con una letra." },
    };
  const client = await createClient();
  const { data, error } = await client.schema("menu").rpc("create_channel", {
    p_group_id: group.data,
    p_code: code,
    p_name: name,
  });
  revalidatePath("/precios-y-carta/configuracion");
  const result = data as DbResult;
  if (error || result?.result !== "applied") return toActionState(result, error);
  return { status: "ok", message: `Se agregó el canal «${name}».` };
}

// «Aprobar todo» o «Rechazar todo» un lote de precios de carta (en /aprobaciones).
export async function decidePriceBatchAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  const v = formValues(formData);
  const batch = uuid.safeParse(v.batchId);
  const decision = z.enum(["approved", "rejected"]).safeParse(v.decision);
  const comment = (v.comment ?? "").trim();
  if (!batch.success || !decision.success)
    return { status: "bad", message: "No encontramos el lote." };
  if (decision.data === "rejected" && comment.length < 3)
    return {
      status: "bad",
      message: "Revisá los campos marcados.",
      fieldErrors: { comment: "Para rechazar, escribí por qué." },
    };
  const client = await createClient();
  const { data, error } = await client.schema("menu").rpc("decide_price_batch", {
    p_batch_id: batch.data,
    p_decision: decision.data,
    p_comment: comment || undefined,
  });
  revalidateMenu();
  const result = data as DbResult;
  if (error || result?.result !== "applied") return toActionState(result, error);
  const decided = result.decided ?? 0;
  const skipped = result.skipped ?? 0;
  const verb = decision.data === "approved" ? "Aprobados" : "Rechazados";
  return {
    status: skipped > 0 ? "warn" : "ok",
    message:
      skipped > 0
        ? `${verb}: ${decided}. Quedaron ${skipped} que tiene que decidir otra persona.`
        : `${verb} los ${decided} precios del lote.`,
  };
}

// Datos del local por mes (Panel de control, P6): costos fijos, cubiertos esperados y utilidad objetivo.
export async function saveMonthTargetsAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  const v = formValues(formData);
  const restaurant = uuid.safeParse(v.restaurantId);
  const month = /^\d{4}-(0[1-9]|1[0-2])$/.test(v.month ?? "") ? `${v.month}-01` : null;
  const fixed = amount(v.fixedCosts);
  const profit = amount(v.targetProfit);
  const covers = Number((v.expectedCovers ?? "").replace(/\./g, ""));
  const why = reason.safeParse(v.reason);
  const errors: Record<string, string> = {};
  if (!month) errors.month = "Elegí el mes.";
  if (fixed === null) errors.fixedCosts = "Escribí los costos fijos en pesos.";
  if (profit === null) errors.targetProfit = "Escribí la utilidad objetivo en pesos.";
  if (!Number.isInteger(covers) || covers <= 0 || covers > 10_000_000)
    errors.expectedCovers = "Escribí cuántos cubiertos esperan.";
  if (!why.success) errors.reason = why.error.issues[0]?.message ?? "Escribí el motivo.";
  if (!restaurant.success) return { status: "bad", message: "No encontramos el local." };
  if (Object.keys(errors).length > 0)
    return { status: "bad", message: "Revisá los campos marcados.", fieldErrors: errors };
  const client = await createClient();
  const { data, error } = await client.schema("org").rpc("set_month_targets", {
    p_restaurant_id: restaurant.data,
    p_month: month!,
    p_fixed_costs_amount: fixed!,
    p_expected_covers: covers,
    p_target_profit_amount: profit!,
    p_reason: why.data!,
  });
  revalidatePath(`/configuracion/locales/${restaurant.data}`);
  const result = data as DbResult;
  if (error || result?.result !== "applied") return toActionState(result, error);
  return { status: "ok", message: "Datos del mes guardados." };
}

// Reconocer, asignar, posponer o cerrar una alarma (Prompt 3, ADR-0076): con motivo; la base valida el permiso en el
// local, a quién se asigna y el plazo (hasta 90 días).
const alertStatusSchema = z
  .object({
    alertId: uuid,
    status: z.enum(["seen", "assigned", "snoozed", "resolved"]),
    reason,
    snoozedUntil: z
      .string()
      .regex(/^\d{4}-\d{2}-\d{2}$/, "Elegí hasta cuándo posponerla.")
      .optional(),
    assigneeId: uuid.optional(),
  })
  .refine((v) => v.status !== "snoozed" || v.snoozedUntil !== undefined, {
    message: "Elegí hasta cuándo posponerla.",
  })
  .refine((v) => v.status !== "assigned" || v.assigneeId !== undefined, {
    message: "Elegí a quién se la asignás.",
  });
const ALERT_DONE = {
  seen: "Quedó como vista.",
  assigned: "Quedó asignada.",
  snoozed: "Quedó pospuesta.",
  resolved: "Quedó cerrada.",
} as const;
export async function setAlertStatusAction(
  payload: z.input<typeof alertStatusSchema>,
): Promise<ActionState> {
  const parsed = alertStatusSchema.safeParse(payload);
  if (!parsed.success)
    return { status: "bad", message: parsed.error.issues[0]?.message ?? "Revisá los datos." };
  const { alertId, status, snoozedUntil, assigneeId } = parsed.data;
  const client = await createClient();
  const { data, error } = await client.schema("menu").rpc("set_alert_status", {
    p_alert_id: alertId,
    p_status: status,
    p_reason: parsed.data.reason,
    // Pospuesta hasta el final de ese día en la Argentina.
    p_snoozed_until: snoozedUntil ? `${snoozedUntil}T23:59:59-03:00` : undefined,
    p_assignee_id: assigneeId,
  });
  revalidateMenu();
  const result = data as DbResult;
  if (error || result?.result !== "applied") return toActionState(result, error);
  return { status: "ok", message: ALERT_DONE[status] };
}

// La pestaña Ventas (ADR-0077): la sincronización, las equivalencias de canal y el ID de tienda de cada local, en un
// lote con motivo. La base (sales.save_sync_settings) revisa cada permiso antes de cambiar nada y rechaza el lote
// entero ante un dato inválido.
const salesSyncSchema = z.object({
  groupId: uuid,
  changes: z
    .object({
      settings: z
        .object({
          interval_seconds: z.union([z.literal(10), z.literal(60)]).optional(),
          day_every_hours: z
            .union([z.literal(0), z.literal(2), z.literal(4), z.literal(6)])
            .optional(),
          stale_after_hours: z.number().int().min(6).max(168).optional(),
        })
        .strict()
        .optional(),
      channel_map: z
        .array(z.object({ id: uuid, channel_id: uuid.nullable() }).strict())
        .max(100)
        .optional(),
      stores: z
        .array(
          z
            .object({
              restaurant_id: uuid,
              store_code: z
                .string()
                .trim()
                .max(64)
                .regex(/^([A-Za-z0-9][A-Za-z0-9_.-]{0,63})?$/, "Revisá el ID de tienda."),
              is_active: z.boolean(),
            })
            .strict(),
        )
        .max(200)
        .optional(),
    })
    .strict(),
  reason,
});
export async function saveSalesSyncAction(
  payload: z.input<typeof salesSyncSchema>,
): Promise<ActionState> {
  const parsed = salesSyncSchema.safeParse(payload);
  if (!parsed.success)
    return { status: "bad", message: parsed.error.issues[0]?.message ?? "Revisá los datos." };
  const client = await createClient();
  const { data, error } = await client.schema("sales").rpc("save_sync_settings", {
    p_group_id: parsed.data.groupId,
    p_changes: parsed.data.changes,
    p_reason: parsed.data.reason,
  });
  revalidatePath("/precios-y-carta/ventas");
  const result = data as DbResult;
  if (error || result?.result !== "applied") return toActionState(result, error);
  return { status: "ok", message: "Cambios guardados." };
}

// El mapeo de productos de TapTapChef a platos (Prompt 5B, ADR-0079): un lote con motivo, todo o nada. La base revisa
// el permiso (sales.map_items en el local), que el plato sea de la marca y que se venda en el local.
const mappingsSchema = z.object({
  restaurantId: uuid,
  changes: z
    .array(z.object({ pos_product_id: uuid, menu_item_id: uuid.nullable() }).strict())
    .min(1, "No hay cambios para guardar.")
    .max(200, "Hasta 200 cambios por vez."),
  reason,
});
export async function saveMappingsAction(
  payload: z.input<typeof mappingsSchema>,
): Promise<ActionState> {
  const parsed = mappingsSchema.safeParse(payload);
  if (!parsed.success)
    return { status: "bad", message: parsed.error.issues[0]?.message ?? "Revisá los datos." };
  const client = await createClient();
  const { data, error } = await client.schema("sales").rpc("save_mappings", {
    p_restaurant_id: parsed.data.restaurantId,
    p_changes: parsed.data.changes,
    p_reason: parsed.data.reason,
  });
  revalidateMenu();
  const result = data as DbResult;
  if (error || result?.result !== "applied") return toActionState(result, error);
  const n = parsed.data.changes.length;
  return { status: "ok", message: n === 1 ? "Mapeo guardado." : `${n} mapeos guardados.` };
}

// Desde la ficha del plato: el producto de TapTapChef cambió de nombre y sigue siendo este plato. Reconfirmar guarda el
// nombre de hoy y la alarma «Cambió el nombre en TapTapChef» se resuelve sola.
export async function reconfirmMappingAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  const v = formValues(formData);
  const restaurant = uuid.safeParse(v.restaurantId);
  const product = uuid.safeParse(v.productId);
  const item = uuid.safeParse(v.itemId);
  const why = reason.safeParse(v.reason);
  if (!restaurant.success || !product.success || !item.success)
    return { status: "bad", message: "No encontramos el producto." };
  if (!why.success)
    return {
      status: "bad",
      message: "Revisá los campos marcados.",
      fieldErrors: { reason: why.error.issues[0]?.message ?? "Escribí el motivo." },
    };
  const client = await createClient();
  const { data, error } = await client.schema("sales").rpc("save_mappings", {
    p_restaurant_id: restaurant.data,
    p_changes: [{ pos_product_id: product.data, menu_item_id: item.data }],
    p_reason: why.data,
  });
  revalidateMenu(item.data);
  const result = data as DbResult;
  if (error || result?.result !== "applied") return toActionState(result, error);
  return { status: "ok", message: "Listo: sigue siendo este plato." };
}

// ---------------------------------------------------------------------------
// Cartas (Prompt 7, ADR-0078). Cada acción llama a una función de la base que revisa el permiso, pide el motivo y deja
// la auditoría; la pantalla solo valida la forma.
// ---------------------------------------------------------------------------
const revalidateMenus = (menuId?: string) => {
  revalidatePath("/precios-y-carta/cartas");
  if (menuId) revalidatePath(`/precios-y-carta/cartas/${menuId}`);
  revalidatePath("/aprobaciones");
};

// El alta (modal corto, criterio 3): dónde vale, canal, horario y nombre. Crea el borrador y abre la ficha.
export async function createMenuAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  const v = formValues(formData);
  const errors: Record<string, string> = {};
  const brand = uuid.safeParse(v.brandId);
  const scope = v.scope ?? "";
  const restaurant = scope === "marca" ? null : uuid.safeParse(scope);
  const channel = uuid.safeParse(v.channelId);
  const period = uuid.safeParse(v.periodId);
  const name = (v.name ?? "").trim();
  if (!brand.success) errors.brandId = "Elegí la marca.";
  if (restaurant !== null && !restaurant.success) errors.scope = "Elegí dónde vale la carta.";
  if (!channel.success) errors.channelId = "Elegí el canal.";
  if (!period.success) errors.periodId = "Elegí el horario.";
  if (name.length === 0) errors.name = "Falta el nombre de la carta.";
  if (name.length > 120) errors.name = "Hasta 120 caracteres.";
  if (Object.keys(errors).length > 0)
    return { status: "bad", message: "Revisá los campos marcados.", fieldErrors: errors };
  const client = await createClient();
  const { data, error } = await client.schema("menu").rpc("create_menu", {
    p_brand_id: brand.data!,
    p_restaurant_id: (restaurant?.data ?? null) as string,
    p_channel_id: channel.data!,
    p_service_period_id: period.data!,
    p_name: name,
    p_reason: `Carta nueva «${name}»`,
  });
  const result = data as (DbResult & { id?: string }) | null;
  if (error || result?.result !== "applied" || !result.id) return toActionState(result, error);
  revalidateMenus();
  redirect(`/precios-y-carta/cartas/${result.id}?aviso=creada`);
}

// El borrador, todo junto: nombre, altas y bajas de platos, sección, orden y descripción.
const menuDraftSchema = z.object({
  menuId: uuid,
  versionId: uuid,
  changes: z.object({
    name: z.string().trim().min(1, "Falta el nombre de la carta.").max(120).optional(),
    add: z.array(uuid).max(200).optional(),
    remove: z.array(uuid).max(200).optional(),
    items: z
      .array(
        z.object({
          menu_item_id: uuid,
          section: z.string().trim().min(1, "Falta la sección.").max(60).optional(),
          sort_order: z.number().int().min(0).max(100_000).optional(),
          description: z
            .string()
            .max(600, "La descripción puede tener hasta 600 caracteres.")
            .optional(),
        }),
      )
      .max(200)
      .optional(),
  }),
  reason,
});
export async function saveMenuDraftAction(
  payload: z.input<typeof menuDraftSchema>,
): Promise<ActionState> {
  const parsed = menuDraftSchema.safeParse(payload);
  if (!parsed.success)
    return { status: "bad", message: parsed.error.issues[0]?.message ?? "Revisá los datos." };
  const client = await createClient();
  const { data, error } = await client.schema("menu").rpc("save_menu_draft", {
    p_version_id: parsed.data.versionId,
    p_changes: parsed.data.changes,
    p_reason: parsed.data.reason,
  });
  revalidateMenus(parsed.data.menuId);
  const result = data as DbResult;
  if (error || result?.result !== "applied") return toActionState(result, error);
  return { status: "ok", message: "Cambios guardados." };
}

// Mandar a aprobar (a Dirección General) o armar una versión nueva: con motivo.
const menuStepSchema = z.object({ menuId: uuid, targetId: uuid, reason });
async function menuStep(
  formData: FormData,
  fn: "submit_menu_version" | "new_menu_version",
  ok: string,
): Promise<ActionState> {
  const v = formValues(formData);
  const parsed = menuStepSchema.safeParse({
    menuId: v.menuId,
    targetId: v.targetId,
    reason: v.reason ?? "",
  });
  if (!parsed.success)
    return {
      status: "bad",
      message: "Revisá los campos marcados.",
      fieldErrors: { reason: parsed.error.issues[0]?.message ?? "Escribí el motivo." },
    };
  const client = await createClient();
  const { data, error } =
    fn === "submit_menu_version"
      ? await client.schema("menu").rpc(fn, {
          p_version_id: parsed.data.targetId,
          p_reason: parsed.data.reason,
        })
      : await client.schema("menu").rpc(fn, {
          p_menu_id: parsed.data.targetId,
          p_reason: parsed.data.reason,
        });
  revalidateMenus(parsed.data.menuId);
  const result = data as DbResult;
  if (error || result?.result !== "applied") return toActionState(result, error);
  // La versión nueva deja afuera los platos dados de baja o que el local dejó de vender: se dice cuáles.
  const leftOut = (result as { left_out?: unknown }).left_out;
  const names = Array.isArray(leftOut) ? leftOut.filter((x) => typeof x === "string") : [];
  if (names.length > 0)
    return {
      status: "ok",
      message: `${ok} Quedaron afuera (dados de baja o que ya no se venden): ${names.join(", ")}.`,
    };
  return { status: "ok", message: ok };
}
export async function submitMenuAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  return menuStep(
    formData,
    "submit_menu_version",
    "La carta quedó en revisión: la aprueba Dirección General desde Aprobaciones.",
  );
}
export async function newMenuVersionAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  return menuStep(
    formData,
    "new_menu_version",
    "Se armó la versión nueva en borrador, con los platos de la publicada.",
  );
}

// Horarios de carta (Configuración): altas, nombres y bajas, en lote y con motivo.
const periodsSchema = z.object({
  groupId: uuid,
  changes: z
    .array(
      z.object({
        id: uuid.optional(),
        name: z.string().trim().min(1, "Falta el nombre del horario.").max(60).optional(),
        is_active: z.boolean().optional(),
      }),
    )
    .min(1, "No hay cambios.")
    .max(50),
  reason,
});
export async function saveServicePeriodsAction(
  payload: z.input<typeof periodsSchema>,
): Promise<ActionState> {
  const parsed = periodsSchema.safeParse(payload);
  if (!parsed.success)
    return { status: "bad", message: parsed.error.issues[0]?.message ?? "Revisá los horarios." };
  const client = await createClient();
  const { data, error } = await client.schema("menu").rpc("save_service_periods", {
    p_group_id: parsed.data.groupId,
    p_changes: parsed.data.changes,
    p_reason: parsed.data.reason,
  });
  revalidatePath("/precios-y-carta/configuracion");
  revalidateMenus();
  const result = data as DbResult;
  if (error || result?.result !== "applied") return toActionState(result, error);
  return { status: "ok", message: "Horarios guardados." };
}

// Desde la tarjeta «Horarios de carta»: agregar uno, o darlo de baja y volver a activarlo (con motivo).
export async function addServicePeriodAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  const v = formValues(formData);
  const name = (v.name ?? "").trim();
  if (name.length === 0 || name.length > 60)
    return {
      status: "bad",
      message: "Revisá los campos marcados.",
      fieldErrors: { name: "El nombre va de 1 a 60 letras." },
    };
  return saveServicePeriodsAction({
    groupId: v.groupId ?? "",
    changes: [{ name }],
    reason: v.reason ?? "",
  });
}
export async function setServicePeriodActiveAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  const v = formValues(formData);
  return saveServicePeriodsAction({
    groupId: v.groupId ?? "",
    changes: [{ id: v.id ?? "", is_active: v.active === "true" }],
    reason: v.reason ?? "",
  });
}
