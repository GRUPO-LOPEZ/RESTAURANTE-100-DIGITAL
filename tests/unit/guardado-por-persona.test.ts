import { readFileSync, readdirSync, statSync } from "node:fs";
import { join } from "node:path";
import { describe, expect, it } from "vitest";

// ADR-0090: lo guardado en memoria es solo por persona («use cache: private»). Nunca compartido mientras la lectura
// dependa de la RLS, y nunca la sesión, el bloqueo, los avisos ni los costos.
const files = (dir: string): string[] =>
  readdirSync(dir).flatMap((name) => {
    const path = join(dir, name).replaceAll("\\", "/");
    if (statSync(path).isDirectory()) return name === "node_modules" ? [] : files(path);
    return /\.tsx?$/.test(name) ? [path] : [];
  });
const sources = [...files("app"), ...files("lib"), ...files("components")].map((path) => ({
  path,
  src: readFileSync(path, "utf8"),
}));

// El cuerpo de una función exportada, hasta la próxima declaración de primer nivel.
function body(src: string, name: string): string | null {
  const start = src.search(new RegExp(`(function|const) ${name}\\b`));
  if (start < 0) return null;
  const next = src.slice(start + 1).search(/\n(export |async function |function |const )/);
  return next < 0 ? src.slice(start) : src.slice(start, start + 1 + next);
}

describe("guardado por persona (ADR-0090)", () => {
  it("nunca «use cache» compartido: solo «use cache: private»", () => {
    const shared = sources
      .filter(({ src }) => /["']use cache(?!: private)["':]/.test(src))
      .map(({ path }) => path);
    expect(shared).toEqual([]);
  });

  it("no guarda la sesión, el bloqueo, los avisos ni los costos", () => {
    const forbidden = [
      ["lib/auth/session.ts", "getMySession"],
      ["lib/auth/session.ts", "requireOperable"],
      ["lib/data.ts", "getUnreadCount"],
      ["lib/data.ts", "getAccountNotices"],
    ] as const;
    for (const [path, name] of forbidden) {
      const fn = body(readFileSync(path, "utf8"), name);
      expect(fn, `${name} existe`).not.toBeNull();
      expect(fn, `${name} no se guarda`).not.toContain("use cache");
    }
    const costs = sources.filter(
      ({ path, src }) => /lib\/(costs|menu|purchasing)/.test(path) && src.includes("use cache"),
    );
    expect(costs.map((c) => c.path)).toEqual([]);
  });

  it("lo guardado lleva su etiqueta y su tiempo, y nunca usa la clave service_role", () => {
    const cached = sources.filter(({ src }) => src.includes('"use cache: private"'));
    expect(cached.length).toBeGreaterThan(0);
    for (const { path, src } of cached) {
      expect(src, `${path}: cacheTag`).toContain("cacheTag(");
      expect(src, `${path}: cacheLife`).toContain("cacheLife(");
      expect(src, `${path}: sin service_role`).not.toMatch(/service_role|SERVICE_ROLE/);
    }
  });

  // Next prohíbe connection() dentro de lo privado (y createClient lo llama): la base se lee con
  // createPrivateCacheClient, con la misma sesión y la misma clave pública.
  it("lo guardado lee la base con createPrivateCacheClient, nunca con createClient", () => {
    for (const { path, src } of sources) {
      for (const body of src.split('"use cache: private"').slice(1)) {
        const fn = body.split(/\nexport |\nasync function |\nfunction /)[0] ?? "";
        expect(fn, `${path}: createClient dentro de lo guardado`).not.toMatch(/\bcreateClient\(/);
        expect(fn, `${path}: connection() dentro de lo guardado`).not.toMatch(/\bconnection\(/);
      }
    }
  });
});
