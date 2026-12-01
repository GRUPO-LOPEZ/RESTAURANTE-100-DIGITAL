import { describe, expect, it } from "vitest";

import {
  MAX_CONFLICT,
  marginMath,
  roundListValue,
  suggestedListValues,
  weightedFoodCost,
} from "@/lib/menu-math";

// El motor de márgenes de la carta (ADR-0074): los mismos casos que supabase/tests/431_menu_engine.test.sql, con las
// cuentas del plan de la Fase 4 (docs/fases/fase-4-plan.md, punto 7). Si cambia uno, cambian los dos.
const SALON = { iibbRate: 0, paymentFeeRate: 0, channelFeeRate: 0, packaging: 0 };

describe("precio neto, contribución y food cost", () => {
  it("caso 1: $ 12.100 con IVA 21 % y costo $ 3.000", () => {
    expect(marginMath(12100, 0.21, "registered", 3000, SALON)).toEqual({
      net: 10000,
      variableCosts: 0,
      grossMargin: 7000,
      netMargin: 7000,
      foodCostRate: 0.3,
      markup: 3.3333,
    });
  });
  it("caso 2: el mismo plato en PedidosYa (28 % y $ 400 de packaging) deja $ 3.800", () => {
    const m = marginMath(12100, 0.21, "registered", 3000, {
      iibbRate: 0,
      paymentFeeRate: 0,
      channelFeeRate: 0.28,
      packaging: 400,
    });
    expect(m.variableCosts).toBe(3200);
    expect(m.netMargin).toBe(3800);
  });
  it("7.1 monotributo: no hay IVA que restar y el costo ya viene con IVA", () => {
    const m = marginMath(12100, 0.21, "monotax", 3630, SALON);
    expect(m.net).toBe(12100);
    expect(m.foodCostRate).toBe(0.3);
    expect(m.grossMargin).toBe(8470);
  });
  it("sin dato no hay número, nunca 0", () => {
    expect(marginMath(12100, 0.21, "registered", null, SALON).netMargin).toBeNull();
    expect(marginMath(null, 0.21, "registered", 3000, SALON).net).toBeNull();
    expect(marginMath(12100, 0.21, null, 3000, SALON).net).toBeNull();
    // Sin las condiciones del canal: MC1 y food cost sí, MC2 no.
    const m = marginMath(12100, 0.21, "registered", 3000, null);
    expect(m.grossMargin).toBe(7000);
    expect(m.foodCostRate).toBe(0.3);
    expect(m.netMargin).toBeNull();
  });
});

describe("redondeo, siempre hacia arriba (7.5)", () => {
  it("a $ 100 y a $ 50", () => {
    expect(roundListValue(12437, "00")).toBe(12500);
    expect(roundListValue(12437, "50")).toBe(12450);
    expect(roundListValue(12437.2, null)).toBe(12438);
    expect(roundListValue(12500, "00")).toBe(12500);
    expect(roundListValue(null, "00")).toBeNull();
  });
});

describe("precios sugeridos (7.6 y 7.7)", () => {
  const base = {
    cost: 3000,
    vatRate: 0.21,
    vatCondition: "registered" as const,
    targetFoodCostRate: 0.28,
    minMargin: 7500,
    variableRate: 0.05,
    packaging: 0,
    costAtSet: null,
    netAtSet: null,
    rounding: "00" as const,
    minListValue: null,
    maxListValue: null,
  };
  it("por food cost 13.000, por contribución 13.400; recomienda el mayor", () => {
    expect(suggestedListValues(base)).toEqual({
      byFoodCost: 13000,
      byMargin: 13400,
      toRecover: null,
      recommended: 13400,
      conflict: null,
    });
  });
  it("con precio máximo $ 13.000: conflicto y sugiere el máximo, no elige solo", () => {
    const s = suggestedListValues({ ...base, maxListValue: 13000 });
    expect(s.recommended).toBe(13000);
    expect(s.conflict).toBe(MAX_CONFLICT);
  });
  it("deriva: costo de $ 3.000 a $ 3.500 → recuperar el food cost de 0,30 pide $ 14.200", () => {
    const s = suggestedListValues({
      ...base,
      cost: 3500,
      targetFoodCostRate: null,
      minMargin: null,
      costAtSet: 3000,
      netAtSet: 10000,
    });
    expect(s.toRecover).toBe(14200);
    expect(s.recommended).toBe(14200);
  });
  it("sin política no hay sugerido", () => {
    expect(
      suggestedListValues({ ...base, targetFoodCostRate: null, minMargin: null }).recommended,
    ).toBeNull();
  });
});

describe("food cost ponderado (caso 6)", () => {
  it("1 u. a 20 % y 9 u. a 40 % con el mismo precio dan 38 %, no 30 %", () => {
    expect(
      weightedFoodCost([
        { cost: 0.2, net: 1, quantity: 1 },
        { cost: 0.4, net: 1, quantity: 9 },
      ]),
    ).toBe(0.38);
  });
  it("sin ventas, vacío", () => {
    expect(weightedFoodCost([])).toBeNull();
  });
});
