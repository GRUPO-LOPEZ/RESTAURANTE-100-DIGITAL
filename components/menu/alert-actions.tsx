"use client";

import * as React from "react";
import { useRouter } from "next/navigation";

import { ActionModal } from "@/components/action-modal";
import { Button } from "@/components/ui/button";
import { DateInput } from "@/components/ui/date-input";
import { Field, Select, Textarea } from "@/components/ui/field";
import { Notice } from "@/components/ui/notice";
import { Segmented } from "@/components/ui/segmented";
import { setAlertStatusAction } from "@/app/precios-y-carta/actions";
import type { ActionState } from "@/lib/auth/results";

type Choice = "seen" | "assigned" | "snoozed" | "resolved";
const CHOICES: { value: Choice; label: string }[] = [
  { value: "seen", label: "La vi" },
  { value: "assigned", label: "Asignar" },
  { value: "snoozed", label: "Posponer" },
  { value: "resolved", label: "Cerrar" },
];

// La pestaña de la bandeja donde queda la alarma después de cada opción.
const GOES_TO: Record<Choice, string> = {
  seen: "",
  assigned: "asignadas",
  snoozed: "pospuestas",
  resolved: "resueltas",
};

// Hoy + n días en la Argentina, en ISO (aaaa-mm-dd).
function isoInDays(n: number): string {
  const d = new Date(Date.now() + n * 86_400_000);
  return d.toLocaleDateString("en-CA", { timeZone: "America/Argentina/Buenos_Aires" });
}

// Gestionar una alarma (Prompt 3, ADR-0076): en un panel corto al costado, sin subpantallas. Cuatro opciones a la vista
// (criterio 9 de Soy), y siempre el motivo, que queda en la historia de la alarma y en la auditoría.
export function AlertActions({
  alertId,
  itemName,
  kindLabel,
  status,
  assignees,
  here,
}: {
  alertId: string;
  // Una alarma ya vista no ofrece «La vi» (guardarla no cambiaría nada).
  status: "open" | "seen" | "assigned" | "snoozed";
  itemName: string;
  kindLabel: string;
  assignees: { user_id: string; name: string }[];
  // La bandeja con sus filtros (lleva ?local=): al guardar, se va a la pestaña donde quedó la alarma, con el aviso.
  here: string;
}) {
  const router = useRouter();
  const choices = status === "open" ? CHOICES : CHOICES.filter((c) => c.value !== "seen");
  const [choice, setChoice] = React.useState<Choice>(choices[0]!.value);
  const [assignee, setAssignee] = React.useState("");
  const [until, setUntil] = React.useState(isoInDays(7));
  const [reason, setReason] = React.useState("");
  const [state, setState] = React.useState<ActionState>({});
  const [pending, startTransition] = React.useTransition();
  const id = `alarma-${alertId}`;

  const submit = (e: React.FormEvent) => {
    e.preventDefault();
    startTransition(async () => {
      const result = await setAlertStatusAction({
        alertId,
        status: choice,
        reason,
        assigneeId: choice === "assigned" && assignee ? assignee : undefined,
        snoozedUntil: choice === "snoozed" && until ? until : undefined,
      });
      setState(result);
      // La alarma cambia de pestaña: el aviso va en la página, no en este panel, que se cierra con la fila.
      if (result.status === "ok") {
        // here puede venir sin «?» (el local sale del selector de arriba): se arma con URLSearchParams.
        const [path, query = ""] = here.split("?");
        const next = new URLSearchParams(query);
        if (GOES_TO[choice]) next.set("estado", GOES_TO[choice]);
        else next.delete("estado");
        next.set("aviso", choice);
        router.push(`${path}?${next.toString()}`);
      }
    });
  };

  return (
    <ActionModal
      side
      label="Gestionar"
      icon="none"
      size="sm"
      accessibleName={`Gestionar la alarma ${kindLabel} de ${itemName}`}
      title={`${kindLabel}: ${itemName}`}
      description="Lo que elijas queda en la historia de la alarma, con el motivo."
    >
      <form onSubmit={submit} className="flex flex-col gap-4">
        <Segmented
          name={`${id}-que`}
          legend="Qué hacés"
          options={choices}
          value={choice}
          onChange={(v) => setChoice(v as Choice)}
        />
        {choice === "assigned" && assignees.length === 0 ? (
          <p className="text-sm text-ink-muted">
            No hay nadie más que gestione alarmas en este local.
          </p>
        ) : null}
        {choice === "assigned" && assignees.length > 0 ? (
          <Field id={`${id}-quien`} label="A quién" required>
            <Select value={assignee} onChange={(e) => setAssignee(e.target.value)} aria-required>
              <option value="" disabled>
                Elegí a quién
              </option>
              {assignees.map((a) => (
                <option key={a.user_id} value={a.user_id}>
                  {a.name}
                </option>
              ))}
            </Select>
          </Field>
        ) : null}
        {choice === "snoozed" ? (
          <Field
            id={`${id}-hasta`}
            label="Hasta"
            hint="Hasta 90 días. Si sigue fallando, vuelve a abrirse."
            required
          >
            <DateInput value={until} onChange={setUntil} min={isoInDays(1)} max={isoInDays(90)} />
          </Field>
        ) : null}
        {choice === "resolved" ? (
          <p className="text-sm text-ink-muted">
            Si el plato sigue fuera de la política, la alarma vuelve a abrirse en 7 días.
          </p>
        ) : null}
        <Field id={`${id}-motivo`} label="Motivo" required>
          <Textarea
            rows={3}
            value={reason}
            onChange={(e) => setReason(e.target.value)}
            maxLength={300}
            aria-required
          />
        </Field>
        {state.message ? (
          <Notice status={state.status === "ok" ? "ok" : "bad"}>{state.message}</Notice>
        ) : null}
        <Button type="submit" disabled={pending} className="self-end">
          {pending ? "Guardando…" : "Guardar"}
        </Button>
      </form>
    </ActionModal>
  );
}
