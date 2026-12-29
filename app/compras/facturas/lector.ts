"use server";

import { z } from "zod";

import { supabaseEnv } from "@/lib/supabase/env";
import { createClient } from "@/lib/supabase/server";

// Leer una factura con IA (C1 de Soy, ADR-0087). La acción llama a la función de servidor leer-factura con la sesión de la
// persona: el permiso y el tope los decide la base. Devuelve una PROPUESTA para precargar el alta; no crea nada. La clave de
// la IA vive solo en la función, nunca acá ni en el navegador.

const uuid = z.string().uuid();

export type LecturaPropuesta = {
  tipo?: string;
  letra?: string;
  cuit?: string;
  razon_social?: string;
  punto_venta?: number;
  numero?: number;
  fecha?: string;
  cae?: string;
  total?: number;
  items?: unknown[];
  percepciones?: unknown[];
};
export type LecturaState =
  | { status: "idle" }
  | { status: "bad"; message: string }
  | {
      status: "ok";
      proposalId: string | null;
      propuesta: LecturaPropuesta;
      revisar: { campo: string; motivo: string }[];
    };

const respuesta = z.object({
  propuesta: z
    .object({
      tipo: z.string().optional(),
      letra: z.string().optional(),
      cuit: z.string().optional(),
      razon_social: z.string().optional(),
      punto_venta: z.number().optional(),
      numero: z.number().optional(),
      fecha: z.string().optional(),
      cae: z.string().optional(),
      total: z.number().optional(),
      items: z.array(z.unknown()).optional(),
      percepciones: z.array(z.unknown()).optional(),
    })
    .passthrough(),
  revisar: z.array(z.object({ campo: z.string(), motivo: z.string() })),
  propuesta_id: z.string().nullable().optional(),
});

export async function readInvoiceAction(formData: FormData): Promise<LecturaState> {
  const restaurant = uuid.safeParse(formData.get("restaurantId"));
  if (!restaurant.success) return { status: "bad", message: "Elegí el local arriba." };
  const file = formData.get("file");
  if (!(file instanceof File) || file.size === 0)
    return { status: "bad", message: "Subí primero la foto o el PDF." };

  const supabase = await createClient();
  const { data: auth } = await supabase.auth.getSession();
  const token = auth.session?.access_token;
  if (!token) return { status: "bad", message: "Tu sesión venció. Volvé a ingresar." };
  const { url, key } = supabaseEnv();

  const body = new FormData();
  body.set("local", restaurant.data);
  body.append("archivo", file);
  const res = await fetch(`${url}/functions/v1/leer-factura`, {
    method: "POST",
    headers: { apikey: key, authorization: `Bearer ${token}` },
    body,
    cache: "no-store",
    signal: AbortSignal.timeout(75_000),
  }).catch(() => null);
  if (!res)
    return {
      status: "bad",
      message: "El lector no contestó a tiempo o no hay conexión. Probá de nuevo o cargala a mano.",
    };
  const json: unknown = await res.json().catch(() => null);
  if (!res.ok) {
    const message =
      typeof (json as { error?: unknown } | null)?.error === "string"
        ? (json as { error: string }).error
        : `El lector no está disponible (código ${res.status}). Cargala a mano y avisale a quien administra el sistema.`;
    return { status: "bad", message };
  }
  const parsed = respuesta.safeParse(json);
  if (!parsed.success) return { status: "bad", message: "No pudimos leerla: cargala a mano." };
  return {
    status: "ok",
    proposalId: parsed.data.propuesta_id ?? null,
    propuesta: parsed.data.propuesta,
    revisar: parsed.data.revisar,
  };
}
