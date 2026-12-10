// M2 de la revisión de Soy: el impacto de un precio ANTES de aprobarlo. Los textos son puros (se prueban en
// tests/unit/price-impact.test.ts); las lecturas están en lib/price-impact-data.ts.

export type ProposedImpactRow = {
  restaurantId: string;
  restaurant: string;
  recipeId: string;
  recipe: string;
  before: number | null;
  after: number | null;
  difference: number | null;
  differencePct: number | null;
};

// Lo que devuelve costing.preview_price_impact al proponer: cuántas cambian, cuántas sin costo completo y la mayor suba
// (solo si la persona ve costos).
export type ProposalImpact = {
  recipes: number;
  restaurants: number;
  incomplete: number;
  topRecipe: string | null;
  topRestaurant: string | null;
  topDifference: number | null;
  topDifferencePct: number | null;
};

const count = new Intl.NumberFormat("es-AR");

function recipesWord(n: number): string {
  return n === 1 ? "1 receta" : `${count.format(n)} recetas`;
}

function placesWord(n: number): string {
  return n === 1 ? "1 local" : `${count.format(n)} locales`;
}

// «Si se aprueba, cambia el costo de 3 recetas en 2 locales.» Sin cambios: lo dice (nunca «0 recetas»).
export function impactHeadline(recipes: number, restaurants: number): string {
  if (recipes === 0) return "Si se aprueba, no cambia el costo de ninguna receta.";
  return `Si se aprueba, cambia el costo de ${recipesWord(recipes)} en ${placesWord(restaurants)}.`;
}

// Las que usan la materia prima pero no tienen costo completo: no se puede decir cuánto cambian.
export function incompleteNote(n: number): string | null {
  if (n <= 0) return null;
  return n === 1
    ? "1 receta más la usa, pero no tiene el costo completo."
    : `${count.format(n)} recetas más la usan, pero no tienen el costo completo.`;
}

// Resumen de las filas de Aprobaciones: cambia de verdad lo que tiene costo antes y después, y distinto.
export function summarizeRows(rows: ProposedImpactRow[]): {
  changed: ProposedImpactRow[];
  recipes: number;
  restaurants: number;
  incomplete: number;
} {
  const changed = rows.filter((r) => r.difference !== null && r.difference !== 0);
  const incomplete = new Set(rows.filter((r) => r.difference === null).map((r) => r.recipeId));
  return {
    changed,
    recipes: new Set(changed.map((r) => r.recipeId)).size,
    restaurants: new Set(changed.map((r) => r.restaurantId)).size,
    incomplete: incomplete.size,
  };
}

export function signedPct(v: number | null): string {
  if (v === null) return "—";
  return `${v > 0 ? "+" : ""}${v.toLocaleString("es-AR", { maximumFractionDigits: 2 })} %`;
}

// Al proponer (M2): «Si se aprueba, cambia el costo de 3 recetas en 2 locales. La que más sube: Salsa fileto en
// Demo Pastas Centro (+1,2 %).» La mayor suba solo llega si la persona ve costos.
export function proposalImpactText(p: ProposalImpact): string[] {
  const lines = [impactHeadline(p.recipes, p.restaurants)];
  if (p.recipes > 0 && p.topRecipe && p.topDifference !== null && p.topDifference > 0) {
    lines.push(
      `La que más sube: ${p.topRecipe}${p.topRestaurant ? ` en ${p.topRestaurant}` : ""} (${signedPct(p.topDifferencePct)}).`,
    );
  }
  const note = incompleteNote(p.incomplete);
  if (note) lines.push(note);
  return lines;
}
