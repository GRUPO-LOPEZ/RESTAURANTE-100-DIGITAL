"use client";

import * as React from "react";
import { useRouter } from "next/navigation";

import { saveMappingsAction } from "@/app/precios-y-carta/actions";
import { FormNotice } from "@/components/form-notice";
import { NewItemForm } from "@/components/menu/new-item-form";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Modal } from "@/components/ui/dialog";
import { Input, Select } from "@/components/ui/field";
import { GroupLayout } from "@/components/ui/group-panel";
import { InfoTip } from "@/components/ui/info-tip";
import { useUnsavedWarning } from "@/components/use-unsaved-warning";
import type { ActionState } from "@/lib/auth/results";
import { money } from "@/lib/menu";
import type { NewItemCandidate } from "@/lib/menu-data";
import { mappingChanges, type MappingDraft } from "@/lib/sales";
import type { Unmapped, UnmappedProduct } from "@/lib/sales-data";
import { cn } from "@/lib/utils";
import { isMeaningfulText, reasonMessage } from "@/lib/meaningful-text";

// Platos → «Sin mapear en TapTapChef» (Prompt 5B, ADR-0079): los productos que se vendieron en el local en los últimos
// 30 días y no tienen plato. Para cada uno, la sugerencia (el mapeo del mismo código en otro local de la marca o un
// nombre parecido) se confirma con un clic; otro plato se elige en la lista; si el plato no existe, «Crear plato» abre
// el alta con el nombre de TapTapChef. Todo va a un borrador que se guarda en un lote con motivo (ADR-0039). Sin plato,
// la venta de ese producto no cuenta para los márgenes ni para la matriz de su rubro.

const CHANGED = "border-2 border-dashed border-ink";
const units = new Intl.NumberFormat("es-AR", { maximumFractionDigits: 2 });
const REASON: Record<UnmappedProduct["suggestions"][number]["reason"], string> = {
  other_place: "así está en otro local de la marca",
  name: "nombre parecido",
};

export function UnmappedTable({
  restaurantId,
  placeName,
  data,
  panel,
  create,
}: {
  restaurantId: string;
  placeName: string;
  data: Unmapped;
  panel: React.ReactNode;
  // Para «Crear plato»: las recetas que pueden ser plato y si la sesión propone precios. null: no da de alta platos.
  create: { candidates: NewItemCandidate[]; canPropose: boolean } | null;
}) {
  const router = useRouter();
  const saved: MappingDraft = React.useMemo(() => ({}), []);
  const [draft, setDraft] = React.useState<MappingDraft>(saved);
  const key = data.products.map((p) => p.id).join(",");
  const [seen, setSeen] = React.useState(key);
  if (seen !== key) {
    setSeen(key);
    setDraft(saved);
  }
  const [reason, setReason] = React.useState("");
  const [state, setState] = React.useState<ActionState>({});
  const [pending, startTransition] = React.useTransition();
  const [creating, setCreating] = React.useState<UnmappedProduct | null>(null);
  const changes = mappingChanges(saved, draft);
  const count = changes.length;
  useUnsavedWarning(count > 0);
  const caption = `Productos de TapTapChef sin plato en ${placeName}, últimos 30 días`;
  const canMap = data.can_map;

  const pick = (id: string, menuItemId: string) =>
    setDraft((d) => ({ ...d, [id]: d[id] === menuItemId ? "" : menuItemId }));

  const save = () => {
    if (count === 0) return;
    if (!isMeaningfulText(reason)) {
      setState({ status: "bad", message: reasonMessage(reason) });
      document.getElementById("mapeo-motivo")?.focus();
      return;
    }
    startTransition(async () => {
      const result = await saveMappingsAction({ restaurantId, changes, reason: reason.trim() });
      setState(result);
      if (result.status === "ok") {
        setReason("");
        setDraft(saved);
        router.refresh();
      }
    });
  };

  return (
    <>
      <GroupLayout panel={panel}>
        <div className="flex flex-wrap items-center gap-2 text-sm text-ink">
          <span>
            Sin plato, la venta de un producto no cuenta para los márgenes ni para la matriz de su
            rubro.
          </span>
          <InfoTip label="Cómo se mapea" className="desk:size-8">
            Cada producto que se vende en TapTapChef tiene que corresponder a un plato de la carta.
            Confirmá la sugerencia con un clic o elegí otro plato. Los descuentos y lo que se vende
            en $0 no se mapean. Guardá todo junto, con el motivo.
          </InfoTip>
        </div>
        {data.total > data.products.length ? (
          <p className="text-sm text-ink" role="note">
            {`Se muestran los ${data.products.length} que más vendieron, de ${data.total}. Al mapearlos aparecen los siguientes.`}
          </p>
        ) : null}
        {data.products.length === 0 ? (
          <p className="rounded-md border border-line bg-surface p-4 text-sm text-ink">
            Todo lo que se vendió en {placeName} en los últimos 30 días tiene plato.
          </p>
        ) : (
          <div className="flex flex-col gap-3 desk:min-h-0 desk:flex-[1_1_0px]">
            {/* Celular: de consulta (el mapeo se guarda en la computadora, con la barra de abajo). */}
            <ul className="flex flex-col gap-2 desk:hidden" aria-label={caption}>
              {data.products.map((p) => {
                const s = p.suggestions[0];
                return (
                  <li
                    key={p.id}
                    className="flex flex-col gap-2 rounded-md border border-line bg-surface p-4"
                  >
                    <span className="font-medium text-ink">{p.name}</span>
                    <span className="text-sm text-ink-muted">
                      {`${units.format(p.units)} u. · ${money(p.amount)} en 30 días`}
                    </span>
                    {s ? <span className="text-sm text-ink">{`Sugerido: ${s.name}`}</span> : null}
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
                    <Th>Producto en TapTapChef</Th>
                    <Th right>Vendido en 30 días</Th>
                    <Th>Plato de la carta</Th>
                  </tr>
                </thead>
                <tbody>
                  {data.products.map((p) => {
                    const s = p.suggestions[0];
                    const value = draft[p.id] ?? "";
                    const changed = value !== "";
                    return (
                      <tr key={p.id} className="border-b border-line last:border-0 hover:bg-app">
                        <td className="min-w-48 px-2 py-1.5 align-middle [overflow-wrap:break-word]">
                          <span className="block font-medium text-ink">{p.name}</span>
                          <span className="block text-xs text-ink-muted">
                            {`Código ${p.code}${p.category ? ` · ${p.category}` : ""}`}
                          </span>
                        </td>
                        <td className="px-2 py-1.5 text-right align-middle whitespace-nowrap tabular-nums">
                          <span className="block text-ink">{money(p.amount)}</span>
                          <span className="block text-xs text-ink-muted">
                            {`${units.format(p.units)} u.`}
                          </span>
                        </td>
                        <td className="px-2 py-1.5 align-middle">
                          {canMap ? (
                            <span className="flex flex-wrap items-center gap-2">
                              {s ? (
                                <SuggestionButton
                                  product={p}
                                  name={s.name}
                                  hint={REASON[s.reason]}
                                  pressed={value === s.menu_item_id}
                                  onClick={() => pick(p.id, s.menu_item_id)}
                                />
                              ) : (
                                <Badge status="none">Sin sugerencia</Badge>
                              )}
                              <Select
                                aria-label={`Otro plato para «${p.name}»${changed ? " (cambio sin guardar)" : ""}`}
                                value={value}
                                onChange={(e) =>
                                  setDraft((d) => ({ ...d, [p.id]: e.target.value }))
                                }
                                className={cn(
                                  "w-56 desk:min-h-control-sm",
                                  changed && value !== s?.menu_item_id && CHANGED,
                                )}
                              >
                                <option value="">{s ? "Otro plato…" : "Elegí el plato…"}</option>
                                {data.items.map((i) => (
                                  <option key={i.id} value={i.id}>
                                    {i.name}
                                  </option>
                                ))}
                              </Select>
                              {create && data.can_create ? (
                                <Button
                                  type="button"
                                  variant="outline"
                                  className="desk:min-h-control-sm"
                                  onClick={() => setCreating(p)}
                                  aria-label={`Crear plato desde «${p.name}»`}
                                >
                                  Crear plato
                                </Button>
                              ) : null}
                            </span>
                          ) : s ? (
                            <span className="text-sm text-ink">{`Sugerido: ${s.name}`}</span>
                          ) : (
                            <Badge status="none">Sin sugerencia</Badge>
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

      {canMap ? (
        <div className="sticky bottom-0 z-10 -mx-gutter hidden flex-col gap-2 border-t border-line bg-surface px-gutter py-2 desk:flex wide:-mx-gutter-wide wide:px-gutter-wide">
          <FormNotice state={state} />
          <div className="flex flex-wrap items-center gap-2">
            <span className="mr-auto text-base font-semibold text-ink" role="status">
              {count === 0
                ? "Sin cambios"
                : count === 1
                  ? "1 mapeo sin guardar"
                  : `${count} mapeos sin guardar`}
            </span>
            <label htmlFor="mapeo-motivo" className="text-sm font-medium text-ink">
              Motivo<span className="sr-only"> de los cambios</span>
            </label>
            <span aria-hidden="true" className="-ml-1 text-sm font-medium text-ink">
              *
            </span>
            <Input
              id="mapeo-motivo"
              placeholder="Por qué cambia"
              aria-required="true"
              className="w-80"
              maxLength={500}
              value={reason}
              onChange={(e) => setReason(e.target.value)}
            />
            <Button
              type="button"
              variant="outline"
              disabled={pending || count === 0}
              onClick={() => {
                setDraft(saved);
                setState({});
              }}
            >
              Descartar
            </Button>
            <Button type="button" disabled={pending || count === 0} onClick={save}>
              {pending ? "Guardando…" : "Guardar cambios"}
            </Button>
          </div>
        </div>
      ) : null}

      {create && creating ? (
        <Modal
          open
          onOpenChange={(next) => {
            if (!next) setCreating(null);
          }}
          title="Nuevo plato desde TapTapChef"
          description={`Para ${placeName}. Queda mapeado a «${creating.name}». El código se pone solo.`}
        >
          <NewItemForm
            restaurantId={restaurantId}
            candidates={create.candidates}
            canPropose={create.canPropose}
            posProduct={{ id: creating.id, name: creating.name }}
          />
        </Modal>
      ) : null}
    </>
  );
}

// Confirmar la sugerencia: un botón que se aprieta (toggle de un clic, ADR-0039).
function SuggestionButton({
  product,
  name,
  hint,
  pressed,
  onClick,
}: {
  product: UnmappedProduct;
  name: string;
  hint?: string;
  pressed: boolean;
  onClick: () => void;
}) {
  return (
    <button
      type="button"
      aria-pressed={pressed}
      aria-label={`${pressed ? "Confirmado" : "Confirmar"}: «${product.name}» es «${name}»${hint ? ` (${hint})` : ""}${pressed ? " (cambio sin guardar)" : ""}`}
      title={hint ? `Sugerido: ${hint}` : undefined}
      onClick={onClick}
      className={cn(
        "inline-flex min-h-touch items-center gap-1 rounded-sm px-2 text-left text-sm font-medium desk:min-h-control-sm",
        "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary",
        pressed
          ? cn("bg-ok text-ok-ink", CHANGED)
          : "border border-line bg-surface text-ink hover:bg-line/50",
      )}
    >
      <span aria-hidden="true">{pressed ? "✓" : "Confirmar:"}</span>
      <span>{name}</span>
    </button>
  );
}

function Th({ children, right }: { children: React.ReactNode; right?: boolean }) {
  return (
    <th
      scope="col"
      className={cn(
        "px-2 py-1.5 text-sm font-medium whitespace-nowrap text-ink-muted",
        right && "text-right",
      )}
    >
      {children}
    </th>
  );
}
