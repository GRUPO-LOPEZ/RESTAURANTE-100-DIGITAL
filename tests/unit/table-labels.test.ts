import { readFileSync } from "node:fs";
import { describe, expect, it, vi } from "vitest";

// lib/data.ts crea el cliente de Supabase del servidor: acá solo interesan los nombres.
vi.mock("@/lib/supabase/server", () => ({ createClient: vi.fn() }));

// El Historial y la ficha de la persona dicen qué cambió con el nombre de la tabla. Toda tabla con auditoría tiene el
// suyo: si no, la gente lee «Dato del sistema» (ADR-0062). Estas no llevan auditoría de cambios:
const UNAUDITED = new Set<string>([
  "audit.audit_events",
  "audit.audit_seals",
  "audit.authentication_security_event_seals",
  "audit.authentication_security_events",
  "core.actors",
  "core.login_throttles",
  "costing.cost_recalc_queue",
  "costing.recipe_cost_current",
  "costing.recipe_cost_snapshot_lines",
  "costing.recipe_cost_snapshots",
  // La cola de reevaluación de alarmas, como la de costos (ADR-0076).
  "menu.alert_queue",
  // La matriz calculada: solo de inserción, como las fotos de costo; la corrida dice cuándo (ADR-0080).
  "menu.menu_engineering_results",
  "menu.menu_engineering_runs",
  "org.provinces",
  // Lo importado del POS no se audita fila por fila: la traza es lo crudo, solo de inserción (ADR-0077).
  "sales.pos_fiscal_docs",
  "sales.pos_products",
  "sales.pos_raw_payloads",
  // La bitácora del tope diario (ADR-0079): técnica, no se lee desde la app.
  "sales.pos_request_log",
  "sales.pos_shifts",
  "sales.pos_sync_requests",
  "sales.pos_ticket_lines",
  "sales.pos_tickets",
  "sales.sync_clocks",
  "org.time_zones",
  // Cocina: la sesión de la tablet y los valores de referencia no se auditan fila por fila (ADR-0100 y 0101).
  "production.device_sessions",
  "production.safety_defaults",
]);

describe("nombres de las tablas con auditoría", () => {
  it("todas tienen un nombre en español", async () => {
    const { TABLE_LABELS } = await import("@/lib/data");
    // Las tablas de cada esquema, de los tipos generados de la base (npm run db:types).
    const tables: string[] = [];
    let schema = "";
    let inTables = false;
    for (const line of readFileSync("lib/database.types.ts", "utf8").split(/\r?\n/)) {
      const top = /^ {2}([a-z]+): \{$/.exec(line);
      if (top?.[1]) schema = top[1];
      if (/^ {4}Tables: \{$/.test(line)) inTables = true;
      else if (/^ {4}[A-Z]/.test(line)) inTables = false;
      const table = /^ {6}([a-z_0-9]+): \{$/.exec(line);
      if (inTables && table?.[1]) tables.push(`${schema}.${table[1]}`);
    }
    expect(tables.length).toBeGreaterThan(60);
    const missing = tables.filter((t) => !TABLE_LABELS[t] && !UNAUDITED.has(t)).sort();
    expect(missing).toEqual([]);
  });
});
