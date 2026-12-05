import { describe, expect, it } from "vitest";

import {
  byQuadrant,
  complexityNote,
  coverState,
  matrixPoints,
  monthName,
  monthTitle,
  movement,
  omnesNotes,
  quadrantLabel,
  versus,
} from "@/lib/matrix";

// Reglas de pantalla de la matriz (ADR-0080). Las cuentas son de la base (pgTAP 460); acá, cómo se muestran.
const item = (over: Partial<Parameters<typeof matrixPoints>[0][number]>) => ({
  menu_item_id: "a",
  name: "Ravioles",
  quadrant: "star" as const,
  previous_quadrant: null,
  strategic_dog: false,
  share: 0.123,
  cm_unit: 5432.6,
  cm_total: 100000,
  ...over,
});

describe("nombres", () => {
  it("el perro estratégico se nombra aparte", () => {
    expect(quadrantLabel("dog")).toBe("Perro");
    expect(quadrantLabel("dog", true)).toBe("Perro estratégico");
    expect(quadrantLabel("star", true)).toBe("Estrella");
  });

  it("los meses en español", () => {
    expect(monthName("2026-11-01")).toBe("noviembre");
    expect(monthTitle("2026-01-01")).toBe("Enero 2026");
  });

  it("el movimiento solo si cambió y se sabe", () => {
    expect(movement("plowhorse", "dog")).toBe("Caballo de batalla → Perro");
    expect(movement("dog", "dog")).toBeNull();
    expect(movement(null, "dog")).toBeNull();
    expect(movement("dog", null)).toBeNull();
  });
});

describe("puntos del gráfico", () => {
  it("solo los platos con cuadrante, participación en % y la burbuja nunca negativa", () => {
    const points = matrixPoints([
      item({}),
      item({ menu_item_id: "b", quadrant: null }),
      item({ menu_item_id: "c", quadrant: "dog", cm_total: -500, previous_quadrant: "puzzle" }),
    ]);
    expect(points.map((p) => p.id)).toEqual(["a", "c"]);
    expect(points[0]).toMatchObject({ x: 12.3, y: 5433, z: 100000, moved: null });
    expect(points[1]).toMatchObject({ z: 0, moved: "Enigma → Perro" });
  });

  it("los cuadrantes en el orden de la pantalla", () => {
    const groups = byQuadrant([item({ quadrant: "dog" }), item({ quadrant: "star" })]);
    expect(groups.map((g) => [g.quadrant, g.items.length])).toEqual([
      ["star", 1],
      ["plowhorse", 0],
      ["puzzle", 0],
      ["dog", 1],
    ]);
  });
});

describe("otras lecturas", () => {
  it("Omnes: amplitud mayor a 3 y relación fuera de 0,90 a 1,00", () => {
    expect(omnesNotes({ amplitude: 3.2, offered_avg: 10000, sold_avg: 8500 })).toEqual({
      amplitudeHigh: true,
      ratio: 0.85,
      ratioOff: true,
    });
    expect(omnesNotes({ amplitude: 2, offered_avg: 10000, sold_avg: 9500 })).toEqual({
      amplitudeHigh: false,
      ratio: 0.95,
      ratioOff: false,
    });
    expect(omnesNotes({ amplitude: null, offered_avg: null, sold_avg: null }).ratio).toBeNull();
  });

  it("complejidad: más de 9 o menos de 5", () => {
    expect(complexityNote(10)).toBe("many");
    expect(complexityNote(4)).toBe("few");
    expect(complexityNote(5)).toBeNull();
    expect(complexityNote(9)).toBeNull();
  });
});

describe("indicadores con ventas", () => {
  it("contribución por cubierto: nunca «Al día» sin datos ni sin objetivo", () => {
    expect(coverState(null, 5000)).toEqual({ status: "none", label: "Sin datos" });
    expect(coverState(6000, null)).toEqual({ status: "none", label: "Sin objetivo" });
    expect(coverState(4999, 5000)).toEqual({ status: "bad", label: "Crítico" });
    expect(coverState(5000, 5000)).toEqual({ status: "ok", label: "Al día" });
  });

  it("la variación contra el mes anterior", () => {
    expect(versus(104, 100, "2026-10-01")).toBe("+4 % contra octubre");
    expect(versus(90, 100, "2026-10-01")).toBe("−10 % contra octubre");
    expect(versus(100, 100, "2026-10-01")).toBe("0 % contra octubre");
    expect(versus(100, null, "2026-10-01")).toBeUndefined();
    expect(versus(100, 0, "2026-10-01")).toBeUndefined();
  });
});
