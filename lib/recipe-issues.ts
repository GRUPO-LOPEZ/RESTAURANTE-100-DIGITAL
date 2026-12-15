// Errores y avisos de una receta (pedido de Joaco, 2026-12-15). Un ERROR es lo que hoy impide pedir la revisión (lo
// decide la base: recipes.version_errors). Un AVISO no impide publicar pero deja un dato sin calcular (el costo o los
// gramos de una fila). Acá solo hay cuentas y textos: no toca la base, así la usan la ficha y el listado.

import { z } from "zod";

import { MISSING_REASON } from "@/lib/recipe-sheet";

export type IssueSeverity = "error" | "warn";
// Dónde se arregla: dentro de la ficha (un tramo de la pantalla) o en otra pantalla (un enlace).
export type IssueTarget = "lines" | "steps" | "yield" | "datos";
export type IssueFix = { label: string; href?: string; target?: IssueTarget };

export type IssueGroup = {
  id: string;
  severity: IssueSeverity;
  title: string;
  // Qué pasa y por qué importa, en una frase.
  detail: string;
  // De qué ingredientes o filas se trata (vacío si es de toda la receta).
  items: string[];
  fix: IssueFix | null;
};

// Lo que devuelve recipes.publish_issues por cada error.
export const publishErrorSchema = z.object({
  kind: z.enum(["no_lines", "no_steps", "no_yield", "line_invalid"]),
  line_order: z.number().nullable(),
  item: z.string().nullable(),
  message: z.string(),
  fix: z.enum(["lines", "steps", "yield", "line"]),
  ingredient_id: z.string().nullable(),
  sub_recipe_id: z.string().nullable(),
});
export const publishIssuesSchema = z.object({ errors: z.array(publishErrorSchema) });
export type PublishError = z.infer<typeof publishErrorSchema>;

// Una fila de la planilla, con lo que la base calculó (el mismo motor que el costo oficial).
export type IssueRow = {
  lineOrder: number;
  item: string;
  ingredientId: string | null;
  subRecipeId: string | null;
  status: string | null;
  weightStatus: string | null;
};

const ingredientHref = (id: string | null) => (id ? `/materias-primas/${id}` : undefined);
const recipeHref = (id: string | null) => (id ? `/recetas/${id}` : undefined);

// Los avisos de una fila, por lo que dice la base. kind agrupa filas con la misma causa.
const WARNINGS: Record<
  string,
  { title: string; short: string; fix: (r: IssueRow) => IssueFix | null; costOnly?: boolean }
> = {
  missing_price: {
    title: "Sin precio",
    short: "sin precio",
    costOnly: true,
    fix: (r) => ({
      label: "Cargar el precio en la materia prima",
      href: ingredientHref(r.ingredientId),
    }),
  },
  missing_conversion: {
    title: "Sin peso por unidad o densidad",
    short: "sin peso por unidad",
    fix: (r) => ({
      label: "Abrir la ficha de la materia prima",
      href: ingredientHref(r.ingredientId),
    }),
  },
  missing_yield: {
    title: "Sin merma o rendimiento aprobado",
    short: "sin merma aprobada",
    costOnly: true,
    fix: (r) => ({
      label: "Abrir la ficha de la materia prima",
      href: ingredientHref(r.ingredientId),
    }),
  },
  missing_legal_entity: {
    title: "El local no tiene razón social",
    short: "local sin razón social",
    costOnly: true,
    fix: () => ({ label: "Lo carga Dirección en la ficha del local" }),
  },
  missing_sub_recipe: {
    title: "Preparación sin versión vigente",
    short: "preparación sin versión",
    costOnly: true,
    fix: (r) => ({ label: "Abrir la preparación", href: recipeHref(r.subRecipeId) }),
  },
  incomplete_sub_recipe: {
    title: "Preparación con un dato faltante",
    short: "preparación incompleta",
    costOnly: true,
    fix: (r) => ({ label: "Abrir la preparación", href: recipeHref(r.subRecipeId) }),
  },
  not_weight: {
    title: "No se pasa a gramos",
    short: "no se pasa a gramos",
    fix: (r) => ({ label: "Abrir la preparación", href: recipeHref(r.subRecipeId) }),
  },
  invalid_quantity: {
    title: "Cantidad para revisar",
    short: "cantidad para revisar",
    fix: () => ({ label: "Corregirla en la fila", target: "lines" }),
  },
};

const ERROR_TITLES: Record<string, string> = {
  no_lines: "Sin ingredientes",
  no_steps: "Sin pasos",
  no_yield: "Sin rendimiento",
  line_invalid: "Una línea que ya no sirve",
};

const ERROR_FIX: Record<string, IssueFix> = {
  no_lines: { label: "Agregar un ingrediente", target: "lines" },
  no_steps: { label: "Agregar un paso", target: "steps" },
  no_yield: { label: "Cargar el rendimiento", target: "yield" },
};

// Los errores que la ficha ve al instante (sin esperar a guardar): lo que se escribió y todavía no se guardó cuenta.
// La base los vuelve a controlar al pedir la revisión, con las mismas palabras.
export type LiveState = {
  dish: boolean;
  lines: number;
  steps: number;
  hasYield: boolean;
};

export function liveErrors(s: LiveState): PublishError[] {
  const out: PublishError[] = [];
  const base = { line_order: null, item: null, ingredient_id: null, sub_recipe_id: null };
  if (s.lines === 0)
    out.push({
      ...base,
      kind: "no_lines",
      message: "La receta no tiene ingredientes.",
      fix: "lines",
    });
  if (s.steps === 0)
    out.push({
      ...base,
      kind: "no_steps",
      message: "La receta necesita al menos un paso.",
      fix: "steps",
    });
  if (!s.hasYield)
    out.push({
      ...base,
      kind: "no_yield",
      message: s.dish
        ? "Faltan las porciones: cargá el peso de la porción o pasá los ingredientes a gramos."
        : "Falta el rendimiento de la receta.",
      fix: "yield",
    });
  return out;
}

export function buildIssueGroups(input: {
  // Los de la base para las líneas (kind line_invalid) y los vivos de la ficha para el resto.
  errors: PublishError[];
  rows: IssueRow[];
  // Sin permiso de costos no hay avisos de costo (ni se sabe si falta un precio).
  showCosts: boolean;
  hasCategory: boolean;
}): IssueGroup[] {
  const groups: IssueGroup[] = [];

  for (const kind of ["no_lines", "no_steps", "no_yield"] as const) {
    const e = input.errors.find((x) => x.kind === kind);
    if (e)
      groups.push({
        id: `error-${kind}`,
        severity: "error",
        title: ERROR_TITLES[kind] ?? kind,
        detail: e.message,
        items: [],
        fix: ERROR_FIX[kind] ?? null,
      });
  }
  const invalid = input.errors.filter((x) => x.kind === "line_invalid");
  if (invalid.length > 0)
    groups.push({
      id: "error-line_invalid",
      severity: "error",
      title: `${ERROR_TITLES.line_invalid} (${invalid.length})`,
      detail: invalid.map((e) => e.message).join(" "),
      items: invalid.map((e) => `Línea ${e.line_order ?? "?"}: ${e.item ?? ""}`.trim()),
      fix: { label: "Cambiar o quitar la línea", target: "lines" },
    });

  // Avisos: una fila puede tener más de una causa (costo y gramos): se cuenta una vez por causa.
  const byKind = new Map<string, { rows: IssueRow[]; fix: IssueFix | null; title: string }>();
  for (const r of input.rows) {
    const kinds = new Set<string>();
    if (r.weightStatus && r.weightStatus !== "ok") kinds.add(r.weightStatus);
    if (input.showCosts && r.status && r.status !== "ok") kinds.add(r.status);
    for (const k of kinds) {
      const def = WARNINGS[k];
      if (!def) continue;
      if (def.costOnly && !input.showCosts) continue;
      const found = byKind.get(k);
      if (found) found.rows.push(r);
      else byKind.set(k, { rows: [r], fix: def.fix(r), title: def.title });
    }
  }
  for (const [k, g] of byKind)
    groups.push({
      id: `warn-${k}`,
      severity: "warn",
      title: `${g.title} (${g.rows.length})`,
      detail: `${MISSING_REASON[k] ?? "Falta un dato para calcularlo."} No impide publicar.`,
      items: g.rows.map((r) => r.item),
      // Un solo enlace por grupo: si las filas son de materias primas distintas, va a la primera y la lista dice cuáles.
      fix: g.fix,
    });

  if (!input.hasCategory)
    groups.push({
      id: "warn-no_category",
      severity: "warn",
      title: "Sin rubro",
      detail: "Se puede publicar, pero no cuenta en ningún rubro.",
      items: [],
      fix: { label: "Elegir el rubro", target: "datos" },
    });
  return groups;
}

export function countIssues(groups: IssueGroup[]): { errors: number; warns: number } {
  let errors = 0;
  let warns = 0;
  for (const g of groups) {
    const n = Math.max(g.items.length, 1);
    if (g.severity === "error") errors += n;
    else warns += n;
  }
  return { errors, warns };
}

// Lo que dice una fila en su columna «Qué pasa»: el primer problema (los errores antes que los avisos), corto.
export function rowIssue(
  r: IssueRow,
  invalid: PublishError[],
  showCosts: boolean,
): { severity: IssueSeverity; label: string; why: string } | null {
  const bad = invalid.find((e) => e.kind === "line_invalid" && e.line_order === r.lineOrder);
  if (bad) return { severity: "error", label: "Error: línea que no sirve", why: bad.message };
  const order = ["missing_conversion", "missing_price", "missing_yield", "missing_sub_recipe"];
  const kinds = [r.weightStatus, showCosts ? r.status : null].filter(
    (k): k is string => !!k && k !== "ok" && k in WARNINGS,
  );
  const k = order.find((x) => kinds.includes(x)) ?? kinds[0];
  if (!k) return null;
  const def = WARNINGS[k];
  if (!def) return null;
  return {
    severity: "warn",
    label: `Aviso: ${def.short}`,
    why: MISSING_REASON[k] ?? "Falta un dato.",
  };
}
