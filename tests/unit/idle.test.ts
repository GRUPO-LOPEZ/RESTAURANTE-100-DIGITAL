import { describe, expect, it } from "vitest";

import { IDLE_MS, isIdle, parseActivity, safeReturn } from "@/lib/auth/idle";

// Bloqueo a las 8 horas sin uso (ADR-0084).
describe("bloqueo por falta de uso", () => {
  const now = Date.parse("2026-12-09T20:00:00Z");

  it("bloquea desde las 8 horas, no antes", () => {
    expect(IDLE_MS).toBe(8 * 60 * 60 * 1000);
    expect(isIdle(now - (8 * 60 - 1) * 60_000, now)).toBe(false);
    expect(isIdle(now - 8 * 60 * 60_000, now)).toBe(true);
  });

  it("sin marca o con una marca rota no bloquea: empieza a contar", () => {
    expect(isIdle(parseActivity(undefined), now)).toBe(false);
    expect(isIdle(parseActivity("ayer"), now)).toBe(false);
    expect(isIdle(parseActivity("-5"), now)).toBe(false);
    expect(parseActivity(String(now))).toBe(now);
  });

  it("después de desbloquear vuelve solo a una pantalla de la app", () => {
    expect(safeReturn("/compras/pagos")).toBe("/compras/pagos");
    expect(safeReturn("//otro.sitio")).toBe("/");
    expect(safeReturn("https://otro.sitio")).toBe("/");
    expect(safeReturn("/bloqueada")).toBe("/");
    expect(safeReturn(undefined)).toBe("/");
  });
});
