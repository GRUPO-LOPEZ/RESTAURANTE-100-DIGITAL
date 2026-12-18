"use client";

import * as React from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";

import { FormNotice } from "@/components/form-notice";
import { proposePricesAction } from "@/app/precios-y-carta/actions";
import { MissingValue } from "@/components/costs/missing-value";
import { Badge } from "@/components/ui/badge";
import { GroupLayout } from "@/components/ui/group-panel";
import { TooltipProvider } from "@/components/ui/tooltip";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/field";
import { useUnsavedWarning } from "@/components/use-unsaved-warning";
import type { ActionState } from "@/lib/auth/results";
import {
  ROW_STATE,
  TAG_LABELS,
  changedPricesLabel,
  money,
  parseListValue,
  percent,
  rowState,
  signedPercent,
  type MenuTag,
} from "@/lib/menu";
import { marginMath, type ChannelTerms, type VatCondition } from "@/lib/menu-math";
import type { MarginRow } from "@/lib/menu-data";
import { cn } from "@/lib/utils";
import { isMeaningfulText, reasonMessage } from "@/lib/meaningful-text";

// Pestaña Platos (Fase 4, ADR-0075), repreciación en planilla (mejora 1 de Soy): el precio se edita en la celda; la
// celda cambiada lleva borde punteado y el precio de antes; la contribución y el food cost se recalculan al instante
// con lib/menu-math.ts (copia de las cuentas de la base); un contador junta los cambios y «Enviar a aprobación» los
// manda juntos, con motivo, a Dirección General (nunca los aprueba quien los propone). Es el patrón de la matriz de
// permisos (ADR-0039). Quien no ve márgenes ve solo el plato, el precio y el estado.

export type RepricingRow = MarginRow & { tags: MenuTag[] };

export function RepricingTable({
  rows,
  caption,
  canSeeMargins,
  canEdit,
  scope,
  restaurantId,
  channelId,
  vatCondition,
  terms,
  detailQuery,
  panel,
  filters,
  empty,
}: {
  // El panel de rubros (a la izquierda), los filtros y lo que se muestra sin filas: los arma la página.
  panel: React.ReactNode;
  filters: React.ReactNode;
  empty: React.ReactNode;
  rows: RepricingRow[];
  caption: string;
  canSeeMargins: boolean;
  // Si la sesión propone precios en este local: el de la marca (Director de Marca, Controller) o la excepción del
  // local (Gerente). La base lo vuelve a validar.
  canEdit: boolean;
  scope: "brand" | "local";
  restaurantId: string;
  // El canal de la tabla; vacío = salón.
  channelId: string | null;
  vatCondition: VatCondition | null;
  terms: ChannelTerms | null;
  // Lo que va después de /precios-y-carta/platos/{id}: el local y la vuelta (?local=…&volver=…).
  detailQuery: string;
}) {
  const router = useRouter();
  const [draft, setDraft] = React.useState<Map<string, string>>(new Map());
  const [reason, setReason] = React.useState("");
  const [state, setState] = React.useState<ActionState>({});
  const [pending, startTransition] = React.useTransition();
  const reasonRef = React.useRef<HTMLInputElement>(null);

  // Lo cambiado: un precio válido distinto del vigente.
  const changes = React.useMemo(() => {
    const out = new Map<string, number>();
    for (const r of rows) {
      const raw = draft.get(r.menu_item_id);
      if (raw === undefined) continue;
      const v = parseListValue(raw);
      if (v !== null && v !== r.list_value) out.set(r.menu_item_id, v);
    }
    return out;
  }, [draft, rows]);
  const invalid = [...draft.entries()].filter(
    ([, raw]) => raw.trim() !== "" && parseListValue(raw) === null,
  );
  useUnsavedWarning(changes.size > 0);

  const discard = () => {
    setDraft(new Map());
    setState({});
  };
  const send = () => {
    if (changes.size === 0) return;
    if (!isMeaningfulText(reason)) {
      setState({ status: "bad", message: reasonMessage(reason) });
      reasonRef.current?.focus();
      return;
    }
    startTransition(async () => {
      const result = await proposePricesAction({
        items: [...changes.entries()].map(([id, value]) => ({
          menu_item_id: id,
          restaurant_id: scope === "local" ? restaurantId : null,
          channel_id: channelId,
          list_value: value,
        })),
        reason: reason.trim(),
      });
      setState(result);
      if (result.status === "ok") {
        setDraft(new Map());
        setReason("");
        router.refresh();
      }
    });
  };

  // La condición de IVA de la fila: neto igual al precio = monotributo o exento; si no, responsable inscripto.
  const vatOf = (r: RepricingRow): VatCondition | null =>
    r.list_value !== null && r.net_value !== null
      ? Math.abs(r.net_value - r.list_value) < 0.01
        ? "monotax"
        : "registered"
      : vatCondition;

  // La barra va después del panel y la tabla, a todo el ancho (como en las fichas), no dentro de la columna derecha.
  return (
    <TooltipProvider>
      <GroupLayout panel={panel}>
        {filters}
        {rows.length === 0 ? (
          empty
        ) : (
          <div className="flex flex-col gap-3 desk:min-h-0 desk:flex-[1_1_0px]">
            {/* Celular: tarjetas de consulta (computadora para operar, celular para supervisar; ADR-0036). */}
            <ul className="flex flex-col gap-2 desk:hidden" aria-label={caption}>
              {rows.map((r) => {
                const st = ROW_STATE[rowState(r, canSeeMargins)];
                return (
                  <li
                    key={r.menu_item_id}
                    className="flex flex-col gap-2 rounded-md border border-line bg-surface p-4"
                  >
                    <div className="flex flex-wrap items-start justify-between gap-2">
                      <Link
                        href={`/precios-y-carta/platos/${r.menu_item_id}${detailQuery}`}
                        className="inline-flex min-h-touch items-center font-medium text-primary underline-offset-4 hover:underline"
                      >
                        {r.display_name}
                      </Link>
                      <Badge status={st.status}>{st.label}</Badge>
                    </div>
                    <dl className="flex flex-col gap-1 text-sm">
                      <div className="flex justify-between gap-2">
                        <dt className="text-ink-muted">Precio de carta</dt>
                        <dd className="tabular-nums">{money(r.list_value)}</dd>
                      </div>
                      {canSeeMargins ? (
                        <>
                          <div className="flex justify-between gap-2">
                            <dt className="text-ink-muted">Contribución</dt>
                            <dd className="tabular-nums">{money(r.net_margin)}</dd>
                          </div>
                          <div className="flex justify-between gap-2">
                            <dt className="text-ink-muted">Food cost</dt>
                            <dd className="tabular-nums">{percent(r.food_cost_rate)}</dd>
                          </div>
                        </>
                      ) : null}
                    </dl>
                  </li>
                );
              })}
            </ul>

            <div
              role="region"
              aria-label={`${caption} (tabla)`}
              tabIndex={0}
              className="relative hidden overflow-x-auto rounded-md border border-line bg-surface focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary desk:block desk:h-0 desk:min-h-0 desk:flex-[1_1_0px] desk:overflow-auto"
            >
              <table className="w-full border-collapse text-left">
                <caption className="sr-only">{caption}</caption>
                <thead className="sticky top-0 z-10 bg-app shadow-[inset_0_-1px_0_var(--color-line)]">
                  <tr className="border-b border-line">
                    <Th>Plato (nombre de fantasía)</Th>
                    <Th right>Precio de carta</Th>
                    {canSeeMargins ? (
                      <>
                        <Th right>Sugerido</Th>
                        <Th right>Costo</Th>
                        <Th right>Contribución</Th>
                        <Th right>Food cost</Th>
                        <Th right>Suba del costo</Th>
                      </>
                    ) : null}
                    <Th>Estado</Th>
                  </tr>
                </thead>
                <tbody>
                  {rows.map((r) => {
                    const raw = draft.get(r.menu_item_id);
                    const changed = changes.get(r.menu_item_id);
                    const bad =
                      raw !== undefined && raw.trim() !== "" && parseListValue(raw) === null;
                    // Con el precio nuevo, la contribución y el food cost de la fila se recalculan acá.
                    const after =
                      changed !== undefined
                        ? marginMath(changed, r.vat_rate ?? 0.21, vatOf(r), r.cost_value, terms)
                        : null;
                    const st = changed !== undefined ? null : ROW_STATE[rowState(r, canSeeMargins)];
                    return (
                      <tr
                        key={r.menu_item_id}
                        className="border-b border-line last:border-0 hover:bg-app"
                      >
                        <td className="min-w-40 px-2 py-1.5 align-middle [overflow-wrap:break-word]">
                          <span className="flex flex-wrap items-center gap-1.5">
                            <Link
                              href={`/precios-y-carta/platos/${r.menu_item_id}${detailQuery}`}
                              className="font-medium text-primary underline-offset-4 hover:underline"
                            >
                              {r.display_name}
                            </Link>
                            {r.tags.includes("flagship") ? (
                              <Badge status="info">{TAG_LABELS.flagship}</Badge>
                            ) : null}
                            {r.status === "trial" ? <Badge status="draft">En prueba</Badge> : null}
                          </span>
                        </td>
                        <td className="px-2 py-1.5 text-right align-middle whitespace-nowrap tabular-nums">
                          {canEdit && !r.pending_request ? (
                            <span className="inline-flex flex-col items-end">
                              <label htmlFor={`precio-${r.menu_item_id}`} className="sr-only">
                                {`Precio de carta de ${r.display_name}`}
                                {changed !== undefined ? " (cambio sin enviar)" : ""}
                              </label>
                              <Input
                                id={`precio-${r.menu_item_id}`}
                                inputMode="decimal"
                                autoComplete="off"
                                placeholder={r.list_value === null ? "—" : undefined}
                                value={
                                  raw ??
                                  (r.list_value === null ? "" : String(Math.round(r.list_value)))
                                }
                                aria-invalid={bad || undefined}
                                onChange={(e) => {
                                  const next = new Map(draft);
                                  next.set(r.menu_item_id, e.target.value);
                                  setDraft(next);
                                }}
                                className={cn(
                                  "w-24 text-right tabular-nums",
                                  changed !== undefined && "border-2 border-dashed border-ink",
                                  bad && "border-bad-ink",
                                )}
                              />
                              {bad ? (
                                <span className="text-xs text-bad-ink">No es un precio</span>
                              ) : changed !== undefined ? (
                                <span className="text-xs text-ink-muted">
                                  antes {money(r.list_value)}
                                </span>
                              ) : null}
                            </span>
                          ) : (
                            money(r.list_value)
                          )}
                        </td>
                        {canSeeMargins ? (
                          <>
                            <td className="px-2 py-1.5 text-right align-middle whitespace-nowrap tabular-nums">
                              {money(r.suggested_list_value)}
                            </td>
                            <td className="px-2 py-1.5 text-right align-middle whitespace-nowrap tabular-nums">
                              {r.cost_value === null ? (
                                <MissingValue why={r.missing.join(" · ") || "Falta el dato"} />
                              ) : (
                                money(r.cost_value)
                              )}
                            </td>
                            <Cell
                              value={money(after ? after.netMargin : r.net_margin)}
                              before={after ? money(r.net_margin) : null}
                            />
                            <Cell
                              value={percent(after ? after.foodCostRate : r.food_cost_rate)}
                              before={after ? percent(r.food_cost_rate) : null}
                            />
                            <td className="px-2 py-1.5 text-right align-middle whitespace-nowrap tabular-nums">
                              {signedPercent(r.drift_rate)}
                            </td>
                          </>
                        ) : null}
                        {/* Si no entra a lo ancho (1440, o la letra de Linux), el estado pasa a dos renglones y se lee
                            entero: la tabla no se desborda (criterio 13). */}
                        <td className="min-w-28 px-2 py-1.5 align-middle">
                          {st ? (
                            <Badge status={st.status} className="whitespace-normal">
                              {st.label}
                            </Badge>
                          ) : (
                            <Badge status="review" className="whitespace-normal">
                              Cambio sin enviar
                            </Badge>
                          )}
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>
          </div>
        )}
      </GroupLayout>

      {canEdit ? (
        <div className="sticky bottom-0 z-10 -mx-gutter hidden flex-col gap-2 border-t border-line bg-surface px-gutter py-2 desk:flex wide:-mx-gutter-wide wide:px-gutter-wide">
          <FormNotice state={state} />
          <div className="flex flex-wrap items-center gap-2">
            <span className="text-base font-semibold text-ink" role="status">
              {changedPricesLabel(changes.size)}
            </span>
            <span className="mr-auto text-sm text-ink-muted">
              {invalid.length > 0
                ? `${invalid.length === 1 ? "Un precio no es válido" : `${invalid.length} precios no son válidos`}: escribilos en pesos, por ejemplo 12.100.`
                : scope === "brand"
                  ? "Precio de la marca: vale en sus locales."
                  : "Precio de este local: la marca sigue igual."}
            </span>
            <label htmlFor="carta-motivo" className="text-sm font-medium text-ink">
              Motivo<span className="sr-only"> de los precios</span>
            </label>
            <span aria-hidden="true" className="-ml-1 text-sm font-medium text-ink">
              *
            </span>
            <Input
              ref={reasonRef}
              id="carta-motivo"
              placeholder="Obligatorio: por qué cambian"
              aria-required="true"
              className="w-64"
              maxLength={500}
              value={reason}
              onChange={(e) => setReason(e.target.value)}
            />
            <Button
              type="button"
              variant="outline"
              disabled={pending || draft.size === 0}
              onClick={discard}
            >
              Descartar
            </Button>
            <Button
              type="button"
              disabled={pending || changes.size === 0 || invalid.length > 0}
              onClick={send}
            >
              {pending ? "Enviando…" : "Enviar a aprobación"}
            </Button>
          </div>
        </div>
      ) : null}
    </TooltipProvider>
  );
}

function Th({ children, right }: { children: React.ReactNode; right?: boolean }) {
  return (
    <th
      scope="col"
      className={cn(
        "px-2 py-2 align-bottom text-sm font-medium text-ink-muted",
        right ? "text-right" : "text-left",
      )}
    >
      {children}
    </th>
  );
}

function Cell({ value, before }: { value: string; before: string | null }) {
  return (
    <td className="px-2 py-1.5 text-right align-middle whitespace-nowrap tabular-nums">
      <span className="inline-flex flex-col items-end">
        {value}
        {before !== null ? <span className="text-xs text-ink-muted">antes {before}</span> : null}
      </span>
    </td>
  );
}
