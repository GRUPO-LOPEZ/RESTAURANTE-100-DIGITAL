"use client";

import { unlock } from "@/app/bloqueada/actions";
import { FormNotice } from "@/components/form-notice";
import { Button } from "@/components/ui/button";
import { FormInput, ServerForm, useServerForm } from "@/components/ui/form";

export function UnlockForm({ back }: { back: string }) {
  const form = useServerForm({ schema: "unlock", action: unlock });
  return (
    <ServerForm form={form} className="flex flex-col gap-4">
      <input type="hidden" name="volver" value={back} />
      <FormInput
        id="password"
        label="Contraseña"
        name="password"
        type="password"
        maxLength={200}
        autoComplete="current-password"
        required
        autoFocus
      />
      <FormNotice state={form.state} />
      <Button type="submit" size="wide" disabled={form.pending}>
        {form.pending ? "Controlando…" : "Desbloquear"}
      </Button>
    </ServerForm>
  );
}
