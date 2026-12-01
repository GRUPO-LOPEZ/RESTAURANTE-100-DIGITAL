"use client";

import * as React from "react";

import { decidePriceBatchAction } from "@/app/precios-y-carta/actions";
import { FormNotice } from "@/components/form-notice";
import { Button } from "@/components/ui/button";
import { Field, Textarea } from "@/components/ui/field";
import type { ActionState } from "@/lib/auth/results";

// «Aprobar todo» o «Rechazar todo» un lote de precios de carta (repreciación en planilla, P2): una sola transacción en
// la base (menu.decide_price_batch), que nunca deja aprobar lo propio. Para rechazar hace falta el motivo.
export function PriceBatchForm({ batchId, count }: { batchId: string; count: number }) {
  const [state, action, pending] = React.useActionState<ActionState, FormData>(
    decidePriceBatchAction,
    {},
  );
  return (
    <form action={action} className="flex flex-col gap-2">
      <input type="hidden" name="batchId" value={batchId} />
      <FormNotice state={state} />
      <Field
        id={`lote-${batchId}`}
        label="Comentario"
        hint="Obligatorio para rechazar."
        error={state.fieldErrors?.comment}
      >
        <Textarea name="comment" rows={2} maxLength={500} />
      </Field>
      <div className="flex flex-col gap-2 sm:flex-row">
        <Button type="submit" name="decision" value="approved" disabled={pending}>
          {`Aprobar los ${count}`}
        </Button>
        <Button
          type="submit"
          name="decision"
          value="rejected"
          variant="destructive"
          disabled={pending}
        >
          {`Rechazar los ${count}`}
        </Button>
      </div>
    </form>
  );
}
