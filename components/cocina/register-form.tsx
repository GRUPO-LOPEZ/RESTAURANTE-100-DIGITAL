"use client";

import * as React from "react";

import { registerAction } from "@/app/cocina/actions";
import { Button } from "@/components/ui/button";
import { Input, Select } from "@/components/ui/field";

export function RegisterForm({ options }: { options: { value: string; label: string }[] }) {
  const [state, action, pending] = React.useActionState(registerAction, {});
  return (
    <form action={action} className="flex flex-col gap-4">
      <label className="flex flex-col gap-1 text-sm font-medium text-ink">
        Local y partida
        <Select name="place" required defaultValue="">
          <option value="" disabled>
            Elegí
          </option>
          {options.map((o) => (
            <option key={o.value} value={o.value}>
              {o.label}
            </option>
          ))}
        </Select>
      </label>
      <label className="flex flex-col gap-1 text-sm font-medium text-ink">
        Nombre de la tablet
        <Input name="name" required maxLength={60} placeholder="Tablet de caliente" />
      </label>
      <p className="text-sm text-ink-muted">Al registrarla se cierra tu sesión en esta tablet.</p>
      {state.message ? (
        <p role="alert" className="rounded-sm bg-bad p-3 text-sm text-bad-ink">
          {state.message}
        </p>
      ) : null}
      <Button type="submit" disabled={pending}>
        Registrar tablet
      </Button>
    </form>
  );
}
