"use server";

import { revalidatePath } from "next/cache";
import { z } from "zod";

import { toActionState, type ActionState } from "@/lib/auth/results";
import { requireOperable } from "@/lib/auth/session";
import { fieldErrors, formValues, schemas } from "@/lib/forms/schemas";
import { supabaseEnv } from "@/lib/supabase/env";
import { createClient } from "@/lib/supabase/server";

// Correos de salida (P5 de Soy, ADR-0086). Cada acción llama a una función de org.* que controla el permiso
// (org.mail_accounts del grupo; el correo de un local, org.manage del local), pide el motivo y deja la auditoría.
// La contraseña viaja una sola vez, de este formulario a la base (que la guarda en Vault), y nunca vuelve.
const uuid = z.string().uuid();
const PATH = "/configuracion/correos";

function invalid(error: z.ZodError): ActionState {
  return { status: "bad", message: "Revisá los campos marcados.", fieldErrors: fieldErrors(error) };
}

export async function saveMailAccountAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  await requireOperable();
  const rawId = formData.get("mailAccountId");
  const editing = typeof rawId === "string" && rawId !== "";
  const id = editing ? uuid.safeParse(rawId) : null;
  if (id && !id.success) return { status: "bad", message: "Falta el correo." };
  const group = uuid.safeParse(formData.get("groupId"));
  if (!group.success) return { status: "bad", message: "Falta el grupo." };
  const fields = (editing ? schemas.mailAccountEdit : schemas.mailAccountNew).safeParse(
    formValues(formData),
  );
  if (!fields.success) return invalid(fields.error);
  const { password, reason, smtp_port, is_primary, ...rest } = fields.data;
  const client = await createClient();
  const { data, error } = await client.schema("org").rpc("save_mail_account", {
    // Sin id, la base crea uno nuevo (los tipos generados no saben que el parámetro acepta nulo).
    p_id: (id?.data ?? null) as string,
    p_group_id: group.data,
    p_data: { ...rest, smtp_port: Number(smtp_port), is_primary: is_primary === "true" },
    p_password: password,
    p_reason: reason,
  });
  const state = toActionState(data, error);
  if (state.status === "ok") {
    revalidatePath(PATH);
    return {
      status: "ok",
      message: editing ? "Correo guardado." : "Correo cargado. Probá la conexión.",
    };
  }
  return state;
}

export async function archiveMailAccountAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  await requireOperable();
  const id = uuid.safeParse(formData.get("mailAccountId"));
  if (!id.success) return { status: "bad", message: "Falta el correo." };
  const fields = schemas.mailAccountArchive.safeParse(formValues(formData));
  if (!fields.success) return invalid(fields.error);
  const client = await createClient();
  const { data, error } = await client
    .schema("org")
    .rpc("archive_mail_account", { p_id: id.data, p_reason: fields.data.reason });
  const state = toActionState(data, error);
  if (state.status === "ok") revalidatePath(PATH);
  return state;
}

// «Probar conexión»: la función mail-check, con la sesión de la persona (la base decide si puede).
const checkResponse = z.object({
  status: z.enum(["connected", "failing"]).optional(),
  detail: z.string().nullable().optional(),
  message: z.string().optional(),
});

export async function checkMailAccountAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  await requireOperable();
  const id = uuid.safeParse(formData.get("mailAccountId"));
  if (!id.success) return { status: "bad", message: "Falta el correo." };
  const supabase = await createClient();
  const { data: auth } = await supabase.auth.getSession();
  const token = auth.session?.access_token;
  if (!token) return { status: "bad", message: "Tu sesión venció. Volvé a ingresar." };
  const { url, key } = supabaseEnv();
  const res = await fetch(`${url}/functions/v1/mail-check`, {
    method: "POST",
    headers: { apikey: key, authorization: `Bearer ${token}`, "content-type": "application/json" },
    body: JSON.stringify({ mail_account_id: id.data }),
    cache: "no-store",
  }).catch(() => null);
  if (!res) return { status: "bad", message: "No pudimos conectarnos. Probá de nuevo." };
  const body = checkResponse.safeParse(await res.json().catch(() => ({})));
  revalidatePath(PATH);
  if (!res.ok || !body.success)
    return {
      status: "bad",
      message: (body.success && body.data.message) || "No pudimos probar el correo.",
    };
  return body.data.status === "connected"
    ? { status: "ok", message: "Conectado: el correo acepta la contraseña." }
    : { status: "bad", message: `No conecta: ${body.data.detail ?? "sin detalle"}` };
}

// El correo de un local (lo elige quien edita el local; vacío, el principal del grupo).
export async function setRestaurantMailAccountAction(
  _prev: ActionState,
  formData: FormData,
): Promise<ActionState> {
  await requireOperable();
  const place = uuid.safeParse(formData.get("placeId"));
  if (!place.success) return { status: "bad", message: "Falta el local." };
  const raw = formData.get("mail_account_id");
  const account = raw === "" || raw === null ? null : uuid.safeParse(raw);
  if (account && !account.success) return { status: "bad", message: "Elegí el correo." };
  const fields = schemas.restaurantMailAccount.safeParse(formValues(formData));
  if (!fields.success) return invalid(fields.error);
  const client = await createClient();
  const { data, error } = await client.schema("org").rpc("set_restaurant_mail_account", {
    p_restaurant_id: place.data,
    // Vacío: el principal del grupo (los tipos generados no saben que acepta nulo).
    p_mail_account_id: (account?.data ?? null) as string,
    p_reason: fields.data.reason,
  });
  const state = toActionState(data, error);
  if (state.status === "ok") {
    revalidatePath(`/configuracion/locales/${place.data}`);
    revalidatePath(PATH);
    return { status: "ok", message: "Correo del local guardado." };
  }
  return state;
}
