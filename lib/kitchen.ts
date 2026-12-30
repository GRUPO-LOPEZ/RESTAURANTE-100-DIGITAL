// Cocina y Producción (ADR-0100): las temperaturas de control, sus nombres y cómo se escriben. Sin acceso a la base:
// se prueba con Vitest y lo usan la pantalla y la acción de servidor.

export type Parameter =
  | "poultry_core"
  | "ground_meat_core"
  | "pork_core"
  | "fish_core"
  | "egg_core"
  | "filling_core"
  | "reheating"
  | "hot_holding"
  | "fridge"
  | "freezer"
  | "cooling_start"
  | "cooling_stage1"
  | "cooling_stage1_hours"
  | "cooling_stage2"
  | "cooling_stage2_hours"
  | "cooling_reminder";

export type Threshold = {
  parameter: Parameter;
  direction: "min" | "max" | "exact";
  unit: string;
  limit_value: number;
  warn_value: number | null;
  pending_validation: boolean;
  is_default: boolean;
};

export const THRESHOLD_GROUPS: { title: string; items: [Parameter, string][] }[] = [
  {
    title: "Cocción y recalentado",
    items: [
      ["poultry_core", "Aves"],
      ["ground_meat_core", "Carne picada"],
      ["pork_core", "Cerdo"],
      ["fish_core", "Pescado"],
      ["egg_core", "Huevo"],
      ["filling_core", "Rellenos"],
      ["reheating", "Recalentado"],
    ],
  },
  {
    title: "Frío y mantenimiento",
    items: [
      ["fridge", "Heladera"],
      ["freezer", "Freezer"],
      ["hot_holding", "Mantenimiento en caliente"],
    ],
  },
  {
    title: "Enfriado",
    items: [
      ["cooling_start", "Arranca desde"],
      ["cooling_stage1", "Primera etapa: bajar a"],
      ["cooling_stage1_hours", "Plazo de la primera"],
      ["cooling_stage2", "Segunda etapa: bajar a"],
      ["cooling_stage2_hours", "Plazo total"],
      ["cooling_reminder", "Aviso antes de vencer"],
    ],
  },
];

export const PARAMETER_LABELS = Object.fromEntries(
  THRESHOLD_GROUPS.flatMap((g) => g.items),
) as Record<Parameter, string>;

// «74», «-18», «4,5». Vacío: null. Otra cosa: undefined (no es válido).
export function parseThreshold(raw: string): number | null | undefined {
  const text = raw.trim().replace(",", ".");
  if (text === "") return null;
  if (!/^-?\d{1,4}(\.\d{1,2})?$/.test(text)) return undefined;
  return Number(text);
}

export const thresholdText = (value: number | null) =>
  value === null ? "" : String(value).replace(".", ",");

// «Atención desde» queda del lado permitido del límite (la misma regla que la base).
export function warnClashes(
  direction: Threshold["direction"],
  limit: number,
  warn: number,
): boolean {
  if (direction === "min") return warn <= limit;
  if (direction === "max") return warn >= limit;
  return true;
}

// Tipo de alimento de una receta (mejora M10): define la temperatura mínima de cocción.
export const FOOD_CATEGORIES = [
  ["poultry", "Ave"],
  ["ground_meat", "Carne picada"],
  ["pork", "Cerdo"],
  ["fish", "Pescado"],
  ["egg", "Huevo"],
  ["filling", "Relleno"],
  ["vegetable", "Vegetal"],
  ["other", "Otro"],
] as const;
export const FOOD_CATEGORY_CODES = FOOD_CATEGORIES.map(([code]) => code);

export const foodCategoryLabel = (code: string) =>
  FOOD_CATEGORIES.find(([c]) => c === code)?.[1] ?? "";
