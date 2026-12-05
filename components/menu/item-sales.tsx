import Link from "next/link";

import { Badge } from "@/components/ui/badge";
import { QUADRANTS, STATUS_REASON, monthName, movement, quadrantLabel } from "@/lib/matrix";
import type { ItemSales } from "@/lib/matrix-data";
import { money } from "@/lib/menu";

const units = new Intl.NumberFormat("es-AR");

// En la ficha del plato, tarjeta «Cómo se vende» (Prompt 6, ADR-0080): lo vendido en el mes en curso por canal, el
// precio real promedio contra el de lista y el cuadrante del último mes cerrado, con su movimiento y la acción. Lo lee
// de menu.item_sales_summary (la misma cuenta que la matriz).
export function ItemSalesBlock({
  sales,
  local,
  category,
}: {
  sales: ItemSales;
  local: string;
  // El rubro del plato: «Ver la matriz» abre la de ese rubro.
  category: string | null;
}) {
  return (
    <div className="flex flex-col gap-2 border-t border-line pt-2">
      {sales.channels.length === 0 ? (
        <p className="text-ink-muted">{`Sin ventas en ${monthName(sales.month)} todavía.`}</p>
      ) : (
        <ul className="flex flex-col gap-1" aria-label={`Ventas de ${monthName(sales.month)}`}>
          {sales.channels.map((c) => {
            // El precio real contra el de lista, solo con los días que tenían precio de lista.
            const below =
              c.list_price !== null &&
              c.listed_real_price !== null &&
              c.listed_real_price < c.list_price;
            return (
              <li key={c.channel_id} className="flex flex-wrap items-baseline gap-x-2 text-ink">
                <span className="font-medium">{c.channel_name}</span>
                <span className="tabular-nums">{`${units.format(c.units)} vendidos en ${monthName(sales.month)}`}</span>
                <span className="text-ink-muted tabular-nums">
                  {/* Contra la lista, solo con los días que tenían precio de lista; sin ellos, el promedio solo. */}
                  {c.listed_real_price !== null && c.list_price !== null
                    ? `precio real ${money(c.listed_real_price)} · lista ${money(c.list_price)}`
                    : `precio real promedio ${money(c.real_price)}`}
                </span>
                {below ? <Badge status="warn">Debajo de lista</Badge> : null}
              </li>
            );
          })}
        </ul>
      )}
      {sales.matrix.length === 0 ? (
        <p className="text-ink-muted">{`Sin matriz de ${monthName(sales.closed_month)}.`}</p>
      ) : (
        <ul
          className="flex flex-col gap-1"
          aria-label={`Matriz de ${monthName(sales.closed_month)}`}
        >
          {sales.matrix.map((m) => {
            const moved = movement(m.previous_quadrant, m.quadrant);
            return (
              <li key={m.channel_id} className="flex flex-col gap-0.5 text-ink">
                <span className="flex flex-wrap items-center gap-2">
                  <span>{`${m.channel_name}, ${monthName(sales.closed_month)}:`}</span>
                  {m.quadrant ? (
                    <Badge status={QUADRANTS[m.quadrant].status}>
                      {quadrantLabel(m.quadrant, m.strategic_dog)}
                    </Badge>
                  ) : (
                    <span className="text-ink-muted">
                      {m.status === "classified" ? "—" : STATUS_REASON[m.status]}
                    </span>
                  )}
                  {moved ? <span className="text-ink-muted">{`(${moved})`}</span> : null}
                </span>
                {m.action ? <span>{m.action}</span> : null}
              </li>
            );
          })}
        </ul>
      )}
      <Link
        href={`/precios-y-carta/matriz?local=${local}&mes=${sales.closed_month}${category ? `&rubro=${category}` : ""}`}
        className="inline-flex min-h-touch w-fit items-center text-primary underline-offset-4 hover:underline desk:min-h-8"
      >
        Ver la matriz
      </Link>
    </div>
  );
}
