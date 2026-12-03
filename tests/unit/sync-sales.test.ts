import { describe, expect, it, vi } from "vitest";

import { fileSource, fileTickets } from "@/supabase/functions/sync-sales/file";
import {
  NIGHT_QUERIES_PER_STORE,
  TAPTAPCHEF_URL,
  classifyResponse,
  nightMinutes,
  requestBody,
  taptapchefSource,
} from "@/supabase/functions/sync-sales/source";

// La función que trae las ventas del POS (ADR-0077): qué se pide, cómo se lee la respuesta y que la clave nunca se
// filtre. Nunca se llama a la API real: el fetch es simulado.
const SECRET = "x9Q-prueba-inexistente-1234567890abcdef";

function fakeFetch(status: number, body: unknown, raw = false) {
  return vi.fn(
    async () =>
      new Response(raw ? String(body) : JSON.stringify(body), {
        status,
        headers: { "content-type": raw ? "text/plain" : "application/json" },
      }),
  );
}

describe("lo que se le pide al POS", () => {
  it("lleva tienda, tabla y fecha", () => {
    expect(requestBody({ store: "t1", table: "tickets", date: "2026-12-02", shift: null })).toEqual(
      { tienda: "t1", tabla: "tickets", fecha: "2026-12-02" },
    );
  });
  it("con turno, manda el turno y no la fecha (numérico si es un número)", () => {
    expect(requestBody({ store: "t1", table: "ventas", date: "2026-12-02", shift: "42" })).toEqual({
      tienda: "t1",
      tabla: "ventas",
      turnoid: 42,
    });
    expect(requestBody({ store: "t1", table: "ventas", date: null, shift: "T-9" })).toEqual({
      tienda: "t1",
      tabla: "ventas",
      turnoid: "T-9",
    });
  });
  it("productosweb no lleva fecha ni turno", () => {
    expect(
      requestBody({ store: "t1", table: "productosweb", date: "2026-12-02", shift: "1" }),
    ).toEqual({ tienda: "t1", tabla: "productosweb" });
  });
});

describe("cómo se lee la respuesta", () => {
  it("un JSON sin error es una respuesta buena", () => {
    expect(classifyResponse(200, { tickets: [] })).toEqual({
      result: "ok",
      httpStatus: 200,
      payload: { tickets: [] },
    });
  });
  it("el límite de consultas no es una falla", () => {
    expect(classifyResponse(429, { status: "error", msg: "Ratelimit superado" }).result).toBe(
      "rate_limited",
    );
    expect(classifyResponse(200, { status: "error", msg: "Rate limit superado" }).result).toBe(
      "rate_limited",
    );
  });
  it("la credencial o el local no autorizado no se reintentan", () => {
    expect(classifyResponse(401, null).result).toBe("unauthorized");
    expect(classifyResponse(403, {}).result).toBe("unauthorized");
    expect(classifyResponse(400, { status: "error", msg: "No autorizado" }).result).toBe(
      "unauthorized",
    );
    expect(classifyResponse(400, { status: "error", msg: "Credencial inválida" }).result).toBe(
      "unauthorized",
    );
  });
  it("otro error se guarda con su mensaje", () => {
    expect(classifyResponse(400, { status: "error", msg: "Tabla inexistente" })).toEqual({
      result: "error",
      httpStatus: 400,
      message: "Tabla inexistente",
    });
    expect(classifyResponse(500, {})).toEqual({
      result: "error",
      httpStatus: 500,
      message: "Error del POS (HTTP 500)",
    });
  });
  it("una respuesta que no es JSON es un error, aunque venga con 200", () => {
    expect(classifyResponse(200, null)).toEqual({
      result: "error",
      httpStatus: 200,
      message: "Respuesta que no es JSON (HTTP 200)",
    });
    expect(classifyResponse(200, [1, 2]).result).toBe("error");
  });
});

describe("la fuente TapTapChef", () => {
  it("sin clave no llama a nada", async () => {
    const f = fakeFetch(200, { tickets: [] });
    const out = await taptapchefSource("", f).fetch({
      store: "t1",
      table: "tickets",
      date: "2026-12-02",
      shift: null,
    });
    expect(out.result).toBe("no_credential");
    expect(f).not.toHaveBeenCalled();
  });
  it("hace un POST con la clave en x-api-secret y el cuerpo de la consulta", async () => {
    const f = fakeFetch(200, { tickets: [{ ticketid: "1" }] });
    const out = await taptapchefSource(SECRET, f).fetch({
      store: "t1",
      table: "tickets",
      date: "2026-12-02",
      shift: null,
    });
    expect(out.result).toBe("ok");
    expect(f).toHaveBeenCalledTimes(1);
    const [url, init] = f.mock.calls[0] as unknown as [string, RequestInit];
    expect(url).toBe(TAPTAPCHEF_URL);
    expect(init.method).toBe("POST");
    expect((init.headers as Record<string, string>)["x-api-secret"]).toBe(SECRET);
    expect(JSON.parse(String(init.body))).toEqual({
      tienda: "t1",
      tabla: "tickets",
      fecha: "2026-12-02",
    });
  });
  it("la clave nunca queda en el mensaje de error", async () => {
    const echo = fakeFetch(400, { status: "error", msg: `Tabla mala para ${SECRET}` });
    const a = await taptapchefSource(SECRET, echo).fetch({
      store: "t1",
      table: "tickets",
      date: "2026-12-02",
      shift: null,
    });
    expect(a.result).toBe("error");
    expect(JSON.stringify(a)).not.toContain(SECRET);

    const broken = vi.fn(async () => {
      throw new Error(`no se pudo conectar con ${SECRET}`);
    });
    const b = await taptapchefSource(SECRET, broken).fetch({
      store: "t1",
      table: "tickets",
      date: "2026-12-02",
      shift: null,
    });
    expect(b.result).toBe("error");
    expect(JSON.stringify(b)).not.toContain(SECRET);
    expect(JSON.stringify(b)).toContain("[oculto]");
  });
  it("la clave se tapa antes de cortar el mensaje (aunque quede justo en el corte)", async () => {
    const msg = `${"x".repeat(190)} ${SECRET}`;
    const out = await taptapchefSource(SECRET, fakeFetch(400, { status: "error", msg })).fetch({
      store: "t1",
      table: "tickets",
      date: "2026-12-02",
      shift: null,
    });
    expect(out.result).toBe("error");
    expect(JSON.stringify(out)).not.toContain(SECRET.slice(0, 8));
  });
  it("una respuesta buena que trae la clave no se guarda", async () => {
    const out = await taptapchefSource(
      SECRET,
      fakeFetch(200, { tickets: [], eco: { "x-api-secret": SECRET } }),
    ).fetch({ store: "t1", table: "tickets", date: "2026-12-02", shift: null });
    expect(out).toEqual({
      result: "error",
      httpStatus: 200,
      message: "La respuesta del POS traía la clave: no se guardó",
    });
  });
  it("no sigue redirecciones (la clave no viaja a otro servidor)", async () => {
    const f = fakeFetch(200, { tickets: [] });
    await taptapchefSource(SECRET, f).fetch({
      store: "t1",
      table: "tickets",
      date: "2026-12-02",
      shift: null,
    });
    const [, init] = f.mock.calls[0] as unknown as [string, RequestInit];
    expect(init.redirect).toBe("error");
  });
  it("una respuesta que no es JSON es un error", async () => {
    const out = await taptapchefSource(SECRET, fakeFetch(502, "Bad gateway", true)).fetch({
      store: "t1",
      table: "tickets",
      date: "2026-12-02",
      shift: null,
    });
    expect(out).toEqual({
      result: "error",
      httpStatus: 502,
      message: "Respuesta que no es JSON (HTTP 502)",
    });
  });
});

describe("la fuente «archivo» (ventas inventadas)", () => {
  it("devuelve siempre lo mismo para la misma tienda y fecha", () => {
    expect(fileTickets("demo-pce", "2026-12-02")).toEqual(fileTickets("demo-pce", "2026-12-02"));
    expect(fileTickets("demo-pce", "2026-12-02")).not.toEqual(
      fileTickets("demo-pce", "2026-12-03"),
    );
  });
  it("trae de 4 a 8 tickets de la noche anterior, que llegan esa madrugada", () => {
    const rows = fileTickets("demo-pce", "2026-12-02");
    expect(rows.length).toBeGreaterThanOrEqual(4);
    expect(rows.length).toBeLessThanOrEqual(8);
    for (const r of rows) {
      expect(String(r.ticketdate).startsWith("2026-12-01T")).toBe(true);
      expect(r.uploaddate).toBe("2026-12-02T01:05:00-03:00");
    }
    expect(new Set(rows.map((r) => r.ticketid)).size).toBe(rows.length);
  });
  it("las otras tablas vuelven vacías", async () => {
    const out = await fileSource().fetch({
      store: "demo-pce",
      table: "ventas",
      date: "2026-12-02",
      shift: null,
    });
    expect(out).toEqual({ result: "ok", httpStatus: 200, payload: { ventas: [] } });
  });
});

describe("cuánto lleva la noche", () => {
  it("9 consultas por local, al ritmo de la credencial", () => {
    expect(NIGHT_QUERIES_PER_STORE).toBe(9);
    expect(nightMinutes(4, 60)).toBe(36);
    expect(nightMinutes(4, 10)).toBe(6);
    expect(nightMinutes(0, 60)).toBe(0);
  });
});
