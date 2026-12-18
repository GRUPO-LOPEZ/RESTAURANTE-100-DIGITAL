import type { BadgeStatus } from "@/components/ui/badge";

// Salud del sistema (Prompt 5.2, ADR-0093): cómo vienen las tareas automáticas. El estado lo decide la base
// (ops.task_state, una sola regla); acá solo se dice en español y se ordena. Sin React ni Supabase: se prueba con Vitest.
export type HealthState = "ok" | "warn" | "bad" | "none";

export type HealthRow = {
  code: string;
  name: string;
  everySeconds: number;
  lastOkAt: string | null;
  lastFailedAt: string | null;
  lastMessage: string | null;
  backlogCount: number;
  backlogSince: string | null;
  state: HealthState;
  // false: un trabajo de pg_cron que nadie anotó (sin plazo, siempre «Sin datos»).
  registered: boolean;
};

// Siempre con una palabra: el color nunca es la única señal. «Sin datos» nunca es verde.
export const HEALTH_STATE: Record<
  HealthState,
  { label: string; status: BadgeStatus; rank: number }
> = {
  bad: { label: "Crítico", status: "bad", rank: 0 },
  warn: { label: "Atención", status: "warn", rank: 1 },
  none: { label: "Sin datos", status: "none", rank: 2 },
  ok: { label: "Al día", status: "ok", rank: 3 },
};

const EVERY: [number, string][] = [
  [60, "Cada minuto"],
  [300, "Cada 5 minutos"],
  [600, "Cada 10 minutos"],
  [3600, "Cada hora"],
  [86400, "Todos los días"],
  [604800, "Una vez por semana"],
  [2678400, "Una vez por mes"],
];

export function everyLabel(seconds: number): string {
  if (seconds <= 0) return "Sin plazo definido";
  const known = EVERY.find(([s]) => s === seconds);
  if (known) return known[1];
  const minutes = Math.round(seconds / 60);
  return minutes < 120 ? `Cada ${minutes} minutos` : `Cada ${Math.round(minutes / 60)} horas`;
}

// «hace 5 min», «hace 3 h», «hace 2 días». Una fecha en el futuro (reloj corrido) se dice «hace instantes».
export function agoLabel(from: string, now: Date): string {
  const minutes = Math.floor((now.getTime() - new Date(from).getTime()) / 60_000);
  if (minutes < 1) return "hace instantes";
  if (minutes < 60) return `hace ${minutes} min`;
  const hours = Math.floor(minutes / 60);
  if (hours < 48) return `hace ${hours} h`;
  return `hace ${Math.floor(hours / 24)} días`;
}

// Qué le pasa a la tarea, en una frase. Vacío si anda bien.
export function healthDetail(row: HealthRow, now: Date): string {
  if (!row.registered)
    return "Nadie anotó cada cuánto tiene que correr: se anota en el registro de tareas.";
  if (row.state === "none") return "Todavía no corrió.";
  if (row.state === "ok") return "";
  const failedLast =
    row.lastFailedAt !== null && (row.lastOkAt === null || row.lastFailedAt > row.lastOkAt);
  if (failedLast && row.lastFailedAt !== null)
    return `Falló ${agoLabel(row.lastFailedAt, now)}: ${row.lastMessage ?? "sin detalle"}.`;
  if (row.backlogCount > 0 && row.backlogSince !== null)
    return `${row.backlogCount === 1 ? "1 mail" : `${row.backlogCount} mails`} sin salir desde ${agoLabel(row.backlogSince, now)}.`;
  if (row.lastOkAt !== null) return `Anduvo bien por última vez ${agoLabel(row.lastOkAt, now)}.`;
  return "Se atrasó.";
}

// Lo crítico primero, después atención, sin datos y al día; dentro de cada grupo, por nombre.
export function sortHealth(rows: HealthRow[]): HealthRow[] {
  return [...rows].sort(
    (a, b) =>
      HEALTH_STATE[a.state].rank - HEALTH_STATE[b.state].rank || a.name.localeCompare(b.name, "es"),
  );
}

export type HealthMetric = {
  key: HealthState;
  label: string;
  value: number;
  total: number;
  status: "ok" | "warn" | "bad" | "none";
  statusLabel: string;
};

// Los 4 indicadores de arriba. Un cero real (ninguna crítica) es bueno y se dice; si no hay ninguna tarea anotada,
// el denominador es 0 y el indicador dice «Sin tareas» (Metric), nunca «Todas al día».
export function healthMetrics(rows: HealthRow[]): HealthMetric[] {
  const total = rows.length;
  const count = (s: HealthState) => rows.filter((r) => r.state === s).length;
  const ok = count("ok");
  const warn = count("warn");
  const bad = count("bad");
  const none = count("none");
  return [
    {
      key: "ok",
      label: "Al día",
      value: ok,
      total,
      status: ok > 0 ? "ok" : "none",
      statusLabel: ok === total && total > 0 ? "Todas al día" : ok > 0 ? "Al día" : "Ninguna",
    },
    {
      key: "warn",
      label: "Atención",
      value: warn,
      total,
      status: warn > 0 ? "warn" : total > 0 ? "ok" : "none",
      statusLabel: warn > 0 ? "Atención" : "Ninguna en atención",
    },
    {
      key: "bad",
      label: "Crítico",
      value: bad,
      total,
      status: bad > 0 ? "bad" : total > 0 ? "ok" : "none",
      statusLabel: bad > 0 ? "Crítico" : "Ninguna crítica",
    },
    {
      key: "none",
      label: "Sin datos",
      value: none,
      total,
      status: "none",
      statusLabel: none > 0 ? "Sin datos" : "Todas con datos",
    },
  ];
}
