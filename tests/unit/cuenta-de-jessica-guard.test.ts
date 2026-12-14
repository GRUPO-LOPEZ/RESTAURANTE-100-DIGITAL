// C6: la cuenta de Jessica en staging. Falla si el script aparece en un flujo que no sea el de staging, en una migración
// o en el seed, si pierde la protección de «solo la base ficticia» o si lleva una contraseña escrita.
import { readFileSync, readdirSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";

const root = path.resolve(import.meta.dirname, "../..");
const read = (file: string) => readFileSync(path.join(root, file), "utf8");
const files = (dir: string) =>
  readdirSync(path.join(root, dir)).map((name) => path.join(dir, name).replaceAll("\\", "/"));

describe("la cuenta de Jessica en staging (C6)", () => {
  it("solo la crea el flujo de staging", () => {
    const using = files(".github/workflows").filter((f) =>
      /demo-user-jessica|load_jessica/.test(read(f)),
    );
    expect(using).toEqual([".github/workflows/deploy-staging.yml"]);
  });

  it("no está en ninguna migración ni en el seed", () => {
    const sql = [...files("supabase/migrations"), "supabase/seed.sql"].filter((f) =>
      /jessica@ejemplo\.test/.test(read(f)),
    );
    expect(sql).toEqual([]);
  });

  it("el script se niega a correr fuera de la base ficticia y no lleva contraseñas", () => {
    const script = read("supabase/staging/demo-user-jessica.sql");
    expect(script).toContain("where id <> '00000000-0000-4000-8000-000000000001'");
    expect(script).toContain("\\unset jessica_password");
    expect(script).toContain("r.code = 'controller'");
    expect(script).not.toMatch(/Demo-Local-2026/);
  });
});
