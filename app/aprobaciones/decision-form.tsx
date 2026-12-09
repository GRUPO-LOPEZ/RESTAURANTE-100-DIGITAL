"use client";

import { Check, MessageSquare, X } from "lucide-react";

import { FormNotice } from "@/components/form-notice";
import { Button } from "@/components/ui/button";
import { FormTextarea, ServerForm, useServerForm } from "@/components/ui/form";
import type { ActionState } from "@/lib/auth/results";
import { isMeaningfulText, MEANINGFUL_MESSAGE } from "@/lib/meaningful-text";

// Aprobar, rechazar o comentar (S6 de Soy, ADR-0085): los mismos tres botones en cada aprobación del sistema. Rechazar
// y comentar piden un texto que se entienda (la base lo vuelve a controlar). Que no decida quien pidió lo valida la
// base, no la pantalla. Quien ve el pedido y no puede decidirlo, igual puede comentarlo.
export function DecisionForm({
  action,
  requestId,
  canDecide = true,
}: {
  action: (state: ActionState, formData: FormData) => Promise<ActionState>;
  requestId: string;
  canDecide?: boolean;
}) {
  const form = useServerForm({
    schema: "decision",
    action: action,
    check: (fd) => {
      const decision = fd.get("decision");
      const comment = String(fd.get("comment") ?? "").trim();
      if (decision === "approved" && comment === "") return undefined;
      if (comment === "")
        return {
          comment:
            decision === "rejected"
              ? "Para rechazar, escribí el motivo."
              : "Escribí el comentario.",
        };
      return isMeaningfulText(comment) ? undefined : { comment: MEANINGFUL_MESSAGE };
    },
  });
  return (
    <ServerForm form={form} className="flex flex-col gap-4">
      <input type="hidden" name="requestId" value={requestId} />
      <FormTextarea
        id={`comentario-${requestId}`}
        label="Comentario"
        hint={
          canDecide
            ? "Obligatorio para rechazar y para comentar. Queda en el historial."
            : "Queda en el pedido y le avisa a quien lo pidió."
        }
        name="comment"
        maxLength={500}
      />
      <FormNotice state={form.state} />
      <div className="flex flex-col gap-2 sm:flex-row">
        {canDecide ? (
          <>
            <Button type="submit" name="decision" value="approved" disabled={form.pending}>
              <Check aria-hidden="true" />
              Aprobar
            </Button>
            <Button
              type="submit"
              name="decision"
              value="rejected"
              variant="destructive"
              disabled={form.pending}
            >
              <X aria-hidden="true" />
              Rechazar
            </Button>
          </>
        ) : null}
        <Button
          type="submit"
          name="decision"
          value="commented"
          variant="outline"
          disabled={form.pending}
        >
          <MessageSquare aria-hidden="true" />
          Comentar
        </Button>
      </div>
    </ServerForm>
  );
}
