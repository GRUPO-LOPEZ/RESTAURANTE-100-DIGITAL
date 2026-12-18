import { existsSync, readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";

// Prompt 8 de las mejoras del sistema: docs/estado.md se lee al empezar cada sesión. Solo lo vigente, por debajo de
// 200 líneas; lo terminado pasa sin cambios a docs/historia/.
describe("docs/estado.md corto", () => {
  it("tiene menos de 200 líneas", () => {
    const lines = readFileSync("docs/estado.md", "utf8").split("\n").length;
    expect(lines, "pasá lo terminado a docs/historia/").toBeLessThan(200);
  });

  it("enlaza a la historia, que existe", () => {
    expect(readFileSync("docs/estado.md", "utf8")).toContain("historia/estado-hasta-2026-12.md");
    expect(existsSync("docs/historia/estado-hasta-2026-12.md")).toBe(true);
  });
});
