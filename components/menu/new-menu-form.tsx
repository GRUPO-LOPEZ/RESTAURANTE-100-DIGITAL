"use client";

import * as React from "react";

import { createMenuAction } from "@/app/precios-y-carta/actions";
import { FormNotice } from "@/components/form-notice";
import { Button } from "@/components/ui/button";
import { Field, Input, Select } from "@/components/ui/field";
import { SegmentedField } from "@/components/ui/segmented-field";
import type { ActionState } from "@/lib/auth/results";

type Option = { id: string; name: string };

// Alta de una carta (criterio 3 de Soy: un modal corto que crea el borrador y abre la ficha). Dónde vale (toda la marca
// o un local, como excepción), el canal, el horario (de la lista del catálogo) y el nombre, que se propone solo. Los
// platos entran solos: los de la marca que se venden ahí. Con pocas opciones, botones a la vista (criterio 9).
export function NewMenuForm({
  brands,
  channels,
  periods,
  restaurantId,
}: {
  brands: (Option & { restaurants: Option[] })[];
  channels: Option[];
  periods: Option[];
  // El local de arriba: la excepción de ese local queda elegida.
  restaurantId?: string;
}) {
  const [state, action, pending] = React.useActionState<ActionState, FormData>(
    createMenuAction,
    {},
  );
  const [brandId, setBrandId] = React.useState(
    (brands.find((b) => b.restaurants.some((r) => r.id === restaurantId)) ?? brands[0])?.id ?? "",
  );
  const brand = brands.find((b) => b.id === brandId);
  const [channelId, setChannelId] = React.useState(channels[0]?.id ?? "");
  const [periodId, setPeriodId] = React.useState(periods[0]?.id ?? "");
  const suggested = (c: string, p: string) => {
    const ch = channels.find((x) => x.id === c)?.name ?? "";
    const pe = periods.find((x) => x.id === p)?.name ?? "";
    // Los nombres tal cual (PedidosYa, Rappi): sin pasarlos a minúsculas.
    return `Carta de ${ch}${pe && pe !== "Todo el día" ? ` · ${pe}` : ""}`;
  };
  const [name, setName] = React.useState(suggested(channelId, periodId));
  // El nombre se propone mientras nadie lo escribió a mano.
  const [typed, setTyped] = React.useState(false);
  const errors = state.fieldErrors ?? {};
  const pick =
    (setter: (v: string) => void, other: "channel" | "period") => (e: React.FormEvent) => {
      const t = e.target as HTMLInputElement | HTMLSelectElement;
      if (t.type !== "radio" && t.tagName !== "SELECT") return;
      setter(t.value);
      if (!typed)
        setName(other === "channel" ? suggested(t.value, periodId) : suggested(channelId, t.value));
    };
  const scopes = [
    { value: "marca", label: "Toda la marca" },
    ...(brand?.restaurants ?? []).map((r) => ({ value: r.id, label: `Solo ${r.name}` })),
  ];
  const scopeDefault =
    restaurantId && brand?.restaurants.some((r) => r.id === restaurantId) ? restaurantId : "marca";

  return (
    <form action={action} className="flex flex-col gap-4">
      <FormNotice state={state} />
      {brands.length > 1 ? (
        <Field id="carta-marca" label="Marca" required error={errors.brandId}>
          <Select name="brandId" value={brandId} onChange={(e) => setBrandId(e.target.value)}>
            {brands.map((b) => (
              <option key={b.id} value={b.id}>
                {b.name}
              </option>
            ))}
          </Select>
        </Field>
      ) : (
        <input type="hidden" name="brandId" value={brandId} />
      )}
      {scopes.length <= 5 ? (
        <SegmentedField
          key={`alcance-${brandId}`}
          id="carta-alcance"
          name="scope"
          label={`Dónde vale${brands.length > 1 ? "" : ` (${brand?.name ?? "la marca"})`}`}
          options={scopes}
          defaultValue={scopeDefault}
          hint="Un local con su propia carta usa esa en lugar de la de la marca."
        />
      ) : (
        <Field id="carta-alcance" label="Dónde vale" required error={errors.scope}>
          <Select key={`alcance-${brandId}`} name="scope" defaultValue={scopeDefault}>
            {scopes.map((s) => (
              <option key={s.value} value={s.value}>
                {s.label}
              </option>
            ))}
          </Select>
        </Field>
      )}
      {scopes.length <= 5 ? <ChoiceError id="carta-alcance" error={errors.scope} /> : null}
      <div onChange={pick(setChannelId, "channel")}>
        {channels.length <= 5 ? (
          <SegmentedField
            id="carta-canal"
            name="channelId"
            label="Canal"
            options={channels.map((c) => ({ value: c.id, label: c.name }))}
            defaultValue={channelId}
          />
        ) : (
          <Field id="carta-canal" label="Canal" required error={errors.channelId}>
            <Select name="channelId" defaultValue={channelId}>
              {channels.map((c) => (
                <option key={c.id} value={c.id}>
                  {c.name}
                </option>
              ))}
            </Select>
          </Field>
        )}
        {channels.length <= 5 ? <ChoiceError id="carta-canal" error={errors.channelId} /> : null}
      </div>
      <div onChange={pick(setPeriodId, "period")}>
        {periods.length <= 5 ? (
          <SegmentedField
            id="carta-horario"
            name="periodId"
            label="Horario"
            options={periods.map((p) => ({ value: p.id, label: p.name }))}
            defaultValue={periodId}
          />
        ) : (
          <Field id="carta-horario" label="Horario" required error={errors.periodId}>
            <Select name="periodId" defaultValue={periodId}>
              {periods.map((p) => (
                <option key={p.id} value={p.id}>
                  {p.name}
                </option>
              ))}
            </Select>
          </Field>
        )}
        {periods.length <= 5 ? <ChoiceError id="carta-horario" error={errors.periodId} /> : null}
      </div>
      <Field id="carta-nombre" label="Nombre" required error={errors.name}>
        <Input
          name="name"
          maxLength={120}
          value={name}
          onChange={(e) => {
            setTyped(true);
            setName(e.target.value);
          }}
        />
      </Field>
      <p className="text-sm text-ink-muted">
        Nace en borrador con los platos de la marca que se venden ahí. El código se pone solo.
      </p>
      <div className="flex justify-end gap-2">
        <Button type="submit" disabled={pending}>
          {pending ? "Creando…" : "Crear y abrir la carta"}
        </Button>
      </div>
    </form>
  );
}

// El error de un grupo de botones (SegmentedField lo lee de React Hook Form; este formulario es de una acción).
function ChoiceError({ id, error }: { id: string; error?: string }) {
  if (!error) return null;
  return (
    <p id={`${id}-error`} role="alert" className="text-sm text-bad-ink">
      {error}
    </p>
  );
}
