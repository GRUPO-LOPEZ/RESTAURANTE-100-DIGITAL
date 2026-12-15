import { describe, expect, it } from "vitest";

import {
  buildIssueGroups,
  countIssues,
  liveErrors,
  publishIssuesSchema,
  rowIssue,
  type IssueRow,
  type PublishError,
} from "@/lib/recipe-issues";

const row = (n: number, item: string, over: Partial<IssueRow> = {}): IssueRow => ({
  lineOrder: n,
  item,
  ingredientId: `ing-${n}`,
  subRecipeId: null,
  status: "ok",
  weightStatus: "ok",
  ...over,
});

describe("errores que se ven al instante", () => {
  it("una receta vacía tiene los tres errores, en orden", () => {
    const e = liveErrors({ dish: true, lines: 0, steps: 0, hasYield: false });
    expect(e.map((x) => x.kind)).toEqual(["no_lines", "no_steps", "no_yield"]);
    expect(e[2]?.message).toContain("porciones");
  });
  it("una receta completa no tiene ninguno", () => {
    expect(liveErrors({ dish: false, lines: 3, steps: 2, hasYield: true })).toEqual([]);
  });
  it("una preparación sin rendimiento no habla de porciones", () => {
    const e = liveErrors({ dish: false, lines: 1, steps: 1, hasYield: false });
    expect(e[0]?.message).toBe("Falta el rendimiento de la receta.");
  });
});

describe("la respuesta de la base", () => {
  it("se lee tal cual la devuelve publish_issues", () => {
    const parsed = publishIssuesSchema.parse({
      errors: [
        {
          kind: "line_invalid",
          line_order: 4,
          item: "Queso rallado",
          message: "Línea 4 (Queso rallado): la materia prima ya no está vigente.",
          fix: "line",
          ingredient_id: "abc",
          sub_recipe_id: null,
        },
      ],
    });
    expect(parsed.errors[0]?.item).toBe("Queso rallado");
  });
  it("rechaza un tipo de error que no existe", () => {
    expect(() =>
      publishIssuesSchema.parse({
        errors: [{ kind: "otro", line_order: null, item: null, message: "x", fix: "lines" }],
      }),
    ).toThrow();
  });
});

describe("grupos de errores y avisos", () => {
  const invalid: PublishError = {
    kind: "line_invalid",
    line_order: 2,
    item: "Harina 000",
    message: "Línea 2 (Harina 000): la materia prima ya no está vigente.",
    fix: "line",
    ingredient_id: "ing-2",
    sub_recipe_id: null,
  };

  it("agrupa los avisos por causa y dice de qué filas son", () => {
    const groups = buildIssueGroups({
      errors: [],
      rows: [
        row(1, "Pan", { status: "missing_price" }),
        row(2, "Muzzarella", { status: "missing_price" }),
        row(3, "Provoleta", { weightStatus: "missing_conversion", status: "missing_conversion" }),
        row(4, "Queso azul"),
      ],
      showCosts: true,
      hasCategory: true,
    });
    const price = groups.find((g) => g.id === "warn-missing_price");
    expect(price?.items).toEqual(["Pan", "Muzzarella"]);
    expect(price?.title).toBe("Sin precio (2)");
    expect(price?.fix?.href).toBe("/materias-primas/ing-1");
    // Una fila sin peso por unidad cuenta una vez, aunque falle el peso y el costo.
    expect(groups.find((g) => g.id === "warn-missing_conversion")?.items).toEqual(["Provoleta"]);
    expect(countIssues(groups)).toEqual({ errors: 0, warns: 3 });
  });

  it("sin permiso de costos no hay avisos de precio", () => {
    const groups = buildIssueGroups({
      errors: [],
      rows: [row(1, "Pan", { status: "missing_price" })],
      showCosts: false,
      hasCategory: true,
    });
    expect(groups).toEqual([]);
  });

  it("los errores van antes que los avisos y no son avisos", () => {
    const groups = buildIssueGroups({
      errors: [...liveErrors({ dish: true, lines: 1, steps: 0, hasYield: true }), invalid],
      rows: [row(1, "Pan", { status: "missing_price" })],
      showCosts: true,
      hasCategory: false,
    });
    expect(groups.map((g) => g.severity)).toEqual(["error", "error", "warn", "warn"]);
    expect(groups[0]?.fix).toEqual({ label: "Agregar un paso", target: "steps" });
    expect(groups.at(-1)?.id).toBe("warn-no_category");
    expect(countIssues(groups)).toEqual({ errors: 2, warns: 2 });
  });

  it("una receta sana no tiene nada", () => {
    expect(
      buildIssueGroups({ errors: [], rows: [row(1, "Pan")], showCosts: true, hasCategory: true }),
    ).toEqual([]);
  });
});

describe("la columna «Qué pasa» de cada fila", () => {
  it("el error de la línea gana al aviso de costo", () => {
    const invalid: PublishError = {
      kind: "line_invalid",
      line_order: 1,
      item: "Pan",
      message: "Línea 1 (Pan): la materia prima ya no está vigente.",
      fix: "line",
      ingredient_id: null,
      sub_recipe_id: null,
    };
    const r = rowIssue(row(1, "Pan", { status: "missing_price" }), [invalid], true);
    expect(r?.severity).toBe("error");
    expect(r?.why).toContain("ya no está vigente");
  });
  it("sin precio es un aviso con su explicación", () => {
    const r = rowIssue(row(1, "Pan", { status: "missing_price" }), [], true);
    expect(r).toEqual({
      severity: "warn",
      label: "Aviso: sin precio",
      why: "No hay precio vigente en este local.",
    });
  });
  it("una fila completa no dice nada", () => {
    expect(rowIssue(row(1, "Pan"), [], true)).toBeNull();
  });
  it("sin permiso de costos no marca el precio", () => {
    expect(rowIssue(row(1, "Pan", { status: "missing_price" }), [], false)).toBeNull();
  });
});
