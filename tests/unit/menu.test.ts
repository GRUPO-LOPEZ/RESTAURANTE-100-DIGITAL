import { describe, expect, it } from "vitest";

import {
  ALERT_TABS,
  SEVERITY,
  alertTab,
  alertsLabel,
  changedPricesLabel,
  countByKind,
  inTab,
  perPlate,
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
  it("cerca del límite (ADR-0083): amarillo desde el «Atención desde», rojo al pasarlo", () => {
    // Food cost 30 % con máximo 32 % y atención desde 29 %: cerca.
    expect(rowState(row({ warn_food_cost_rate: 0.29 }), true)).toBe("near");
    // Contribución $ 7.000 con mínima $ 6.000 y atención desde $ 7.500: cerca.
    expect(rowState(row({ warn_margin_amount: 7500 }), true)).toBe("near");
    // Suba del costo 9 % con máxima 10 % y atención desde 8 %: cerca.
    expect(rowState(row({ drift_rate: 0.09, warn_drift_rate: 0.08 }), true)).toBe("near");
    // Sin banda, o lejos de ella, al día; pasar el límite manda sobre la banda.
    expect(rowState(row({ warn_food_cost_rate: 0.31 }), true)).toBe("ok");
    expect(rowState(row({ food_cost_rate: 0.35, warn_food_cost_rate: 0.29 }), true)).toBe(
      "out_of_policy",
    );
    const m = platesMetrics(
      [
        row({ warn_food_cost_rate: 0.29 }),
        row({ food_cost_rate: 0.35, warn_food_cost_rate: 0.29 }),
        row(),
        row({ drift_rate: 0.09, warn_drift_rate: 0.08 }),
      ],
      true,
    );
    // La suba del costo cerca de su máximo va a su propio indicador, no a «Fuera de política».
    expect([m.outOfPolicy, m.nearPolicy, m.lostMargin, m.nearDrift]).toEqual([1, 1, 0, 1]);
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

// Alarmas (Prompt 3, ADR-0076): las pestañas de estado, la plata por plato y el panel de tipos.
describe("alarmas", () => {
  it("la severidad siempre va con palabra", () => {
    expect(SEVERITY.red).toEqual({ label: "Crítico", status: "bad" });
    expect(SEVERITY.yellow).toEqual({ label: "Atención", status: "warn" });
    expect(SEVERITY.info).toEqual({ label: "Información", status: "info" });
  });

  it("las abiertas juntan las abiertas y las vistas; un estado desconocido va a Abiertas", () => {
    const abiertas = alertTab(undefined);
    expect(abiertas.label).toBe("Abiertas");
    expect(alertTab("cualquiera")).toBe(abiertas);
    expect(inTab("open", abiertas)).toBe(true);
    expect(inTab("seen", abiertas)).toBe(true);
    expect(inTab("snoozed", abiertas)).toBe(false);
    expect(inTab("snoozed", alertTab("pospuestas"))).toBe(true);
    expect(inTab("resolved", alertTab("resueltas"))).toBe(true);
    // Cada estado está en una sola pestaña.
    for (const s of ["open", "seen", "assigned", "snoozed", "resolved"] as const)
      expect(ALERT_TABS.filter((t) => inTab(s, t))).toHaveLength(1);
  });

  it("la plata por plato: sin dato o sin pérdida, raya (nunca $ 0)", () => {
    expect(perPlate(820)).toBe("$ 820 por plato");
    expect(perPlate(0)).toBe("—");
    expect(perPlate(null)).toBe("—");
  });

  it("el panel de tipos cuenta por tipo, en el orden del catálogo", () => {
    const a = (kind: "no_recipe" | "cost_drift", kind_label: string) => ({ kind, kind_label });
    expect(
      countByKind([
        a("no_recipe", "Sin costo confiable"),
        a("cost_drift", "Perdió margen"),
        a("no_recipe", "Sin costo confiable"),
      ]),
    ).toEqual([
      { id: "no_recipe", name: "Sin costo confiable", count: 2 },
      { id: "cost_drift", name: "Perdió margen", count: 1 },
    ]);
    expect(countByKind([])).toEqual([]);
  });

  it("cuenta las alarmas con su palabra", () => {
    expect(alertsLabel(1)).toBe("1 alarma");
    expect(alertsLabel(0)).toBe("0 alarmas");
    expect(alertsLabel(3)).toBe("3 alarmas");
  });
});
