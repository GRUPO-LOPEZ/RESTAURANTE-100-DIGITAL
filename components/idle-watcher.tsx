"use client";

import { useRouter } from "next/navigation";
import { useEffect } from "react";

import { ACTIVITY_COOKIE, IDLE_MS, LOCK_PATH, isIdle, parseActivity } from "@/lib/auth/idle";

const EVENTS = ["keydown", "pointerdown", "pointermove", "wheel", "touchstart", "scroll"] as const;
const WRITE_EVERY_MS = 60_000;

function readActivity(): number | null {
  const match = document.cookie.match(new RegExp(`(?:^|; )${ACTIVITY_COOKIE}=([^;]*)`));
  return parseActivity(match?.[1]);
}

function writeActivity(now: number) {
  // Dura lo mismo que la marca del servidor; sin «Recordar sesión», la sesión de Supabase igual se borra al cerrar.
  const secure = location.protocol === "https:" ? "; secure" : "";
  document.cookie = `${ACTIVITY_COOKIE}=${now}; path=/; max-age=${60 * 60 * 24 * 400}; samesite=lax${secure}`;
}

// Bloqueo a las 8 horas sin uso (ADR-0084): mientras la persona usa la pantalla (aunque no viaje nada, por ejemplo
// escribiendo en una ficha) renueva la marca, como mucho una vez por minuto. Si pasan 8 horas, va a la pantalla
// bloqueada aunque la pestaña esté quieta. Varias pestañas comparten la misma marca.
export function IdleWatcher() {
  const router = useRouter();
  useEffect(() => {
    let lastWrite = 0;
    const onActivity = () => {
      const now = Date.now();
      if (now - lastWrite < WRITE_EVERY_MS) return;
      // Si ya pasaron las 8 horas, no se renueva: la próxima revisión bloquea.
      if (isIdle(readActivity(), now)) return;
      lastWrite = now;
      writeActivity(now);
    };
    const check = () => {
      if (isIdle(readActivity(), Date.now())) {
        const back = encodeURIComponent(location.pathname);
        router.replace(`${LOCK_PATH}?volver=${back}`);
      }
    };
    for (const e of EVENTS) window.addEventListener(e, onActivity, { passive: true });
    document.addEventListener("visibilitychange", check);
    const timer = window.setInterval(check, Math.min(WRITE_EVERY_MS, IDLE_MS));
    return () => {
      for (const e of EVENTS) window.removeEventListener(e, onActivity);
      document.removeEventListener("visibilitychange", check);
      window.clearInterval(timer);
    };
  }, [router]);
  return null;
}
