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
import {
  dueText,
  MISSING_LABELS,
  readingState,
  type Batch,
  type Batches,
  type Reply,
} from "@/lib/kitchen-tablet";

const STAGES = { start: "Inicio", stage1: "A las 2 h", stage2: "A las 6 h" } as const;
const STAGE_PARAMETER = {
  start: "cooling_start",
  stage1: "cooling_stage1",
  stage2: "cooling_stage2",
} as const;

export const quantityText = (b: { quantity: number; unit: string }) =>
  `${String(b.quantity).replace(".", ",")} ${b.unit}`;

// La etapa del enfriado que toca, o nulo si no hay que enfriar (o ya está).
export function nextStage(b: Batch): keyof typeof STAGES | null {
  if (!b.needs_cooking || b.cooling_waived) return null;
  const done = new Set(b.cooling.map((c) => c.stage));
  return (["start", "stage1", "stage2"] as const).find((s) => !done.has(s)) ?? null;
}

// Empezar una preparación: cuál y cuánto.
export function NewBatchScreen({
  data,
  send,
  busy,
  error,
  done,
  back,
}: {
  data: Batches;
  send: Send;
  busy: boolean;
  error: string;
  done: () => Promise<void>;
  back: () => void;
}) {
  const [recipeId, setRecipeId] = React.useState("");
  const [amount, setAmount] = React.useState("");
  const [requestId] = React.useState(() => crypto.randomUUID());
  const recipe = data.recipes.find((r) => r.id === recipeId);
  const quantity = numberOf(amount);

  const save = async () => {
    const reply = await send("start_batch", {
      recipe_id: recipeId,
      quantity: quantity!,
      request_id: requestId,
    });
    if (reply?.batch_id) await done();
  };

  return (
    <Screen
      title="Nueva preparación"
      sub={`${data.station} · ${data.name}`}
      back={back}
      error={error}
      footer={
        <>
          <span className="text-base text-ink-muted">
            {recipe ? `${recipe.name}: ${amount || "—"} ${recipe.unit}` : "Elegí la preparación."}
          </span>
          <Big
            tone="primary"
            disabled={!recipe || !quantity || quantity <= 0 || busy}
            onClick={() => void save()}
          >
            Empezar
          </Big>
        </>
      }
    >
      {data.recipes.length === 0 ? (
        <p className="text-xl text-ink">No hay preparaciones publicadas para este local.</p>
      ) : (
        <div className="flex min-h-0 flex-wrap items-start gap-6">
          <div
            className="flex max-h-full min-w-0 flex-1 basis-96 flex-wrap content-start gap-2 overflow-y-auto"
            role="group"
            aria-label="Preparación"
          >
            {data.recipes.map((r) => (
              <Big key={r.id} aria-pressed={r.id === recipeId} onClick={() => setRecipeId(r.id)}>
                {r.name}
              </Big>
            ))}
          </div>
          <div className="flex w-full max-w-sm flex-col gap-3">
            <span className="text-kpi font-semibold text-ink tabular-nums">
              {amount || "—"} {recipe?.unit}
            </span>
            <Keypad value={amount} onChange={setAmount} />
          </div>
        </div>
      )}
    </Screen>
  );
}

// Los lotes abiertos de la partida y la lectura de enfriado del elegido.
export function CoolingScreen({
  data,
  batch,
  select,
  send,
  busy,
  error,
  setError,
  reload,
  cook,
  finish,
  back,
}: {
  data: Batches;
  batch?: Batch;
  select: (id: string) => void;
  send: Send;
  busy: boolean;
  error: string;
  setError: (message: string) => void;
  reload: () => Promise<void>;
  cook: (id: string) => void;
  finish: (id: string) => void;
  back: () => void;
}) {
  return (
    <Screen
      title="Preparaciones en curso"
      sub={`${data.station} · ${data.name}`}
      back={back}
      error={error}
    >
      {data.batches.length === 0 ? (
        <p className="text-xl text-ink">No hay preparaciones abiertas en esta partida.</p>
      ) : (
        <div className="flex flex-col gap-4 desk:flex-row">
          <ul className="flex flex-col gap-2 desk:w-80">
            {data.batches.map((b) => (
              <li key={b.id}>
                <Big
                  aria-pressed={b.id === batch?.id}
                  onClick={() => select(b.id)}
                  className="flex w-full flex-col items-start gap-1 py-3 text-left"
                >
                  <span>
                    {b.product_name} · {quantityText(b)}
                  </span>
                  <span className="text-base font-normal text-ink-muted">{b.lot_number}</span>
                  <Countdown batch={b} />
                </Big>
              </li>
            ))}
          </ul>
          {batch ? (
            <BatchDetail
              key={`${batch.id}-${batch.cooling.length}`}
              data={data}
              batch={batch}
              send={send}
              busy={busy}
              setError={setError}
              reload={reload}
              cook={() => cook(batch.id)}
              finish={() => finish(batch.id)}
            />
          ) : (
            <p className="text-xl text-ink-muted">Elegí una preparación.</p>
          )}
        </div>
      )}
    </Screen>
  );
}

// Cuánto falta. Se actualiza sola cada medio minuto, sin pedir nada al servidor.
export function Countdown({ batch }: { batch: Batch }) {
  const [now, setNow] = React.useState(() => new Date());
  React.useEffect(() => {
    const timer = setInterval(() => setNow(new Date()), 30000);
    return () => clearInterval(timer);
  }, []);
  if (batch.deviation_pending)
    return <Chip tone="bg-bad text-bad-ink">Decide el jefe de cocina</Chip>;
  if (!batch.next_due) return null;
  const due = dueText(batch.next_due, now);
  return (
    <Chip tone={due.late ? "bg-bad text-bad-ink" : "bg-warn text-warn-ink"}>
      Próxima lectura: {due.text.toLowerCase()}
    </Chip>
  );
}

const Chip = ({ tone, children }: { tone: string; children: React.ReactNode }) => (
  <span className={`rounded-sm px-2 py-1 text-base ${tone}`}>{children}</span>
);

function BatchDetail({
  data,
  batch,
  send,
  busy,
  setError,
  reload,
  cook,
  finish,
}: {
  data: Batches;
  batch: Batch;
  send: Send;
  busy: boolean;
  setError: (message: string) => void;
  reload: () => Promise<void>;
  cook: () => void;
  finish: () => void;
}) {
  const [value, setValue] = React.useState("");
  const [note, setNote] = React.useState("");
  const [late, setLate] = React.useState<Late>(NO_LATE);
  const [requestId] = React.useState(() => crypto.randomUUID());
  const toCook = batch.missing.includes("cooking");
  const stage = toCook ? null : nextStage(batch);
  const reading = numberOf(value);
  const state = stage
    ? readingState(data.thresholds, STAGE_PARAMETER[stage], reading)
    : { status: "none" as const };
  const critical = reading !== null && state.status === "bad";

  const save = async () => {
    const times = lateArgs(late, data.time_zone);
    if (typeof times === "string") return setError(times);
    const reply = await send("cooling", {
      batch_id: batch.id,
      stage: stage!,
      value: reading!,
      note: critical ? note : undefined,
      request_id: requestId,
      ...times,
    });
    if (reply && reply.result !== "invalid") await reload();
  };

  return (
    <section
      aria-label={batch.product_name}
      className="flex min-w-0 flex-1 flex-col gap-3 rounded-md border border-line bg-surface p-4"
    >
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h2 className="text-xl font-semibold text-ink">
          {batch.product_name} · {quantityText(batch)}
        </h2>
        <Big onClick={finish}>Terminar lote</Big>
      </div>
      {batch.cooling.length > 0 ? (
        <p className="text-base text-ink-muted">
          {batch.cooling.map((c) => `${STAGES[c.stage]}: ${degrees(c.value)}`).join(" · ")}
        </p>
      ) : null}
      {toCook ? (
        <Big tone="primary" className="self-start" onClick={cook}>
          Tomar la temperatura de cocción
        </Big>
      ) : stage ? (
        <>
          <h3 className="text-xl font-medium text-ink">Enfriado: {STAGES[stage].toLowerCase()}</h3>
          <div className="flex flex-wrap items-start gap-6">
            <Keypad signed value={value} onChange={setValue} />
            <div className="flex flex-col items-start gap-3" aria-live="polite">
              <span className="text-kpi font-semibold text-ink tabular-nums">
                {value || "—"} °C
              </span>
              {reading !== null ? <StateWord status={state.status} /> : null}
            </div>
          </div>
          {critical ? (
            <Phrases
              legend="¿Qué pasó?"
              options={["Lo puse en baño de hielo", "Lo pasé al abatidor", "Avisé al jefe"]}
              value={note}
              onChange={setNote}
            />
          ) : null}
          <LateEntry late={late} timeZone={data.time_zone} onChange={setLate} />
          <Big
            tone="primary"
            className="self-start"
            disabled={reading === null || (critical && note.trim().length < 2) || busy}
            onClick={() => void save()}
          >
            Guardar lectura
          </Big>
        </>
      ) : (
        <p className="text-xl text-ink">
          {batch.deviation_pending
            ? "El jefe de cocina tiene que decidir qué se hace."
            : "No quedan lecturas de enfriado."}
        </p>
      )}
    </section>
  );
}

const DISCARD_REASONS = [
  ["temperature", "Temperatura"],
  ["cooling", "Enfriado"],
  ["expired", "Vencido"],
  ["accident", "Se cayó o se rompió"],
  ["quality", "No quedó bien"],
  ["other", "Otro"],
] as const;

// Terminar un lote: lo que falta, la etiqueta o el descarte.
export function FinishScreen({
  data,
  batch,
  send,
  busy,
  error,
  done,
  back,
}: {
  data: Batches;
  batch: Batch;
  send: Send;
  busy: boolean;
  error: string;
  done: () => void;
  back: () => void;
}) {
  const [discarding, setDiscarding] = React.useState(false);
  const [reason, setReason] = React.useState<(typeof DISCARD_REASONS)[number][0] | "">("");
  const [note, setNote] = React.useState("");
  const [label, setLabel] = React.useState<Reply | null>(null);
  const [requestId, setRequestId] = React.useState(() => crypto.randomUUID());
  const [missing, setMissing] = React.useState(batch.missing);

  const print = async () => {
    const reply = await send("label", { batch_id: batch.id, request_id: requestId });
    if (reply?.result === "missing" && Array.isArray(reply.missing)) setMissing(reply.missing);
    if (reply?.result !== "ok") return;
    // «Reimprimir» es otra copia: queda anotada aparte.
    setRequestId(crypto.randomUUID());
    setLabel(reply);
    setTimeout(() => window.print(), 100);
  };
  const discard = async () => {
    const reply = await send("discard", {
      batch_id: batch.id,
      reason: reason as (typeof DISCARD_REASONS)[number][0],
      note: note || undefined,
    });
    if (reply?.result === "ok") done();
  };

  if (label)
    return (
      <Screen title="Etiqueta" sub={`${data.station} · ${data.name}`} error={error}>
        <Label label={label} unit={batch.unit} timeZone={data.time_zone} />
        <div className="flex flex-wrap gap-3 print:hidden">
          <Big tone="primary" onClick={done}>
            Salió bien
          </Big>
          <Big disabled={busy} onClick={() => void print()}>
            Reimprimir
          </Big>
        </div>
      </Screen>
    );

  return (
    <Screen
      title={`Terminar · ${batch.product_name}`}
      sub={`${quantityText(batch)} · ${batch.lot_number} · ${data.name}`}
      back={back}
      error={error}
    >
      {missing.length > 0 ? (
        <section className="rounded-md bg-warn p-4 text-warn-ink">
          <h2 className="text-xl font-semibold">Todavía no se puede etiquetar. Falta:</h2>
          <ul className="list-inside list-disc text-xl">
            {missing.map((m) => (
              <li key={m}>{MISSING_LABELS[m] ?? m}</li>
            ))}
          </ul>
        </section>
      ) : (
        <Big tone="primary" className="self-start" disabled={busy} onClick={() => void print()}>
          Imprimir etiqueta
        </Big>
      )}
      {!discarding ? (
        <Big tone="bad" className="self-start" onClick={() => setDiscarding(true)}>
          Descartar el lote
        </Big>
      ) : (
        <section className="flex flex-col gap-3">
          <div className="flex flex-wrap gap-2" role="group" aria-label="Por qué se descarta">
            {DISCARD_REASONS.map(([code, text]) => (
              <Big key={code} aria-pressed={reason === code} onClick={() => setReason(code)}>
                {text}
              </Big>
            ))}
          </div>
          {reason === "other" ? (
            <Phrases
              legend="Qué pasó"
              options={["Se contaminó", "Sobró de más"]}
              value={note}
              onChange={setNote}
            />
          ) : null}
          <Big
            tone="bad"
            className="self-start"
            disabled={!reason || (reason === "other" && note.trim().length < 2) || busy}
            onClick={() => void discard()}
          >
            Confirmar el descarte
          </Big>
        </section>
      )}
    </Screen>
  );
}

// La etiqueta de 62 mm (ADR-0103). Al imprimir sale solo esto.
function Label({ label, unit, timeZone }: { label: Reply; unit: string; timeZone: string }) {
  const when = (iso?: string) =>
    iso
      ? new Intl.DateTimeFormat("es-AR", {
          timeZone,
          day: "2-digit",
          month: "2-digit",
          year: "numeric",
          hour: "2-digit",
          minute: "2-digit",
          hourCycle: "h23",
        }).format(new Date(iso))
      : "—";
  return (
    <div className="kitchen-label w-64 rounded-sm border border-ink bg-surface p-3 text-ink">
      <p className="text-xl font-semibold">{label.product}</p>
      <p className="text-base">Lote {label.lot_number}</p>
      <p className="text-base">
        Cantidad: {quantityText({ quantity: Number(label.quantity), unit })}
      </p>
      <p className="text-base">Elaborado: {when(label.made_at)}</p>
      <p className="text-base font-semibold">Vence: {when(label.expires_at)}</p>
      <p className="text-sm">Hizo: {label.made_by}</p>
    </div>
  );
}
