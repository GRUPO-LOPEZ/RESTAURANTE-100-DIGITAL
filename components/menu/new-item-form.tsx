"use client";

import * as React from "react";

import { createMenuItemAction } from "@/app/precios-y-carta/actions";
import { FormNotice } from "@/components/form-notice";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Field, Input, Select } from "@/components/ui/field";
import type { ActionState } from "@/lib/auth/results";
import { money } from "@/lib/menu";
import type { NewItemCandidate } from "@/lib/menu-data";

const RELIABILITY: Record<string, { label: string; status: "ok" | "info" | "warn" | "none" }> = {
  verified: { label: "Verificado", status: "ok" },
  estimated: { label: "Estimado", status: "info" },
  stale: { label: "Desactualizado", status: "warn" },
  incomplete: { label: "Incompleto", status: "none" },
};

// Alta de un plato en la carta (boceto «Nuevo plato», criterio 3 de Soy: un modal corto que crea y abre la ficha).
// La marca sale del local de arriba; el rubro y el costo, de la receta; el nombre de fantasía se propone con el de la
// receta y el precio, con el sugerido. El plato entra «En prueba» y el precio va a aprobación de Dirección General. La
// descripción no se pide acá: se escribe en la ficha. Desde un producto de TapTapChef sin plato (ADR-0079), el nombre
// propuesto es el de TapTapChef (se puede cambiar) y el plato queda mapeado a ese producto.
export function NewItemForm({
  restaurantId,
  candidates,
  canPropose,
  posProduct,
}: {
  restaurantId: string;
  candidates: NewItemCandidate[];
  // Si la sesión puede proponer precios: si no (Dirección, que los aprueba), el plato se crea sin precio.
  canPropose: boolean;
  posProduct?: { id: string; name: string };
}) {
  const [state, action, pending] = React.useActionState<ActionState, FormData>(
    createMenuItemAction,
    {},
  );
  const [recipeId, setRecipeId] = React.useState("");
  const recipe = candidates.find((c) => c.recipe_id === recipeId);
  const [name, setName] = React.useState(posProduct?.name ?? "");
  const [price, setPrice] = React.useState("");
  const errors = state.fieldErrors ?? {};

  return (
    <form action={action} className="flex flex-col gap-4">
      <input type="hidden" name="restaurantId" value={restaurantId} />
      {posProduct ? <input type="hidden" name="posProductId" value={posProduct.id} /> : null}
      <FormNotice state={state} />
      <Field id="plato-receta" label="Receta de tipo plato" required error={errors.recipeId}>
        <Select
          name="recipeId"
          value={recipeId}
          onChange={(e) => {
            const next = candidates.find((c) => c.recipe_id === e.target.value);
            setRecipeId(e.target.value);
            if (!posProduct) setName(next?.recipe_name ?? "");
            setPrice(
              next?.suggested_list_value ? String(Math.round(next.suggested_list_value)) : "",
            );
          }}
        >
          <option value="" disabled>
            Elegí la receta
          </option>
          {candidates.map((c) => (
            <option key={c.recipe_id} value={c.recipe_id}>
              {`${c.recipe_name}${c.version_number ? ` · versión ${c.version_number}` : ""}${
                c.menu_items > 0
                  ? ` · ya está en ${c.menu_items === 1 ? "1 plato" : `${c.menu_items} platos`}`
                  : ""
              }`}
            </option>
          ))}
        </Select>
      </Field>
      <div className="grid gap-3 sm:grid-cols-2">
        <div className="flex flex-col gap-1">
          <span className="text-sm font-medium text-ink">Rubro</span>
          <span className="text-sm text-ink">
            {recipe ? `${recipe.category_name ?? "—"} (de la receta)` : "—"}
          </span>
        </div>
        <div className="flex flex-col gap-1">
          <span className="text-sm font-medium text-ink">Costo por porción hoy</span>
          <span className="flex items-center gap-2 text-sm text-ink tabular-nums">
            {recipe ? money(recipe.cost_value) : "—"}
            {recipe?.reliability ? (
              <Badge status={RELIABILITY[recipe.reliability]?.status ?? "none"}>
                {RELIABILITY[recipe.reliability]?.label ?? recipe.reliability}
              </Badge>
            ) : null}
          </span>
        </div>
      </div>
      <Field
        id="plato-nombre"
        label="Nombre de fantasía"
        required
        error={errors.displayName}
        hint={
          posProduct
            ? "El de la carta. Se propone con el de TapTapChef."
            : "El de la carta y TapTapChef. Se propone con el nombre de la receta."
        }
      >
        <Input
          name="displayName"
          maxLength={120}
          value={name}
          onChange={(e) => setName(e.target.value)}
        />
      </Field>
      {canPropose ? (
        <Field
          id="plato-precio"
          label="Precio de carta en salón, con IVA"
          error={errors.listValue}
          hint={
            recipe?.suggested_list_value
              ? `Sugerido ${money(recipe.suggested_list_value)} según la política del rubro. Va a aprobación de Dirección General.`
              : "Va a aprobación de Dirección General. Si lo dejás vacío, el plato queda sin precio."
          }
        >
          <Input
            name="listValue"
            inputMode="decimal"
            autoComplete="off"
            className="w-44 text-right tabular-nums"
            value={price}
            onChange={(e) => setPrice(e.target.value)}
          />
        </Field>
      ) : (
        <p className="text-sm text-ink-muted">
          El precio lo propone el Director de Marca o el Controller desde la planilla.
        </p>
      )}
      <p className="text-sm text-ink-muted">
        Entra «En prueba», con el período de gracia de la política. La descripción de la carta se
        escribe en la ficha.
      </p>
      <div className="flex justify-end gap-2">
        <Button type="submit" disabled={pending}>
          {pending
            ? "Creando…"
            : posProduct
              ? "Crear, mapear y abrir la ficha"
              : "Crear y abrir la ficha"}
        </Button>
      </div>
    </form>
  );
}
