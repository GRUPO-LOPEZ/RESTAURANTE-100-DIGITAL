// Bloqueo por falta de uso (ADR-0084, revisión de staging de Soy, A5; decisión de Joaco del 2026-12-09): a las 8 horas
// sin uso la pantalla se bloquea y se desbloquea solo con la contraseña, sin volver a pedir el código. La sesión de
// Supabase sigue viva. Una sola regla para el proxy y el navegador. Sin React ni Next, para probarla con Vitest.
export const IDLE_MINUTES = 8 * 60;
export const IDLE_MS = IDLE_MINUTES * 60_000;

// La hora del último uso (milisegundos). No es secreta ni httpOnly: el navegador la renueva mientras se escribe en
// una pantalla aunque no viaje nada al servidor.
export const ACTIVITY_COOKIE = "lf-actividad";
// Puesta por el servidor al bloquear (httpOnly): hasta que se ponga la contraseña, todo va a /bloqueada.
export const LOCK_COOKIE = "lf-bloqueo";
export const LOCK_PATH = "/bloqueada";

/** La hora guardada, o null si falta o no vale (una cookie rota no bloquea: empieza a contar de nuevo). */
export function parseActivity(value: string | undefined): number | null {
  if (!value || !/^\d{1,15}$/.test(value)) return null;
  return Number(value);
}

/** Pasaron 8 horas o más sin uso. Sin hora guardada, no: la sesión empieza a contar ahora. */
export function isIdle(lastSeen: number | null, now: number): boolean {
  return lastSeen !== null && now - lastSeen >= IDLE_MS;
}

/** A dónde volver después de desbloquear: solo una ruta interna de la app. */
export function safeReturn(value: unknown): string {
  const next = typeof value === "string" ? value : "";
  return /^\/[A-Za-z0-9/_-]*$/.test(next) && !next.startsWith("//") && !next.startsWith(LOCK_PATH)
    ? next
    : "/";
}
