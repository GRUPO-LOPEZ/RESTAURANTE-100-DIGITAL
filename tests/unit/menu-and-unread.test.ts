import { beforeEach, describe, expect, it, vi } from "vitest";
import { readFileSync } from "node:fs";

import { createClient, createPrivateCacheClient } from "@/lib/supabase/server";

// Prompt 1 de las mejoras del sistema: el menú en una sola consulta y el contador de avisos sin falso cero.
vi.mock("@/lib/supabase/server", () => ({
  createClient: vi.fn(),
  createPrivateCacheClient: vi.fn(),
}));
// Lo guardado por persona (ADR-0090) solo existe dentro de Next: acá, etiquetas y tiempos no hacen nada.
vi.mock("next/cache", () => ({ cacheTag: vi.fn(), cacheLife: vi.fn(), updateTag: vi.fn() }));
vi.mock("react", async (orig) => ({
  ...(await orig<typeof import("react")>()),
  cache: <T>(fn: T) => fn,
}));

type Result = { data?: unknown; error?: unknown; count?: number | null };

// Un cliente de mentira: cada consulta termina en la misma respuesta.
function fakeClient(result: Result) {
  const rpc = vi.fn(async () => result);
  const chain: Record<string, unknown> = {};
  for (const m of ["from", "select", "is"]) chain[m] = vi.fn(() => chain);
  chain.then = (ok: (r: Result) => unknown) => Promise.resolve(result).then(ok);
  const client = { schema: vi.fn(() => ({ rpc, from: chain.from })) };
  vi.mocked(createClient).mockResolvedValue(
    client as unknown as Awaited<ReturnType<typeof createClient>>,
  );
  vi.mocked(createPrivateCacheClient).mockResolvedValue(
    client as unknown as Awaited<ReturnType<typeof createPrivateCacheClient>>,
  );
  return { rpc };
}

describe("getMenus", () => {
  beforeEach(() => vi.resetModules());

  it("pregunta todo en una sola llamada", async () => {
    const { rpc } = fakeClient({
      data: { anywhere: { "users.view": true }, group_wide: {} },
      error: null,
    });
    const { getMenus } = await import("@/lib/auth/session");
    const menus = await getMenus();
    expect(rpc).toHaveBeenCalledTimes(1);
    expect(rpc.mock.calls[0]).toEqual(["my_menu_permissions", expect.any(Object)]);
    expect(menus.users).toBe(true);
    expect(menus.invite).toBe(false);
  });

  it("si la base falla, no muestra ningún menú", async () => {
    fakeClient({ data: null, error: { message: "caída" } });
    const { getMenus } = await import("@/lib/auth/session");
    const menus = await getMenus();
    expect(Object.values(menus).every((v) => v === false)).toBe(true);
  });

  it("si la respuesta no es válida, no muestra ningún menú", async () => {
    fakeClient({ data: { anywhere: "todo" }, error: null });
    const { getMenus } = await import("@/lib/auth/session");
    const menus = await getMenus();
    expect(Object.values(menus).every((v) => v === false)).toBe(true);
  });
});

describe("getUnreadCount", () => {
  beforeEach(() => vi.resetModules());

  it("si la lectura falla, devuelve null y no 0", async () => {
    fakeClient({ count: null, error: { message: "caída" } });
    const { getUnreadCount } = await import("@/lib/data");
    expect(await getUnreadCount()).toBeNull();
  });

  it("sin avisos, devuelve 0", async () => {
    fakeClient({ count: 0, error: null });
    const { getUnreadCount } = await import("@/lib/data");
    expect(await getUnreadCount()).toBe(0);
  });
});

// La pgTAP 463 compara la función con las mismas listas que pide el menú: si se agrega un permiso a una y no a la
// otra, la prueba de la base deja de cubrirlo.
describe("listas del menú", () => {
  const quoted = (text: string) =>
    [...text.matchAll(/["']([a-z_]+\.[a-z_]+)["']/g)].map((m) => m[1]).sort();
  const between = (text: string, from: string, to: string) => {
    const start = text.indexOf(from);
    return text.slice(start, text.indexOf(to, start));
  };

  it("session.ts y la pgTAP 463 piden los mismos permisos", () => {
    const ts = readFileSync("lib/auth/session.ts", "utf8");
    const sql = readFileSync("supabase/tests/463_my_menu_permissions.test.sql", "utf8");
    const tsAnywhere = quoted(between(ts, "const ANYWHERE", "] as const"));
    const tsGroup = quoted(between(ts, "const GROUP_WIDE", "] as const"));
    expect(tsAnywhere.length).toBeGreaterThan(30);
    expect(quoted(between(sql, "pg_temp.anywhere()", "$$;"))).toEqual(tsAnywhere);
    expect(quoted(between(sql, "pg_temp.group_wide()", "$$;"))).toEqual(tsGroup);
  });
});

// Con la lectura de avisos fallida, la barra y el celular muestran «—»: nunca nada, que parecería «sin avisos».
describe("navegación con avisos que no se pudieron leer", () => {
  it("marca el acceso de avisos como desconocido y no pone número", async () => {
    const { mobileItems, navGroups } = await import("@/lib/nav");
    const all = new Proxy({}, { get: () => true }) as Parameters<typeof mobileItems>[0];
    const mobile = mobileItems(all, null);
    expect(mobile.some((i) => i.noticesUnknown)).toBe(true);
    expect(mobile.some((i) => i.count !== undefined)).toBe(false);
    const desk = navGroups(all, null).flatMap((g) => g.items);
    expect(desk.some((i) => i.noticesUnknown)).toBe(true);
    expect(mobileItems(all, 3).some((i) => i.noticesUnknown)).toBe(false);
  });
});
