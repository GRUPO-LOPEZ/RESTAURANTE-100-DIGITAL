"use server";

import { randomUUID } from "node:crypto";
import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { z } from "zod";

import { toActionState, type ActionState } from "@/lib/auth/results";
import { codeChangedHref } from "@/lib/codes";
import {
  fieldErrors,
  formValues,
  ingredientSheetSchema,
  isChecked,
  schemas,
} from "@/lib/forms/schemas";
import { parseAmount, parseMoney } from "@/lib/money";
import { productChanges } from "@/lib/purchase-product";
import { PHOTO_EXTENSIONS, checkPhoto } from "@/lib/photo-file";
import type { PricePreview } from "@/lib/price-proposal";
import { createClient } from "@/lib/supabase/server";

// Acciones del catálogo. Cada una llama a una función de la base que valida catalog.manage, pide
// el motivo y deja la auditoría (ADR-0012): la pantalla solo valida la forma y traduce la respuesta.
const uuid = z.string().uuid();

function invalid(error: z.ZodError): ActionState {
  return { status: "bad", message: "Revisá los campos marcados.", fieldErrors: fieldErrors(error) };
}

// Las funciones del catálogo devuelven un id o nada: si no hay error, salió bien.
function done(error: { message?: string; code?: string } | null, message: string): ActionState {
  return error ? toActionState(null, error) : { status: "ok", message };
}

const decimal = (value: string) => Number(value.replace(",", "."));

function ingredientId(formData: FormData) {
  return uuid.safeParse(formData.get("ingredientId"));
}

export async function createIngredientAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  const fields = schemas.ingredient.safeParse(formValues(formData));
  if (!fields.success) return invalid(fields.error);
  const categoryId = uuid.safeParse(fields.data.category_id);
  if (!categoryId.success)
    return { status: "bad", fieldErrors: { category_id: "Elegí el rubro." } };
  const supabase = await createClient();
  // El grupo es el de la categoría elegida (la base vuelve a controlar que coincidan).
  const { data: category } = await supabase
    .schema("catalog")
    .from("ingredient_categories")
    .select("group_id")
    .eq("id", categoryId.data)
    .maybeSingle();
  if (!category) return { status: "bad", fieldErrors: { category_id: "Elegí el rubro." } };
  const { data, error } = await supabase.schema("catalog").rpc("create_ingredient", {
    p_group_id: category.group_id,
    p_name: fields.data.name,
    p_category_id: categoryId.data,
    p_recipe_unit: fields.data.recipe_unit,
    p_details: {},
    p_reason: fields.data.reason,
    p_expected_code: fields.data.expected_code ?? "",
  });
  const result = data as { id?: string; code?: string } | null;
  if (error || !result?.id) return toActionState(null, error);
  revalidatePath("/materias-primas");
  // Si salió otro código que el de la vista previa, la ficha lo avisa (ADR-0041).
  redirect(
    codeChangedHref(`/materias-primas/${result.id}`, fields.data.expected_code, result.code),
  );
}

export async function setActiveAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  const fields = schemas.reason.safeParse(formValues(formData));
  if (!fields.success) return invalid(fields.error);
  const id = ingredientId(formData);
  const active = formData.get("active");
  if (!id.success || (active !== "true" && active !== "false"))
    return { status: "bad", message: "Falta la materia prima." };
  const supabase = await createClient();
  const { error } = await supabase.schema("catalog").rpc("set_ingredient_active", {
    p_id: id.data,
    p_active: active === "true",
    p_reason: fields.data.reason,
  });
  revalidatePath(`/materias-primas/${id.data}`);
  revalidatePath("/materias-primas");
  return done(
    error,
    active === "true" ? "Se puede volver a usar." : "Desactivada. No se borró nada.",
  );
}

export async function createProductAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  const fields = schemas.product.safeParse(formValues(formData));
  if (!fields.success) return invalid(fields.error);
  const id = ingredientId(formData);
  if (!id.success) return { status: "bad", message: "Falta la materia prima." };
  const supplierId = fields.data.supplier_id ? uuid.safeParse(fields.data.supplier_id) : null;
  if (supplierId && !supplierId.success)
    return { status: "bad", fieldErrors: { supplier_id: "Elegí un proveedor de la lista." } };
  const supabase = await createClient();
  const { error } = await supabase.schema("catalog").rpc("create_purchase_product", {
    p_ingredient_id: id.data,
    // Sin código: lo arma la base (ADR-0067). El tipo generado no refleja que acepta nulo.
    p_code: null as unknown as string,
    p_description: fields.data.description,
    p_package_unit: fields.data.package_unit,
    p_units_per_package: Number(fields.data.units_per_package),
    p_content_per_unit: decimal(fields.data.content_per_unit),
    p_content_unit: fields.data.content_unit,
    p_details: {
      ...(supplierId ? { supplier_id: supplierId.data } : {}),
      ...(fields.data.brand_name ? { brand_name: fields.data.brand_name } : {}),
      ...(fields.data.supplier_sku ? { supplier_sku: fields.data.supplier_sku } : {}),
    },
    p_reason: fields.data.reason,
  });
  revalidatePath(`/materias-primas/${id.data}`);
  return done(error, "Producto de compra agregado.");
}

// Editar un producto de compra (ADR-0044). Solo viaja lo que cambió respecto de lo que el panel mostró al abrirse.
// Con precios, el envase y el contenido llegan deshabilitados; si igual llegaran cambiados, la base los rechaza.
export async function updateProductAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  const values = formValues(formData);
  const fields = schemas.productEdit.safeParse(values);
  if (!fields.success) return invalid(fields.error);
  const id = ingredientId(formData);
  const productId = uuid.safeParse(formData.get("productId"));
  if (!id.success || !productId.success) return { status: "bad", message: "Falta el producto." };
  if (fields.data.supplier_id && !uuid.safeParse(fields.data.supplier_id).success)
    return { status: "bad", fieldErrors: { supplier_id: "Elegí un proveedor de la lista." } };
  const original = productOriginal.safeParse(parseJson(formData.get("original")));
  if (!original.success) return { status: "bad", message: "Recargá la página y volvé a intentar." };
  const { reason, ...submitted } = fields.data;
  const changes = productChanges(original.data, submitted);
  if (Object.keys(changes).length === 0) return { status: "bad", message: "No cambiaste nada." };
  const supabase = await createClient();
  // El producto tiene que ser de esta materia prima (si no, el aviso y la recarga irían a otra ficha). El permiso lo
  // decide la base igual, sobre la materia prima real del producto.
  const { data: owner } = await supabase
    .schema("catalog")
    .from("purchase_products")
    .select("id")
    .eq("id", productId.data)
    .eq("ingredient_id", id.data)
    .maybeSingle();
  if (!owner) return { status: "bad", message: "Ese producto no es de esta materia prima." };
  const { error } = await supabase.schema("catalog").rpc("update_purchase_product", {
    p_id: productId.data,
    p_changes: changes,
    p_reason: reason,
  });
  if (error) return toActionState(null, error);
  revalidatePath(`/materias-primas/${id.data}`);
  // El aviso va arriba de la ficha: si deja de comprarse, sale de la tabla y su panel se cierra con la fila.
  const query = new URLSearchParams({ aviso: "producto" });
  const volver = formData.get("volver");
  if (typeof volver === "string" && /^\/materias-primas(\?|$)/.test(volver))
    query.set("volver", volver);
  redirect(`/materias-primas/${id.data}?${query}`);
}

const productOriginal = z.object({
  description: z.string(),
  brand_name: z.string(),
  supplier_id: z.string(),
  supplier_sku: z.string(),
  notes: z.string(),
  is_active: z.string(),
  package_unit: z.string(),
  units_per_package: z.string(),
  content_per_unit: z.string(),
  content_unit: z.string(),
});

function parseJson(value: FormDataEntryValue | null): unknown {
  if (typeof value !== "string") return null;
  try {
    return JSON.parse(value);
  } catch {
    return null;
  }
}

export async function createSupplierAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  const fields = schemas.supplier.safeParse(formValues(formData));
  if (!fields.success) return invalid(fields.error);
  const groupId = uuid.safeParse(formData.get("groupId"));
  const back = ingredientId(formData);
  if (!groupId.success) return { status: "bad", message: "Falta el grupo." };
  const supabase = await createClient();
  // El código lo pone la base (PROV-0001), con la operativa vacía para completar en la ficha (ADR-0050).
  const { error } = await supabase.schema("purchasing").rpc("create_supplier", {
    p_group_id: groupId.data,
    p_name: fields.data.name,
    p_tax_id: fields.data.tax_id ?? "",
    p_reason: fields.data.reason,
  });
  if (back.success) revalidatePath(`/materias-primas/${back.data}`);
  return done(error, "Proveedor creado. Ya lo podés elegir en el producto.");
}

// Rendimientos (etapa 2.1 B). Un ensayo nunca cambia el estándar: el estándar se propone y lo
// aprueba un Chef de todo el grupo (ADR-0021).
const grams = (value: string | undefined) => (value ? decimal(value) : undefined);

export async function recordYieldTestAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  const fields = schemas.yieldTest.safeParse(formValues(formData));
  if (!fields.success) return invalid(fields.error);
  const id = ingredientId(formData);
  const processId = uuid.safeParse(fields.data.process_id);
  const restaurantId = uuid.safeParse(fields.data.restaurant_id);
  if (!id.success) return { status: "bad", message: "Falta la materia prima." };
  if (!processId.success)
    return { status: "bad", fieldErrors: { process_id: "Elegí el proceso." } };
  if (!restaurantId.success)
    return { status: "bad", fieldErrors: { restaurant_id: "Elegí el local donde se midió." } };
  const measures = {
    gross_weight: grams(fields.data.gross_weight),
    clean_weight: grams(fields.data.clean_weight),
    before_cooking_weight: grams(fields.data.before_cooking_weight),
    after_cooking_weight: grams(fields.data.after_cooking_weight),
  };
  const supabase = await createClient();
  const { error } = await supabase.schema("catalog").rpc("record_yield_test", {
    p_ingredient_id: id.data,
    p_process_id: processId.data,
    p_restaurant_id: restaurantId.data,
    p_tested_on: fields.data.tested_on,
    p_measures: Object.fromEntries(Object.entries(measures).filter(([, v]) => v !== undefined)),
    p_details: {
      samples: Number(fields.data.samples),
      ...(fields.data.cut ? { cut: fields.data.cut } : {}),
      ...(fields.data.responsible ? { responsible: fields.data.responsible } : {}),
    },
    p_reason: fields.data.reason,
  });
  revalidatePath(`/materias-primas/${id.data}`);
  return done(error, "Ensayo registrado. El estándar no cambia: si hace falta, proponé uno nuevo.");
}

export async function proposeYieldAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  const fields = schemas.yieldProposal.safeParse(formValues(formData));
  if (!fields.success) return invalid(fields.error);
  const id = ingredientId(formData);
  const processId = uuid.safeParse(fields.data.process_id);
  if (!id.success) return { status: "bad", message: "Falta la materia prima." };
  if (!processId.success)
    return { status: "bad", fieldErrors: { process_id: "Elegí el proceso." } };
  const supabase = await createClient();
  const { error } = await supabase.schema("catalog").rpc("propose_yield_standard", {
    p_ingredient_id: id.data,
    p_process_id: processId.data,
    p_cut: fields.data.cut ?? "",
    // La limpieza se escribe en %; la base la guarda entre 0 y 1, con 4 decimales.
    p_cleaning_yield: Math.round(decimal(fields.data.cleaning_percent) * 100) / 10000,
    p_cooking_factor: decimal(fields.data.cooking_factor),
    p_method: fields.data.method ?? "",
    p_declared_no_loss: isChecked(fields.data.declared_no_loss),
    p_reason: fields.data.reason,
  });
  revalidatePath(`/materias-primas/${id.data}`);
  return error
    ? toActionState(null, error)
    : {
        status: "info",
        message: "Queda pendiente: lo tiene que aprobar un Chef de todo el grupo, distinto de vos.",
      };
}

// Mermas en % (ADR-0040): la base propone, juntas, la limpieza y el descongelado como estándares (catalog.propose_waste);
// no cambian el costo hasta que las apruebe un Chef de todo el grupo.
export async function proposeWasteAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  const fields = schemas.waste.safeParse(formValues(formData));
  if (!fields.success) return invalid(fields.error);
  const id = ingredientId(formData);
  if (!id.success) return { status: "bad", message: "Falta la materia prima." };
  const loss = (text: string | undefined) =>
    text ? Math.round(decimal(text) * 100) / 10000 : undefined;
  const supabase = await createClient();
  const { data, error } = await supabase.schema("catalog").rpc("propose_waste", {
    p_ingredient_id: id.data,
    p_cleaning_loss: loss(fields.data.cleaning_loss),
    p_thawing_loss: loss(fields.data.thawing_loss),
    p_declared_no_loss: isChecked(fields.data.declared_no_loss),
    p_method: fields.data.method ?? "",
    p_reason: fields.data.reason,
  });
  revalidatePath(`/materias-primas/${id.data}`);
  if (error) return toActionState(null, error);
  const requests = Number((data as { requests?: number } | null)?.requests ?? 0);
  return {
    status: "info",
    message:
      requests === 1
        ? "Queda pendiente: la tiene que aprobar un Chef de todo el grupo, distinto de vos."
        : "Quedan pendientes: las tiene que aprobar un Chef de todo el grupo, distinto de vos.",
  };
}

// Proponer un precio (ADR-0029). La base controla prices.propose en el lugar elegido, calcula la
// variación y crea la solicitud: la aprueba el Controller y, si la variación supera el % del grupo,
// también Dirección General.
const PLACE =
  /^(group|brand|restaurant):([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})$/;

// Cómo quedaría el precio antes de proponerlo (ADR-0067): la base hace la misma cuenta y los mismos controles que al
// proponer, sin guardar nada. Los mensajes de sus controles ya vienen en español.
const previewSchema = z.object({
  net_unit_cost: z.number(),
  gross_unit_cost: z.number(),
  base_unit: z.string(),
  variation: z.number().nullable(),
  variation_today: z.number().nullable(),
  variation_lookback: z.number().nullable(),
  lookback_days: z.number(),
  first: z.boolean(),
  direction: z.boolean(),
});

// Lo que devuelve costing.preview_price_impact (M2).
const impactSchema = z.object({
  recipes: z.number(),
  restaurants: z.number(),
  incomplete: z.number(),
  top_recipe: z.string().nullable(),
  top_restaurant: z.string().nullable(),
  top_difference: z.number().nullable(),
  top_difference_pct: z.number().nullable(),
});

export async function previewPriceAction(
  values: Record<string, string>,
): Promise<{ preview?: PricePreview; message?: string }> {
  // Los mismos campos que al proponer; el motivo todavía puede faltar. La pantalla ya los controló.
  const fields = schemas.priceProposal.safeParse({ ...values, reason: "Vista previa" });
  if (!fields.success) return { message: "Revisá los datos." };
  const v = fields.data;
  const product = uuid.safeParse(v.product_id);
  const place = PLACE.exec(v.place);
  const supplier = v.supplier_id ? uuid.safeParse(v.supplier_id) : null;
  if (!product.success || !place || (supplier && !supplier.success))
    return { message: "Revisá los datos." };
  const [, scope, placeId] = place;
  const invoice = v.document_type === "invoice";
  const supabase = await createClient();
  const { data, error } = await supabase.schema("costing").rpc("preview_price", {
    p_purchase_product_id: product.data,
    p_scope_type: scope as string,
    // La función acepta lugares vacíos (según el alcance); el tipo generado no lo refleja.
    p_brand_id: (scope === "brand" ? placeId : null) as string,
    p_restaurant_id: (scope === "restaurant" ? placeId : null) as string,
    p_valid_from: v.valid_from,
    p_package_price: parseMoney(v.package_price) ?? 0,
    p_document_type: v.document_type,
    p_vat_rate: (invoice ? Number(v.vat_rate) : null) as number,
    p_price_includes_vat: invoice ? isChecked(v.price_includes_vat) : true,
    p_discount_amount: parseMoney(v.discount_amount || "0") ?? 0,
    p_supplier_id: (supplier?.data ?? null) as string,
    p_source: v.source,
  });
  if (error) return { message: toActionState(null, error).message };
  const row = previewSchema.safeParse(data);
  if (!row.success) return { message: "No pudimos calcular cómo queda." };
  const r = row.data;
  // M2: cuántas recetas cambian si se aprueba. Si falla, la vista previa de importes sale igual.
  const { data: impactData, error: impactError } = await supabase
    .schema("costing")
    .rpc("preview_price_impact", {
      p_purchase_product_id: product.data,
      p_scope_type: scope as string,
      p_brand_id: (scope === "brand" ? placeId : null) as string,
      p_restaurant_id: (scope === "restaurant" ? placeId : null) as string,
      p_document_type: v.document_type,
      p_net_unit_cost: r.net_unit_cost,
      p_gross_unit_cost: r.gross_unit_cost,
      p_valid_from: v.valid_from,
    });
  const impact = impactError ? null : impactSchema.safeParse(impactData);
  return {
    preview: {
      impact:
        impact?.success === true
          ? {
              recipes: impact.data.recipes,
              restaurants: impact.data.restaurants,
              incomplete: impact.data.incomplete,
              topRecipe: impact.data.top_recipe,
              topRestaurant: impact.data.top_restaurant,
              topDifference: impact.data.top_difference,
              topDifferencePct: impact.data.top_difference_pct,
            }
          : null,
      netUnitCost: r.net_unit_cost,
      grossUnitCost: r.gross_unit_cost,
      baseUnit: r.base_unit,
      variation: r.variation,
      variationToday: r.variation_today,
      variationLookback: r.variation_lookback,
      lookbackDays: r.lookback_days,
      first: r.first,
      direction: r.direction,
    },
  };
}

export async function proposePriceAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  const fields = schemas.priceProposal.safeParse(formValues(formData));
  if (!fields.success) return invalid(fields.error);
  const id = ingredientId(formData);
  const product = uuid.safeParse(fields.data.product_id);
  const place = PLACE.exec(fields.data.place);
  const supplier = fields.data.supplier_id ? uuid.safeParse(fields.data.supplier_id) : null;
  if (!id.success) return { status: "bad", message: "Falta la materia prima." };
  if (!product.success) return { status: "bad", fieldErrors: { product_id: "Elegí el producto." } };
  if (!place) return { status: "bad", fieldErrors: { place: "Elegí para quién vale." } };
  if (supplier && !supplier.success)
    return { status: "bad", fieldErrors: { supplier_id: "Elegí el proveedor." } };
  const [, scope, placeId] = place;
  const invoice = fields.data.document_type === "invoice";
  const supabase = await createClient();
  const { error } = await supabase.schema("costing").rpc("propose_price", {
    p_purchase_product_id: product.data,
    p_scope_type: scope as string,
    // La función acepta lugares vacíos (según el alcance); el tipo generado no lo refleja.
    p_brand_id: (scope === "brand" ? placeId : null) as string,
    p_restaurant_id: (scope === "restaurant" ? placeId : null) as string,
    p_valid_from: fields.data.valid_from,
    p_package_price: parseMoney(fields.data.package_price) ?? 0,
    p_document_type: fields.data.document_type,
    p_vat_rate: (invoice ? Number(fields.data.vat_rate) : null) as number,
    p_price_includes_vat: invoice ? isChecked(fields.data.price_includes_vat) : true,
    p_discount_amount: parseMoney(fields.data.discount_amount || "0") ?? 0,
    p_supplier_id: (supplier?.data ?? null) as string,
    p_source: fields.data.source,
    p_notes: fields.data.notes ?? "",
    p_reason: fields.data.reason,
  });
  revalidatePath(`/materias-primas/${id.data}`);
  return error
    ? toActionState(null, error)
    : {
        status: "info",
        message:
          "Precio propuesto. Queda pendiente: lo aprueba el Controller y, si cambia mucho, también Dirección General.",
      };
}

// Vista previa del código de una materia prima nueva (ADR-0041), sin entregar el número. Sin permiso, null.
export async function previewIngredientCodeAction(categoryId: string): Promise<string | null> {
  const category = uuid.safeParse(categoryId);
  if (!category.success) return null;
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("catalog")
    .rpc("preview_ingredient_code", { p_category_id: category.data });
  return error ? null : (data ?? null);
}

// Ficha única (ADR-0043): todo lo que se editó en la ficha, en un solo guardado con un motivo. La base
// (catalog.save_ingredient_sheet) llama a las funciones de siempre en una transacción: si algo falla, no guarda nada.
export async function saveIngredientSheetAction(
  payload: z.input<typeof ingredientSheetSchema>,
): Promise<ActionState> {
  const parsed = ingredientSheetSchema.safeParse(payload);
  if (!parsed.success)
    return { status: "bad", message: parsed.error.issues[0]?.message ?? "Revisá los datos." };
  const p = parsed.data;
  const client = await createClient();
  const { data, error } = await client.schema("catalog").rpc("save_ingredient_sheet", {
    p_id: p.ingredientId,
    p_expected_stamp: p.expectedStamp,
    // Los bloques que no cambiaron van vacíos: la base no los toca.
    p_data: p.data as unknown as string,
    p_aliases: p.aliases as unknown as string[],
    p_conversions: (p.conversions
      ? p.conversions.map((c) =>
          c.removed
            ? { kind: c.kind, factor: null }
            : {
                kind: c.kind,
                // parseAmount entiende «0,92» y «1.500»; el esquema ya controló que sea un número.
                factor: String(parseAmount(c.factor)),
                source: c.source,
                measured_on: c.measured_on,
                measured_by: c.measured_by,
              },
        )
      : null) as unknown as string,
    p_allergens: p.allergens as unknown as string,
    p_requires_thawing: p.requiresThawing as unknown as boolean,
    p_reason: p.reason,
  });
  revalidatePath(`/materias-primas/${p.ingredientId}`);
  revalidatePath("/materias-primas");
  const result = data as { result?: string; message?: string; thawing?: string } | null;
  if (error || result?.result !== "applied") return toActionState(result, error);
  // Dejar de comprarla congelada baja el costo: lo aprueba un Chef de todo el grupo (ADR-0040).
  if (result.thawing === "pending_approval")
    return {
      status: "info",
      message:
        "Cambios guardados. Queda pendiente: dejar de comprarla congelada lo tiene que aprobar un Chef de todo el grupo.",
    };
  if (result.thawing === "applied")
    return {
      status: "ok",
      message: "Guardado: se compra congelada. Los costos se actualizan en un minuto.",
    };
  return { status: "ok", message: "Cambios guardados." };
}

// Foto del producto (ADR-0066). Llega achicada desde el navegador; acá se controla de nuevo, se sube al bucket con la
// sesión de la persona (Storage aplica los permisos) y se registra en la base. El nombre del archivo lo arma el
// servidor, nunca la pantalla.
export async function setIngredientPhotoAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  const fields = schemas.photoReason.safeParse(formValues(formData));
  if (!fields.success) return invalid(fields.error);
  const id = ingredientId(formData);
  if (!id.success) return { status: "bad", message: "Falta la materia prima." };
  const photo = await checkPhoto(formData.get("photo"));
  if ("error" in photo) return { status: "bad", fieldErrors: { photo: photo.error } };
  const supabase = await createClient();
  const { data: row, error: readError } = await supabase
    .schema("catalog")
    .from("ingredients")
    .select("id, group_id")
    .eq("id", id.data)
    .maybeSingle();
  if (readError || !row) return { status: "bad", message: "No encontramos la materia prima." };
  const path = `${row.group_id}/ingredients/${row.id}/${randomUUID()}.${PHOTO_EXTENSIONS[photo.type]}`;
  const { error: uploadError } = await supabase.storage
    .from("recipe-media")
    .upload(path, photo.file, { contentType: photo.type, upsert: false });
  // Si Storage la rechazó, se llama igual: sin permiso, la base registra el rechazo; con permiso, dice que no se subió.
  const { data, error } = await supabase.schema("catalog").rpc("set_ingredient_photo", {
    p_ingredient_id: row.id,
    p_storage_path: path,
    p_reason: fields.data.reason,
  });
  revalidatePath(`/materias-primas/${row.id}`);
  revalidatePath("/materias-primas");
  if (uploadError && !error && toActionState(data, error).status === "ok")
    return { status: "bad", message: "No pudimos subir la foto: probá de nuevo." };
  return toActionState(data, error);
}

export async function removeIngredientPhotoAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  const fields = schemas.photoReason.safeParse(formValues(formData));
  if (!fields.success) return invalid(fields.error);
  const id = ingredientId(formData);
  if (!id.success) return { status: "bad", message: "Falta la materia prima." };
  const supabase = await createClient();
  const { data, error } = await supabase.schema("catalog").rpc("remove_ingredient_photo", {
    p_ingredient_id: id.data,
    p_reason: fields.data.reason,
  });
  revalidatePath(`/materias-primas/${id.data}`);
  revalidatePath("/materias-primas");
  return toActionState(data, error);
}
