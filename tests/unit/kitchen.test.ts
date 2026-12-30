import { describe, expect, it } from "vitest";

import { PARAMETER_LABELS, parseThreshold, thresholdText, warnClashes } from "@/lib/kitchen";

describe("las temperaturas de cocina (ADR-0100)", () => {
  it("lee números con coma y negativos; vacío es vacío y lo demás no vale", () => {
    expect(parseThreshold("74")).toBe(74);
    expect(parseThreshold(" -18 ")).toBe(-18);
    expect(parseThreshold("4,5")).toBe(4.5);
    expect(parseThreshold("")).toBeNull();
    expect(parseThreshold("4°")).toBeUndefined();
    expect(thresholdText(4.5)).toBe("4,5");
  });

  it("«Atención desde» queda del lado permitido del límite", () => {
    // Mínimo 74: avisar desde 76 está bien; desde 73, no. Máximo 5: desde 4 está bien; desde 6, no.
    expect(warnClashes("min", 74, 76)).toBe(false);
    expect(warnClashes("min", 74, 73)).toBe(true);
    expect(warnClashes("max", 5, 4)).toBe(false);
    expect(warnClashes("max", 5, 6)).toBe(true);
  });

  it("tiene nombre para los 16 límites", () => {
    expect(Object.keys(PARAMETER_LABELS)).toHaveLength(16);
  });
});
