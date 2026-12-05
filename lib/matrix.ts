// Reglas de pantalla de la matriz de ingeniería de menú (Prompt 6, ADR-0080), sin acceso a la base: los nombres de los
// cuadrantes y de los estados, el armado de los puntos del gráfico y los indicadores con ventas. Las cuentas son las
// de la base (menu.compute_matrix): acá solo se muestran. Se prueban con Vitest (tests/unit/matrix.test.ts).
import type { BadgeStatus } from "@/components/ui/badge";

export type Quadrant = "star" | "plowhorse" | "puzzle" | "dog";
export type MatrixStatus =
  | "classified"
  | "grace"
  | "low_availability"
  | "no_cost"
  | "no_margin"
  | "insufficient"
  | "blocked";
export type CategoryStatus = "ok" | "insufficient" | "blocked";
export type Pavesic = "prime" | "standard" | "sleeper" | "problem";

// El nombre va siempre al lado del color (el color nunca es la única señal).
export const QUADRANTS: Record<Quadrant, { label: string; plural: string; status: BadgeStatus }> = {
  star: { label: "Estrella", plural: "Estrellas", status: "ok" },
  plowhorse: { label: "Caballo de batalla", plural: "Caballos de batalla", status: "info" },
  puzzle: { label: "Enigma", plural: "Enigmas", status: "review" },
  dog: { label: "Perro", plural: "Perros", status: "warn" },
};
export const QUADRANT_ORDER: Quadrant[] = ["star", "plowhorse", "puzzle", "dog"];

export function quadrantLabel(q: Quadrant, strategic = false): string {
  return q === "dog" && strategic ? "Perro estratégico" : QUADRANTS[q].label;
}

// Por qué un plato no tiene cuadrante.
export const STATUS_REASON: Record<Exclude<MatrixStatus, "classified">, string> = {
  grace: "Recién dado de alta: está en su gracia",
  low_availability: "Estuvo en la carta pocos días del mes",
  no_cost: "Sin costo confiable",
  no_margin: "Sin contribución calculable (faltan las condiciones del canal)",
  insufficient: "El rubro tiene pocos datos",
  blocked: "El rubro tiene productos sin mapear",
};

export const CATEGORY_STATUS: Record<CategoryStatus, { label: string; status: BadgeStatus }> = {
  ok: { label: "Con matriz", status: "ok" },
  insufficient: { label: "Pocos datos", status: "none" },
  blocked: { label: "Sin mapear", status: "warn" },
};

export const PAVESIC: Record<Pavesic, string> = {
  prime: "Ideal: deja mucho y cuesta poco",
  standard: "Deja mucho, cuesta mucho",
  sleeper: "Deja poco, cuesta poco",
  problem: "Problema: deja poco y cuesta mucho",
};

// De dónde salió el costo de la corrida.
export const COST_SOURCE: Record<"month_end" | "current" | "mixed", string> = {
  month_end: "costo de la foto de fin de mes",
  current: "costo vigente",
  mixed: "costo de fin de mes (algunos platos, el vigente: no tenían foto)",
};

const MONTHS = [
  "enero",
  "febrero",
  "marzo",
  "abril",
  "mayo",
  "junio",
  "julio",
  "agosto",
  "septiembre",
  "octubre",
  "noviembre",
  "diciembre",
];

// «2026-11-01» → «noviembre».
export function monthName(month: string): string {
  return MONTHS[Number(month.slice(5, 7)) - 1] ?? month;
}

// «2026-11-01» → «Noviembre 2026».
export function monthTitle(month: string): string {
  const name = monthName(month);
  return `${name.charAt(0).toUpperCase()}${name.slice(1)} ${month.slice(0, 4)}`;
}

// El movimiento contra el mes anterior: «Caballo de batalla → Perro», o nada si no cambió o no se sabe.
export function movement(previous: Quadrant | null, now: Quadrant | null): string | null {
  if (!previous || !now || previous === now) return null;
  return `${QUADRANTS[previous].label} → ${QUADRANTS[now].label}`;
}

export type MatrixPoint = {
  id: string;
  name: string;
  quadrant: Quadrant;
  strategic: boolean;
  // Participación en porcentaje (0 a 100) y contribución por plato.
  x: number;
  y: number;
  // Tamaño de la burbuja: la contribución total (nunca negativa: una burbuja no tiene tamaño negativo).
  z: number;
  moved: string | null;
};

type MatrixItemLike = {
  menu_item_id: string;
  name: string;
  quadrant: Quadrant | null;
  previous_quadrant: Quadrant | null;
  strategic_dog: boolean;
  share: number | null;
  cm_unit: number | null;
  cm_total: number | null;
};

// Los puntos del gráfico: solo los platos con cuadrante.
export function matrixPoints(items: MatrixItemLike[]): MatrixPoint[] {
  return items.flatMap((i) =>
    i.quadrant && i.share !== null && i.cm_unit !== null
      ? [
          {
            id: i.menu_item_id,
            name: i.name,
            quadrant: i.quadrant,
            strategic: i.strategic_dog,
            x: Math.round(i.share * 1000) / 10,
            y: Math.round(i.cm_unit),
            z: Math.max(i.cm_total ?? 0, 0),
            moved: movement(i.previous_quadrant, i.quadrant),
          },
        ]
      : [],
  );
}

// Los platos de cada cuadrante, en el orden de la pantalla.
export function byQuadrant<T extends { quadrant: Quadrant | null }>(
  items: T[],
): { quadrant: Quadrant; items: T[] }[] {
  return QUADRANT_ORDER.map((q) => ({ quadrant: q, items: items.filter((i) => i.quadrant === q) }));
}

// Omnes: amplitud de precios del rubro mayor a 3, o relación entre lo vendido y lo ofrecido fuera de 0,90 a 1,00.
export function omnesNotes(o: {
  amplitude: number | null;
  offered_avg: number | null;
  sold_avg: number | null;
}): { amplitudeHigh: boolean; ratio: number | null; ratioOff: boolean } {
  const ratio =
    o.offered_avg && o.sold_avg !== null
      ? Math.round((o.sold_avg / o.offered_avg) * 100) / 100
      : null;
  return {
    amplitudeHigh: o.amplitude !== null && o.amplitude > 3,
    ratio,
    ratioOff: ratio !== null && (ratio < 0.9 || ratio > 1),
  };
}

// Complejidad: platos activos del rubro (alerta si son más de 9 o menos de 5).
export function complexityNote(activeItems: number): "many" | "few" | null {
  if (activeItems > 9) return "many";
  if (activeItems < 5) return "few";
  return null;
}

// La contribución por cubierto del Inicio contra el objetivo del mes (decisión 4 de Joaco): Crítico si queda debajo.
// Sin objetivo o sin cubiertos, no hay estado (nunca «Al día» sin datos).
export function coverState(
  cmPerCover: number | null,
  target: number | null,
): { status: BadgeStatus; label: string } {
  if (cmPerCover === null) return { status: "none", label: "Sin datos" };
  if (target === null) return { status: "none", label: "Sin objetivo" };
  return cmPerCover < target
    ? { status: "bad", label: "Crítico" }
    : { status: "ok", label: "Al día" };
}

// La variación contra el mes anterior, en puntos o en porcentaje: «+4 % contra octubre». Vacía sin el dato anterior.
export function versus(
  now: number | null,
  before: number | null,
  previousMonth: string,
): string | undefined {
  if (now === null || before === null || before === 0) return undefined;
  const change = Math.round(((now - before) / Math.abs(before)) * 100);
  const sign = change > 0 ? "+" : change < 0 ? "−" : "";
  return `${sign}${Math.abs(change)} % contra ${monthName(previousMonth)}`;
}
