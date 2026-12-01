// Las cuentas del motor de márgenes de la carta (ADR-0074), copia exacta de las funciones puras de la base:
// menu.margin_math, menu.round_list_value, menu.suggested_list_values y menu.weighted_food_cost
// (supabase/migrations/20261222120000_menu_base.sql). La fuente de verdad es la base: esta copia existe para que la
// planilla de repreciación recalcule el margen mientras se edita el precio, sin ir a la base. Las dos se prueban con
// los mismos casos (tests/unit/menu-math.test.ts y supabase/tests/431_menu_engine.test.sql).
// Sin dato no hay número: todas devuelven null, nunca 0.

export type VatCondition = "registered" | "monotax" | "exempt";
export type Rounding = "00" | "50";

const round = (value: number, decimals: number) => {
  const f = 10 ** decimals;
  return Math.round(value * f) / f;
};

export type ChannelTerms = {
  iibbRate: number;
  paymentFeeRate: number;
  channelFeeRate: number;
  packaging: number;
};

export type Margins = {
  net: number | null;
  variableCosts: number | null;
  grossMargin: number | null;
  netMargin: number | null;
  foodCostRate: number | null;
  markup: number | null;
};

// Precio neto, costos variables, MC1, MC2 (la que decide), food cost y markup.
// El costo es el que da el Recetario: sin IVA en un responsable inscripto, con IVA en monotributo o exento.
export function marginMath(
  listValue: number | null,
  vatRate: number,
  vatCondition: VatCondition | null,
  cost: number | null,
  terms: ChannelTerms | null,
): Margins {
  const net =
    listValue == null || vatCondition == null
      ? null
      : vatCondition === "registered"
        ? listValue / (1 + vatRate)
        : listValue;
  const variable =
    net == null || terms == null
      ? null
      : net * (terms.iibbRate + terms.paymentFeeRate + terms.channelFeeRate) + terms.packaging;
  return {
    net: net == null ? null : round(net, 4),
    variableCosts: variable == null ? null : round(variable, 4),
    grossMargin: net == null || cost == null ? null : round(net - cost, 4),
    netMargin:
      net == null || cost == null || variable == null ? null : round(net - variable - cost, 4),
    foodCostRate: net != null && net > 0 && cost != null ? round(cost / net, 6) : null,
    markup: cost != null && cost > 0 && net != null ? round(net / cost, 4) : null,
  };
}

// Siempre hacia arriba: a $ 100 («00»), a $ 50 («50») o al peso.
export function roundListValue(value: number | null, rounding: Rounding | null): number | null {
  if (value == null) return null;
  // Se quitan los restos de la coma flotante antes de redondear hacia arriba (12.000,0000001 no es 12.100).
  const v = round(value, 6);
  if (rounding === "00") return Math.ceil(v / 100) * 100;
  if (rounding === "50") return Math.ceil(v / 50) * 50;
  return Math.ceil(v);
}

export type SuggestionInput = {
  cost: number | null;
  vatRate: number;
  vatCondition: VatCondition | null;
  targetFoodCostRate: number | null;
  minMargin: number | null;
  variableRate: number | null;
  packaging: number | null;
  costAtSet: number | null;
  netAtSet: number | null;
  rounding: Rounding | null;
  minListValue: number | null;
  maxListValue: number | null;
};

export type Suggestion = {
  byFoodCost: number | null;
  byMargin: number | null;
  toRecover: number | null;
  recommended: number | null;
  conflict: string | null;
};

export const MAX_CONFLICT = "La política pide más que el precio máximo: se sugiere el máximo.";

// Precios de carta sugeridos, con IVA y redondeados: por food cost objetivo, por contribución mínima, para recuperar
// el food cost que tenía al fijar el precio, y el recomendado (el mayor, acotado por el mínimo y el máximo).
export function suggestedListValues(i: SuggestionInput): Suggestion {
  const gross = i.vatCondition == null ? null : i.vatCondition === "registered" ? 1 + i.vatRate : 1;
  const byFoodCost =
    gross != null &&
    i.cost != null &&
    i.cost > 0 &&
    i.targetFoodCostRate != null &&
    i.targetFoodCostRate > 0
      ? roundListValue((i.cost / i.targetFoodCostRate) * gross, i.rounding)
      : null;
  const byMargin =
    gross != null &&
    i.cost != null &&
    i.minMargin != null &&
    i.variableRate != null &&
    i.packaging != null &&
    i.variableRate < 1
      ? roundListValue(
          ((i.cost + i.minMargin + i.packaging) / (1 - i.variableRate)) * gross,
          i.rounding,
        )
      : null;
  const toRecover =
    gross != null &&
    i.cost != null &&
    i.cost > 0 &&
    i.costAtSet != null &&
    i.costAtSet > 0 &&
    i.netAtSet != null &&
    i.netAtSet > 0 &&
    i.cost > i.costAtSet
      ? roundListValue(((i.cost * i.netAtSet) / i.costAtSet) * gross, i.rounding)
      : null;
  const best = Math.max(byFoodCost ?? 0, byMargin ?? 0, toRecover ?? 0) || null;
  let recommended = best;
  let conflict: string | null = null;
  if (best != null && i.maxListValue != null && best > i.maxListValue) {
    recommended = i.maxListValue;
    conflict = MAX_CONFLICT;
  } else if (best != null && i.minListValue != null && best < i.minListValue) {
    recommended = i.minListValue;
  }
  return { byFoodCost, byMargin, toRecover, recommended, conflict };
}

// Food cost ponderado: costo vendido sobre venta neta; nunca el promedio de los porcentajes (caso 6).
export function weightedFoodCost(
  rows: { cost: number; net: number; quantity: number }[],
): number | null {
  const sales = rows.reduce((a, r) => a + r.net * r.quantity, 0);
  if (sales <= 0) return null;
  return round(rows.reduce((a, r) => a + r.cost * r.quantity, 0) / sales, 6);
}
