"use client";

import * as React from "react";

import { StateWord } from "@/components/cocina/checklist";
import {
  Big,
  degrees,
  Keypad,
  LateEntry,
  lateArgs,
  NO_LATE,
  numberOf,
  Phrases,
  Screen,
  type Late,
  type Send,
} from "@/components/cocina/parts";
import { Input } from "@/components/ui/field";
import { FOOD_CATEGORIES } from "@/lib/kitchen";
import { readingState, temperatureParameter, type Batch, type Batches } from "@/lib/kitchen-tablet";

const KINDS = [
  ["fridge", "Heladera"],
  ["freezer", "Freezer"],
  ["hot_holding", "Mantener caliente"],
  ["cooking", "Cocción"],
  ["reheating", "Recalentado"],
] as const;
type Kind = (typeof KINDS)[number][0];

// Lo que se suele hacer cuando una medición está mal.
const ACTIONS: Record<Kind, string[]> = {
  fridge: ["Lo pasé a otra heladera", "Avisé al jefe de cocina"],
  freezer: ["Lo pasé a otro freezer", "Avisé al jefe de cocina"],
  hot_holding: ["Lo volví a calentar", "Avisé al jefe de cocina"],
  cooking: ["Sigo cocinando", "Avisé al jefe de cocina"],
  reheating: ["Sigo calentando", "Avisé al jefe de cocina"],
};

// Con lote: es la cocción de esa preparación, y el tipo de alimento sale de la receta.
export function TemperatureScreen({
  data,
  batch,
  send,
  busy,
  error,
  setError,
  done,
  back,
}: {
  data: Batches;
  batch?: Batch;
  send: Send;
  busy: boolean;
  error: string;
  setError: (message: string) => void;
  done: () => Promise<void>;
  back: () => void;
}) {
  const [kind, setKind] = React.useState<Kind>(batch ? "cooking" : "fridge");
  const [category, setCategory] = React.useState("");
  const [subject, setSubject] = React.useState("");
  const [value, setValue] = React.useState("");
  const [action, setAction] = React.useState("");
  const [late, setLate] = React.useState<Late>(NO_LATE);
  // Uno por pantalla: un doble toque no guarda dos lecturas.
  const [requestId] = React.useState(() => crypto.randomUUID());
  // Cambiar de qué se mide borra lo tecleado: no pasa de una medición a otra.
  const change = (next: Kind) => {
    setKind(next);
    setCategory("");
    setSubject("");
    setValue("");
    setAction("");
    setLate(NO_LATE);
    setError("");
  };

  const food = batch ? (batch.food_category ?? "poultry") : category;
  const reading = numberOf(value);
  const state = readingState(data.thresholds, temperatureParameter(kind, food), reading);
  const critical = reading !== null && state.status === "bad";
  // Heladera y freezer tienen nombre de sobra; la comida hay que decir cuál.
  const needsSubject =
    !batch && (kind === "cooking" || kind === "reheating" || kind === "hot_holding");
  const name = batch?.product_name ?? (subject.trim() || KINDS.find(([k]) => k === kind)![1]);
  const ready =
    reading !== null &&
    (!needsSubject || subject.trim().length > 1) &&
    (kind !== "cooking" || food !== "") &&
    (!critical || action.trim().length > 1);

  const save = async () => {
    const times = lateArgs(late, data.time_zone);
    if (typeof times === "string") return setError(times);
    const reply = await send("temperature", {
      kind,
      food_category: kind === "cooking" ? food : undefined,
      subject: name,
      value: reading!,
      corrective_action: critical ? action : undefined,
      batch_id: batch?.id,
      request_id: requestId,
      ...times,
    });
    if (reply?.result !== "ok") return;
    await done();
  };

  return (
    <Screen
      title={batch ? `Cocción · ${batch.product_name}` : "Temperatura"}
      sub={`${data.station} · ${data.name}`}
      back={back}
      error={error}
      footer={
        <>
          <span className="text-base text-ink-muted">
            {ready ? "" : "Completá lo que falta para guardar."}
          </span>
          <Big tone="primary" disabled={!ready || busy} onClick={() => void save()}>
            Guardar temperatura
          </Big>
        </>
      }
    >
      {batch ? null : (
        <div className="flex flex-wrap gap-2" role="group" aria-label="Qué se mide">
          {KINDS.map(([k, label]) => (
            <Big key={k} aria-pressed={kind === k} onClick={() => change(k)}>
              {label}
            </Big>
          ))}
        </div>
      )}
      {!batch && kind === "cooking" ? (
        <div className="flex flex-wrap gap-2" role="group" aria-label="Tipo de alimento">
          {FOOD_CATEGORIES.map(([code, label]) => (
            <Big key={code} aria-pressed={category === code} onClick={() => setCategory(code)}>
              {label}
            </Big>
          ))}
        </div>
      ) : null}
      {batch ? null : (
        <label className="flex flex-col gap-1 text-base font-medium text-ink">
          {needsSubject ? "Qué es" : "Cuál (opcional)"}
          <Input
            maxLength={120}
            value={subject}
            onChange={(e) => setSubject(e.target.value)}
            className="min-h-14 text-xl"
          />
        </label>
      )}
      <div className="flex flex-wrap items-start gap-6">
        <Keypad signed value={value} onChange={setValue} />
        <div className="flex flex-col items-start gap-3" aria-live="polite">
          <span className="text-kpi font-semibold text-ink tabular-nums">{value || "—"} °C</span>
          {reading !== null ? <StateWord status={state.status} /> : null}
        </div>
        {critical ? (
          <div className="min-w-0 flex-1 basis-80">
            <Phrases
              legend="¿Qué hiciste?"
              options={ACTIONS[kind]}
              value={action}
              onChange={setAction}
            />
          </div>
        ) : null}
      </div>
      <LateEntry late={late} timeZone={data.time_zone} onChange={setLate} />
      {!batch && data.readings.length > 0 ? (
        <section aria-label="Lecturas de hoy" className="text-base text-ink-muted">
          Hoy:{" "}
          {data.readings
            .slice(0, 5)
            .map((r) => `${r.subject} ${degrees(r.value)}`)
            .join(" · ")}
        </section>
      ) : null}
    </Screen>
  );
}
