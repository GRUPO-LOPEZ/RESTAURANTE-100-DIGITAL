import { describe, expect, it } from "vitest";

import {
  STORE_STATUS,
  dateTimeAr,
  olderThanHours,
  parseStaleHours,
  queueMinutes,
  shortWhen,
  storeCodeError,
  syncChanges,
  syncSummary,
  type SyncDraft,
} from "@/lib/sales";

// La pestaña Ventas (ADR-0077): los estados en palabras, los indicadores y lo que se manda a guardar.
const saved: SyncDraft = {
  interval: "60",
  day: "4",
  staleHours: "24",
  channels: { m1: "c1", m2: "" },
  stores: { r1: { code: "demo-pce", active: true }, r2: { code: "", active: false } },
};

describe("los estados de cada local", () => {
  it("todos tienen palabra, y ninguno sin datos se muestra como positivo", () => {
    for (const s of Object.values(STORE_STATUS)) expect(s.label.length).toBeGreaterThan(0);
    expect(STORE_STATUS.ok.tone).toBe("ok");
    expect(STORE_STATUS.no_store.tone).toBe("none");
    expect(STORE_STATUS.never.tone).toBe("warn");
    expect(STORE_STATUS.stale.tone).toBe("bad");
    expect(STORE_STATUS.failing.tone).toBe("bad");
  });
});

describe("los indicadores", () => {
  it("cuenta los locales al día, los que fallan y las consultas fallidas", () => {
    expect(
      syncSummary([
        { status: "ok", failed: 0 },
        { status: "stale", failed: 0 },
        { status: "failing", failed: 2 },
        { status: "no_store", failed: 0 },
        { status: "inactive", failed: 1 },
      ]),
    ).toEqual({ total: 5, ok: 1, bad: 2, pending: 2, syncing: 3, failed: 3 });
  });
  it("sin locales, todo en cero", () => {
    expect(syncSummary([])).toEqual({
      total: 0,
      ok: 0,
      bad: 0,
      pending: 0,
      syncing: 0,
      failed: 0,
    });
  });
  it("la cola se vacía al ritmo de la credencial", () => {
    expect(queueMinutes(9, 60)).toBe(9);
    expect(queueMinutes(9, 10)).toBe(2);
    expect(queueMinutes(0, 60)).toBe(0);
  });
  it("una fecha más vieja que el plazo está vencida", () => {
    const now = Date.parse("2026-12-03T12:00:00Z");
    expect(olderThanHours("2026-12-02T11:00:00Z", 24, now)).toBe(true);
    expect(olderThanHours("2026-12-02T13:00:00Z", 24, now)).toBe(false);
  });
  it("la última sincronización, corta: hoy, ayer o el día", () => {
    const now = Date.parse("2026-12-03T15:00:00Z");
    expect(shortWhen("2026-12-03T17:30:00Z", now)).toBe("hoy 14:30");
    expect(shortWhen("2026-12-03T01:10:00Z", now)).toBe("ayer 22:10");
    expect(shortWhen("2026-12-01T15:00:00Z", now)).toBe("01/12");
  });
  it("las fechas, en dd/mm/aaaa y hora de la Argentina", () => {
    expect(dateTimeAr("2026-12-03T01:05:00Z")).toBe("02/12/2026, 22:05");
  });
});

describe("lo que se guarda", () => {
  it("sin cambios, no manda nada", () => {
    expect(syncChanges(saved, saved)).toEqual({ count: 0, errors: [], changes: {} });
  });
  it("manda solo lo que cambió, con los números como números", () => {
    const draft: SyncDraft = {
      ...saved,
      interval: "10",
      staleHours: "48",
      channels: { m1: "c1", m2: "c2" },
      stores: { ...saved.stores, r2: { code: " pno-1 ", active: true } },
    };
    expect(syncChanges(saved, draft)).toEqual({
      count: 4,
      errors: [],
      changes: {
        settings: { interval_seconds: 10, stale_after_hours: 48 },
        channel_map: [{ id: "m2", channel_id: "c2" }],
        stores: [{ restaurant_id: "r2", store_code: "pno-1", is_active: true }],
      },
    });
  });
  it("quitar el canal manda null, y vaciar el ID de tienda lo da de baja", () => {
    const draft: SyncDraft = {
      ...saved,
      channels: { m1: "", m2: "" },
      stores: { ...saved.stores, r1: { code: "", active: true } },
    };
    expect(syncChanges(saved, draft).changes).toEqual({
      channel_map: [{ id: "m1", channel_id: null }],
      stores: [{ restaurant_id: "r1", store_code: "", is_active: true }],
    });
  });
  it("avisa lo que no es válido", () => {
    const draft: SyncDraft = {
      ...saved,
      staleHours: "5",
      stores: { ...saved.stores, r2: { code: "mal código", active: true } },
    };
    expect(syncChanges(saved, draft).errors).toEqual([
      "Las horas para darlo por vencido van de 6 a 168.",
      "ID de tienda: Solo letras, números, guiones y puntos (hasta 64).",
    ]);
  });
  it("el ID de tienda y las horas, con las mismas reglas que la base", () => {
    expect(storeCodeError("")).toBeNull();
    expect(storeCodeError("demo_pce.1-a")).toBeNull();
    expect(storeCodeError("-empieza-con-guion")).not.toBeNull();
    expect(storeCodeError("x".repeat(65))).not.toBeNull();
    expect(parseStaleHours("6")).toBe(6);
    expect(parseStaleHours("168")).toBe(168);
    expect(parseStaleHours("169")).toBeUndefined();
    expect(parseStaleHours("12.5")).toBeUndefined();
  });
});
