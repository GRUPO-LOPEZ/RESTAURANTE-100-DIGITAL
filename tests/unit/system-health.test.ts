import { describe, expect, it } from "vitest";

import {
  HEALTH_STATE,
  agoLabel,
  everyLabel,
  healthDetail,
  healthMetrics,
  sortHealth,
  type HealthRow,
  type HealthState,
} from "@/lib/system-health";

const NOW = new Date("2027-01-20T12:00:00Z");

function row(patch: Partial<HealthRow> & { state: HealthState }): HealthRow {
  return {
    code: "tarea",
    name: "Tarea",
    everySeconds: 3600,
    lastOkAt: null,
    lastFailedAt: null,
    lastMessage: null,
    backlogCount: 0,
    backlogSince: null,
    registered: true,
    ...patch,
  };
}

describe("Salud del sistema", () => {
  it("cada estado lleva su palabra, y «Sin datos» nunca es verde", () => {
    expect(HEALTH_STATE.ok.label).toBe("Al día");
    expect(HEALTH_STATE.warn.label).toBe("Atención");
    expect(HEALTH_STATE.bad.label).toBe("Crítico");
    expect(HEALTH_STATE.none.label).toBe("Sin datos");
    expect(HEALTH_STATE.none.status).toBe("none");
  });

  it("dice cada cuánto corre", () => {
    expect(everyLabel(60)).toBe("Cada minuto");
    expect(everyLabel(3600)).toBe("Cada hora");
    expect(everyLabel(86400)).toBe("Todos los días");
    expect(everyLabel(2678400)).toBe("Una vez por mes");
    expect(everyLabel(1200)).toBe("Cada 20 minutos");
    expect(everyLabel(0)).toBe("Sin plazo definido");
  });

  it("dice hace cuánto", () => {
    expect(agoLabel("2027-01-20T11:59:30Z", NOW)).toBe("hace instantes");
    expect(agoLabel("2027-01-20T11:55:00Z", NOW)).toBe("hace 5 min");
    expect(agoLabel("2027-01-20T09:00:00Z", NOW)).toBe("hace 3 h");
    expect(agoLabel("2027-01-17T12:00:00Z", NOW)).toBe("hace 3 días");
    expect(agoLabel("2027-01-21T12:00:00Z", NOW)).toBe("hace instantes");
  });

  it("explica qué pasa con cada tarea", () => {
    expect(healthDetail(row({ state: "ok", lastOkAt: "2027-01-20T11:50:00Z" }), NOW)).toBe("");
    expect(healthDetail(row({ state: "none" }), NOW)).toBe("Todavía no corrió.");
    expect(healthDetail(row({ state: "none", registered: false }), NOW)).toContain(
      "Nadie anotó cada cuánto",
    );
    expect(
      healthDetail(
        row({
          state: "bad",
          lastOkAt: "2027-01-20T08:00:00Z",
          lastFailedAt: "2027-01-20T11:00:00Z",
          lastMessage: "timeout",
        }),
        NOW,
      ),
    ).toBe("Falló hace 1 h: timeout.");
    expect(
      healthDetail(
        row({ state: "bad", lastFailedAt: "2027-01-20T11:00:00Z", lastMessage: null }),
        NOW,
      ),
    ).toBe("Falló hace 1 h: sin detalle.");
    expect(
      healthDetail(
        row({
          state: "bad",
          lastOkAt: "2027-01-20T11:50:00Z",
          backlogCount: 2,
          backlogSince: "2027-01-20T11:00:00Z",
        }),
        NOW,
      ),
    ).toBe("2 mails sin salir desde hace 1 h.");
    expect(healthDetail(row({ state: "warn", lastOkAt: "2027-01-20T09:00:00Z" }), NOW)).toBe(
      "Anduvo bien por última vez hace 3 h.",
    );
  });

  it("una falla vieja, después de una corrida buena, no se cuenta como la última", () => {
    expect(
      healthDetail(
        row({
          state: "warn",
          lastOkAt: "2027-01-20T09:00:00Z",
          lastFailedAt: "2027-01-20T08:00:00Z",
          lastMessage: "viejo",
        }),
        NOW,
      ),
    ).toBe("Anduvo bien por última vez hace 3 h.");
  });

  it("ordena lo crítico primero y después por nombre", () => {
    const sorted = sortHealth([
      row({ code: "a", name: "Zeta", state: "ok" }),
      row({ code: "b", name: "Beta", state: "none" }),
      row({ code: "c", name: "Alfa", state: "bad" }),
      row({ code: "d", name: "Gamma", state: "warn" }),
      row({ code: "e", name: "Álamo", state: "ok" }),
    ]);
    expect(sorted.map((r) => r.code)).toEqual(["c", "d", "b", "e", "a"]);
  });

  it("los 4 indicadores cuentan por estado y un cero real es bueno", () => {
    const metrics = healthMetrics([
      row({ state: "ok" }),
      row({ state: "ok" }),
      row({ state: "none" }),
    ]);
    expect(metrics.map((m) => [m.key, m.value])).toEqual([
      ["ok", 2],
      ["warn", 0],
      ["bad", 0],
      ["none", 1],
    ]);
    expect(metrics.every((m) => m.total === 3)).toBe(true);
    expect(metrics[2]).toMatchObject({ status: "ok", statusLabel: "Ninguna crítica" });
    expect(metrics[3]).toMatchObject({ status: "none", statusLabel: "Sin datos" });
  });

  it("nunca dice «Todas al día» sin tareas ni con alguna sin datos", () => {
    expect(healthMetrics([])[0]).toMatchObject({ value: 0, total: 0, status: "none" });
    expect(healthMetrics([])[0]?.statusLabel).not.toBe("Todas al día");
    expect(healthMetrics([row({ state: "ok" }), row({ state: "none" })])[0]?.statusLabel).toBe(
      "Al día",
    );
    expect(healthMetrics([row({ state: "ok" })])[0]?.statusLabel).toBe("Todas al día");
  });

  it("lo crítico se ve rojo con su palabra", () => {
    const [, , bad] = healthMetrics([row({ state: "bad" })]);
    expect(bad).toMatchObject({ value: 1, status: "bad", statusLabel: "Crítico" });
  });
});
