"use client";

import * as React from "react";
import { useRouter } from "next/navigation";

import { saveMenuDraftAction } from "@/app/precios-y-carta/actions";
import { FormNotice } from "@/components/form-notice";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Input, Select } from "@/components/ui/field";
import { Tooltip, TooltipProvider } from "@/components/ui/tooltip";
import { useUnsavedWarning } from "@/components/use-unsaved-warning";
import type { ActionState } from "@/lib/auth/results";
import { money } from "@/lib/menu";
import { allergenText } from "@/lib/menus";
import type { MenuLine, MenuSheet } from "@/lib/menus-data";
import { cn } from "@/lib/utils";
import { isMeaningfulText, reasonMessage } from "@/lib/meaningful-text";

// Ficha de una carta (Prompt 7, ADR-0078): la planilla de platos del borrador se edita donde se ve (quitar, agregar,
// sección, orden y descripción propia) sobre un borrador común; la barra fija de abajo cuenta los cambios, pide el
// motivo y guarda todo en una transacción (menu.save_menu_draft). Mismo patrón que la ficha del plato (ADR-0046).

type Edit = { section?: string; sort_order?: number; description?: string };
type Draft = { removed: string[]; added: string[]; edits: Record<string, Edit> };
const EMPTY: Draft = { removed: [], added: [], edits: {} };

type Ctx = {
  editable: boolean;
  draft: Draft;
  setDraft: React.Dispatch<React.SetStateAction<Draft>>;
  count: number;
  reason: string;
  setReason: (v: string) => void;
  state: ActionState;
  pending: boolean;
  discard: () => void;
  save: () => void;
};
const SheetCtx = React.createContext<Ctx | null>(null);
const useSheet = () => {
  const c = React.useContext(SheetCtx);
  if (!c) throw new Error("Falta MenuSheetProvider");
  return c;
};
const changedRing = "border-2 border-dashed border-ink";

// Los cambios sin guardar, para el botón «Mandar a aprobar» del encabezado (fuera del proveedor).
let pendingCount = 0;
const listeners = new Set<() => void>();
function setPending(n: number) {
  if (n === pendingCount) return;
  pendingCount = n;
  listeners.forEach((l) => l());
}
function subscribe(l: () => void) {
  listeners.add(l);
  return () => {
    listeners.delete(l);
  };
}

// «Mandar a aprobar» no sale con cambios sin guardar: se mandaría lo guardado y lo editado se perdería.
export function SubmitGate({ children }: { children: React.ReactNode }) {
  const pending = React.useSyncExternalStore(
    subscribe,
    () => pendingCount,
    () => 0,
  );
  if (pending === 0) return <span className="hidden desk:contents">{children}</span>;
  return (
    <span className="hidden desk:contents">
      {/* El encabezado está fuera del TooltipProvider de la ficha: lleva el suyo. */}
      <TooltipProvider>
        <Tooltip content="Guardá o descartá los cambios primero.">
          <Button type="button" aria-disabled="true" className="opacity-60">
            Mandar a aprobar
          </Button>
        </Tooltip>
      </TooltipProvider>
    </span>
  );
}

export function MenuSheetProvider({
  menuId,
  versionId,
  editable,
  lines,
  children,
}: {
  menuId: string;
  versionId: string;
  editable: boolean;
  lines: MenuLine[];
  children: React.ReactNode;
}) {
  const router = useRouter();
  const [draft, setDraft] = React.useState<Draft>(EMPTY);
  const [reason, setReason] = React.useState("");
  const [state, setState] = React.useState<ActionState>({});
  const [pending, startTransition] = React.useTransition();
  // Si la versión cambió en el servidor (se guardó), el borrador vuelve a lo guardado.
  const key = `${versionId}:${JSON.stringify(lines.map((l) => [l.menu_item_id, l.section, l.sort_order, l.description_override]))}`;
  const [seen, setSeen] = React.useState(key);
  if (seen !== key) {
    setSeen(key);
    setDraft(EMPTY);
  }
  const byId = new Map(lines.map((l) => [l.menu_item_id, l]));
  // Solo cuenta lo que de verdad cambia contra lo guardado.
  const items = Object.entries(draft.edits)
    .filter(([id]) => byId.has(id) && !draft.removed.includes(id))
    .map(([id, e]) => {
      const l = byId.get(id)!;
      const out: { menu_item_id: string } & Edit = { menu_item_id: id };
      if (e.section !== undefined && e.section.trim() !== l.section) out.section = e.section.trim();
      if (e.sort_order !== undefined && e.sort_order !== l.sort_order)
        out.sort_order = e.sort_order;
      if (e.description !== undefined && e.description.trim() !== (l.description_override ?? ""))
        out.description = e.description.trim();
      return out;
    })
    .filter((x) => Object.keys(x).length > 1);
  const count = draft.removed.length + draft.added.length + items.length;
  useUnsavedWarning(count > 0);
  React.useEffect(() => {
    setPending(count);
    return () => setPending(0);
  }, [count]);

  const value: Ctx = {
    editable,
    draft,
    setDraft,
    count,
    reason,
    setReason,
    state,
    pending,
    discard: () => {
      setDraft(EMPTY);
      setState({});
    },
    save: () => {
      if (count === 0) return;
      if (!isMeaningfulText(reason)) {
        setState({ status: "bad", message: reasonMessage(reason) });
        document.getElementById("carta-motivo")?.focus();
        return;
      }
      if (items.some((i) => i.section === "")) {
        setState({ status: "bad", message: "Cada plato necesita su sección." });
        return;
      }
      startTransition(async () => {
        const result = await saveMenuDraftAction({
          menuId,
          versionId,
          changes: {
            ...(draft.added.length > 0 ? { add: draft.added } : {}),
            ...(draft.removed.length > 0 ? { remove: draft.removed } : {}),
            ...(items.length > 0 ? { items } : {}),
          },
          reason: reason.trim(),
        });
        setState(result);
        if (result.status === "ok") {
          setReason("");
          setDraft(EMPTY);
          router.refresh();
        }
      });
    },
  };
  return <SheetCtx.Provider value={value}>{children}</SheetCtx.Provider>;
}

// La planilla de platos (criterio 8): número y orden en celdas angostas, el texto con el resto del ancho. En el celular,
// de consulta.
export function MenuLinesEditor({
  lines,
  candidates,
  sections,
}: {
  lines: MenuLine[];
  candidates: MenuSheet["candidates"];
  sections: string[];
}) {
  const { editable, draft, setDraft } = useSheet();
  const [toAdd, setToAdd] = React.useState("");
  const [extra, setExtra] = React.useState<string[]>([]);
  const [newSection, setNewSection] = React.useState("");
  // Las secciones salen de una lista (criterio 9): las de la marca, las de esta carta y las agregadas acá.
  const options = Array.from(
    new Map(
      [...sections, ...lines.map((l) => l.section), ...extra].map((x) => [
        x.trim().toLocaleLowerCase("es"),
        x.trim(),
      ]),
    ).values(),
  ).sort((a, b) => a.localeCompare(b, "es"));
  const edit = (id: string, patch: Edit) =>
    setDraft((d) => ({ ...d, edits: { ...d.edits, [id]: { ...d.edits[id], ...patch } } }));
  const toggleRemove = (id: string) =>
    setDraft((d) => ({
      ...d,
      removed: d.removed.includes(id) ? d.removed.filter((x) => x !== id) : [...d.removed, id],
    }));
  const pendingAdds = candidates.filter((c) => draft.added.includes(c.menu_item_id));
  const rest = candidates.filter((c) => !draft.added.includes(c.menu_item_id));

  return (
    <div className="flex flex-col gap-2">
      <table className="w-full border-collapse text-sm">
        <caption className="sr-only">Platos de la carta</caption>
        <thead className="sticky top-0 z-10 bg-surface shadow-[inset_0_-1px_0_var(--color-line)]">
          <tr className="text-ink-muted">
            <th scope="col" className="py-1 pr-2 text-left font-medium">
              Plato
            </th>
            <th scope="col" className="w-40 py-1 pr-2 text-left font-medium">
              Sección
            </th>
            {editable ? (
              <th scope="col" className="w-20 py-1 pr-2 text-right font-medium">
                Orden
              </th>
            ) : null}
            <th scope="col" className="py-1 pr-2 text-left font-medium">
              Descripción
            </th>
            <th scope="col" className="w-24 py-1 text-right font-medium">
              Precio
            </th>
            {editable ? (
              <th scope="col" className="w-20 py-1 text-right font-medium">
                <span className="sr-only">Quitar</span>
              </th>
            ) : null}
          </tr>
        </thead>
        <tbody>
          {lines.map((l) => {
            const e = draft.edits[l.menu_item_id] ?? {};
            const removed = draft.removed.includes(l.menu_item_id);
            const section = e.section ?? l.section;
            const order = e.sort_order ?? l.sort_order;
            const desc = e.description ?? l.description_override ?? "";
            return (
              <tr
                key={l.menu_item_id}
                className={cn(
                  "border-b border-line last:border-0",
                  removed && "bg-bad text-bad-ink",
                )}
              >
                <th scope="row" className="py-1 pr-2 text-left align-middle font-normal">
                  <span className={cn("block font-medium", removed && "line-through")}>
                    {l.display_name}
                  </span>
                  <span
                    className={cn("block text-xs", removed ? "text-bad-ink" : "text-ink-muted")}
                  >
                    {removed
                      ? "Sale de la carta (cambio sin guardar)"
                      : `${l.code}${l.item_status === "trial" ? " · en prueba" : ""} · ${allergenText(l.allergens)}`}
                  </span>
                </th>
                <td className="py-1 pr-2 align-middle">
                  {editable && !removed ? (
                    <Select
                      aria-label={`Sección de ${l.display_name}`}
                      value={section}
                      onChange={(ev) => edit(l.menu_item_id, { section: ev.target.value })}
                      className={cn("h-8", section.trim() !== l.section && changedRing)}
                    >
                      {options.map((o) => (
                        <option key={o} value={o}>
                          {o}
                        </option>
                      ))}
                    </Select>
                  ) : (
                    section
                  )}
                </td>
                {editable ? (
                  <td className="py-1 pr-2 align-middle">
                    {removed ? null : (
                      <Input
                        aria-label={`Orden de ${l.display_name}`}
                        inputMode="numeric"
                        value={String(order)}
                        onChange={(ev) => {
                          const n = Number(ev.target.value.replace(/\D/g, ""));
                          edit(l.menu_item_id, { sort_order: Math.min(100_000, n) });
                        }}
                        className={cn(
                          "h-8 text-right tabular-nums",
                          order !== l.sort_order && changedRing,
                        )}
                      />
                    )}
                  </td>
                ) : null}
                <td className="py-1 pr-2 align-middle">
                  {editable && !removed ? (
                    <Input
                      aria-label={`Descripción de ${l.display_name} en esta carta`}
                      maxLength={600}
                      placeholder={l.description ?? "La del plato"}
                      value={desc}
                      onChange={(ev) => edit(l.menu_item_id, { description: ev.target.value })}
                      className={cn(
                        "h-8",
                        desc.trim() !== (l.description_override ?? "") && changedRing,
                      )}
                    />
                  ) : (
                    <span className={cn(!l.description && !removed && "text-ink-muted")}>
                      {l.description ?? "Sin descripción"}
                    </span>
                  )}
                </td>
                <td className="py-1 text-right align-middle tabular-nums">
                  {l.list_value === null ? (
                    <Badge status={removed ? "none" : "bad"}>Sin precio</Badge>
                  ) : (
                    <>
                      {money(l.list_value)}
                      {l.channel_fallback ? (
                        <span className={cn("block text-xs", !removed && "text-ink-muted")}>
                          el de salón
                        </span>
                      ) : null}
                    </>
                  )}
                </td>
                {editable ? (
                  <td className="py-1 text-right align-middle">
                    <Button
                      type="button"
                      variant="link"
                      className={cn("min-h-8 px-0", removed && "text-bad-ink underline")}
                      aria-label={`${removed ? "Deshacer: volver a poner" : "Quitar"} ${l.display_name}`}
                      onClick={() => toggleRemove(l.menu_item_id)}
                    >
                      {removed ? "Deshacer" : "Quitar"}
                    </Button>
                  </td>
                ) : null}
              </tr>
            );
          })}
          {pendingAdds.map((c) => (
            <tr
              key={c.menu_item_id}
              className="border-b border-line bg-ok text-ok-ink last:border-0"
            >
              <th scope="row" className="py-1 pr-2 text-left align-middle font-normal">
                <span className="block font-medium">{c.display_name}</span>
                <span className="block text-xs">Entra a la carta (cambio sin guardar)</span>
              </th>
              <td className="py-1 pr-2 align-middle">{c.section}</td>
              <td className="py-1 pr-2 align-middle" />
              <td className="py-1 pr-2 align-middle">La del plato</td>
              <td className="py-1 text-right align-middle">Al guardar</td>
              <td className="py-1 text-right align-middle">
                <Button
                  type="button"
                  variant="link"
                  className="min-h-8 px-0 text-ok-ink underline"
                  aria-label={`Deshacer: no agregar ${c.display_name}`}
                  onClick={() =>
                    setDraft((d) => ({ ...d, added: d.added.filter((x) => x !== c.menu_item_id) }))
                  }
                >
                  Deshacer
                </Button>
              </td>
            </tr>
          ))}
        </tbody>
      </table>
      {editable ? (
        <div className="flex flex-wrap items-center gap-2">
          {rest.length > 0 ? (
            <>
              {/* Elegir no agrega: agrega el botón (con el teclado, cada flecha cambiaría la elección). */}
              <Select
                aria-label="Plato de la marca para agregar"
                value={toAdd}
                className="h-8 w-72"
                onChange={(ev) => setToAdd(ev.target.value)}
              >
                <option value="">Elegí un plato…</option>
                {rest.map((c) => (
                  <option key={c.menu_item_id} value={c.menu_item_id}>
                    {`${c.display_name} · ${c.section}`}
                  </option>
                ))}
              </Select>
              <Button
                type="button"
                variant="outline"
                size="sm"
                disabled={!toAdd}
                onClick={() => {
                  setDraft((d) => ({ ...d, added: [...d.added, toAdd] }));
                  setToAdd("");
                }}
              >
                + Agregar plato
              </Button>
            </>
          ) : null}
          <Input
            aria-label="Sección nueva"
            placeholder="Sección nueva"
            maxLength={60}
            value={newSection}
            onChange={(ev) => setNewSection(ev.target.value.replace(/[<>]/g, ""))}
            className="ml-auto h-8 w-44"
          />
          <Button
            type="button"
            variant="outline"
            size="sm"
            disabled={newSection.trim().length === 0}
            onClick={() => {
              setExtra((x) => [...x, newSection.trim()]);
              setNewSection("");
            }}
          >
            + Agregar sección
          </Button>
        </div>
      ) : null}
    </div>
  );
}

export function MenuSheetBar() {
  const { editable, count, reason, setReason, state, pending, discard, save } = useSheet();
  if (!editable) return null;
  return (
    <div className="sticky bottom-0 z-10 -mx-gutter hidden flex-col gap-2 border-t border-line bg-surface px-gutter py-2 desk:flex wide:-mx-gutter-wide wide:px-gutter-wide">
      <FormNotice state={state} />
      <div className="flex flex-wrap items-center gap-2">
        <span className="mr-auto text-base font-semibold text-ink" role="status">
          {count === 0
            ? "Sin cambios"
            : count === 1
              ? "1 cambio sin guardar"
              : `${count} cambios sin guardar`}
        </span>
        <label htmlFor="carta-motivo" className="text-sm font-medium text-ink">
          Motivo<span className="sr-only"> de los cambios</span>
        </label>
        <span aria-hidden="true" className="-ml-1 text-sm font-medium text-ink">
          *
        </span>
        <Input
          id="carta-motivo"
          placeholder="Obligatorio: por qué cambia"
          aria-required="true"
          className="w-80"
          maxLength={500}
          value={reason}
          onChange={(e) => setReason(e.target.value)}
        />
        <Button type="button" variant="outline" disabled={pending || count === 0} onClick={discard}>
          Descartar
        </Button>
        <Button type="button" disabled={pending || count === 0} onClick={save}>
          {pending ? "Guardando…" : "Guardar cambios"}
        </Button>
      </div>
    </div>
  );
}
