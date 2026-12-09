import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { describe, expect, it } from "vitest";

import { MENU_ACCESS, menuAccess } from "@/lib/auth/menu-access";

// Pantalla «Sin permiso» (ADR-0084): cada menú dice su pantalla y permisos que existen en la base.
describe("pantallas y permisos", () => {
  const dir = join(process.cwd(), "supabase", "migrations");
  const sql = readdirSync(dir)
    .filter((f) => f.endsWith(".sql"))
    .map((f) => readFileSync(join(dir, f), "utf8"))
    .join("\n");

  it("cada permiso nombrado existe en core.permissions", () => {
    const codes = new Set(Object.values(MENU_ACCESS).flatMap((a) => a.permissions));
    const missing = [...codes].filter((c) => !sql.includes(`'${c}'`));
    expect(missing).toEqual([]);
  });

  it("cada pantalla tiene nombre y al menos un permiso", () => {
    for (const a of Object.values(MENU_ACCESS)) {
      expect(a.screen.trim()).not.toBe("");
      expect(a.permissions.length).toBeGreaterThan(0);
    }
  });

  it("una pantalla desconocida no se inventa", () => {
    expect(menuAccess("payments")?.screen).toBe("Pagos");
    expect(menuAccess("toString")).toBeNull();
    expect(menuAccess("nada")).toBeNull();
    expect(menuAccess(undefined)).toBeNull();
  });
});
