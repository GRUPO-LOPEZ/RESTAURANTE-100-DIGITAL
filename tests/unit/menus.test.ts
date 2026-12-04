import { describe, expect, it } from "vitest";

import {
  MENU_GROUPS,
  VERSION_STATUS,
  allergenText,
  printAllergenText,
  bySection,
  diffSummary,
  graceText,
  inMenuGroup,
  menuScope,
  printFooter,
  printPrice,
} from "@/lib/menus";

// Cartas (Prompt 7, ADR-0078): lo que la pantalla y la carta impresa dicen con palabras.

describe("estados de una versión", () => {
  it("cada estado tiene su palabra (nunca solo color)", () => {
    for (const s of Object.values(VERSION_STATUS)) expect(s.label.length).toBeGreaterThan(3);
    expect(VERSION_STATUS.in_review).toEqual({ label: "En revisión", tone: "review" });
    expect(VERSION_STATUS.draft).toEqual({ label: "Borrador", tone: "draft" });
  });

  it("una publicada con una versión abierta cae en los dos grupos del panel", () => {
    const row = { published_number: 1, open_status: "draft" as const };
    const groups = MENU_GROUPS.filter((g) => inMenuGroup(row, g.id)).map((g) => g.id);
    expect(groups).toEqual(["publicadas", "borradores"]);
  });

  it("una sin publicar ni abierta cae en «Sin publicar»", () => {
    const row = { published_number: null, open_status: null };
    expect(MENU_GROUPS.filter((g) => inMenuGroup(row, g.id)).map((g) => g.id)).toEqual([
      "sin-publicar",
    ]);
  });
});

describe("dónde vale", () => {
  it("de la marca o solo de un local", () => {
    expect(menuScope({ brand_name: "Demo Pastas", restaurant_name: null })).toBe(
      "Toda la marca Demo Pastas",
    );
    expect(menuScope({ brand_name: "Demo Pastas", restaurant_name: "Demo Pastas Centro" })).toBe(
      "Solo Demo Pastas Centro",
    );
  });
});

describe("la carta impresa", () => {
  it("el precio, sin centavos y con el signo", () => {
    expect(printPrice(12100)).toBe("$ 12.100");
    expect(printPrice(12100.6)).toBe("$ 12.101");
    expect(printPrice(null)).toBe("Consultar");
  });

  it("los alérgenos: sin verificar nunca parece «sin alérgenos»", () => {
    expect(allergenText(["Cereales con gluten", "Huevo"])).toBe(
      "Contiene: cereales con gluten, huevo",
    );
    expect(allergenText([])).toBe("Sin alérgenos declarados");
    expect(allergenText(null)).toBe("Alérgenos sin verificar");
    // En la carta impresa, para el cliente, sin avisos internos.
    expect(printAllergenText(null)).toBe("Consultá los alérgenos con el personal");
    expect(printAllergenText([])).toBe("Sin alérgenos declarados");
  });

  it("las secciones en el orden de sus platos", () => {
    const lines = [
      { section: "Pastas", n: 1 },
      { section: "Postres", n: 2 },
      { section: "Pastas", n: 3 },
    ];
    expect(bySection(lines).map(([s, l]) => [s, l.map((x) => x.n)])).toEqual([
      ["Pastas", [1, 3]],
      ["Postres", [2]],
    ]);
  });

  it("el pie dice la versión y quién la aprobó (criterio 14)", () => {
    expect(
      printFooter({
        code: "CARTA-PAS-001",
        version_number: 2,
        status: "published",
        published_by_name: "Diego Directivo",
        published_at: "2026-12-04T15:00:00Z",
      }),
    ).toBe("CARTA-PAS-001 · versión 2 · Aprobó Diego Directivo el 4/12/2026");
    expect(
      printFooter({
        code: "CARTA-PAS-002",
        version_number: 1,
        status: "draft",
        published_by_name: null,
        published_at: null,
      }),
    ).toBe("CARTA-PAS-002 · versión 1 · Sin aprobar");
  });
});

describe("qué cambia", () => {
  const item = { menu_item_id: "x" };
  it("la primera versión", () => {
    expect(diffSummary({ against_version: null, added: [], removed: [], changed: [] })).toBe(
      "Es la primera versión de la carta.",
    );
  });
  it("sin cambios", () => {
    expect(diffSummary({ against_version: 1, added: [], removed: [], changed: [] })).toBe(
      "Igual que la versión 1.",
    );
  });
  it("altas, bajas y cambios en una frase", () => {
    expect(
      diffSummary({ against_version: 1, added: [item, item], removed: [item], changed: [item] }),
    ).toBe(
      "Contra la versión 1: 2 platos entran, 1 plato sale y 1 plato cambia de precio o texto.",
    );
    expect(diffSummary({ against_version: 3, added: [], removed: [], changed: [item, item] })).toBe(
      "Contra la versión 3: 2 platos cambian de precio o texto.",
    );
  });
});

describe("los días de prueba", () => {
  it("cuenta los que faltan", () => {
    expect(graceText(12)).toBe("Faltan 12 días");
    expect(graceText(1)).toBe("Falta 1 día");
    expect(graceText(0)).toBe("Terminó la prueba");
    expect(graceText(null)).toBe("Sin fecha de alta");
  });
});
