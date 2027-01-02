"use client";

import * as React from "react";
import Link from "next/link";

import { enterAction, leaveAction, loadAction, peopleAction } from "@/app/cocina/actions";
import {
  Countdown,
  CoolingScreen,
  FinishScreen,
  NewBatchScreen,
} from "@/components/cocina/batches";
import { ChecklistScreen } from "@/components/cocina/checklist";
import { Big, Keypad, Problem, Screen, useSend } from "@/components/cocina/parts";
import { TemperatureScreen } from "@/components/cocina/temperature";
import {
  CHECKLIST_LABELS,
  type Batches,
  type Checklist,
  type Home,
  type Reply,
  type ViewName,
} from "@/lib/kitchen-tablet";

// Dónde está parada la persona. Los datos se piden al entrar a cada pantalla y después de cada carga.
type Where =
  | { at: "people" }
  | { at: "home"; data: Home }
  | { at: "checklist"; data: Checklist }
  | { at: "temperature"; data: Batches; batchId?: string }
  | { at: "new"; data: Batches }
  | { at: "batches"; data: Batches; batchId?: string }
  | { at: "finish"; data: Batches; batchId: string };

// La misma regla que la base (ADR-0101): a los 15 minutos sin tocar, vuelve a «¿Quién está cargando?».
const IDLE_MS = 15 * 60 * 1000;

export function Tablet() {
  const [where, setWhere] = React.useState<Where>({ at: "people" });
  const [offline, setOffline] = React.useState(false);
  const leave = React.useCallback(() => {
    setWhere({ at: "people" });
    void leaveAction().catch(() => setOffline(true));
  }, []);
  const { send, error, setError, busy } = useSend(leave, setOffline);

  React.useEffect(() => {
    const off = () => setOffline(true);
    const on = () => setOffline(false);
    window.addEventListener("offline", off);
    window.addEventListener("online", on);
    return () => {
      window.removeEventListener("offline", off);
      window.removeEventListener("online", on);
    };
  }, []);

  const inside = where.at !== "people";
  React.useEffect(() => {
    if (!inside) return;
    let timer = setTimeout(leave, IDLE_MS);
    const touch = () => {
      clearTimeout(timer);
      timer = setTimeout(leave, IDLE_MS);
    };
    window.addEventListener("pointerdown", touch);
    window.addEventListener("keydown", touch);
    return () => {
      clearTimeout(timer);
      window.removeEventListener("pointerdown", touch);
      window.removeEventListener("keydown", touch);
    };
  }, [inside, leave]);

  // Pide los datos de una pantalla. Nulo: no se pudo (y ya se avisó).
  const load = async <N extends ViewName>(view: N, args: { run_id?: string } = {}) => {
    const data = await loadAction(view, args).catch(() => null);
    setOffline(data === null);
    if (!data) return null;
    if (data.result !== "ok") {
      if (data.result === "denied") setError("No podés ver eso. Avisale al jefe de cocina.");
      else leave();
      return null;
    }
    return data as Extract<typeof data, { thresholds: unknown }>;
  };
  const goHome = async () => {
    setError("");
    const data = (await load("home")) as Home | null;
    if (data) setWhere({ at: "home", data });
  };
  const goBatches = async (at: "temperature" | "new" | "batches" | "finish", batchId?: string) => {
    const data = (await load("batches")) as Batches | null;
    if (data) setWhere({ at, data, batchId } as Where);
  };
  const go = (at: "temperature" | "new" | "batches" | "finish", batchId?: string) => {
    setError("");
    void goBatches(at, batchId);
  };
  const goChecklist = async (runId: string) => {
    const data = (await load("checklist", { run_id: runId })) as Checklist | null;
    if (data) setWhere({ at: "checklist", data });
  };

  const common = { send, busy, error };
  let screen: React.ReactNode;
  if (where.at === "people")
    screen = <People onEnter={() => void goHome()} onOffline={setOffline} />;
  else if (where.at === "home")
    screen = (
      <HomeScreen
        data={where.data}
        error={error}
        leave={leave}
        temperature={() => go("temperature")}
        batches={(id) => go("batches", id)}
        newBatch={() => go("new")}
        checklist={async (shiftId, list) => {
          setError("");
          let runId = list.run_id;
          if (!runId) {
            const reply = await send("start_checklist", { kind: list.kind, shift_id: shiftId });
            runId = reply?.run_id ?? null;
          }
          if (runId) await goChecklist(runId);
        }}
      />
    );
  else if (where.at === "checklist")
    screen = (
      <ChecklistScreen
        {...common}
        data={where.data}
        setError={setError}
        reload={() => goChecklist(where.data.run_id)}
        back={() => void goHome()}
      />
    );
  else if (where.at === "temperature") {
    const batch = where.data.batches.find((b) => b.id === where.batchId);
    screen = (
      <TemperatureScreen
        {...common}
        data={where.data}
        batch={batch}
        setError={setError}
        done={() => (batch ? goBatches("batches", batch.id) : goHome())}
        back={() => (batch ? go("batches", batch.id) : void goHome())}
      />
    );
  } else if (where.at === "new")
    screen = (
      <NewBatchScreen
        {...common}
        data={where.data}
        done={() => goBatches("batches")}
        back={() => void goHome()}
      />
    );
  else {
    const batch = where.data.batches.find((b) => b.id === where.batchId);
    screen =
      where.at === "finish" && batch ? (
        <FinishScreen
          {...common}
          data={where.data}
          batch={batch}
          done={() => void goHome()}
          back={() => go("batches", batch.id)}
        />
      ) : (
        <CoolingScreen
          {...common}
          data={where.data}
          batch={batch}
          select={(id) => {
            setError("");
            setWhere({ at: "batches", data: where.data, batchId: id });
          }}
          setError={setError}
          reload={() => goBatches("batches", where.batchId)}
          cook={(id) => go("temperature", id)}
          finish={(id) => go("finish", id)}
          back={() => void goHome()}
        />
      );
  }

  return (
    <div className="flex h-dvh flex-col bg-app print:h-auto">
      {offline ? (
        <p role="alert" className="bg-bad px-6 py-2 text-xl font-semibold text-bad-ink">
          Sin conexión: no se guarda nada. Anotalo en el papel y cargalo cuando vuelva.
        </p>
      ) : null}
      {screen}
    </div>
  );
}

// «¿Quién está cargando?»: nombre y PIN de 4 números.
function People({
  onEnter,
  onOffline,
}: {
  onEnter: () => void;
  onOffline: (off: boolean) => void;
}) {
  const [list, setList] = React.useState<Reply | null>(null);
  const [chosen, setChosen] = React.useState<{ user_id: string; name: string } | null>(null);
  const [pin, setPin] = React.useState("");
  const [message, setMessage] = React.useState("");

  const refresh = React.useCallback(() => {
    void peopleAction()
      .catch(() => null)
      .then((reply) => {
        onOffline(reply === null);
        setList(reply);
      });
  }, [onOffline]);
  React.useEffect(refresh, [refresh]);

  const type = async (next: string) => {
    if (next.length > 4 || !/^\d*$/.test(next)) return;
    setPin(next);
    setMessage("");
    if (next.length < 4) return;
    const reply = await enterAction(chosen!.user_id, next).catch(() => null);
    onOffline(reply === null);
    setPin("");
    if (reply?.result === "ok") return onEnter();
    setMessage(
      !reply
        ? "No pudimos comprobar el PIN. Probá de nuevo."
        : reply.result === "wrong_pin"
          ? `PIN incorrecto. Quedan ${reply.attempts_left ?? 0} intentos.`
          : reply.result === "locked"
            ? "Quedó bloqueado por varios intentos. Avisale al jefe de cocina."
            : reply.result === "device_locked"
              ? "La tablet se frenó por muchos PIN mal. Esperá 10 minutos."
              : "Esa persona no puede cargar en esta tablet.",
    );
  };

  if (!list)
    return (
      <Screen title="Cocina">
        <p className="text-xl text-ink">Cargando… Si no aparece, revisá la conexión.</p>
        <Big className="self-start" onClick={refresh}>
          Reintentar
        </Big>
      </Screen>
    );
  if (list.result !== "ok")
    return (
      <Screen title="Cocina">
        <p className="text-xl text-ink">
          {list.result === "station_closed"
            ? "Esta partida está cerrada o el local está inactivo."
            : "Esta tablet no está registrada."}
        </p>
        <Link href="/cocina/registrar" className="text-xl text-primary underline">
          Registrar la tablet
        </Link>
      </Screen>
    );

  const sub = `${list.restaurant} · ${list.station}`;
  if (chosen)
    return (
      <Screen title={chosen.name} sub={sub} back={() => setChosen(null)}>
        <div className="mx-auto flex w-full max-w-sm flex-col items-center gap-4">
          <p className="text-xl text-ink">Poné tu PIN</p>
          <p className="text-kpi text-ink">
            <span aria-hidden="true">{"●".repeat(pin.length).padEnd(4, "○")}</span>
            <span className="sr-only">{pin.length} de 4 números</span>
          </p>
          <Problem>{message}</Problem>
          <Keypad whole={4} value={pin} onChange={(v) => void type(v)} />
        </div>
      </Screen>
    );
  return (
    <Screen title="¿Quién está cargando?" sub={sub}>
      {list.people?.length ? (
        <div className="grid grid-cols-2 gap-3 desk:grid-cols-4">
          {list.people.map((p) => (
            <Big
              key={p.user_id}
              className="min-h-16"
              onClick={() => {
                setChosen(p);
                setPin("");
                setMessage("");
              }}
            >
              {p.name}
            </Big>
          ))}
        </div>
      ) : (
        <p className="text-xl text-ink">
          Nadie tiene PIN todavía. Cada persona lo crea en «Mi cuenta».
        </p>
      )}
    </Screen>
  );
}

function HomeScreen({
  data,
  error,
  leave,
  temperature,
  batches,
  newBatch,
  checklist,
}: {
  data: Home;
  error: string;
  leave: () => void;
  temperature: () => void;
  batches: (id?: string) => void;
  newBatch: () => void;
  checklist: (shiftId: string, list: Home["shifts"][number]["checklists"][number]) => Promise<void>;
}) {
  return (
    <Screen
      title={`Partida ${data.station}`}
      sub={`${data.restaurant} · ${data.name}`}
      actions={<Big onClick={leave}>Salir</Big>}
      error={error}
    >
      <div className="flex flex-wrap gap-3">
        <Big tone="primary" className="min-h-16" onClick={temperature}>
          Tomar temperatura
        </Big>
        <Big className="min-h-16" onClick={newBatch}>
          Nueva preparación
        </Big>
        <Big className="min-h-16" onClick={() => batches()}>
          En curso ({data.batches.length})
        </Big>
      </div>
      <div className="grid gap-3 desk:grid-cols-2">
        <section
          aria-label="Checklists"
          className="flex flex-col gap-2 rounded-md border border-line bg-surface p-4"
        >
          <h2 className="text-xl font-semibold text-ink">Checklists de hoy</h2>
          {data.shifts.length === 0 ? (
            <p className="text-base text-ink-muted">Hoy no hay turnos.</p>
          ) : null}
          {data.shifts.map((s) =>
            s.checklists.map((c) => (
              <Big
                key={`${s.id}-${c.kind}`}
                tone={c.closed ? "ok" : "outline"}
                className="flex items-center justify-between gap-3 text-left"
                onClick={() => void checklist(s.id, c)}
              >
                <span>
                  {CHECKLIST_LABELS[c.kind]} · {s.name}
                </span>
                <span className="text-base whitespace-nowrap">
                  {c.closed ? "Cerrado" : `${c.answered} de ${c.total}`}
                </span>
              </Big>
            )),
          )}
        </section>
        <section
          aria-label="Pendientes"
          className="flex flex-col gap-2 rounded-md border border-line bg-surface p-4"
        >
          <h2 className="text-xl font-semibold text-ink">Pendientes</h2>
          {data.batches.map((b) => (
            <Big key={b.id} className="text-left" onClick={() => batches(b.id)}>
              <span className="mr-2">{b.product_name}</span>
              <Countdown batch={b} />
            </Big>
          ))}
          {data.alerts.slice(0, 4).map((a) => (
            <p key={a.id} className="rounded-sm bg-bad p-3 text-base text-bad-ink">
              {a.title}
            </p>
          ))}
          {data.alerts.length > 4 ? (
            <p className="text-base text-bad-ink">Y {data.alerts.length - 4} avisos más.</p>
          ) : null}
          {data.batches.length + data.alerts.length === 0 ? (
            <p className="text-base text-ink-muted">Nada pendiente en la partida.</p>
          ) : null}
        </section>
      </div>
    </Screen>
  );
}
