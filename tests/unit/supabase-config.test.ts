import { readFileSync } from "node:fs";
import { join } from "node:path";

import { describe, expect, it } from "vitest";

// supabase/config.toml lo hereda staging (config push). Dos cosas que no se pueden escapar por un cambio distraído:
const config = readFileSync(join(import.meta.dirname, "../../supabase/config.toml"), "utf8");

describe("la configuración de Supabase", () => {
  it("la API no expone esquemas internos (net, audit, vault, cron, extensions)", () => {
    const line = /^schemas\s*=\s*\[(.*)\]/m.exec(config);
    expect(line).not.toBeNull();
    const schemas = (line?.[1] ?? "").split(",").map((s) => s.trim().replace(/"/g, ""));
    // net: Supabase da execute sobre net.http_post a los roles de la API y no se puede quitar (ADR-0072). Si se
    // expusiera, cualquier sesión podría hacer pedidos HTTP desde la base.
    for (const internal of ["net", "audit", "vault", "cron", "extensions", "supabase_functions"])
      expect(schemas).not.toContain(internal);
  });

  it("no hay secretos de funciones en el repositorio", () => {
    // Las claves de las funciones (SMTP, DISPATCH_SECRET) las carga Soy en el panel; si vivieran acá, staging
    // quedaría con una clave pública (ADR-0072).
    expect(config).not.toMatch(/^\[edge_runtime\.secrets\]/m);
    expect(config).not.toMatch(/^\s*SMTP_PASS\s*=/m);
    expect(config).not.toMatch(/^\s*DISPATCH_SECRET\s*=/m);
  });
});
