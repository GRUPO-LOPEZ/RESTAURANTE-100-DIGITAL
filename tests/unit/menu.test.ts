import { describe, expect, it } from "vitest";

import {
  changedPricesLabel,
  money,
  parseListValue,
  percent,
  platesMetrics,
  rowState,
  signedPercent,
  type MarginRow,
} from "@/lib/menu";

// Reglas de pantalla de Precios y Carta (ADR-0075): el estado de cada plato, los 4 indicadores de Platos (sin datos no
// hay número: nunca 0 % ni «todo al día») y cómo se lee un precio tipeado en la celda.
const row = (patch: Partial<MarginRow & { net_value: number | null }> = {}) => ({
  list_value: 12100,
  net_value: 10000,
  cost_value: 3000,
  reliability: "verified" as const,
  net_margin: 7000,
  food_cost_rate: 0.3,
  drift_rate: 0,
  max_food_cost_rate: 0.32,
  min_margin_amount: 6000,
  max_drift_rate: 0.1,
  pending_request: false,
  missing: [],
  ...patch,
});

describe("el estado de un plato, con palabra", () => {
  it("al día, fuera de política, perdió margen y costo desactualizado", () => {
    expect(rowState(row(), true)).toBe("ok");
    expect(rowState(row({ food_cost_rate: 0.35 }), true)).toBe("out_of_policy");
    expect(rowState(row({ net_margin: 5000 }), true)).toBe("out_of_policy");
    expect(rowState(row({ drift_rate: 0.15 }), true)).toBe("drift");
    expect(rowState(row({ reliability: "stale" }), true)).toBe("stale");
  });
  it("sin precio, costo incompleto y pendiente de aprobación", () => {
    expect(rowState(row({ list_value: null }), true)).toBe("no_price");
    expect(rowState(row({ cost_value: null, reliability: "incomplete" }), true)).toBe("incomplete");
    expect(rowState(row({ pending_request: true, list_value: null }), true)).toBe("pending");
  });
  it("quien no ve márgenes solo ve si tiene precio", () => {
    expect(rowState(row({ cost_value: null, net_margin: null }), false)).toBe("no_data");
    expect(rowState(row({ list_value: null }), false)).toBe("no_price");
  });
  it("sin política no hay «fuera de política»", () => {
    expect(
      rowState(
        row({ max_food_cost_rate: null, min_margin_amount: null, food_cost_rate: 0.6 }),
        true,
      ),
    ).toBe("ok");
  });
});

describe("los 4 indicadores de Platos", () => {
  it("food cost teórico: suma de costos sobre suma de netos, no promedio de porcentajes", () => {
    const m = platesMetrics(
      [row(), row({ cost_value: 6000, net_value: 10000, food_cost_rate: 0.6 })],
      true,
    );
    expect(m.foodCost).toBeCloseTo(0.45);
    expect(m.outOfPolicy).toBe(1);
    expect(m.total).toBe(2);
  });
  it("sin platos con costo y precio, no hay número", () => {
    const m = platesMetrics([row({ cost_value: null, reliability: "incomplete" })], true);
    expect(m.foodCost).toBeNull();
    expect(m.foodCostBase).toBe(0);
    expect(m.missing).toBe(1);
  });
  it("quien no ve márgenes no recibe food cost", () => {
    expect(platesMetrics([row()], false).foodCost).toBeNull();
  });
});

describe("formatos y celdas", () => {
  it("pesos sin decimales y porcentajes con uno", () => {
    expect(money(12100)).toBe("$ 12.100");
    expect(money(null)).toBe("—");
    expect(percent(0.3)).toBe("30,0 %");
    expect(signedPercent(0.15)).toBe("+15,0 %");
    expect(percent(null)).toBe("—");
  });
  it("un precio tipeado en la celda", () => {
    expect(parseListValue("12.100")).toBe(12100);
    expect(parseListValue("$ 12.100,50")).toBe(12100.5);
    expect(parseListValue("12100")).toBe(12100);
    expect(parseListValue("abc")).toBeNull();
    expect(parseListValue("0")).toBeNull();
  });
  it("el contador de la barra", () => {
    expect(changedPricesLabel(0)).toBe("Sin cambios");
    expect(changedPricesLabel(1)).toBe("1 precio cambiado");
    expect(changedPricesLabel(3)).toBe("3 precios cambiados");
  });
});
