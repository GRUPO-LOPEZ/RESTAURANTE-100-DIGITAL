"use client";

import * as React from "react";
import { useRouter } from "next/navigation";

import { saveSalesSyncAction } from "@/app/precios-y-carta/actions";
import { FormNotice } from "@/components/form-notice";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Input, Select } from "@/components/ui/field";
import { InfoTip } from "@/components/ui/info-tip";
import { Segmented } from "@/components/ui/segmented";
import { Tile } from "@/components/ui/tile";
import { useUnsavedWarning } from "@/components/use-unsaved-warning";
import type { ActionState } from "@/lib/auth/results";
import {
  DAY_OPTIONS,
  INTERVAL_OPTIONS,
  NIGHT_QUERIES_PER_STORE,
  STORE_STATUS,
  dateTimeAr,
  nightMinutes,
  parseStaleHours,
  storeCodeError,
  syncChanges,
  type SyncDraft,
} from "@/lib/sales";
import type { SyncOverview } from "@/lib/sales-data";
import { cn } from "@/lib/utils";
import { isMeaningfulText, reasonMessage } from "@/lib/meaningful-text";

// La pestaña Ventas en la computadora (ADR-0077): los locales con su ID de tienda y su estado, la sincronización y las
// equivalencias de canal. Se edita donde se ve; todo va a un borrador que se guarda en un lote con motivo (ADR-0039).
// Quien solo lee ve lo mismo, sin poder cambiarlo.

function initialDraft(o: SyncOverview): SyncDraft {
  return {
    interval: String(o.settings.interval_seconds),
    day: String(o.settings.day_every_hours),
    staleHours: String(o.settings.stale_after_hours),
    channels: Object.fromEntries(o.channel_map.map((m) => [m.id, m.channel_id ?? ""])),
    stores: Object.fromEntries(
      o.stores.map((s) => [s.restaurant_id, { code: s.store_code ?? "", active: s.is_active }]),
    ),
  };
}

const CHANGED = "border-2 border-dashed border-ink";

export function SalesSyncEditor({
  overview,
  highlight,
}: {
  overview: SyncOverview;
  // El local del selector de arriba (o del enlace de un aviso): su fila se marca.
  highlight: string | null;
}) {
  const router = useRouter();
  const saved = React.useMemo(() => initialDraft(overview), [overview]);
  const [draft, setDraft] = React.useState<SyncDraft>(saved);
  const key = JSON.stringify(saved);
  const [seen, setSeen] = React.useState(key);
  if (seen !== key) {
    setSeen(key);
    setDraft(saved);
  }
  const [reason, setReason] = React.useState("");
  const [state, setState] = React.useState<ActionState>({});
  const [pending, startTransition] = React.useTransition();

  const canSettings = overview.can_edit_settings;
  const canStores = overview.can_edit_stores;
  const { count, errors, changes } = syncChanges(saved, draft);
  useUnsavedWarning(count > 0);

  const syncing = Object.values(draft.stores).filter(
    (s) => s.code.trim() !== "" && s.active,
  ).length;
  const night = nightMinutes(syncing, Number(draft.interval));
  const staleBad = parseStaleHours(draft.staleHours) === undefined;

  const save = () => {
    if (count === 0) return;
    if (errors.length > 0) {
      setState({ status: "bad", message: errors[0] });
      return;
    }
    if (!isMeaningfulText(reason)) {
      setState({ status: "bad", message: reasonMessage(reason) });
      document.getElementById("ventas-motivo")?.focus();
      return;
    }
    startTransition(async () => {
      const result = await saveSalesSyncAction({
        groupId: overview.group_id,
        changes,
        reason: reason.trim(),
      });
      setState(result);
      if (result.status === "ok") {
        setReason("");
        router.refresh();
      }
    });
  };

  const setStore = (id: string, patch: Partial<{ code: string; active: boolean }>) =>
    setDraft((d) => ({ ...d, stores: { ...d.stores, [id]: { ...d.stores[id]!, ...patch } } }));
  // Un local que no tenía tienda: al cargarle el ID, sincroniza (si no, quedaría «Pausado» sin que nadie lo pidiera).
  const setCode = (id: string, code: string) => {
    const s0 = saved.stores[id]!;
    setStore(id, s0.code.trim() === "" ? { code, active: code.trim() !== "" } : { code });
  };
  const [staleTouched, setStaleTouched] = React.useState(false);
  const staleInvalid = staleTouched && staleBad;
  const useSelect = overview.channels.length + 1 > 5;
  const channelOptions = [
    { value: "", label: "Sin canal" },
    ...overview.channels.map((c) => ({ value: c.id, label: c.name })),
  ];

  return (
    <div className="flex flex-col gap-4 desk:min-h-0 desk:flex-[1_1_0px]">
      <div className="grid gap-4 desk:min-h-0 desk:flex-[1_1_0px] desk:grid-cols-[3fr_2fr] desk:grid-rows-[minmax(0,1fr)_minmax(0,1fr)]">
        <Tile
          title="Locales"
          titleExtra={
            <InfoTip label="ID de tienda" className="desk:size-8">
              El ID de tienda lo da TapTapChef para cada local. Sin él, el local no sincroniza. Lo
              carga Dirección: con el ID de un local se traen sus ventas.
            </InfoTip>
          }
          scroll
          className="desk:row-span-2"
        >
          <table className="w-full border-collapse text-sm">
            <caption className="sr-only">Locales y su sincronización de ventas</caption>
            <thead>
              <tr className="border-b border-line text-ink-muted">
                <th scope="col" className="py-1 text-left font-medium">
                  Local
                </th>
                <th scope="col" className="py-1 pl-3 text-left font-medium">
                  ID de tienda
                </th>
                <th scope="col" className="py-1 pl-3 text-left font-medium">
                  Sincroniza
                </th>
                <th scope="col" className="py-1 pl-3 text-right font-medium">
                  Último ticket
                </th>
                <th scope="col" className="py-1 pl-3 text-left font-medium">
                  <span className="inline-flex items-center gap-1">
                    Estado
                    <InfoTip label="Estados de un local" className="desk:size-8">
                      <ul className="flex flex-col gap-1">
                        {Object.values(STORE_STATUS).map((x) => (
                          <li key={x.label}>
                            <span className="font-medium">{x.label}:</span> {x.hint}
                          </li>
                        ))}
                      </ul>
                    </InfoTip>
                  </span>
                </th>
              </tr>
            </thead>
            <tbody>
              {overview.stores.map((s) => {
                const d = draft.stores[s.restaurant_id]!;
                const s0 = saved.stores[s.restaurant_id]!;
                const codeChanged = d.code.trim() !== s0.code.trim();
                const err = storeCodeError(d.code);
                const st = STORE_STATUS[s.status];
                const hasCode = d.code.trim() !== "";
                const dropped = s0.code.trim() !== "" && !hasCode;
                const on = d.active && hasCode;
                return (
                  <tr
                    key={s.restaurant_id}
                    aria-current={highlight === s.restaurant_id ? "true" : undefined}
                    className={cn(
                      "border-b border-line last:border-0",
                      highlight === s.restaurant_id &&
                        "outline-2 -outline-offset-2 outline-primary",
                    )}
                  >
                    <th scope="row" className="py-1 text-left font-normal text-ink">
                      {s.name}
                      {highlight === s.restaurant_id ? (
                        <span className="block text-xs font-medium text-primary">
                          Local elegido
                        </span>
                      ) : null}
                      {s.source === "file" ? (
                        <span className="block text-xs text-ink-muted">Ventas de prueba</span>
                      ) : null}
                    </th>
                    <td className="py-1 pl-3">
                      <Input
                        aria-label={`ID de tienda de ${s.name}${codeChanged ? " (cambio sin guardar)" : ""}`}
                        aria-invalid={err ? true : undefined}
                        aria-describedby={
                          err || dropped ? `ventas-id-${s.restaurant_id}` : undefined
                        }
                        autoComplete="off"
                        spellCheck={false}
                        maxLength={64}
                        disabled={!s.can_edit}
                        placeholder="Sin cargar"
                        value={d.code}
                        onChange={(e) => setCode(s.restaurant_id, e.target.value)}
                        className={cn(
                          "w-40 desk:min-h-8",
                          codeChanged && CHANGED,
                          err && "border-2 border-bad-ink",
                        )}
                      />
                      {err || dropped ? (
                        <span
                          id={`ventas-id-${s.restaurant_id}`}
                          className="block text-xs text-bad-ink"
                        >
                          {err ?? "Se deja de sincronizar este local"}
                        </span>
                      ) : null}
                    </td>
                    <td className="py-1 pl-3">
                      <button
                        type="button"
                        aria-pressed={on}
                        aria-label={`${on ? "Sí" : "No"}: ${s.name} sincroniza${hasCode ? "" : " (cargá el ID de tienda)"}${d.active !== s0.active ? " (cambio sin guardar)" : ""}`}
                        disabled={!s.can_edit || !hasCode}
                        onClick={() => setStore(s.restaurant_id, { active: !d.active })}
                        className={cn(
                          "inline-flex min-h-touch min-w-12 items-center justify-center rounded-sm px-2 text-sm font-medium desk:min-h-8",
                          "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary disabled:opacity-60",
                          on ? "bg-ok text-ok-ink" : "bg-none text-none-ink",
                          d.active !== s0.active && CHANGED,
                        )}
                      >
                        {on ? "Sí" : "No"}
                      </button>
                    </td>
                    <td className="py-1 pl-3 text-right whitespace-nowrap tabular-nums">
                      {s.last_ticket_at ? dateTimeAr(s.last_ticket_at) : "—"}
                    </td>
                    <td className="py-1 pl-3">
                      <Badge status={st.tone}>{st.label}</Badge>
                      {s.shifts_mismatch > 0 ? (
                        <span className="mt-1 flex items-center gap-1">
                          <Badge status="warn">
                            {s.shifts_mismatch === 1
                              ? "1 turno no cierra"
                              : `${s.shifts_mismatch} turnos no cierran`}
                          </Badge>
                          <InfoTip label="Turnos que no cierran" className="desk:size-8">
                            La suma de los tickets del turno no da el total del informe de cierre de
                            TapTapChef. Se volvió a pedir una vez y sigue igual: revisalo con el
                            local. Últimos 7 días.
                          </InfoTip>
                        </span>
                      ) : null}
                      {s.last_error && s.status === "failing" ? (
                        <span className="block text-xs text-ink-muted">
                          TapTapChef respondió: {s.last_error}
                        </span>
                      ) : null}
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </Tile>

        <Tile
          title="Sincronización"
          titleExtra={
            <InfoTip label="Sincronización" className="desk:size-8">
              Todas las consultas a TapTapChef salen de una sola cola, de a una, respetando el
              límite de la credencial: una cada 10 segundos y 50 por día. De noche se piden las
              ventas de ayer de cada local. Lo del día sale solo si sobra más que la reserva de la
              noche (5 consultas por local, más 5).
            </InfoTip>
          }
          scroll
        >
          <div className="flex flex-col gap-2">
            {canSettings ? (
              <>
                <Segmented
                  name="ventas-intervalo"
                  legend="Límite de la credencial"
                  inline
                  compact
                  labelClassName="w-48"
                  options={INTERVAL_OPTIONS.map((o) => ({ ...o, label: `Una cada ${o.label}` }))}
                  value={draft.interval}
                  changed={draft.interval !== saved.interval}
                  onChange={(v) => setDraft((d) => ({ ...d, interval: v }))}
                />
                <Segmented
                  name="ventas-dia"
                  legend="Ventas del día"
                  inline
                  compact
                  labelClassName="w-48"
                  options={DAY_OPTIONS}
                  value={draft.day}
                  changed={draft.day !== saved.day}
                  onChange={(v) => setDraft((d) => ({ ...d, day: v }))}
                />
              </>
            ) : (
              <dl className="flex flex-col gap-2 px-1 text-sm">
                <div className="flex gap-2">
                  <dt className="w-48 font-medium text-ink">Límite de la credencial</dt>
                  <dd>Una cada {draft.interval} segundos</dd>
                </div>
                <div className="flex gap-2">
                  <dt className="w-48 font-medium text-ink">Ventas del día</dt>
                  <dd>{DAY_OPTIONS.find((o) => o.value === draft.day)?.label}</dd>
                </div>
              </dl>
            )}
            <div className="flex flex-wrap items-center gap-2 px-1 text-sm">
              <label htmlFor="ventas-vencido" className="w-48 font-medium text-ink">
                Dar por vencido a las
              </label>
              <Input
                id="ventas-vencido"
                inputMode="numeric"
                autoComplete="off"
                disabled={!canSettings}
                aria-invalid={staleInvalid || undefined}
                aria-describedby="ventas-vencido-ayuda"
                value={draft.staleHours}
                onChange={(e) => setDraft((d) => ({ ...d, staleHours: e.target.value }))}
                onBlur={() => setStaleTouched(true)}
                className={cn(
                  "w-20 text-right tabular-nums desk:min-h-8",
                  draft.staleHours !== saved.staleHours && CHANGED,
                  staleInvalid && "border-2 border-bad-ink",
                )}
              />
              <span
                id="ventas-vencido-ayuda"
                className={staleInvalid ? "text-bad-ink" : "text-ink-muted"}
              >
                {staleInvalid ? "De 6 a 168 horas" : "horas sin ventas"}
              </span>
            </div>
            <p className="px-1 text-sm text-ink">
              {syncing === 0
                ? "Ningún local sincroniza todavía."
                : `Con ${syncing} ${syncing === 1 ? "local" : "locales"}, la noche lleva unos ${night} min (${NIGHT_QUERIES_PER_STORE} consultas por local).`}
            </p>
            <p className="px-1 text-sm text-ink-muted">
              {overview.last_request_at
                ? `Última consulta: ${dateTimeAr(overview.last_request_at)}`
                : "Todavía no salió ninguna consulta."}
            </p>
          </div>
        </Tile>

        <Tile
          title="Equivalencias de canal"
          titleExtra={
            <InfoTip label="Equivalencias de canal" className="desk:size-8">
              Cada tipo de venta de TapTapChef («Salon», «Delivery»…) va a un canal de la carta. Un
              tipo nuevo llega sin canal y avisa; nunca crea un canal.
            </InfoTip>
          }
          scroll
        >
          {overview.channel_map.length === 0 ? (
            <p className="text-sm text-ink-muted">
              Todavía no llegó ningún tipo de venta. Aparecen solos con las primeras ventas.
            </p>
          ) : (
            <ul className="flex flex-col">
              {overview.channel_map.map((m) => {
                const v = draft.channels[m.id] ?? "";
                const changed = v !== (saved.channels[m.id] ?? "");
                return (
                  <li
                    key={m.id}
                    className="flex flex-wrap items-center gap-2 border-b border-line py-1 last:border-0"
                  >
                    <span className="w-28 text-sm font-medium text-ink">{m.type_name}</span>
                    {!canSettings ? (
                      <Badge status={v ? "neutral" : "warn"}>
                        {channelOptions.find((o) => o.value === v)?.label ?? "Sin canal"}
                      </Badge>
                    ) : useSelect ? (
                      <Select
                        aria-label={`Canal de ${m.type_name}${changed ? " (cambio sin guardar)" : ""}`}
                        disabled={!canSettings}
                        value={v}
                        onChange={(e) =>
                          setDraft((d) => ({
                            ...d,
                            channels: { ...d.channels, [m.id]: e.target.value },
                          }))
                        }
                        className={cn("w-48 desk:min-h-8", changed && CHANGED)}
                      >
                        {channelOptions.map((o) => (
                          <option key={o.value} value={o.value}>
                            {o.label}
                          </option>
                        ))}
                      </Select>
                    ) : (
                      <Segmented
                        name={`ventas-canal-${m.id}`}
                        legend={`Canal de ${m.type_name}`}
                        hideLegend
                        compact
                        options={channelOptions}
                        value={v}
                        changed={changed}
                        onChange={(nv) =>
                          setDraft((d) => ({ ...d, channels: { ...d.channels, [m.id]: nv } }))
                        }
                      />
                    )}
                  </li>
                );
              })}
            </ul>
          )}
        </Tile>
      </div>

      {canSettings || canStores ? (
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
            <label htmlFor="ventas-motivo" className="text-sm font-medium text-ink">
              Motivo<span className="sr-only"> de los cambios</span>
            </label>
            <span aria-hidden="true" className="-ml-1 text-sm font-medium text-ink">
              *
            </span>
            <Input
              id="ventas-motivo"
              placeholder="Por qué cambia"
              aria-required="true"
              className="w-80"
              maxLength={500}
              value={reason}
              onChange={(e) => setReason(e.target.value)}
            />
            <Button
              type="button"
              variant="outline"
              disabled={pending || count === 0}
              onClick={() => {
                setDraft(saved);
                setState({});
              }}
            >
              Descartar
            </Button>
            <Button type="button" disabled={pending || count === 0} onClick={save}>
              {pending ? "Guardando…" : "Guardar cambios"}
            </Button>
          </div>
        </div>
      ) : null}
    </div>
  );
}
