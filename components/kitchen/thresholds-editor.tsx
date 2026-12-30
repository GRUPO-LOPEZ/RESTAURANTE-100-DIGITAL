"use client";

import * as React from "react";
import { useRouter } from "next/navigation";

import { saveThresholdsAction } from "@/app/configuracion/cocina/actions";
import { FormNotice } from "@/components/form-notice";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/field";
import { Tile } from "@/components/ui/tile";
import { useUnsavedWarning } from "@/components/use-unsaved-warning";
import type { ActionState } from "@/lib/auth/results";
import {
  parseThreshold,
  THRESHOLD_GROUPS,
  thresholdText,
  warnClashes,
  type Parameter,
  type Threshold,
} from "@/lib/kitchen";
import { isMeaningfulText, reasonMessage } from "@/lib/meaningful-text";
import { cn } from "@/lib/utils";

// Temperaturas de un local (ADR-0100), tipo B sin scroll: se edita donde se ve y se guarda todo junto, con motivo. Un
// valor queda «a validar» hasta que alguien marca que lo confirmó el bromatólogo.

type Row = { limit: string; warn: string; validated: boolean };
type Draft = Partial<Record<Parameter, Row>>;

const toDraft = (items: Threshold[]): Draft =>
  Object.fromEntries(
    items.map((t) => [
      t.parameter,
      {
        limit: thresholdText(t.limit_value),
        warn: thresholdText(t.warn_value),
        validated: !t.pending_validation,
      },
    ]),
  );

export function ThresholdsEditor({
  restaurantId,
  thresholds,
  canEdit,
}: {
  restaurantId: string;
  thresholds: Threshold[];
  canEdit: boolean;
}) {
  const router = useRouter();
  const saved = React.useMemo(() => toDraft(thresholds), [thresholds]);
  const [draft, setDraft] = React.useState<Draft>(saved);
  const key = restaurantId + JSON.stringify(saved);
  const [seen, setSeen] = React.useState(key);
  if (seen !== key) {
    setSeen(key);
    setDraft(saved);
  }
  const [reason, setReason] = React.useState("");
  const [state, setState] = React.useState<ActionState>({});
  const [pending, startTransition] = React.useTransition();

  const byParameter = new Map(thresholds.map((t) => [t.parameter, t]));
  const errors: string[] = [];
  const changes: {
    parameter: Parameter;
    limit_value: number;
    warn_value: number | null;
    validated: boolean;
  }[] = [];
  const invalid = new Set<string>();
  for (const group of THRESHOLD_GROUPS) {
    for (const [parameter, label] of group.items) {
      const d = draft[parameter];
      const s = saved[parameter];
      const t = byParameter.get(parameter);
      if (!d || !s || !t) continue;
      if (d.limit === s.limit && d.warn === s.warn && d.validated === s.validated) continue;
      const limit = parseThreshold(d.limit);
      const warn = parseThreshold(d.warn);
      if (limit === null || limit === undefined || (t.unit !== "°C" && limit <= 0)) {
        errors.push(`${label}: escribí un número`);
        invalid.add(`${parameter}:limit`);
      } else if (warn === undefined || (warn !== null && warnClashes(t.direction, limit, warn))) {
        errors.push(`${label}: «Atención desde» tiene que quedar dentro de lo permitido`);
        invalid.add(`${parameter}:warn`);
      } else {
        changes.push({ parameter, limit_value: limit, warn_value: warn, validated: d.validated });
      }
    }
  }
  const count = changes.length + errors.length;
  useUnsavedWarning(count > 0);

  const set = (parameter: Parameter, patch: Partial<Row>) =>
    setDraft((d) => ({ ...d, [parameter]: { ...d[parameter]!, ...patch } }));

  const save = () => {
    if (count === 0) return;
    if (errors.length > 0) {
      setState({ status: "bad", message: errors[0] });
      document.querySelector<HTMLInputElement>('input[aria-invalid="true"]')?.focus();
      return;
    }
    if (!isMeaningfulText(reason)) {
      setState({ status: "bad", message: reasonMessage(reason) });
      document.getElementById("temperaturas-motivo")?.focus();
      return;
    }
    startTransition(async () => {
      const result = await saveThresholdsAction({
        restaurantId,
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

  return (
    <div className="flex flex-col gap-4 desk:min-h-0 desk:flex-[1_1_0px]">
      <div className="grid gap-4 desk:min-h-0 desk:flex-[1_1_0px] desk:grid-cols-3 desk:grid-rows-[minmax(0,1fr)]">
        {THRESHOLD_GROUPS.map((group) => (
          <Tile key={group.title} title={group.title} scroll>
            <ul className="flex flex-col text-sm">
              {group.items.map(([parameter, label]) => {
                const t = byParameter.get(parameter);
                const d = draft[parameter];
                const s = saved[parameter];
                if (!t || !d || !s) return null;
                const changed = (field: keyof Row) => d[field] !== s[field];
                const unit = t.unit === "horas" ? "h" : t.unit === "minutos" ? "min" : t.unit;
                const sign = t.direction === "min" ? "Mín." : t.direction === "max" ? "Máx." : "";
                const field = (name: "limit" | "warn", spoken: string) => (
                  <Input
                    aria-label={`${label}: ${spoken}${changed(name) ? ", cambio sin guardar" : ""}`}
                    aria-invalid={invalid.has(`${parameter}:${name}`) || undefined}
                    inputMode="text"
                    autoComplete="off"
                    readOnly={!canEdit}
                    value={d[name]}
                    // Un límite nuevo vuelve a estar «A validar»: lo confirmado era el anterior.
                    onChange={(e) =>
                      set(
                        parameter,
                        name === "limit"
                          ? { limit: e.target.value, validated: false }
                          : { warn: e.target.value },
                      )
                    }
                    className={cn(
                      "w-16 text-right tabular-nums desk:min-h-8",
                      changed(name) && "border-2 border-dashed border-ink",
                      invalid.has(`${parameter}:${name}`) && "border-2 border-bad-ink",
                    )}
                  />
                );
                return (
                  <li
                    key={parameter}
                    className="flex flex-col gap-0.5 border-b border-line py-1 last:border-0"
                  >
                    <div className="flex items-center justify-between gap-2">
                      <span className="text-ink">{label}</span>
                      <span className="flex items-center gap-1">
                        <span className="text-xs text-ink-muted">{sign}</span>
                        {field("limit", `límite en ${t.unit}`)}
                        <span className="w-8 text-ink-muted">{unit}</span>
                      </span>
                    </div>
                    <div className="flex flex-wrap items-center justify-between gap-2">
                      {canEdit ? (
                        <button
                          type="button"
                          aria-pressed={d.validated}
                          onClick={() => set(parameter, { validated: !d.validated })}
                          className={cn(
                            "min-h-touch rounded-sm px-2 text-xs font-medium desk:min-h-7",
                            d.validated ? "bg-ok text-ok-ink" : "bg-warn text-warn-ink",
                            changed("validated") && "border-2 border-dashed border-ink",
                          )}
                        >
                          {d.validated ? "Validado" : "A validar"}
                          <span className="sr-only">: {label}</span>
                        </button>
                      ) : (
                        <Badge status={d.validated ? "ok" : "warn"}>
                          {d.validated ? "Validado" : "A validar"}
                        </Badge>
                      )}
                      {t.direction !== "exact" ? (
                        <span className="flex items-center gap-1">
                          <span className="text-xs text-ink-muted">Atención desde</span>
                          {field("warn", "atención desde")}
                          <span className="w-8 text-ink-muted">{unit}</span>
                        </span>
                      ) : null}
                    </div>
                  </li>
                );
              })}
            </ul>
          </Tile>
        ))}
      </div>
      {canEdit ? (
        <div className="flex flex-wrap items-center gap-3 rounded-md border border-line bg-surface px-4 py-3">
          <p className="text-sm text-ink" role="status">
            {count === 0 ? "Sin cambios" : count === 1 ? "1 cambio" : `${count} cambios`}
          </p>
          <Input
            id="temperaturas-motivo"
            aria-label="Motivo del cambio"
            placeholder="Motivo del cambio"
            maxLength={500}
            value={reason}
            onChange={(e) => setReason(e.target.value)}
            className="min-w-0 flex-1"
          />
          <FormNotice state={state} />
          <Button
            type="button"
            variant="outline"
            disabled={count === 0 || pending}
            onClick={() => {
              setDraft(saved);
              setState({});
            }}
          >
            Descartar
          </Button>
          <Button type="button" disabled={count === 0 || pending} onClick={save}>
            {pending ? "Guardando…" : "Guardar cambios"}
          </Button>
        </div>
      ) : null}
    </div>
  );
}
