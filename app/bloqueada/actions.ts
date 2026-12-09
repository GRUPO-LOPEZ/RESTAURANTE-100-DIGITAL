"use server";

import { createClient as createPlainClient } from "@supabase/supabase-js";
import { cookies, headers } from "next/headers";
import { redirect } from "next/navigation";
import { z } from "zod";

import { type ActionState } from "@/lib/auth/results";
import { ACTIVITY_COOKIE, LOCK_COOKIE, safeReturn } from "@/lib/auth/idle";
import { getMySession } from "@/lib/auth/session";
import { fieldErrors, formValues, schemas } from "@/lib/forms/schemas";
import { supabaseEnv } from "@/lib/supabase/env";
import { REMEMBER_COOKIE, rememberFromCookie, sessionCookieOptions } from "@/lib/supabase/remember";

const sessionSchema = z.object({
  session: z.object({
    access_token: z.string(),
    refresh_token: z.string(),
  }),
});
const messageSchema = z.object({ message: z.string() });

// Desbloquear (ADR-0084): la contraseña se controla con la misma Edge Function del ingreso (auth-login), así los
// intentos fallidos cuentan para el bloqueo de la cuenta al quinto (ADR-0010). La sesión que esa prueba abre se cierra
// enseguida: la que sigue es la de antes, ya verificada con el código. Por eso no se vuelve a pedir.
export async function unlock(_prev: ActionState, formData: FormData): Promise<ActionState> {
  const parsed = schemas.unlock.safeParse(formValues(formData));
  if (!parsed.success)
    return {
      status: "bad",
      message: "Escribí tu contraseña.",
      fieldErrors: fieldErrors(parsed.error),
    };

  // La sesión de antes tiene que seguir viva (no desactivada ni cerrada desde Usuarios).
  const session = await getMySession();
  if (!session.signed_in || session.session_active === false || !session.email || !session.user_id)
    redirect("/ingresar");

  const { url, key } = supabaseEnv();
  const h = await headers();
  let res: Response;
  try {
    res = await fetch(`${url}/functions/v1/auth-login`, {
      method: "POST",
      headers: {
        apikey: key,
        "content-type": "application/json",
        "x-client-ip": h.get("x-forwarded-for")?.split(",")[0]?.trim() ?? "",
        "x-client-user-agent": (h.get("user-agent") ?? "").slice(0, 300),
      },
      body: JSON.stringify({ email: session.email, password: parsed.data.password }),
      cache: "no-store",
    });
  } catch {
    return { status: "bad", message: "No pudimos conectarnos. Probá de nuevo en un momento." };
  }
  const body: unknown = await res.json().catch(() => null);
  if (!res.ok) {
    const msg = messageSchema.safeParse(body);
    return {
      status: res.status === 423 ? "warn" : "bad",
      message: msg.success
        ? msg.data.message
        : "No pudimos controlar la contraseña. Probá de nuevo.",
    };
  }
  const ok = sessionSchema.safeParse(body);
  if (!ok.success)
    return { status: "bad", message: "No pudimos controlar la contraseña. Probá de nuevo." };

  // La sesión de prueba no se guarda en ningún lado y se cierra siempre, salga como salga. La identidad sale del
  // token (no del cuerpo): tiene que ser la misma cuenta que está bloqueada.
  const probe = createPlainClient(url, key, {
    auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
  });
  let sameUser = false;
  try {
    const set = await probe.auth.setSession({
      access_token: ok.data.session.access_token,
      refresh_token: ok.data.session.refresh_token,
    });
    sameUser = !set.error && set.data.user?.id === session.user_id;
  } finally {
    await probe.auth.signOut({ scope: "local" }).catch(() => undefined);
  }
  if (!sameUser)
    return { status: "bad", message: "No pudimos controlar la contraseña. Probá de nuevo." };

  const store = await cookies();
  const remember = rememberFromCookie(store.get(REMEMBER_COOKIE)?.value);
  store.delete(LOCK_COOKIE);
  store.set(
    ACTIVITY_COOKIE,
    String(Date.now()),
    sessionCookieOptions(
      {
        sameSite: "lax" as const,
        secure: process.env.NODE_ENV === "production",
        path: "/",
        maxAge: 60 * 60 * 24 * 400,
      },
      remember,
    ),
  );
  redirect(safeReturn(parsed.data.volver));
}
