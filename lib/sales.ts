// Las reglas de la pestaña Ventas (ADR-0077), sin React ni Supabase: se prueban con Vitest (tests/unit/sales.test.ts).
// La base dice el estado de cada local; acá se pasa a palabras, se arman los indicadores y lo que se guarda.
import { NIGHT_QUERIES_PER_STORE, nightMinutes } from "@/supabase/functions/sync-sales/source";

export { NIGHT_QUERIES_PER_STORE, nightMinutes };

export type StoreStatus = "no_store" | "inactive" | "never" | "ok" | "failing" | "stale";
export type BadgeTone = "ok" | "warn" | "bad" | "none";

// Cada estado con su palabra (nunca solo color) y su explicación corta.
export const STORE_STATUS: Record<StoreStatus, { label: string; tone: BadgeTone; hint: string }> = {
  no_store: {
    label: "Sin ID de tienda",
    tone: "none",
    hint: "No sincroniza hasta cargar el ID de tienda de TapTapChef.",
  },
  inactive: { label: "Pausado", tone: "none", hint: "Tiene ID de tienda, pero no se sincroniza." },
  never: { label: "Sin ventas todavía", tone: "warn", hint: "Todavía no llegó ninguna venta." },
  ok: { label: "Al día", tone: "ok", hint: "Las ventas llegan." },
  failing: {
    label: "Con errores",
    tone: "bad",
    hint: "La última consulta falló después del último éxito.",
  },
  stale: { label: "Vencido", tone: "bad", hint: "Pasó el plazo sin ventas sincronizadas." },
};

export const INTERVAL_OPTIONS = [
  { value: "10", label: "10 segundos" },
  { value: "60", label: "60 segundos" },
];
export const DAY_OPTIONS = [
  { value: "2", label: "Cada 2 h" },
  { value: "4", label: "Cada 4 h" },
  { value: "6", label: "Cada 6 h" },
  { value: "0", label: "Solo de noche" },
];

// Un ID de tienda válido (el mismo control que la base).
export const STORE_CODE = /^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$/;

export function storeCodeError(code: string): string | null {
  const v = code.trim();
  if (v === "") return null;
  return STORE_CODE.test(v) ? null : "Solo letras, números, guiones y puntos (hasta 64).";
}

// Horas para darlo por vencido: un entero de 6 a 168. undefined = no es válido.
export function parseStaleHours(raw: string): number | undefined {
  const v = raw.trim();
  if (!/^\d{1,3}$/.test(v)) return undefined;
  const n = Number(v);
  return n >= 6 && n <= 168 ? n : undefined;
}

// Minutos que lleva vaciar la cola al ritmo de la credencial.
export function queueMinutes(queued: number, intervalSeconds: number): number {
  return Math.ceil((queued * intervalSeconds) / 60);
}

type StoreLike = { status: StoreStatus; failed: number };

// Los indicadores de la pestaña: cuántos locales están al día y si alguno necesita atención.
export function syncSummary(stores: StoreLike[]) {
  const total = stores.length;
  const ok = stores.filter((s) => s.status === "ok").length;
  const bad = stores.filter((s) => s.status === "failing" || s.status === "stale").length;
  // Lo que todavía no manda ventas: sin ID, pausado o sin ninguna venta todavía.
  const pending = stores.filter(
    (s) => s.status === "never" || s.status === "no_store" || s.status === "inactive",
  ).length;
  const syncing = stores.filter((s) => s.status !== "no_store" && s.status !== "inactive").length;
  const failed = stores.reduce((a, s) => a + s.failed, 0);
  return { total, ok, bad, pending, syncing, failed };
}

// Fecha y hora de la Argentina, dd/mm/aaaa hh:mm.
export function dateTimeAr(value: string): string {
  return new Intl.DateTimeFormat("es-AR", {
    day: "2-digit",
    month: "2-digit",
    year: "numeric",
    hour: "2-digit",
    minute: "2-digit",
    hour12: false,
    timeZone: "America/Argentina/Buenos_Aires",
  }).format(new Date(value));
}

// Lo que se manda a la base: solo lo que cambió.
export type SyncDraft = {
  interval: string;
  day: string;
  staleHours: string;
  channels: Record<string, string>;
  stores: Record<string, { code: string; active: boolean }>;
};

export function syncChanges(saved: SyncDraft, draft: SyncDraft) {
  const errors: string[] = [];
  const settings: Record<string, number> = {};
  if (draft.interval !== saved.interval) settings.interval_seconds = Number(draft.interval);
  if (draft.day !== saved.day) settings.day_every_hours = Number(draft.day);
  if (draft.staleHours !== saved.staleHours) {
    const h = parseStaleHours(draft.staleHours);
    if (h === undefined) errors.push("Las horas para darlo por vencido van de 6 a 168.");
    else settings.stale_after_hours = h;
  }
  const channel_map = Object.keys(draft.channels)
    .filter((id) => draft.channels[id] !== saved.channels[id])
    .map((id) => ({ id, channel_id: draft.channels[id] || null }));
  const stores = Object.keys(draft.stores)
    .filter((id) => {
      const d = draft.stores[id]!;
      const s = saved.stores[id]!;
      return d.code.trim() !== s.code.trim() || d.active !== s.active;
    })
    .map((restaurant_id) => {
      const d = draft.stores[restaurant_id]!;
      const err = storeCodeError(d.code);
      if (err) errors.push(`ID de tienda: ${err}`);
      return { restaurant_id, store_code: d.code.trim(), is_active: d.active };
    });
  const count = Object.keys(settings).length + channel_map.length + stores.length;
  return {
    count,
    errors,
    changes: {
      ...(Object.keys(settings).length > 0 ? { settings } : {}),
      ...(channel_map.length > 0 ? { channel_map } : {}),
      ...(stores.length > 0 ? { stores } : {}),
    },
  };
}

// Si una fecha quedó más atrás que el plazo (para marcar la última sincronización como vencida).
export function olderThanHours(iso: string, hours: number, now: number = Date.now()): boolean {
  return now - new Date(iso).getTime() > hours * 3_600_000;
}

// Corto, para un indicador: «hoy 14:30», «ayer 22:10» o «01/12» (la fecha entera va al lado).
export function shortWhen(iso: string, now: number = Date.now()): string {
  const day = (t: number) =>
    new Intl.DateTimeFormat("en-CA", { timeZone: "America/Argentina/Buenos_Aires" }).format(t);
  const t = new Date(iso).getTime();
  const time = new Intl.DateTimeFormat("es-AR", {
    hour: "2-digit",
    minute: "2-digit",
    hour12: false,
    timeZone: "America/Argentina/Buenos_Aires",
  }).format(t);
  if (day(t) === day(now)) return `hoy ${time}`;
  if (day(t) === day(now - 86_400_000)) return `ayer ${time}`;
  const [, mm, dd] = day(t).split("-");
  return `${dd}/${mm}`;
}
