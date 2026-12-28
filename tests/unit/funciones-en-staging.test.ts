import { readdirSync, readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";

// Una función que no está en la línea de publicación anda en local y en CI, pero en staging no existe.
describe("publicación de funciones en staging", () => {
  it("publica todas las funciones de supabase/functions", () => {
    const funciones = readdirSync("supabase/functions", { withFileTypes: true })
      .filter((e) => e.isDirectory() && !e.name.startsWith("_"))
      .map((e) => e.name);
    const linea = readFileSync(".github/workflows/deploy-staging.yml", "utf8")
      .split("\n")
      .find((l) => l.includes("functions deploy "));
    const publicadas = linea?.trim().split("functions deploy ")[1]?.split(/\s+/) ?? [];
    expect([...publicadas].sort()).toEqual(funciones.sort());
  });
});
