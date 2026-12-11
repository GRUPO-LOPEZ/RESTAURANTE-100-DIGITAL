import Link from "next/link";
import { useId } from "react";

import { Badge } from "@/components/ui/badge";
import { ScrollFocus } from "@/components/ui/scroll-focus";
import type { IngredientRow } from "@/lib/catalog";

// M5 de la revisión de staging de Soy: al tocar un rubro de compra, sus materias primas a la vista, en un subpanel que
// se desplaza por dentro. Ni la página ni los indicadores de la ficha se mueven, y no se va a otra pantalla. Es la lista
// entera, no una página de 15 (lo pidió Soy); el tope de 200 cuida la pantalla y, si se pasa, lleva al listado.
export const RUBRO_INGREDIENTS_LIMIT = 200;

export function RubroIngredients({
  rubro,
  rubroId,
  rows,
  total,
}: {
  rubro: string;
  rubroId: string;
  rows: IngredientRow[];
  total: number;
}) {
  // Las activas primero; dentro de cada grupo, por nombre (como llegan).
  const sorted = [...rows.filter((r) => r.isActive), ...rows.filter((r) => !r.isActive)];
  const title = `Materias primas de ${rubro}`;
  const headingId = useId();
  return (
    <section
      aria-labelledby={headingId}
      className="flex min-w-0 flex-col rounded-md border border-line bg-surface xl:min-h-0"
    >
      <div className="flex items-baseline justify-between gap-2 border-b border-line px-4 py-3">
        <h2 id={headingId} className="text-xl font-semibold text-ink">
          Materias primas
        </h2>
        <span className="text-sm text-ink-muted tabular-nums">
          {total === 1 ? "1 materia prima" : `${total} materias primas`}
        </span>
      </div>
      <div className="relative xl:min-h-0 xl:flex-[1_1_0px] xl:overflow-y-auto">
        <ScrollFocus />
        {sorted.length === 0 ? (
          <p className="p-4 text-sm text-ink-muted">Este rubro todavía no tiene materias primas.</p>
        ) : (
          <ul aria-label={title} className="flex flex-col divide-y divide-line">
            {sorted.map((r) => (
              <li key={r.id}>
                <Link
                  href={`/materias-primas/${r.id}`}
                  className="flex min-h-touch items-center gap-2 px-4 py-1.5 hover:bg-line/50 desk:min-h-8"
                >
                  <span className="min-w-0 flex-1 text-sm [overflow-wrap:anywhere] text-ink">
                    {r.name}
                  </span>
                  {r.isActive ? null : <Badge status="none">Desactivada</Badge>}
                  <span className="shrink-0 text-xs text-ink-muted tabular-nums">{r.code}</span>
                </Link>
              </li>
            ))}
          </ul>
        )}
        {total > rows.length ? (
          <p className="p-4 text-sm">
            <Link
              href={`/materias-primas?rubro=${rubroId}`}
              className="inline-flex min-h-touch items-center text-primary underline underline-offset-4 desk:min-h-8"
            >
              Ver las {total} en Materias primas
            </Link>
          </p>
        ) : null}
      </div>
    </section>
  );
}
