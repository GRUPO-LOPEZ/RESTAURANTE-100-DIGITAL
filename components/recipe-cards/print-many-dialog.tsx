"use client";

import { Printer } from "lucide-react";
import { useState, useTransition } from "react";

import { Button } from "@/components/ui/button";
import { Checkbox } from "@/components/ui/checkbox";
import { Modal } from "@/components/ui/dialog";
import { Segmented } from "@/components/ui/segmented";
import { printableRecipesAction } from "@/app/recetas/actions";
import { PRINT_MANY_LIMIT, PRINT_MODES, type PrintFilter } from "@/lib/print-many";
import { RECIPE_CARDS } from "@/lib/recipe-cards";

// Imprimir varias recetas juntas (M8 de la revisión de Soy): las del filtro de la pantalla vienen marcadas; se elige la
// ficha y si va una por hoja o juntas. Lleva a la vista previa (/recetas/imprimir), que es la que se imprime.
export function PrintManyDialog({ filter, back }: { filter: PrintFilter; back: string }) {
  const [open, setOpen] = useState(false);
  // Las recetas del filtro con versión vigente, hasta el tope: se leen al abrir (null: todavía no, o no se pudo).
  const [recipes, setRecipes] = useState<{ id: string; name: string; code: string }[]>([]);
  const [more, setMore] = useState(false);
  const [state, setState] = useState<"idle" | "loading" | "ready" | "failed">("idle");
  const [, startTransition] = useTransition();
  const [checked, setChecked] = useState<Set<string>>(new Set());
  const [card, setCard] = useState<string>("servicio");
  const [mode, setMode] = useState<string>("hoja");
  const selected = recipes.filter((r) => checked.has(r.id));
  function openDialog() {
    setOpen(true);
    setState("loading");
    startTransition(async () => {
      const result = await printableRecipesAction(filter);
      if (!result) {
        setState("failed");
        return;
      }
      setRecipes(result.recipes);
      setMore(result.more);
      setChecked(new Set(result.recipes.map((r) => r.id)));
      setState("ready");
    });
  }
  const href = `/recetas/imprimir?${new URLSearchParams([
    ["ids", selected.map((r) => r.id).join(",")],
    ["ver", card],
    ["modo", mode],
    ["volver", back],
  ]).toString()}`;

  return (
    <>
      <Button type="button" variant="outline" aria-haspopup="dialog" onClick={openDialog}>
        <Printer aria-hidden="true" />
        Imprimir varias
      </Button>
      <Modal
        open={open}
        onOpenChange={setOpen}
        title="Imprimir varias recetas"
        description={
          more
            ? `Vienen marcadas las primeras ${PRINT_MANY_LIMIT} del filtro con versión vigente.`
            : "Vienen marcadas las del filtro con versión vigente."
        }
      >
        {state === "loading" ? (
          <p role="status" className="text-sm text-ink-muted">
            Buscando las recetas del filtro…
          </p>
        ) : state === "failed" ? (
          <p role="alert" className="text-sm text-ink">
            No pudimos cargar las recetas. Cerrá y probá de nuevo.
          </p>
        ) : recipes.length === 0 ? (
          <p className="text-sm text-ink">
            Ninguna receta del filtro tiene versión vigente. Cambiá el rubro o la búsqueda.
          </p>
        ) : (
          <>
            <fieldset className="flex flex-col gap-2">
              <legend className="mb-1 text-sm font-medium text-ink">Recetas</legend>
              <div className="flex items-center gap-2">
                <span aria-live="polite" className="mr-auto text-sm text-ink tabular-nums">
                  {selected.length} de {recipes.length} marcadas
                </span>
                <Button
                  type="button"
                  variant="ghost"
                  size="sm"
                  onClick={() => setChecked(new Set(recipes.map((r) => r.id)))}
                >
                  Marcar todas
                </Button>
                <Button
                  type="button"
                  variant="ghost"
                  size="sm"
                  onClick={() => setChecked(new Set())}
                >
                  Desmarcar todas
                </Button>
              </div>
              {/* En la computadora, dos columnas: 20 recetas entran sin desplazarse. */}
              <div className="relative max-h-64 overflow-y-auto rounded-sm border border-line px-3 desk:grid desk:max-h-none desk:grid-cols-2 desk:gap-x-4 desk:overflow-visible">
                {recipes.map((r) => (
                  <Checkbox
                    key={r.id}
                    id={`imprimir-${r.id}`}
                    label={`${r.name} · ${r.code}`}
                    checked={checked.has(r.id)}
                    onChange={(e) => {
                      const next = new Set(checked);
                      if (e.target.checked) next.add(r.id);
                      else next.delete(r.id);
                      setChecked(next);
                    }}
                    className="desk:min-h-9 desk:text-sm"
                  />
                ))}
              </div>
            </fieldset>
            <Segmented
              name="imprimir-ficha"
              legend="Qué ficha"
              options={RECIPE_CARDS.map((c) => ({ value: c.key, label: c.label }))}
              value={card}
              onChange={setCard}
              compact
            />
            <Segmented
              name="imprimir-modo"
              legend="Cómo: una por hoja, o juntas para aprovechar las hojas"
              options={PRINT_MODES.map((m) => ({ value: m.value, label: m.label }))}
              value={mode}
              onChange={setMode}
              compact
            />
          </>
        )}
        <div className="flex flex-wrap items-center justify-end gap-2">
          {state === "ready" && recipes.length > 0 && selected.length === 0 ? (
            <p className="mr-auto text-sm text-ink">Marcá al menos una receta.</p>
          ) : null}
          <Button type="button" variant="outline" onClick={() => setOpen(false)}>
            Cancelar
          </Button>
          {selected.length > 0 ? (
            <Button asChild>
              <a href={href}>Ver para imprimir</a>
            </Button>
          ) : (
            <Button type="button" disabled>
              Ver para imprimir
            </Button>
          )}
        </div>
      </Modal>
    </>
  );
}
