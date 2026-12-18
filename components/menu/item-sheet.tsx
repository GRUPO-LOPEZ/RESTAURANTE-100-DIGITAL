"use client";

import * as React from "react";
import { useRouter } from "next/navigation";

import { saveItemSheetAction } from "@/app/precios-y-carta/actions";
import { FormNotice } from "@/components/form-notice";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Field, Input, Select, Textarea } from "@/components/ui/field";
import { useUnsavedWarning } from "@/components/use-unsaved-warning";
import type { ActionState } from "@/lib/auth/results";
import { TAGS, TAG_LABELS, type MenuTag } from "@/lib/menu";
import { cn } from "@/lib/utils";
import { isMeaningfulText, reasonMessage } from "@/lib/meaningful-text";

// Ficha del plato (Fase 4, ADR-0075): se edita donde se ve (nombre de fantasía, descripción y etiquetas) sobre un
// borrador común; la barra fija de abajo cuenta los cambios, pide el motivo y guarda todo en una transacción
// (menu.save_item_sheet). Mismo patrón que las fichas de proveedor y de materia prima (ADR-0046).

type Draft = { displayName: string; description: string; tags: MenuTag[] };

type Ctx = {
  editable: boolean;
  saved: Draft;
  draft: Draft;
  set: (patch: Partial<Draft>) => void;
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
  if (!c) throw new Error("Falta ItemSheetProvider");
  return c;
};
const changedRing = "border-2 border-dashed border-ink";

export function ItemSheetProvider({
  itemId,
  editable,
  initial,
  children,
}: {
  itemId: string;
  editable: boolean;
  initial: Draft;
  children: React.ReactNode;
}) {
  const router = useRouter();
  const [draft, setDraft] = React.useState<Draft>(initial);
  const [reason, setReason] = React.useState("");
  const [state, setState] = React.useState<ActionState>({});
  const [pending, startTransition] = React.useTransition();
  // Si la ficha cambió en el servidor (se guardó), el borrador vuelve a lo guardado.
  // (Se compara durante el render, como recomienda React, en vez de un efecto.)
  const key = JSON.stringify(initial);
  const [seen, setSeen] = React.useState(key);
  if (seen !== key) {
    setSeen(key);
    setDraft(initial);
  }

  const nameChanged = draft.displayName.trim() !== initial.displayName;
  const descChanged = draft.description.trim() !== initial.description;
  const tagsOn = draft.tags.filter((t) => !initial.tags.includes(t));
  const tagsOff = initial.tags.filter((t) => !draft.tags.includes(t));
  const count = (nameChanged ? 1 : 0) + (descChanged ? 1 : 0) + tagsOn.length + tagsOff.length;
  useUnsavedWarning(count > 0);

  const value: Ctx = {
    editable,
    saved: initial,
    draft,
    set: (patch) => setDraft((d) => ({ ...d, ...patch })),
    count,
    reason,
    setReason,
    state,
    pending,
    discard: () => {
      setDraft(initial);
      setState({});
    },
    save: () => {
      if (count === 0) return;
      if (!isMeaningfulText(reason)) {
        setState({ status: "bad", message: reasonMessage(reason) });
        document.getElementById("plato-motivo")?.focus();
        return;
      }
      startTransition(async () => {
        const result = await saveItemSheetAction({
          id: itemId,
          changes: {
            ...(nameChanged ? { display_name: draft.displayName.trim() } : {}),
            ...(descChanged ? { menu_description: draft.description.trim() } : {}),
            ...(tagsOn.length > 0 ? { tags_on: tagsOn } : {}),
            ...(tagsOff.length > 0 ? { tags_off: tagsOff } : {}),
          },
          reason: reason.trim(),
        });
        setState(result);
        if (result.status === "ok") {
          setReason("");
          router.refresh();
        }
      });
    },
  };
  return <SheetCtx.Provider value={value}>{children}</SheetCtx.Provider>;
}

// «En la carta»: nombre de fantasía y descripción, editables donde se ven (en la computadora; en el celular, de
// consulta: la barra de guardar no está, ADR-0036).
export function MenuTextFields() {
  const { editable, saved, draft, set } = useSheet();
  const read = (
    <dl className="flex flex-col gap-2 text-sm">
      <div>
        <dt className="text-ink-muted">Nombre de fantasía</dt>
        <dd className="text-ink">{saved.displayName}</dd>
      </div>
      <div>
        <dt className="text-ink-muted">Descripción</dt>
        <dd className="text-ink">{saved.description || "Sin descripción todavía."}</dd>
      </div>
    </dl>
  );
  if (!editable) return read;
  return (
    <>
      <div className="hidden desk:contents">
        <div className="flex flex-col gap-3">
          <Field id="plato-nombre-fantasia" label="Nombre de fantasía" required>
            <Input
              maxLength={120}
              value={draft.displayName}
              onChange={(e) => set({ displayName: e.target.value })}
              className={cn(draft.displayName.trim() !== saved.displayName && changedRing)}
            />
          </Field>
          <Field
            id="plato-descripcion"
            label="Descripción"
            hint="La que lee el cliente en la carta."
          >
            <Textarea
              rows={3}
              maxLength={600}
              value={draft.description}
              onChange={(e) => set({ description: e.target.value })}
              className={cn(draft.description.trim() !== saved.description && changedRing)}
            />
          </Field>
        </div>
      </div>
      <div className="desk:hidden">{read}</div>
    </>
  );
}

// Etiquetas estratégicas (boceto): las puestas como chips con «✕» y «+ Agregar» (un desplegable: son más de 5,
// criterio 9). En el celular, de consulta.
export function TagEditor() {
  const { editable, saved, draft, set } = useSheet();
  const read =
    saved.tags.length === 0 ? (
      <p className="text-sm text-ink-muted">Sin etiquetas.</p>
    ) : (
      <ul className="flex flex-wrap gap-1.5" aria-label="Etiquetas">
        {saved.tags.map((t) => (
          <li key={t}>
            <Badge status="info">{TAG_LABELS[t]}</Badge>
          </li>
        ))}
      </ul>
    );
  if (!editable) return read;
  const rest = TAGS.filter((t) => !draft.tags.includes(t));
  return (
    <>
      <div className="hidden desk:contents">
        <div className="flex flex-wrap items-center gap-1.5">
          {draft.tags.length === 0 ? (
            <span className="text-sm text-ink-muted">Sin etiquetas.</span>
          ) : null}
          {draft.tags.map((t) => (
            <span
              key={t}
              className={cn(
                "inline-flex items-center gap-1 rounded-sm bg-info pl-2 text-sm text-info-ink",
                !saved.tags.includes(t) && "border border-dashed border-ink",
              )}
            >
              {TAG_LABELS[t]}
              {!saved.tags.includes(t) ? (
                <span className="sr-only"> (cambio sin guardar)</span>
              ) : null}
              <button
                type="button"
                aria-label={`Quitar la etiqueta ${TAG_LABELS[t]}`}
                onClick={() => set({ tags: draft.tags.filter((x) => x !== t) })}
                className="inline-flex min-h-8 min-w-8 items-center justify-center rounded-sm focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary"
              >
                <span aria-hidden="true">✕</span>
              </button>
            </span>
          ))}
          {rest.length > 0 ? (
            <Select
              aria-label="Agregar una etiqueta"
              value=""
              className="w-auto"
              onChange={(e) =>
                e.target.value && set({ tags: [...draft.tags, e.target.value as MenuTag] })
              }
            >
              <option value="">+ Agregar</option>
              {rest.map((t) => (
                <option key={t} value={t}>
                  {TAG_LABELS[t]}
                </option>
              ))}
            </Select>
          ) : null}
        </div>
        {saved.tags.filter((t) => !draft.tags.includes(t)).length > 0 ? (
          <p className="mt-1 text-xs text-ink-muted">
            {`Se quitan: ${saved.tags
              .filter((t) => !draft.tags.includes(t))
              .map((t) => TAG_LABELS[t])
              .join(", ")} (cambio sin guardar).`}
          </p>
        ) : null}
      </div>
      <div className="desk:hidden">{read}</div>
    </>
  );
}

export function ItemSheetBar() {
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
        <label htmlFor="plato-motivo" className="text-sm font-medium text-ink">
          Motivo<span className="sr-only"> de los cambios</span>
        </label>
        <span aria-hidden="true" className="-ml-1 text-sm font-medium text-ink">
          *
        </span>
        <Input
          id="plato-motivo"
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
