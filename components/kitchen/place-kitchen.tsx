"use client";

import * as React from "react";
import { useRouter } from "next/navigation";
import { Plus, X } from "lucide-react";

import {
  clearPinAction,
  revokeDeviceAction,
  saveKitchenAction,
} from "@/app/configuracion/cocina/actions";
import { ActionForm } from "@/components/action-form";
import { ActionModal } from "@/components/action-modal";
import { FormNotice } from "@/components/form-notice";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/field";
import { FormTextarea } from "@/components/ui/form";
import { ShortList } from "@/components/ui/short-list";
import type { ActionState } from "@/lib/auth/results";
import type { PlaceKitchen } from "@/lib/kitchen-data";
import { isMeaningfulText, reasonMessage } from "@/lib/meaningful-text";
import { cn } from "@/lib/utils";
import { useUnsavedWarning } from "@/components/use-unsaved-warning";

// La cocina de un local, desde su ficha (ADR-0100 y 0101): partidas con un toque, turnos en una planilla corta y, al
// lado, las tablets registradas y quién tiene PIN. Partidas y turnos se guardan juntos, con motivo; dar de baja una
// tablet o borrar un PIN se hace en el momento, cada uno con el suyo.

const WEEKDAYS = [
  [1, "L", "Lunes"],
  [2, "M", "Martes"],
  [3, "M", "Miércoles"],
  [4, "J", "Jueves"],
  [5, "V", "Viernes"],
  [6, "S", "Sábado"],
  [7, "D", "Domingo"],
] as const;

type Shift = PlaceKitchen["shifts"][number] & { key: string; remove: boolean };

const toShifts = (shifts: PlaceKitchen["shifts"]): Shift[] =>
  shifts.map((s) => ({ ...s, key: s.id, remove: false }));

export function PlaceKitchenPanel({
  placeId,
  kitchen,
}: {
  placeId: string;
  kitchen: PlaceKitchen;
}) {
  const router = useRouter();
  const savedOn = JSON.stringify(kitchen.stations.filter((s) => s.enabled).map((s) => s.id));
  const [on, setOn] = React.useState(
    () => new Set(kitchen.stations.filter((s) => s.enabled).map((s) => s.id)),
  );
  const [shifts, setShifts] = React.useState(() => toShifts(kitchen.shifts));
  const key = savedOn + JSON.stringify(kitchen.shifts);
  const [seen, setSeen] = React.useState(key);
  if (seen !== key) {
    setSeen(key);
    setOn(new Set(kitchen.stations.filter((s) => s.enabled).map((s) => s.id)));
    setShifts(toShifts(kitchen.shifts));
  }
  const [next, setNext] = React.useState(1);
  const [reason, setReason] = React.useState("");
  const [state, setState] = React.useState<ActionState>({});
  const [pending, startTransition] = React.useTransition();

  const stationChanges = kitchen.stations
    .filter((s) => on.has(s.id) !== s.enabled)
    .map((s) => ({ station_id: s.id, enabled: on.has(s.id) }));
  const saved = new Map(kitchen.shifts.map((s) => [s.id, s]));
  const shiftChanges = shifts.filter((s) => {
    const before = saved.get(s.id);
    if (!before) return !s.remove;
    return (
      s.remove ||
      s.name !== before.name ||
      s.startsAt !== before.startsAt ||
      s.endsAt !== before.endsAt ||
      s.active !== before.active ||
      s.days.join() !== before.days.join()
    );
  });
  const count = stationChanges.length + shiftChanges.length;
  useUnsavedWarning(count > 0);
  const discard = () => {
    setOn(new Set(kitchen.stations.filter((s) => s.enabled).map((s) => s.id)));
    setShifts(toShifts(kitchen.shifts));
    setState({});
  };
  // «1600» o «16» se entienden como las 16:00: el teclado numérico no tiene «:».
  const asHour = (text: string) => {
    const m = /^(\d{1,2}):?(\d{2})?$/.exec(text.trim());
    return m ? `${m[1]!.padStart(2, "0")}:${m[2] ?? "00"}` : text;
  };

  const edit = (shiftKey: string, patch: Partial<Shift>) =>
    setShifts((all) => all.map((s) => (s.key === shiftKey ? { ...s, ...patch } : s)));

  const save = () => {
    if (count === 0) return;
    if (!isMeaningfulText(reason)) {
      setState({ status: "bad", message: reasonMessage(reason) });
      document.getElementById("cocina-motivo")?.focus();
      return;
    }
    startTransition(async () => {
      const result = await saveKitchenAction({
        restaurantId: placeId,
        stations: stationChanges,
        shifts: shiftChanges.map((s) => ({
          id: s.id,
          name: s.name,
          starts_at: s.startsAt,
          ends_at: s.endsAt,
          active: s.active,
          remove: s.remove,
          days: s.days,
        })),
        reason: reason.trim(),
      });
      setState(result);
      if (result.status === "ok") {
        setReason("");
        router.refresh();
      }
    });
  };

  return (
    <div
      className="grid gap-6 desk:grid-cols-[3fr_2fr]"
      data-dirty={count > 0 ? "true" : undefined}
    >
      <div className="flex flex-col gap-4">
        <fieldset className="flex flex-col gap-2" disabled={!kitchen.canManage}>
          <legend className="mb-2 text-sm font-medium text-ink">Partidas del local</legend>
          <div className="flex flex-wrap gap-2">
            {kitchen.stations.map((s) => {
              const pressed = on.has(s.id);
              return (
                <button
                  key={s.id}
                  type="button"
                  aria-pressed={pressed}
                  onClick={() =>
                    setOn((current) => {
                      const copy = new Set(current);
                      if (!copy.delete(s.id)) copy.add(s.id);
                      return copy;
                    })
                  }
                  className={cn(
                    "min-h-touch rounded-sm border border-line px-3 text-sm desk:min-h-8",
                    pressed ? "bg-ok font-medium text-ok-ink" : "bg-surface text-ink",
                    pressed !== s.enabled && "border-2 border-dashed border-ink",
                  )}
                >
                  {pressed ? "✓ " : ""}
                  {s.name}
                </button>
              );
            })}
          </div>
        </fieldset>

        <fieldset className="flex flex-col gap-2" disabled={!kitchen.canManage}>
          <legend className="mb-2 text-sm font-medium text-ink">Turnos</legend>
          {shifts.every((s) => s.remove) ? (
            <p className="text-sm text-ink-muted">Todavía no hay turnos.</p>
          ) : null}
          <ul className="flex flex-col gap-2">
            {shifts
              .filter((s) => !s.remove)
              .map((s) => (
                <li key={s.key} className="flex flex-wrap items-center gap-2">
                  <Input
                    aria-label="Nombre del turno"
                    placeholder="Mediodía"
                    maxLength={60}
                    value={s.name}
                    onChange={(e) => edit(s.key, { name: e.target.value })}
                    className="min-w-0 flex-1"
                  />
                  <Input
                    aria-label={`Empieza ${s.name}`}
                    placeholder="12:00"
                    inputMode="numeric"
                    maxLength={5}
                    value={s.startsAt}
                    onChange={(e) => edit(s.key, { startsAt: e.target.value })}
                    onBlur={(e) => edit(s.key, { startsAt: asHour(e.target.value) })}
                    className="w-20 text-right tabular-nums"
                  />
                  <span className="text-sm text-ink-muted">a</span>
                  <Input
                    aria-label={`Termina ${s.name}`}
                    placeholder="16:00"
                    inputMode="numeric"
                    maxLength={5}
                    value={s.endsAt}
                    onChange={(e) => edit(s.key, { endsAt: e.target.value })}
                    onBlur={(e) => edit(s.key, { endsAt: asHour(e.target.value) })}
                    className="w-20 text-right tabular-nums"
                  />
                  {kitchen.canManage ? (
                    <Button
                      type="button"
                      variant="link"
                      size="sm"
                      className="min-w-8"
                      aria-label={`Quitar el turno ${s.name}`}
                      onClick={() => edit(s.key, { remove: true })}
                    >
                      <X aria-hidden="true" />
                    </Button>
                  ) : null}
                  <div role="group" aria-label={`Días de ${s.name}`} className="flex w-full gap-1">
                    {WEEKDAYS.map(([day, letter, label]) => {
                      const works = s.days.includes(day);
                      return (
                        <button
                          key={day}
                          type="button"
                          aria-pressed={works}
                          onClick={() =>
                            edit(s.key, {
                              days: works
                                ? s.days.filter((d) => d !== day)
                                : [...s.days, day].sort(),
                            })
                          }
                          className={cn(
                            "min-h-touch min-w-touch rounded-sm border border-line text-sm desk:min-h-7 desk:min-w-9",
                            works ? "bg-ok font-medium text-ok-ink" : "bg-surface text-ink-muted",
                          )}
                        >
                          <span aria-hidden="true">
                            {works ? "✓" : ""}
                            {letter}
                          </span>
                          <span className="sr-only">{label}</span>
                        </button>
                      );
                    })}
                  </div>
                </li>
              ))}
          </ul>
          {kitchen.canManage ? (
            <Button
              type="button"
              variant="outline"
              size="sm"
              className="self-start"
              onClick={() => {
                setShifts((all) => [
                  ...all,
                  {
                    key: `nuevo-${next}`,
                    id: "",
                    name: "",
                    startsAt: "",
                    endsAt: "",
                    active: true,
                    days: [1, 2, 3, 4, 5, 6, 7],
                    remove: false,
                  },
                ]);
                setNext((n) => n + 1);
              }}
            >
              <Plus aria-hidden="true" />
              Agregar turno
            </Button>
          ) : null}
        </fieldset>

        {kitchen.canManage ? (
          <div className="flex flex-wrap items-center gap-2 border-t border-line pt-3">
            <Input
              id="cocina-motivo"
              aria-label="Motivo del cambio"
              placeholder="Motivo del cambio"
              maxLength={500}
              value={reason}
              onChange={(e) => setReason(e.target.value)}
              className="min-w-0 flex-1"
            />
            <span className="text-sm text-ink" role="status">
              {count === 0 ? "Sin cambios" : count === 1 ? "1 cambio" : `${count} cambios`}
            </span>
            <Button
              type="button"
              variant="outline"
              disabled={count === 0 || pending}
              onClick={discard}
            >
              Descartar
            </Button>
            <Button type="button" disabled={count === 0 || pending} onClick={save}>
              {pending ? "Guardando…" : "Guardar la cocina"}
            </Button>
            <FormNotice state={state} />
          </div>
        ) : null}
      </div>

      {kitchen.canDevices ? (
        <div className="flex flex-col gap-4">
          <section aria-label="Tablets" className="flex flex-col gap-2">
            <h3 className="text-sm font-medium text-ink">Tablets registradas</h3>
            <ShortList
              label="Tablets registradas"
              items={kitchen.devices}
              limit={4}
              itemKey={(d) => d.id}
              empty={<p className="text-sm text-ink-muted">Todavía no hay tablets.</p>}
              renderItem={(d) => (
                <span className="flex min-h-control-sm items-center justify-between gap-2 text-sm">
                  <span className="text-ink">
                    {d.name} <span className="text-ink-muted">· {d.station}</span>
                  </span>
                  <ActionModal
                    label="Dar de baja"
                    accessibleName={`Dar de baja ${d.name}`}
                    title={`Dar de baja «${d.name}»`}
                    description="La tablet deja de funcionar en el momento."
                    variant="link"
                    icon="none"
                    size="sm"
                    wide={false}
                  >
                    <ActionForm
                      action={revokeDeviceAction}
                      submitLabel="Dar de baja"
                      variant="destructive"
                    >
                      <input type="hidden" name="deviceId" value={d.id} />
                      <input type="hidden" name="placeId" value={placeId} />
                      <FormTextarea
                        id={`tablet-${d.id}-motivo`}
                        name="reason"
                        label="Motivo"
                        required
                        maxLength={500}
                      />
                    </ActionForm>
                  </ActionModal>
                </span>
              )}
            />
          </section>
          <section aria-label="PIN de cocina" className="flex flex-col gap-2">
            <h3 className="text-sm font-medium text-ink">Con PIN de cocina</h3>
            <ShortList
              label="Personas con PIN"
              items={kitchen.people}
              limit={4}
              itemKey={(p) => p.userId}
              empty={
                <p className="text-sm text-ink-muted">
                  Nadie eligió su PIN todavía. Cada persona lo elige en «Mi cuenta».
                </p>
              }
              renderItem={(p) => (
                <span className="flex min-h-control-sm items-center justify-between gap-2 text-sm">
                  <span className="flex items-center gap-2 text-ink">
                    {p.name}
                    {p.locked ? <Badge status="warn">Bloqueado</Badge> : null}
                  </span>
                  <ActionModal
                    label="Borrar PIN"
                    accessibleName={`Borrar PIN de ${p.name}`}
                    title={`Borrar el PIN de ${p.name}`}
                    description="Va a tener que elegir uno nuevo en «Mi cuenta». Nadie ve ni elige el PIN de otra persona."
                    variant="link"
                    icon="none"
                    size="sm"
                    wide={false}
                  >
                    <ActionForm action={clearPinAction} submitLabel="Borrar el PIN">
                      <input type="hidden" name="userId" value={p.userId} />
                      <input type="hidden" name="placeId" value={placeId} />
                      <FormTextarea
                        id={`pin-${p.userId}-motivo`}
                        name="reason"
                        label="Motivo"
                        required
                        maxLength={500}
                      />
                    </ActionForm>
                  </ActionModal>
                </span>
              )}
            />
          </section>
        </div>
      ) : null}
    </div>
  );
}
