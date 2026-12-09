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
      thresholdState({ value: 0.099, limit: 0.1, direction: "max", warnAt: null }).status,
    ).toBe("ok");
  });

  // ADR-0083: «Atención desde», en la misma unidad que el límite (los mismos casos que la pgTAP 437 con
  // menu.band_severity, para que la pantalla y la base digan lo mismo).
  it("máximo con «Atención desde»: amarillo desde ese valor hasta el límite, verde antes", () => {
    const fc = (value: number) =>
      thresholdState({ value, limit: 0.32, direction: "max", warnAt: 0.3 }).status;
    expect(fc(0.33)).toBe("bad");
    expect(fc(0.31)).toBe("warn");
    expect(fc(0.3)).toBe("warn");
    expect(fc(0.32)).toBe("warn");
    expect(fc(0.29)).toBe("ok");
    expect(thresholdState({ value: 0.31, limit: 0.32, direction: "max", warnAt: 0.3 }).label).toBe(
      "Atención",
    );
  });

  it("mínimo con «Atención desde»: amarillo hasta ese valor, verde arriba", () => {
    const cm = (value: number) =>
      thresholdState({ value, limit: 10000, direction: "min", warnAt: 11000 }).status;
    expect(cm(9000)).toBe("bad");
    expect(cm(10500)).toBe("warn");
    expect(cm(12000)).toBe("ok");
  });

  it("un «Atención desde» del lado equivocado del límite no cuenta", () => {
    expect(
      thresholdState({ value: 0.31, limit: 0.32, direction: "max", warnAt: 0.35 }).status,
    ).toBe("ok");
    expect(
      thresholdState({ value: 10500, limit: 10000, direction: "min", warnAt: 9000 }).status,
    ).toBe("ok");
  });

  it("«Perdió margen» en Platos va en rojo", () => {
    expect(ROW_STATE.drift.status).toBe("bad");
  });
});
