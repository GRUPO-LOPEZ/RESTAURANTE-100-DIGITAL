import { ActionModal } from "@/components/action-modal";
import { InfoTip } from "@/components/ui/info-tip";
import { ShortList } from "@/components/ui/short-list";
import { formatMoney } from "@/lib/prices";
import {
  impactHeadline,
  incompleteNote,
  signedPct,
  summarizeRows,
  type ProposedImpactRow,
} from "@/lib/price-impact";
import { getApprovalPriceImpact } from "@/lib/price-impact-data";

// M2 de la revisión de Soy: en Aprobaciones, antes de aprobar un precio, cuánto cambia el costo de las recetas que usan
// esa materia prima (directo o por una preparación). Es una proyección con el costo de hoy (costing.approval_price_impact):
// no toca nada oficial. Las 3 que más cambian a la vista y «Ver las N» con todas, en el panel lateral. Se carga aparte
// (Suspense), para no frenar la bandeja. Quien no ve costos no ve este bloque.
export async function ApprovalPriceImpact({ requestId }: { requestId: string }) {
  const result = await getApprovalPriceImpact(requestId);
  if (result.status === "error") {
    return (
      <p className="w-fit rounded-sm bg-none px-2 py-1 text-sm text-none-ink">
        Sin datos: no pudimos calcular el impacto en las recetas.
      </p>
    );
  }
  const { changed, recipes, restaurants, incomplete } = summarizeRows(result.rows);
  const note = incompleteNote(incomplete);
  return (
    <section
      aria-label="Impacto en las recetas"
      className="flex flex-col gap-2 rounded-sm border border-line p-3 text-sm"
    >
      <p className="flex items-center gap-1 font-medium text-ink">
        {impactHeadline(recipes, restaurants)}
        <InfoTip label="Impacto en las recetas" className="desk:size-control-sm">
          Es el costo de hoy de cada receta con este precio en lugar del vigente. Si se aprueban
          otros precios a la vez, el resultado final puede ser distinto.
        </InfoTip>
      </p>
      <ShortList
        label="Recetas que más cambian"
        items={changed}
        itemKey={(r) => `${r.restaurantId}:${r.recipeId}`}
        renderItem={(r) => <ImpactLine row={r} />}
        empty={null}
        more={
          changed.length > 3 ? (
            <ActionModal
              side
              variant="link"
              icon="none"
              size="sm"
              label={`Ver las ${changed.length.toLocaleString("es-AR")}`}
              accessibleName={`Ver las ${changed.length.toLocaleString("es-AR")} recetas que cambian`}
              title="Recetas que cambian de costo"
              description={impactHeadline(recipes, restaurants)}
            >
              <ul className="flex flex-col divide-y divide-line" aria-label="Recetas que cambian">
                {changed.map((r) => (
                  <li key={`${r.restaurantId}:${r.recipeId}`}>
                    <ImpactLine row={r} />
                  </li>
                ))}
              </ul>
            </ActionModal>
          ) : null
        }
      />
      {note ? <p className="text-ink-muted">{note}</p> : null}
    </section>
  );
}

// Una receta: nombre y local; a la derecha, antes → después y la variación (con signo: el color no es la única señal).
function ImpactLine({ row }: { row: ProposedImpactRow }) {
  return (
    <span className="flex min-h-control-sm flex-wrap items-center justify-between gap-x-3 py-1">
      <span className="min-w-0 text-ink">
        {row.recipe} <span className="text-ink-muted">· {row.restaurant}</span>
      </span>
      <span className="text-ink-muted tabular-nums">
        <span className="sr-only">pasa de </span>
        {row.before === null ? <Missing /> : formatMoney(row.before)}
        <span aria-hidden="true"> → </span>
        <span className="sr-only"> a </span>
        {row.after === null ? <Missing /> : formatMoney(row.after)}{" "}
        <span className="font-medium text-ink">
          <span className="sr-only">variación </span>({signedPct(row.differencePct)})
        </span>
      </span>
    </span>
  );
}

// Sin costo: la raya se ve, el lector de pantalla dice «sin costo».
function Missing() {
  return (
    <>
      <span aria-hidden="true">—</span>
      <span className="sr-only">sin costo</span>
    </>
  );
}
