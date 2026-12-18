import { readFileSync, readdirSync, statSync } from "node:fs";
import { join } from "node:path";
import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";

import { PageSkeleton } from "@/components/ui/skeleton";

// Prompt 2 de las mejoras del sistema: mientras llegan los datos, la pantalla muestra su forma.
describe("PageSkeleton", () => {
  for (const kind of ["panel", "sheet", "list", "table", "form"] as const) {
    it(`«${kind}» se anuncia como ocupado y dice «Cargando…» a los lectores de pantalla`, () => {
      const html = renderToStaticMarkup(createElement(PageSkeleton, { kind }));
      expect(html).toContain('role="status"');
      expect(html).toContain('aria-busy="true"');
      expect(html).toContain(`data-skeleton="${kind}"`);
      expect(html).toContain('<span class="sr-only">Cargando…</span>');
      // Los bloques grises no se leen: solo el texto de arriba.
      expect(html).toContain('aria-hidden="true"');
    });
  }

  it("solo usa tokens y el pulso se apaga con «reducir movimiento»", () => {
    const src = readFileSync("components/ui/skeleton.tsx", "utf8");
    expect(src).not.toMatch(
      /#[0-9a-f]{3,6}\b|rgb\(|\b(bg|text|border)-(gray|slate|zinc|neutral|blue)-\d/i,
    );
    expect(src).toContain("motion-reduce:animate-none");
  });
});

// Cada pantalla de trabajo usa su esqueleto en la carga principal: si una nueva se olvida, esta prueba avisa.
describe("pantallas con esqueleto", () => {
  const SIN_ESQUELETO = new Set([
    "app/bloqueada/page.tsx",
    "app/ingresar/doble-verificacion/page.tsx",
    "app/sin-permiso/page.tsx",
    "app/precios-y-carta/cartas/[id]/imprimir/page.tsx",
  ]);
  const pages = (dir: string): string[] =>
    readdirSync(dir).flatMap((name) => {
      const path = join(dir, name).replaceAll("\\", "/");
      if (statSync(path).isDirectory()) return pages(path);
      return name === "page.tsx" ? [path] : [];
    });

  it("toda pantalla con AppShell y carga tiene un Loading con kind", () => {
    const missing = pages("app").filter((p) => {
      if (SIN_ESQUELETO.has(p)) return false;
      const src = readFileSync(p, "utf8");
      return (
        src.includes("<AppShell") && src.includes("<Loading") && !src.includes("<Loading kind=")
      );
    });
    expect(missing).toEqual([]);
  });
});
