// La tablet de cocina (ADR-0101): lo que devuelve la base, lo que se puede cargar y las cuentas de la pantalla.
// Sin acceso a la base: se prueba con Vitest.
import { z } from "zod";

import type { Parameter } from "@/lib/kitchen";
import { thresholdState, type ThresholdState } from "@/lib/metrics";

const thresholdRow = z.object({
  parameter: z.string(),
  direction: z.enum(["min", "max", "exact"]),
  limit_value: z.coerce.number(),
  warn_value: z.coerce.number().nullable(),
});
export type TabletThreshold = z.infer<typeof thresholdRow>;

const base = z.object({
  result: z.literal("ok"),
  restaurant: z.string(),
  station: z.string(),
  name: z.string(),
  kitchen_day: z.string(),
  time_zone: z.string(),
  chief: z.boolean(),
  thresholds: z.array(thresholdRow),
});

const cooling = z.object({
  stage: z.enum(["start", "stage1", "stage2"]),
  value: z.coerce.number(),
  state: z.string(),
  measured_at: z.string(),
});

const batch = z.object({
  id: z.string(),
  lot_number: z.string(),
  product_name: z.string(),
  quantity: z.coerce.number(),
  unit: z.string(),
  needs_cooking: z.boolean(),
  food_category: z.string().nullable(),
  cooling_waived: z.boolean(),
  deviation_pending: z.boolean(),
  missing: z.array(z.string()),
  cooling: z.array(cooling),
  next_due: z.string().nullable(),
});
export type Batch = z.infer<typeof batch>;

export const viewSchemas = {
  home: base.extend({
    shifts: z.array(
      z.object({
        id: z.string(),
        name: z.string(),
        starts_at: z.string(),
        ends_at: z.string(),
        checklists: z.array(
          z.object({
            kind: z.enum(["opening_general", "opening_station", "closing"]),
            run_id: z.string().nullable(),
            closed: z.boolean(),
            total: z.number(),
            answered: z.number(),
          }),
        ),
      }),
    ),
    batches: z.array(batch),
    alerts: z.array(z.object({ id: z.string(), title: z.string() })),
  }),
  checklist: base.extend({
    run_id: z.string(),
    kind: z.enum(["opening_general", "opening_station", "closing"]),
    closed: z.boolean(),
    items: z.array(
      z.object({
        id: z.string(),
        label: z.string(),
        asks_value: z.boolean(),
        parameter: z.string().nullable(),
        answer: z
          .object({
            id: z.string(),
            result: z.enum(["ok", "fail", "na"]),
            value: z.coerce.number().nullable(),
            note: z.string().nullable(),
          })
          .nullable(),
      }),
    ),
  }),
  batches: base.extend({
    recipes: z.array(
      z.object({
        id: z.string(),
        name: z.string(),
        food_category: z.string().nullable(),
        unit: z.string(),
        mine: z.boolean(),
      }),
    ),
    batches: z.array(batch),
    readings: z.array(
      z.object({
        id: z.string(),
        subject: z.string(),
        value: z.coerce.number(),
        state: z.string(),
        measured_at: z.string(),
      }),
    ),
  }),
};
export type Home = z.infer<typeof viewSchemas.home>;
export type Checklist = z.infer<typeof viewSchemas.checklist>;
export type Batches = z.infer<typeof viewSchemas.batches>;
export type ViewName = keyof typeof viewSchemas;
export type Views = { home: Home; checklist: Checklist; batches: Batches };

const id = z.string().uuid();
const value = z.number().finite().min(-100).max(400);
const note = z.string().trim().max(500).optional();
const late = { measured_at: z.string().datetime().optional(), late_reason: note };

export const recordSchemas = {
  temperature: z.object({
    kind: z.enum(["cooking", "hot_holding", "fridge", "freezer", "reheating"]),
    food_category: z.string().max(20).optional(),
    subject: z.string().trim().max(120),
    value,
    corrective_action: note,
    batch_id: id.optional(),
    request_id: id,
    ...late,
  }),
  start_checklist: z.object({
    kind: z.enum(["opening_general", "opening_station", "closing"]),
    shift_id: id,
  }),
  answer: z.object({
    run_id: id,
    item_id: id,
    result: z.enum(["ok", "fail", "na"]),
    value: value.optional(),
    note,
    supersedes_id: id.nullable(),
    correction_reason: note,
    request_id: id,
    ...late,
  }),
  close_checklist: z.object({ run_id: id }),
  start_batch: z.object({
    recipe_id: id,
    quantity: z.number().positive().max(100000),
    request_id: id,
  }),
  cooling: z.object({
    batch_id: id,
    stage: z.enum(["start", "stage1", "stage2"]),
    value,
    note,
    request_id: id,
    ...late,
  }),
  label: z.object({ batch_id: id, request_id: id }),
  discard: z.object({
    batch_id: id,
    reason: z.enum(["temperature", "cooling", "expired", "accident", "quality", "other"]),
    note,
  }),
};
export type RecordName = keyof typeof recordSchemas;
export type RecordArgs<N extends RecordName> = z.input<(typeof recordSchemas)[N]>;

export const replySchema = z.object({
  result: z.string(),
  message: z.string().optional(),
  id: z.string().optional(),
  run_id: z.string().optional(),
  batch_id: z.string().optional(),
  state: z.string().optional(),
  missing: z.union([z.number(), z.array(z.string())]).optional(),
  lot_number: z.string().optional(),
  product: z.string().optional(),
  quantity: z.union([z.string(), z.number()]).optional(),
  made_at: z.string().optional(),
  expires_at: z.string().optional(),
  made_by: z.string().optional(),
  attempts_left: z.number().optional(),
  people: z.array(z.object({ user_id: z.string(), name: z.string() })).optional(),
  restaurant: z.string().optional(),
  station: z.string().optional(),
});
export type Reply = z.infer<typeof replySchema>;

const CORE: Record<string, Parameter> = {
  poultry: "poultry_core",
  ground_meat: "ground_meat_core",
  pork: "pork_core",
  fish: "fish_core",
  egg: "egg_core",
  filling: "filling_core",
};

// Qué parámetro manda en una lectura. Nulo: ese alimento no tiene mínimo.
export function temperatureParameter(kind: string, category?: string | null): string | null {
  if (kind === "cooking") return CORE[category ?? ""] ?? null;
  return kind;
}

// El semáforo de una lectura, antes de guardarla. La base vuelve a calcularlo.
export function readingState(
  thresholds: TabletThreshold[],
  parameter: string | null,
  reading: number | null,
): ThresholdState {
  const t = thresholds.find((x) => x.parameter === parameter);
  return thresholdState({
    value: reading,
    limit: t?.limit_value ?? null,
    direction: t?.direction === "min" ? "min" : "max",
    warnAt: t?.warn_value,
  });
}

// La hora del papel («14:30», hora del local) como instante: la última vez que fue esa hora, a más tardar ahora.
export function paperTime(hhmm: string, timeZone: string, now: Date): string | null {
  const m = /^(\d{1,2}):?(\d{2})$/.exec(hhmm.trim());
  if (!m || Number(m[1]) > 23 || Number(m[2]) > 59) return null;
  const parts = Object.fromEntries(
    new Intl.DateTimeFormat("en-CA", {
      timeZone,
      hourCycle: "h23",
      year: "numeric",
      month: "2-digit",
      day: "2-digit",
      hour: "2-digit",
      minute: "2-digit",
    })
      .formatToParts(now)
      .map((p) => [p.type, Number(p.value)]),
  );
  const wallNow = Date.UTC(parts.year!, parts.month! - 1, parts.day, parts.hour, parts.minute);
  const offset = wallNow - Math.floor(now.getTime() / 60000) * 60000;
  let wall = Date.UTC(parts.year!, parts.month! - 1, parts.day, Number(m[1]), Number(m[2]));
  if (wall > wallNow) wall -= 86400000;
  return new Date(wall - offset).toISOString();
}

// «En 38 min», «En 1 h 10 min» o «Pasó hace 5 min».
export function dueText(due: string, now: Date): { text: string; late: boolean } {
  const minutes = Math.floor((new Date(due).getTime() - now.getTime()) / 60000);
  const abs = Math.abs(minutes);
  const time = abs < 60 ? `${abs} min` : `${Math.floor(abs / 60)} h ${abs % 60} min`;
  return minutes < 0
    ? { text: `Pasó hace ${time}`, late: true }
    : { text: `En ${time}`, late: false };
}

export const MISSING_LABELS: Record<string, string> = {
  cooking: "Temperatura de cocción",
  cooling_start: "Lectura de inicio del enfriado",
  cooling_stage1: "Lectura de las 2 h",
  cooling_stage2: "Lectura de las 6 h",
  decision: "Que decida el jefe de cocina",
  shelf_life: "Cargar la vida útil en la receta",
  expired: "El lote está vencido: hay que descartarlo",
};

export const CHECKLIST_LABELS = {
  opening_general: "Apertura general",
  opening_station: "Apertura de la partida",
  closing: "Cierre",
} as const;
