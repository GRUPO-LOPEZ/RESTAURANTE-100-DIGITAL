// M2: los textos del impacto de un precio antes de aprobarlo (lib/price-impact.ts).
import { describe, expect, it } from "vitest";

import {
  impactHeadline,
  incompleteNote,
  proposalImpactText,
  signedPct,
  summarizeRows,
  type ProposedImpactRow,
} from "@/lib/price-impact";

const row = (over: Partial<ProposedImpactRow>): ProposedImpactRow => ({
  restaurantId: "l1",
  restaurant: "Demo Pastas Centro",
  recipeId: "r1",
  recipe: "Salsa fileto",
  before: 100,
  after: 110,
  difference: 10,
  differencePct: 10,
  ...over,
});

describe("impacto de un precio", () => {
  it("dice cuántas recetas y locales cambian, en singular y en plural", () => {
    expect(impactHeadline(1, 1)).toBe("Si se aprueba, cambia el costo de 1 receta en 1 local.");
    expect(impactHeadline(12, 3)).toBe(
      "Si se aprueba, cambia el costo de 12 recetas en 3 locales.",
    );
  });

  it("sin cambios lo dice con palabras, nunca «0 recetas»", () => {
    expect(impactHeadline(0, 0)).toBe("Si se aprueba, no cambia el costo de ninguna receta.");
  });

  it("aparta las recetas sin costo completo", () => {
    expect(incompleteNote(0)).toBeNull();
    expect(incompleteNote(1)).toBe("1 receta más la usa, pero no tiene el costo completo.");
    expect(incompleteNote(2)).toBe("2 recetas más la usan, pero no tienen el costo completo.");
  });

  it("cuenta solo lo que cambia de verdad, una receta por local", () => {
    const s = summarizeRows([
      row({}),
      row({ restaurantId: "l2", restaurant: "Demo Pastas Norte" }),
      row({ recipeId: "r2", recipe: "Provoleta", difference: 0, after: 100 }),
      row({
        recipeId: "r3",
        recipe: "Lasaña",
        before: null,
        after: null,
        difference: null,
        differencePct: null,
      }),
    ]);
    expect(s.recipes).toBe(1);
    expect(s.restaurants).toBe(2);
    expect(s.changed).toHaveLength(2);
    expect(s.incomplete).toBe(1);
  });

  it("la variación lleva su signo (el color no es la única señal)", () => {
    expect(signedPct(1.5)).toBe("+1,5 %");
    expect(signedPct(-0.46)).toBe("-0,46 %");
    expect(signedPct(null)).toBe("—");
  });

  it("al proponer, la mayor suba solo si se conoce (quien no ve costos no la recibe)", () => {
    const base = {
      recipes: 3,
      restaurants: 2,
      incomplete: 0,
      topRecipe: null,
      topRestaurant: null,
      topDifference: null,
      topDifferencePct: null,
    };
    expect(proposalImpactText(base)).toEqual([
      "Si se aprueba, cambia el costo de 3 recetas en 2 locales.",
    ]);
    expect(
      proposalImpactText({
        ...base,
        incomplete: 1,
        topRecipe: "Salsa fileto",
        topRestaurant: "Demo Pastas Centro",
        topDifference: 275,
        topDifferencePct: 1.2,
      }),
    ).toEqual([
      "Si se aprueba, cambia el costo de 3 recetas en 2 locales.",
      "La que más sube: Salsa fileto en Demo Pastas Centro (+1,2 %).",
      "1 receta más la usa, pero no tiene el costo completo.",
    ]);
  });
});
