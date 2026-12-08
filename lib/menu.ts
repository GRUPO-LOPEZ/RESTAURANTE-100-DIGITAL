// Reglas de pantalla de Precios y Carta (Fase 4, ADR-0075), sin acceso a la base: el estado de cada plato, los
// indicadores de la pestaña Platos y los nombres. Las cuentas son las del motor (la base) y su copia en
// lib/menu-math.ts. Se prueban con Vitest (tests/unit/menu.test.ts).
import type { BadgeStatus } from "@/components/ui/badge";
import { thresholdState } from "@/lib/metrics";

export type MenuItemStatus = "active" | "seasonal" | "trial" | "retired";
export type MenuTag =
  | "flagship"
  | "traffic_builder"
  | "margin_maker"
  | "complement"
  | "starter"
  | "seasonal"
  | "experimental"
  | "retire_candidate";

export const ITEM_STATUS_LABELS: Record<MenuItemStatus, string> = {
  active: "Activo",
  seasonal: "Estacional",
  trial: "En prueba",
  retired: "De baja",
};
export const ITEM_STATUS_BADGE: Record<MenuItemStatus, BadgeStatus> = {
  active: "ok",
  seasonal: "info",
  trial: "draft",
  retired: "none",
};

export const TAG_LABELS: Record<MenuTag, string> = {
  flagship: "Emblema",
  traffic_builder: "Tractor",
  margin_maker: "Contribución",
  complement: "Complementario",
  starter: "Entrada",
  seasonal: "Estacional",
  experimental: "Experimental",
  retire_candidate: "Candidato a retiro",
};
export const TAGS = Object.keys(TAG_LABELS) as MenuTag[];

// Dónde se cambian los parámetros de la carta: lo dice el tooltip de cada indicador (regla 2 de Soy, ADR-0082).
export const SETTINGS_WHERE = "Precios y Carta → Configuración";

// Lo que la pantalla necesita de una fila de menu.item_margins.
export type MarginRow = {
  list_value: number | null;
  cost_value: number | null;
  reliability: "verified" | "estimated" | "stale" | "incomplete" | null;
  net_margin: number | null;
  food_cost_rate: number | null;
  drift_rate: number | null;
  max_food_cost_rate: number | null;
  min_margin_amount: number | null;
  max_drift_rate: number | null;
  // «Atención desde» de cada límite (ADR-0083). Vacío: sin banda.
  warn_food_cost_rate?: number | null;
  warn_margin_amount?: number | null;
  warn_drift_rate?: number | null;
  pending_request: boolean;
  missing: string[];
};

export type RowState =
  | "pending"
  | "no_price"
  | "incomplete"
  | "out_of_policy"
  | "drift"
  | "near"
  | "stale"
  | "ok"
  | "no_data";

export const ROW_STATE: Record<RowState, { label: string; status: BadgeStatus }> = {
  pending: { label: "Pendiente de aprobación", status: "review" },
  no_price: { label: "Sin precio", status: "bad" },
  incomplete: { label: "Costo incompleto", status: "none" },
  out_of_policy: { label: "Fuera de política", status: "bad" },
  // Pasó la suba máxima del costo: fuera del parámetro, rojo (regla 2 de Soy, ADR-0082).
  drift: { label: "Perdió margen", status: "bad" },
  // Desde el «Atención desde» de algún límite, sin pasarlo: amarillo (ADR-0083).
  near: { label: "Cerca del límite", status: "warn" },
  stale: { label: "Costo desactualizado", status: "warn" },
  ok: { label: "Al día", status: "ok" },
  // Quien no ve márgenes: el plato tiene precio, y nada más que decir.
  no_data: { label: "Con precio", status: "info" },
};

// Fuera de política: food cost por encima del máximo o contribución por debajo de la mínima (solo si hay política).
// El semáforo lo decide thresholdState (lib/metrics.ts), la misma regla en todo el sistema.
export function outOfPolicy(r: MarginRow): boolean {
  return (
    thresholdState({ value: r.food_cost_rate, limit: r.max_food_cost_rate, direction: "max" })
      .status === "bad" ||
    thresholdState({ value: r.net_margin, limit: r.min_margin_amount, direction: "min" }).status ===
      "bad"
  );
}

// Perdió margen: el costo subió más que la suba máxima desde que se fijó el precio.
export function lostMargin(r: MarginRow): boolean {
  return (
    thresholdState({ value: r.drift_rate, limit: r.max_drift_rate, direction: "max" }).status ===
    "bad"
  );
}

// Cerca de la política: dentro de la banda amarilla del food cost o de la contribución (ADR-0083). La misma regla
// que menu.band_severity en las alarmas.
export function nearPolicy(r: MarginRow): boolean {
  return [
    thresholdState({
      value: r.food_cost_rate,
      limit: r.max_food_cost_rate,
      direction: "max",
      warnAt: r.warn_food_cost_rate,
    }),
    thresholdState({
      value: r.net_margin,
      limit: r.min_margin_amount,
      direction: "min",
      warnAt: r.warn_margin_amount,
    }),
  ].some((t) => t.status === "warn");
}

// Cerca de la suba máxima del costo (ADR-0083).
export function nearDrift(r: MarginRow): boolean {
  return (
    thresholdState({
      value: r.drift_rate,
      limit: r.max_drift_rate,
      direction: "max",
      warnAt: r.warn_drift_rate,
    }).status === "warn"
  );
}

// Cerca del límite: en la banda amarilla de algún límite, sin pasar ninguno.
export function nearLimit(r: MarginRow): boolean {
  return nearPolicy(r) || nearDrift(r);
}

// El estado de una fila, con palabra. El orden decide cuál se ve cuando pasan varias cosas.
export function rowState(r: MarginRow, canSeeMargins: boolean): RowState {
  if (r.pending_request) return "pending";
  if (r.list_value === null) return "no_price";
  if (!canSeeMargins) return "no_data";
  if (r.cost_value === null || r.reliability === "incomplete") return "incomplete";
  if (outOfPolicy(r)) return "out_of_policy";
  if (lostMargin(r)) return "drift";
  if (nearLimit(r)) return "near";
  if (r.reliability === "stale") return "stale";
  return "ok";
}

// Los 4 indicadores de Platos. Sin platos con datos no hay número (nunca 0 % ni «todos al día»).
export type PlatesMetrics = {
  // Food cost teórico: Σ costo / Σ neto de los platos con los dos datos (sin ventas: cada plato pesa igual).
  foodCost: number | null;
  foodCostBase: number;
  maxFoodCost: number | null;
  // El «Atención desde» del food cost, si todos los platos tienen el mismo (como maxFoodCost).
  warnFoodCost: number | null;
  outOfPolicy: number;
  // Los platos dentro de la política pero cerca del food cost máximo o de la contribución mínima (ADR-0083).
  nearPolicy: number;
  withPolicy: number;
  lostMargin: number;
  // Los que no perdieron margen pero están cerca de la suba máxima del costo.
  nearDrift: number;
  withDrift: number;
  missing: number;
  total: number;
};

export function platesMetrics(
  rows: (MarginRow & { net_value: number | null })[],
  canSeeMargins: boolean,
): PlatesMetrics {
  const priced = rows.filter(
    (r) =>
      r.cost_value !== null &&
      r.net_value !== null &&
      r.net_value > 0 &&
      r.reliability !== "incomplete",
  );
  const sumCost = priced.reduce((a, r) => a + (r.cost_value ?? 0), 0);
  const sumNet = priced.reduce((a, r) => a + (r.net_value ?? 0), 0);
  const maxes = new Set(
    rows.map((r) => r.max_food_cost_rate).filter((x): x is number => x !== null),
  );
  // Solo los platos con máximo: un rubro sin política no borra la banda del resto.
  const warns = new Set(
    rows.filter((r) => r.max_food_cost_rate !== null).map((r) => r.warn_food_cost_rate ?? null),
  );
  return {
    foodCost: canSeeMargins && sumNet > 0 ? sumCost / sumNet : null,
    foodCostBase: priced.length,
    maxFoodCost: maxes.size === 1 ? [...maxes][0]! : null,
    warnFoodCost: maxes.size === 1 && warns.size === 1 ? ([...warns][0] ?? null) : null,
    outOfPolicy: rows.filter((r) => outOfPolicy(r)).length,
    nearPolicy: rows.filter((r) => !outOfPolicy(r) && nearPolicy(r)).length,
    withPolicy: rows.filter((r) => r.max_food_cost_rate !== null || r.min_margin_amount !== null)
      .length,
    lostMargin: rows.filter((r) => lostMargin(r)).length,
    nearDrift: rows.filter((r) => !lostMargin(r) && nearDrift(r)).length,
    withDrift: rows.filter((r) => r.max_drift_rate !== null && r.drift_rate !== null).length,
    missing: rows.filter(
      (r) =>
        r.list_value === null ||
        (canSeeMargins && (r.cost_value === null || r.reliability === "incomplete")),
    ).length,
    total: rows.length,
  };
}

// Pesos sin decimales («$ 12.100») y porcentajes con un decimal («30,0 %»), como el boceto.
const pesos = new Intl.NumberFormat("es-AR", { maximumFractionDigits: 0 });
const pct = new Intl.NumberFormat("es-AR", { minimumFractionDigits: 1, maximumFractionDigits: 1 });
export const money = (v: number | null | undefined) =>
  v === null || v === undefined ? "—" : `$ ${pesos.format(Math.round(v))}`;
export const percent = (v: number | null | undefined) =>
  v === null || v === undefined ? "—" : `${pct.format(v * 100)} %`;
export const signedPercent = (v: number | null | undefined) =>
  v === null || v === undefined ? "—" : `${v > 0 ? "+" : ""}${pct.format(v * 100)} %`;

// Un precio tipeado en la celda: «12.100», «12100», «$ 12.100,50». Null si no es un número positivo.
export function parseListValue(raw: string): number | null {
  const clean = raw.replace(/\$/g, "").replace(/\s/g, "").replace(/\./g, "").replace(",", ".");
  if (!/^\d+(\.\d{1,2})?$/.test(clean)) return null;
  const n = Number(clean);
  return n > 0 ? n : null;
}

// ---------------------------------------------------------------------------
// Alarmas (Prompt 3, ADR-0076)
// ---------------------------------------------------------------------------
export const ALERT_KINDS = [
  "mapping_missing",
  "no_recipe",
  "no_price",
  "cost_drift",
  "food_cost_high",
  "margin_below_floor",
  "channel_unprofitable",
  "price_inconsistent",
  "discount_leak",
  "popularity_drop",
  "puzzle_low_exposure",
  "quadrant_change",
  "cover_margin_low",
  "theoretical_vs_actual",
  "stale_data",
  "pos_name_changed",
] as const;
export type AlertKind = (typeof ALERT_KINDS)[number];
export type AlertSeverity = "red" | "yellow" | "info";
export type AlertStatus = "open" | "seen" | "assigned" | "snoozed" | "resolved";

// La severidad, con palabra (nunca solo color).
export const SEVERITY: Record<AlertSeverity, { label: string; status: BadgeStatus }> = {
  red: { label: "Crítico", status: "bad" },
  yellow: { label: "Atención", status: "warn" },
  info: { label: "Información", status: "info" },
};
export const ALERT_STATUS_LABELS: Record<AlertStatus, string> = {
  open: "Abierta",
  seen: "Vista",
  assigned: "Asignada",
  snoozed: "Pospuesta",
  resolved: "Resuelta",
};

// Las pestañas de estado de la bandeja: abiertas (abiertas y vistas), asignadas, pospuestas y resueltas.
export const ALERT_TABS = [
  { value: "", label: "Abiertas", statuses: ["open", "seen"] },
  { value: "asignadas", label: "Asignadas", statuses: ["assigned"] },
  { value: "pospuestas", label: "Pospuestas", statuses: ["snoozed"] },
  { value: "resueltas", label: "Resueltas", statuses: ["resolved"] },
] as const satisfies readonly { value: string; label: string; statuses: readonly AlertStatus[] }[];
export type AlertTab = (typeof ALERT_TABS)[number];
export function alertTab(raw: string | undefined): AlertTab {
  return ALERT_TABS.find((t) => t.value === (raw ?? "")) ?? ALERT_TABS[0];
}
export function inTab(status: AlertStatus, tab: AlertTab): boolean {
  return (tab.statuses as readonly AlertStatus[]).includes(status);
}

// «$ 820 menos por plato» (decisión 1 de Joaco: sin ventas, la plata es por plato vendido).
export function perPlate(v: number | null): string {
  return v === null || v <= 0 ? "—" : `${money(v)} por plato`;
}

// Las alarmas por tipo, para el panel de la izquierda (con su nombre y cantidad), en el orden en que aparecen.
export function countByKind<T extends { kind: AlertKind; kind_label: string }>(
  rows: T[],
): { id: AlertKind; name: string; count: number }[] {
  const out = new Map<AlertKind, { id: AlertKind; name: string; count: number }>();
  for (const r of rows) {
    const g = out.get(r.kind) ?? { id: r.kind, name: r.kind_label, count: 0 };
    g.count += 1;
    out.set(r.kind, g);
  }
  return [...out.values()].sort((a, b) => ALERT_KINDS.indexOf(a.id) - ALERT_KINDS.indexOf(b.id));
}

// «1 alarma» / «3 alarmas».
export const alertsLabel = (n: number) => (n === 1 ? "1 alarma" : `${n} alarmas`);

// «1 precio cambiado» / «3 precios cambiados».
export const changedPricesLabel = (n: number) =>
  n === 0 ? "Sin cambios" : n === 1 ? "1 precio cambiado" : `${n} precios cambiados`;
