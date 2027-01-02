"use client";

import * as React from "react";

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
import { CHECKLIST_LABELS, readingState, type Checklist } from "@/lib/kitchen-tablet";

type Item = Checklist["items"][number];
type Result = "ok" | "fail" | "na";

// Un punto que se está contestando: lo que falta escribir antes de guardar.
type Draft = {
  item: Item;
  result: Result;
  value: string;
  note: string;
  why: string;
  // De cada punto: ni la hora del papel ni el pedido pasan de uno a otro.
  late: Late;
  requestId: string;
};

const RESULT_LABELS: Record<Result, string> = { ok: "Bien", fail: "Mal", na: "N/A" };

export function ChecklistScreen({
  data,
  send,
  busy,
  error,
  setError,
  reload,
  back,
}: {
  data: Checklist;
  send: Send;
  busy: boolean;
  error: string;
  setError: (message: string) => void;
  reload: () => Promise<void>;
  back: () => void;
}) {
  const [draft, setDraft] = React.useState<Draft | null>(null);
  const answered = data.items.filter((i) => i.answer).length;
  const missing = data.items.length - answered;

  const save = async (d: Draft) => {
    const reading = d.item.asks_value && d.result !== "na" ? numberOf(d.value) : null;
    const times = lateArgs(d.late, data.time_zone);
    if (typeof times === "string") return setError(times);
    const reply = await send("answer", {
      run_id: data.run_id,
      item_id: d.item.id,
      result: d.result,
      value: reading ?? undefined,
      note: d.note || undefined,
      supersedes_id: d.item.answer?.id ?? null,
      correction_reason: d.why || undefined,
      request_id: d.requestId,
      ...times,
    });
    if (!reply || (reply.result !== "ok" && reply.result !== "changed")) return;
    // También si alguien lo cambió: se vuelve a la lista para ver cómo quedó.
    setDraft(null);
    await reload();
  };

  const choose = (item: Item, result: Result) => {
    if (data.closed) return;
    const next = {
      item,
      result,
      value: "",
      note: "",
      why: "",
      late: NO_LATE,
      requestId: crypto.randomUUID(),
    };
    setError("");
    // «Bien», sin número y sin corregir nada: un toque.
    if (result === "ok" && !item.asks_value && !item.answer) void save(next);
    else setDraft(next);
  };

  const close = async () => {
    const reply = await send("close_checklist", { run_id: data.run_id });
    if (reply?.result === "ok") back();
    if (reply?.result === "incomplete") await reload();
  };

  if (draft) {
    const asks = draft.item.asks_value && draft.result !== "na";
    const reading = numberOf(draft.value);
    const state = asks ? readingState(data.thresholds, draft.item.parameter, reading) : null;
    const needsNote = draft.result !== "ok";
    const wrongOk = draft.result === "ok" && state?.status === "bad";
    const ready =
      !wrongOk &&
      (!asks || reading !== null) &&
      (!needsNote || draft.note.trim().length > 1) &&
      (!draft.item.answer || draft.why.length > 1);
    return (
      <Screen
        title={draft.item.label}
        sub={`${RESULT_LABELS[draft.result]} · ${data.station} · ${data.name}`}
        back={() => setDraft(null)}
        error={error}
        footer={
          <>
            <span className="text-base text-ink-muted">
              {ready ? "" : "Completá lo que falta para guardar."}
            </span>
            {wrongOk ? (
              <Big tone="bad" onClick={() => setDraft({ ...draft, result: "fail" })}>
                Está fuera de rango: marcar «Mal»
              </Big>
            ) : null}
            <Big tone="primary" disabled={!ready || busy} onClick={() => void save(draft)}>
              Guardar
            </Big>
          </>
        }
      >
        {asks ? (
          <div className="flex flex-wrap items-start gap-6">
            <Keypad
              signed
              value={draft.value}
              onChange={(value) => setDraft({ ...draft, value })}
            />
            <div className="flex flex-col gap-2" aria-live="polite">
              <span className="text-kpi font-semibold text-ink tabular-nums">
                {draft.value || "—"} °C
              </span>
              {state && reading !== null ? <StateWord status={state.status} /> : null}
            </div>
          </div>
        ) : null}
        {needsNote ? (
          <Phrases
            legend={draft.result === "fail" ? "¿Qué hiciste?" : "¿Por qué no aplica?"}
            options={
              draft.result === "fail"
                ? ["Lo preparé de nuevo", "Avisé al jefe de cocina", "Falta producto"]
                : ["Hoy no se usa", "Está en reparación"]
            }
            value={draft.note}
            onChange={(note) => setDraft({ ...draft, note })}
          />
        ) : null}
        {draft.item.answer ? (
          <Phrases
            legend="Por qué se corrige"
            options={["Me equivoqué al tocar", "Ya lo resolví"]}
            value={draft.why}
            onChange={(why) => setDraft({ ...draft, why })}
          />
        ) : null}
        <LateEntry
          late={draft.late}
          timeZone={data.time_zone}
          onChange={(late) => setDraft({ ...draft, late })}
        />
      </Screen>
    );
  }

  return (
    <Screen
      title={`Checklist · ${CHECKLIST_LABELS[data.kind]}`}
      sub={`${data.station} · ${data.name} · ${answered} de ${data.items.length}`}
      back={back}
      error={error}
      footer={
        <>
          <span className="text-base font-semibold text-warn-ink">
            {data.closed
              ? "Cerrado: ya no se cambia."
              : missing > 0
                ? `Para cerrar ${missing === 1 ? "falta 1 punto" : `faltan ${missing} puntos`}.`
                : ""}
          </span>
          {data.closed ? null : (
            <Big tone="primary" disabled={missing > 0 || busy} onClick={() => void close()}>
              Cerrar checklist
            </Big>
          )}
        </>
      }
    >
      <ol className="flex flex-col gap-2">
        {data.items.map((item, n) => (
          <li
            key={item.id}
            className="flex flex-wrap items-center gap-3 rounded-md border border-line bg-surface py-2 pr-2 pl-4"
          >
            <span className="min-w-0 flex-1 basis-64 text-base text-ink">
              {n + 1}. {item.label}
              {item.answer?.value != null ? ` · ${degrees(item.answer.value)}` : ""}
              {item.answer?.note ? ` · ${item.answer.note}` : ""}
            </span>
            <div className="flex gap-2" role="group" aria-label={item.label}>
              {(["ok", "fail", "na"] as const).map((r) => {
                const on = item.answer?.result === r;
                return (
                  <Big
                    key={r}
                    tone={on ? (r === "ok" ? "ok" : r === "fail" ? "bad" : "outline") : "outline"}
                    aria-pressed={on}
                    disabled={data.closed || busy}
                    onClick={() => choose(item, r)}
                    className="min-w-20"
                  >
                    {on ? "✓ " : ""}
                    {RESULT_LABELS[r]}
                  </Big>
                );
              })}
            </div>
          </li>
        ))}
      </ol>
    </Screen>
  );
}

export function StateWord({ status }: { status: "ok" | "warn" | "bad" | "none" }) {
  const [tone, word] = {
    ok: ["bg-ok text-ok-ink", "Bien"],
    warn: ["bg-warn text-warn-ink", "Atención"],
    bad: ["bg-bad text-bad-ink", "Fuera de rango"],
    none: ["bg-none text-none-ink", "Sin mínimo"],
  }[status];
  return <span className={`rounded-sm px-3 py-2 text-xl font-semibold ${tone}`}>{word}</span>;
}
