import Link from "next/link";

import { Badge } from "@/components/ui/badge";
import { InfoTip } from "@/components/ui/info-tip";
import { coverState, monthName, versus } from "@/lib/matrix";
import type { SalesKpis } from "@/lib/matrix-data";
import { money, percent } from "@/lib/menu";

// Las ventas del mes en el Inicio de Precios y Carta (Prompt 6, ADR-0080): una franja (uno o dos renglones) debajo de los 5
// indicadores (el Inicio ya tiene 5 tarjetas y no hay lugar para otras 4). Ventas netas, contribución total,
// contribución por cubierto contra el objetivo del mes y food cost real, con la variación contra el mes anterior. Sale
// de la matriz guardada (menu.sales_kpis), así coincide con la Matriz y con el informe mensual. Sin datos, lo dice.
export function SalesStrip({ sales, local }: { sales: SalesKpis; local: string }) {
  const now = sales.current;
  const before = sales.previous;
  if (!now)
    return (
      <p className="text-sm text-ink-muted">
        {`Ventas de ${monthName(sales.month)}: todavía no hay datos de TapTapChef para este local.`}
      </p>
    );
  const prev = before?.month ?? sales.month;
  // Un mes en curso no se compara con uno entero (4 días contra 30 darían −90 %): la variación, solo con el mes cerrado.
  const vs = (a: number | null, b: number | null | undefined) =>
    now.is_closed ? versus(a, b ?? null, prev) : undefined;
  const cover = coverState(now.cm_per_cover, now.target_per_cover);
  const facts: { label: string; value: string; detail?: string }[] = [
    {
      label: "Ventas netas",
      value: money(now.net_sales),
      detail: vs(now.net_sales, before?.net_sales),
    },
    {
      label: "Contribución total",
      value: `${money(now.cm_total)}${now.cm_partial ? " (parcial)" : ""}`,
      detail: vs(now.cm_total, before?.cm_total),
    },
    {
      label: "Food cost real",
      value: percent(now.food_cost_rate),
      detail:
        now.real_vs_list_rate === null
          ? undefined
          : `se cobró el ${percent(now.real_vs_list_rate)} de la lista`,
    },
  ];
  return (
    <section
      aria-label={`Ventas de ${monthName(now.month)}`}
      className="flex flex-wrap items-center gap-x-5 gap-y-1 rounded-md border border-line bg-surface px-4 py-2 text-sm"
    >
      <span className="flex items-center gap-1 font-medium text-ink">
        {`Ventas de ${monthName(now.month)}${now.is_closed ? "" : " (hasta ayer)"}`}
        <InfoTip label="De dónde salen" className="desk:size-8">
          De las ventas de TapTapChef con su plato, con los descuentos repartidos en el ticket. El
          costo es el de la foto de fin de mes o, en el mes en curso, el de hoy.
        </InfoTip>
      </span>
      {facts.map((f) => (
        <span key={f.label} className="flex items-baseline gap-1.5">
          <span className="text-ink-muted">{f.label}</span>
          <span className="font-semibold text-ink tabular-nums">{f.value}</span>
          {f.detail ? <span className="text-xs text-ink-muted">{f.detail}</span> : null}
        </span>
      ))}
      <span className="flex items-center gap-1.5">
        <span className="text-ink-muted">Contribución por cubierto</span>
        <span className="font-semibold text-ink tabular-nums">{money(now.cm_per_cover)}</span>
        {now.target_per_cover === null ? null : (
          <span className="text-xs text-ink-muted">{`objetivo ${money(now.target_per_cover)}`}</span>
        )}
        <Badge status={cover.status}>{cover.label}</Badge>
      </span>
      <Link
        href={`/precios-y-carta/matriz${local}`}
        className="ml-auto inline-flex min-h-touch items-center text-primary underline-offset-4 hover:underline desk:min-h-8"
      >
        Ver la matriz
      </Link>
    </section>
  );
}
