import { describe, expect, it } from "vitest";

import { ROW_STATE } from "@/lib/menu";
import { thresholdState } from "@/lib/metrics";

// Regla 2 de Soy (ADR-0082): fuera del parámetro, rojo siempre; sin parámetro, gris; nunca verde sin datos.
describe("thresholdState", () => {
  it("sin parámetro: gris «Sin política», aunque haya valor", () => {
    expect(thresholdState({ value: 0.5, limit: null, direction: "max" })).toEqual({
      status: "none",
      label: "Sin política",
    });
  });

  it("sin valor: gris «Sin datos», nunca verde", () => {
    expect(thresholdState({ value: null, limit: 0.32, direction: "max" }).status).toBe("none");
  });

  it("máximo: pasarlo apenas ya es rojo (no hace falta 1,5 veces)", () => {
    expect(thresholdState({ value: 0.1001, limit: 0.1, direction: "max" }).status).toBe("bad");
    expect(thresholdState({ value: 0.231, limit: 0.1, direction: "max" }).label).toBe("Crítico");
  });

  it("igual al límite está dentro", () => {
    expect(thresholdState({ value: 0.1, limit: 0.1, direction: "max" }).status).toBe("ok");
    expect(thresholdState({ value: 7000, limit: 7000, direction: "min" }).status).toBe("ok");
  });

  it("mínimo: quedar debajo es rojo", () => {
    expect(thresholdState({ value: 6999, limit: 7000, direction: "min" }).status).toBe("bad");
  });

  it("sin banda configurada no hay amarillo", () => {
    expect(thresholdState({ value: 0.099, limit: 0.1, direction: "max" }).status).toBe("ok");
    expect(
      thresholdState({ value: 0.099, limit: 0.1, direction: "max", warnMargin: null }).status,
    ).toBe("ok");
  });

  it("con banda: amarillo cerca del límite, verde lejos", () => {
    // Máximo 32 % con banda del 10 %: de 28,8 % a 32 % es «Atención».
    expect(thresholdState({ value: 0.3, limit: 0.32, direction: "max", warnMargin: 0.1 })).toEqual({
      status: "warn",
      label: "Atención",
    });
    expect(
      thresholdState({ value: 0.28, limit: 0.32, direction: "max", warnMargin: 0.1 }).status,
    ).toBe("ok");
    // Mínimo $ 7.000 con banda del 10 %: hasta $ 7.700 es «Atención».
    expect(
      thresholdState({ value: 7500, limit: 7000, direction: "min", warnMargin: 0.1 }).status,
    ).toBe("warn");
    expect(
      thresholdState({ value: 8000, limit: 7000, direction: "min", warnMargin: 0.1 }).status,
    ).toBe("ok");
  });

  it("«Perdió margen» en Platos va en rojo", () => {
    expect(ROW_STATE.drift.status).toBe("bad");
  });
});
