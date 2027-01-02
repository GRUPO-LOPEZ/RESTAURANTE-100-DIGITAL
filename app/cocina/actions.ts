"use server";

import { createHash, randomBytes } from "node:crypto";

import { cookies } from "next/headers";
import { redirect } from "next/navigation";
import { z } from "zod";

import { ACTIVITY_COOKIE, isIdle, parseActivity } from "@/lib/auth/idle";
import { toActionState, type ActionState } from "@/lib/auth/results";
import {
  recordSchemas,
  replySchema,
  viewSchemas,
  type RecordName,
  type Reply,
  type ViewName,
  type Views,
} from "@/lib/kitchen-tablet";
import { supabaseEnv } from "@/lib/supabase/env";
import { createClient } from "@/lib/supabase/server";

// La tablet de cocina (ADR-0101). Sin sesión de la app: la llave de la tablet y la de la persona viven en cookies
// que el navegador no puede leer, y todo lo decide la base a través de la función «kitchen».
const DEVICE_COOKIE = "lf_tablet";
const PERSON_COOKIE = "lf_cocinero";
const cookieBase = {
  httpOnly: true,
  sameSite: "strict" as const,
  secure: process.env.NODE_ENV === "production",
  path: "/cocina",
};

// Nulo: no hubo respuesta (sin conexión o servicio caído). No se guardó nada.
async function kitchen(body: Record<string, unknown>): Promise<unknown> {
  const device = (await cookies()).get(DEVICE_COOKIE)?.value;
  if (!device) return { result: "unknown_device" };
  const { url, key } = supabaseEnv();
  const res = await fetch(`${url}/functions/v1/kitchen`, {
    method: "POST",
    headers: { apikey: key, "content-type": "application/json" },
    body: JSON.stringify({ ...body, device_token: device }),
    cache: "no-store",
  }).catch(() => null);
  if (!res?.ok) return null;
  return res.json().catch(() => null);
}

const session = async () => (await cookies()).get(PERSON_COOKIE)?.value ?? "";
const parseReply = (data: unknown): Reply | null => replySchema.safeParse(data).data ?? null;

export async function peopleAction(): Promise<Reply | null> {
  return parseReply(await kitchen({ action: "people" }));
}

export async function enterAction(userId: string, pin: string): Promise<Reply | null> {
  const input = z
    .object({ userId: z.string().uuid(), pin: z.string().regex(/^\d{4}$/) })
    .safeParse({ userId, pin });
  if (!input.success) return { result: "wrong_pin" };
  const data = await kitchen({ action: "open", user_id: input.data.userId, pin: input.data.pin });
  const token = z.object({ session_token: z.string() }).safeParse(data);
  if (token.success) (await cookies()).set(PERSON_COOKIE, token.data.session_token, cookieBase);
  return parseReply(data);
}

export async function leaveAction(): Promise<void> {
  const token = await session();
  if (token) await kitchen({ action: "close", session_token: token });
  (await cookies()).delete({ name: PERSON_COOKIE, path: "/cocina" });
}

export async function loadAction<N extends ViewName>(
  view: N,
  args: { run_id?: string } = {},
): Promise<Views[N] | Reply | null> {
  const parsed = z.object({ run_id: z.string().uuid().optional() }).safeParse(args);
  if (!Object.hasOwn(viewSchemas, view) || !parsed.success) return null;
  const token = await session();
  if (!token) return { result: "expired" };
  const data = await kitchen({
    action: "view",
    name: view,
    session_token: token,
    args: parsed.data,
  });
  const ok = viewSchemas[view].safeParse(data);
  return ok.success ? (ok.data as Views[N]) : parseReply(data);
}

export async function recordAction(name: RecordName, args: unknown): Promise<Reply | null> {
  if (!Object.hasOwn(recordSchemas, name)) return null;
  const parsed = recordSchemas[name].safeParse(args);
  if (!parsed.success) return { result: "invalid", message: "Revisá los datos." };
  const token = await session();
  if (!token) return { result: "expired" };
  return parseReply(
    await kitchen({ action: "record", name, session_token: token, args: parsed.data }),
  );
}

// Registrar la tablet: lo hace una persona con su cuenta, y al terminar se cierra su sesión.
export async function registerAction(_prev: ActionState, formData: FormData): Promise<ActionState> {
  const parsed = z
    .object({
      place: z.string().regex(/^[0-9a-f-]{36}:[0-9a-f-]{36}$/, "Elegí local y partida."),
      name: z.string().trim().min(1, "Ponele un nombre a la tablet.").max(60),
    })
    .safeParse(Object.fromEntries(formData));
  if (!parsed.success)
    return { status: "bad", message: parsed.error.issues[0]?.message ?? "Revisá los datos." };
  const jar = await cookies();
  // Las acciones de servidor se pueden pedir desde /cocina, que es pública: el bloqueo por inactividad se controla acá.
  if (isIdle(parseActivity(jar.get(ACTIVITY_COOKIE)?.value), Date.now()))
    redirect("/bloqueada?volver=/cocina/registrar");
  const [restaurantId, stationId] = parsed.data.place.split(":");
  const token = randomBytes(32).toString("hex");
  const client = await createClient();
  const { data, error } = await client.schema("production").rpc("register_device", {
    p_restaurant_id: restaurantId!,
    p_station_id: stationId!,
    p_name: parsed.data.name,
    p_token_hash: createHash("sha256").update(token).digest("hex"),
  });
  const state = toActionState(data, error);
  if (state.status !== "ok") return state;
  jar.set(DEVICE_COOKIE, token, { ...cookieBase, maxAge: 60 * 60 * 24 * 400 });
  jar.delete({ name: PERSON_COOKIE, path: "/cocina" });
  await client.auth.signOut({ scope: "local" });
  redirect("/cocina");
}
