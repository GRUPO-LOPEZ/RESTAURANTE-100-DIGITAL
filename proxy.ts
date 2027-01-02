import { createServerClient } from "@supabase/ssr";
import { NextResponse, type NextRequest } from "next/server";

import { ACTIVITY_COOKIE, LOCK_COOKIE, LOCK_PATH, isIdle, parseActivity } from "@/lib/auth/idle";
import { supabaseEnv } from "@/lib/supabase/env";
import { REMEMBER_COOKIE, rememberFromCookie, sessionCookieOptions } from "@/lib/supabase/remember";

// Proxy de Next 16 (antes "middleware"): renueva la sesión de Supabase en las cookies y manda
// a /ingresar a quien no tiene sesión. Es solo una comodidad: la seguridad real está en la base
// y cada acción de servidor vuelve a validar (docs de Next: no depender solo del proxy).
const PUBLIC_PATHS = ["/ingresar", "/sin-acceso"];

export async function proxy(request: NextRequest) {
  let response = NextResponse.next({ request });
  const { url, key } = supabaseEnv();
  const remember = rememberFromCookie(request.cookies.get(REMEMBER_COOKIE)?.value);

  const supabase = createServerClient(url, key, {
    cookies: {
      getAll() {
        return request.cookies.getAll();
      },
      setAll(cookiesToSet) {
        for (const { name, value } of cookiesToSet) request.cookies.set(name, value);
        response = NextResponse.next({ request });
        for (const { name, value, options } of cookiesToSet)
          response.cookies.set(name, value, sessionCookieOptions(options, remember));
      },
    },
  });

  const { data } = await supabase.auth.getClaims();
  const path = request.nextUrl.pathname;
  // La tablet de cocina (ADR-0101) entra sin cuenta. Solo «/cocina»: registrar una tablet sí pide sesión.
  const isPublic =
    path === "/cocina" || PUBLIC_PATHS.some((p) => path === p || path.startsWith(`${p}/`));

  if (!data?.claims && !isPublic) {
    const login = request.nextUrl.clone();
    login.pathname = "/ingresar";
    login.search = "";
    return NextResponse.redirect(login);
  }

  // Bloqueo a las 8 horas sin uso (ADR-0084): la sesión sigue, pero hasta poner la contraseña todo va a /bloqueada,
  // también las acciones de servidor (son pedidos a la misma ruta). Protege la computadora que quedó abierta; la base
  // sigue decidiendo cada permiso.
  // Bloqueada, una acción de servidor desde una ruta pública tampoco corre (se identifican por id, no por ruta).
  if (
    data?.claims &&
    isPublic &&
    request.headers.has("next-action") &&
    request.cookies.get(LOCK_COOKIE)?.value === "1" &&
    !path.startsWith("/ingresar")
  ) {
    return new NextResponse(null, { status: 403 });
  }
  if (data?.claims && !isPublic) {
    const cookieOptions = sessionCookieOptions(
      {
        sameSite: "lax" as const,
        secure: process.env.NODE_ENV === "production",
        path: "/",
        maxAge: 60 * 60 * 24 * 400,
      },
      remember,
    );
    const onLock = path === LOCK_PATH;
    const now = Date.now();
    const locked =
      request.cookies.get(LOCK_COOKIE)?.value === "1" ||
      isIdle(parseActivity(request.cookies.get(ACTIVITY_COOKIE)?.value), now);
    if (locked) {
      if (onLock) {
        response.cookies.set(LOCK_COOKIE, "1", { ...cookieOptions, httpOnly: true });
        return response;
      }
      const lock = request.nextUrl.clone();
      lock.pathname = LOCK_PATH;
      lock.search = request.method === "GET" ? `?volver=${encodeURIComponent(path)}` : "";
      const redirect = NextResponse.redirect(lock, 303);
      for (const c of response.cookies.getAll()) redirect.cookies.set(c);
      redirect.cookies.set(LOCK_COOKIE, "1", { ...cookieOptions, httpOnly: true });
      return redirect;
    }
    if (!onLock) response.cookies.set(ACTIVITY_COOKIE, String(now), cookieOptions);
  }
  return response;
}

export const config = {
  matcher: ["/((?!_next/static|_next/image|favicon.ico|.*\\.(?:svg|png|jpg|ico|webmanifest)$).*)"],
};
