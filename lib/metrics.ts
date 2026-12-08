// Métricas confiables (ADR-0036): un indicador nunca muestra un estado positivo cuando no hay datos.
// Decide qué texto y qué estado lleva un número. Sin acceso a la base: se prueba con Vitest.

export type MetricStatus = "ok" | "warn" | "bad" | "info" | "none";

export type MetricInput = {
  // El valor a mostrar, ya formateado o como número. null = no se calculó o falta el dato.
  value: number | string | null;
  // El denominador, si el indicador es "N de total". 0 = no hay sobre qué medir.
  total?: number | null;
  // Qué se dice cuando el denominador es 0: "Sin recetas con costo calculado".
  emptyLabel: string;
  // Por qué falta el dato, si falta.
  missingReason?: string;
  // Si el dato está vencido, y desde cuándo vale (para mostrar su fecha).
  stale?: boolean;
  asOf?: string | null;
  // El estado según la regla del indicador, cuando el dato está completo y vigente.
  status: MetricStatus;
  statusLabel: string;
};

export type MetricView = {
  value: string;
  status: MetricStatus;
  statusLabel: string;
  detail: string | null;
};

const number = new Intl.NumberFormat("es-AR");

// Lo que falta de un total (decisión de Soy, 2026-11-13): una sola regla para todo el sistema (Inicio, Calidad,
// accesos y celular). Sin total no hay datos; sin faltas, completo; si falta más de la mitad, crítico; si no, atención.
export type MissingState = { status: "ok" | "warn" | "bad" | "none"; label: string };

export function missingState(missing: number, total: number): MissingState {
  if (total <= 0) return { status: "none", label: "Sin datos" };
  if (missing <= 0) return { status: "ok", label: "Completo" };
  const label = missing === 1 ? "Falta 1" : `Faltan ${number.format(missing)}`;
  return { status: missing * 2 > total ? "bad" : "warn", label };
}

// El semáforo de un valor contra su parámetro (regla 2 de Soy, ADR-0082 y ADR-0083): una sola regla para todo el
// sistema, la misma que menu.band_severity en la base. Sin parámetro, gris «Sin política» (nunca verde). Fuera del
// parámetro, rojo, siempre. Desde el «Atención desde» que se carga con el parámetro, amarillo. Si no, verde. Igual al
// límite está dentro; un «Atención desde» del lado equivocado del límite no cuenta.
// «max»: el valor no puede pasar el límite (food cost, suba del costo). «min»: no puede quedar debajo (contribución).
export type ThresholdInput = {
  value: number | null;
  limit: number | null;
  direction: "max" | "min";
  // «Atención desde» (ADR-0083), en la misma unidad que el límite: con máximo 32 %, 30 % = amarillo desde 30 %.
  // Sin banda, no hay amarillo.
  warnAt?: number | null;
};

export type ThresholdState = {
  status: "ok" | "warn" | "bad" | "none";
  label: "Al día" | "Atención" | "Crítico" | "Sin política" | "Sin datos";
};

export function thresholdState({
  value,
  limit,
  direction,
  warnAt,
}: ThresholdInput): ThresholdState {
  if (limit === null) return { status: "none", label: "Sin política" };
  if (value === null) return { status: "none", label: "Sin datos" };
  const out = direction === "max" ? value > limit : value < limit;
  if (out) return { status: "bad", label: "Crítico" };
  if (warnAt !== null && warnAt !== undefined) {
    const near =
      direction === "max" ? warnAt < limit && value >= warnAt : warnAt > limit && value <= warnAt;
    if (near) return { status: "warn", label: "Atención" };
  }
  return { status: "ok", label: "Al día" };
}

export function metricView(m: MetricInput): MetricView {
  // Sin denominador no hay porcentaje ni "todo al día": no hay datos.
  if (m.total === 0) {
    return { value: "—", status: "none", statusLabel: "Sin datos", detail: m.emptyLabel };
  }
  if (m.value === null || m.value === "") {
    return {
      value: "—",
      status: "none",
      statusLabel: "Sin datos",
      detail: m.missingReason ?? "Falta el dato.",
    };
  }
  const value = typeof m.value === "number" ? number.format(m.value) : m.value;
  if (m.stale) {
    const detail = m.asOf ? `Dato del ${m.asOf}` : "Dato vencido";
    // Lo más grave primero (decisión de Joaco, 2026-11-09): un dato vencido que además es crítico dice «Crítico».
    if (m.status === "bad") return { value, status: "bad", statusLabel: "Crítico", detail };
    return { value, status: "warn", statusLabel: "Desactualizado", detail };
  }
  return { value, status: m.status, statusLabel: m.statusLabel, detail: null };
}
