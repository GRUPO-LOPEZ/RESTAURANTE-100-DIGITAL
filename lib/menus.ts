// Cartas (Prompt 7, ADR-0078): lo que la pantalla y la carta para imprimir dicen con palabras. Sin acceso a la base:
// lo prueba tests/unit/menus.test.ts.

export type VersionStatus = "draft" | "in_review" | "approved" | "published" | "archived";
type Tone = "ok" | "warn" | "bad" | "info" | "none" | "review" | "draft";

export const VERSION_STATUS: Record<VersionStatus, { label: string; tone: Tone }> = {
  draft: { label: "Borrador", tone: "draft" },
  in_review: { label: "En revisión", tone: "review" },
  approved: { label: "Aprobada", tone: "info" },
  published: { label: "Publicada", tone: "ok" },
  archived: { label: "Archivada", tone: "none" },
};

// El panel izquierdo del listado: cada estado con su nombre y lo que cuenta.
export const MENU_GROUPS = [
  { id: "publicadas", name: "Publicadas", key: "published" },
  { id: "en-revision", name: "En revisión", key: "in_review" },
  { id: "borradores", name: "Borradores", key: "draft" },
  { id: "sin-publicar", name: "Sin publicar", key: "archived" },
] as const;
export type MenuGroupId = (typeof MENU_GROUPS)[number]["id"];

type GroupRow = {
  published_number: number | null;
  open_status: VersionStatus | null;
};
// En qué grupo del panel cae una carta. Una publicada con una versión abierta cae en los dos.
export function inMenuGroup(row: GroupRow, group: MenuGroupId): boolean {
  if (group === "publicadas") return row.published_number !== null;
  if (group === "en-revision") return row.open_status === "in_review";
  if (group === "borradores") return row.open_status === "draft";
  return row.published_number === null && row.open_status === null;
}

// Dónde vale: «Toda la marca Demo Pastas» o «Solo Demo Pastas Centro».
export function menuScope(row: {
  brand_name: string | null;
  restaurant_name: string | null;
}): string {
  return row.restaurant_name
    ? `Solo ${row.restaurant_name}`
    : `Toda la marca${row.brand_name ? ` ${row.brand_name}` : ""}`;
}

const pesos = new Intl.NumberFormat("es-AR", { maximumFractionDigits: 0 });
// El precio de la carta impresa: sin centavos, con el signo.
export const printPrice = (v: number | null) =>
  v === null ? "Consultar" : `$ ${pesos.format(Math.round(v))}`;

// «Contiene: gluten, huevo» para la carta. Null: «sin verificar» (nunca una lista vacía que parezca «sin alérgenos»).
export function allergenText(allergens: string[] | null): string {
  if (allergens === null) return "Alérgenos sin verificar";
  if (allergens.length === 0) return "Sin alérgenos declarados";
  return `Contiene: ${allergens.map((a) => a.toLowerCase()).join(", ")}`;
}

// En el papel que ve el cliente no va un aviso interno: si los alérgenos no están verificados, se consulta.
export function printAllergenText(allergens: string[] | null): string {
  if (allergens === null) return "Consultá los alérgenos con el personal";
  return allergenText(allergens);
}

// Las secciones de la carta en el orden de sus platos (la primera aparición manda).
export function bySection<T extends { section: string }>(lines: T[]): [string, T[]][] {
  const out = new Map<string, T[]>();
  for (const l of lines) {
    const list = out.get(l.section);
    if (list) list.push(l);
    else out.set(l.section, [l]);
  }
  return [...out.entries()];
}

// Lo que cambia una versión, en una frase: «2 platos entran, 1 sale y 3 cambian de precio».
export function diffSummary(diff: {
  against_version: number | null;
  added: unknown[];
  removed: unknown[];
  changed: unknown[];
}): string {
  if (diff.against_version === null) return "Es la primera versión de la carta.";
  const plates = (n: number, one: string, many: string) =>
    `${n} ${n === 1 ? `plato ${one}` : `platos ${many}`}`;
  const parts = [
    diff.added.length > 0 ? plates(diff.added.length, "entra", "entran") : null,
    diff.removed.length > 0 ? plates(diff.removed.length, "sale", "salen") : null,
    diff.changed.length > 0
      ? plates(diff.changed.length, "cambia de precio o texto", "cambian de precio o texto")
      : null,
  ].filter((x): x is string => x !== null);
  if (parts.length === 0) return `Igual que la versión ${diff.against_version}.`;
  const last = parts.pop()!;
  return `Contra la versión ${diff.against_version}: ${parts.length > 0 ? `${parts.join(", ")} y ${last}` : last}.`;
}

// Los días que le quedan a un plato en prueba: «Faltan 12 días», «Vence hoy».
export function graceText(daysLeft: number | null): string {
  if (daysLeft === null) return "Sin fecha de alta";
  if (daysLeft <= 0) return "Terminó la prueba";
  return daysLeft === 1 ? "Falta 1 día" : `Faltan ${daysLeft} días`;
}

// La línea de pie de la carta impresa (criterio 14): versión, quién aprobó y cuándo.
export function printFooter(p: {
  code: string;
  version_number: number;
  status: VersionStatus;
  published_by_name: string | null;
  published_at: string | null;
}): string {
  const when = p.published_at
    ? new Date(p.published_at).toLocaleDateString("es-AR", {
        timeZone: "America/Argentina/Buenos_Aires",
      })
    : null;
  const approved =
    p.status === "published" || p.status === "archived"
      ? `Aprobó ${p.published_by_name ?? "—"}${when ? ` el ${when}` : ""}`
      : "Sin aprobar";
  return `${p.code} · versión ${p.version_number} · ${approved}`;
}
