import { RECIPE_CARDS, recipeCardKey, type RecipeCardKey } from "@/lib/recipe-cards";

// Imprimir varias recetas juntas (M8 de la revisión de Soy). Sin React ni Supabase.

export const PRINT_MANY_LIMIT = 20;

// El filtro de la lista de Recetas que viaja al abrir «Imprimir varias» (la lista se lee recién ahí, no al cargar).
export type PrintFilter = {
  search?: string;
  types?: string[];
  scope?: string;
  categoryIds?: string[];
};

export const PRINT_MODES = [
  { value: "hoja", label: "Una por hoja" },
  { value: "juntas", label: "Juntas" },
] as const;
export type PrintMode = (typeof PRINT_MODES)[number]["value"];

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** Los ids de la dirección: válidos, sin repetir y en su orden, hasta el tope. `dropped` cuenta los que pasan del tope. */
export function parsePrintIds(value: string | string[] | undefined): {
  ids: string[];
  dropped: number;
} {
  const all = (Array.isArray(value) ? value : value ? [value] : [])
    .flatMap((v) => v.split(","))
    .map((v) => v.trim().toLowerCase())
    .filter((v) => UUID.test(v));
  const unique = [...new Set(all)];
  return {
    ids: unique.slice(0, PRINT_MANY_LIMIT),
    dropped: Math.max(0, unique.length - PRINT_MANY_LIMIT),
  };
}

export function printMode(value: string | undefined): PrintMode {
  return value === "juntas" ? "juntas" : "hoja";
}

/** La ficha elegida; la de entrada para varias es Servicio (ingredientes y medidas). */
export function printCard(value: string | undefined): RecipeCardKey {
  return value && RECIPE_CARDS.some((c) => c.key === value) ? recipeCardKey(value) : "servicio";
}
