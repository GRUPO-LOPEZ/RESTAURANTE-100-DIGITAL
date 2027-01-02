"use client";

import * as React from "react";
import { Delete } from "lucide-react";

import { recordAction } from "@/app/cocina/actions";
import { Input } from "@/components/ui/field";
import { paperTime, type RecordArgs, type RecordName, type Reply } from "@/lib/kitchen-tablet";
import { cn } from "@/lib/utils";

// Piezas de la tablet de cocina: botones grandes (56 a 64 px), manos ocupadas.

export type Send = <N extends RecordName>(name: N, args: RecordArgs<N>) => Promise<Reply | null>;

// Lo que la pantalla hace con cada respuesta. Nulo o false: no se guardó.
export function useSend(onExpired: () => void, onOffline: (off: boolean) => void) {
  const [error, setError] = React.useState("");
  const [busy, setBusy] = React.useState(false);
  const send: Send = async (name, args) => {
    setBusy(true);
    setError("");
    const reply = await recordAction(name, args).catch(() => null);
    setBusy(false);
    onOffline(reply === null);
    if (!reply) return null;
    if (["expired", "unknown_device", "station_closed"].includes(reply.result)) {
      onExpired();
      return null;
    }
    if (reply.result === "invalid") setError(reply.message ?? "Revisá los datos.");
    if (reply.result === "denied") setError("No podés cargar esto. Avisale al jefe de cocina.");
    if (reply.result === "changed")
      setError("Alguien lo cambió recién. Fijate cómo quedó y volvé a cargar.");
    return reply;
  };
  return { send, error, setError, busy };
}

export function Big({
  className,
  tone = "outline",
  ...props
}: React.ComponentProps<"button"> & { tone?: "primary" | "outline" | "ok" | "bad" | "warn" }) {
  return (
    <button
      type="button"
      className={cn(
        "min-h-14 rounded-sm border border-line px-5 text-xl font-semibold focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary disabled:opacity-50",
        tone === "primary" && "border-transparent bg-primary text-primary-ink",
        tone === "outline" && "bg-surface text-ink",
        tone === "ok" && "bg-ok text-ok-ink",
        tone === "bad" && "bg-bad text-bad-ink",
        tone === "warn" && "bg-warn text-warn-ink",
        "aria-pressed:border-2 aria-pressed:border-ink",
        className,
      )}
      {...props}
    />
  );
}

// El encabezado de cada pantalla y, debajo, el contenido (que se desplaza solo si no entra).
export function Screen({
  title,
  sub,
  back,
  actions,
  footer,
  error,
  children,
}: {
  title: string;
  sub?: string;
  back?: () => void;
  actions?: React.ReactNode;
  footer?: React.ReactNode;
  // Fijo abajo: se ve aunque el contenido esté desplazado.
  error?: string;
  children: React.ReactNode;
}) {
  return (
    <>
      <header className="flex flex-wrap items-center justify-between gap-3 bg-nav px-6 py-3 text-nav-ink">
        <div>
          <h1 className="text-2xl font-semibold text-primary-ink">{title}</h1>
          {sub ? <p className="text-base">{sub}</p> : null}
        </div>
        <div className="flex flex-wrap gap-3">
          {actions}
          {back ? <Big onClick={back}>Volver</Big> : null}
        </div>
      </header>
      <main className="flex min-h-0 flex-1 flex-col gap-3 overflow-y-auto p-4">{children}</main>
      {error ? (
        <div className="px-4 pb-2">
          <Problem>{error}</Problem>
        </div>
      ) : null}
      {footer ? (
        <footer className="flex flex-wrap items-center justify-between gap-3 border-t border-line bg-surface px-6 py-3">
          {footer}
        </footer>
      ) : null}
    </>
  );
}

export const Problem = ({ children }: { children: React.ReactNode }) =>
  children ? (
    <p role="alert" className="rounded-sm bg-bad p-3 text-xl font-medium text-bad-ink">
      {children}
    </p>
  ) : null;

// Teclado numérico grande. El valor es texto con coma («-18,5»).
export function Keypad({
  value,
  onChange,
  signed = false,
  whole,
}: {
  value: string;
  onChange: (value: string) => void;
  signed?: boolean;
  // Solo números enteros de hasta tantas cifras (el PIN). Sin esto, temperaturas y cantidades con un decimal.
  whole?: number;
}) {
  const press = (key: string) => {
    if (key === "borrar") return onChange(value.slice(0, -1));
    if (key === "±") return onChange(value.startsWith("-") ? value.slice(1) : `-${value}`);
    const next = value + key;
    const fits = whole
      ? /^\d*$/.test(next) && next.length <= whole
      : /^-?\d{0,4}(,\d?)?$/.test(next);
    if (fits) onChange(next);
  };
  // Con signo hacen falta dos teclas más: van en una cuarta columna, para no sumar una fila.
  const keys = signed
    ? ["1", "2", "3", "borrar", "4", "5", "6", "±", "7", "8", "9", ",", "0"]
    : [..."123456789", ",", "0", "borrar"];
  return (
    <div
      className={cn("grid w-full max-w-sm gap-2", signed ? "grid-cols-4" : "grid-cols-3")}
      role="group"
      aria-label="Teclado"
    >
      {keys.map((k) => (
        <Big
          key={k}
          className={cn(whole && k === "," && "invisible", signed && k === "0" && "col-span-3")}
          aria-label={k === "±" ? "Bajo cero" : k === "borrar" ? "Borrar" : k}
          onClick={() => press(k)}
        >
          {k === "borrar" ? <Delete aria-hidden="true" className="mx-auto" /> : k}
        </Big>
      ))}
    </div>
  );
}

export const numberOf = (text: string) =>
  /^-?\d+(,\d)?$/.test(text) ? Number(text.replace(",", ".")) : null;
export const degrees = (n: number) => `${String(n).replace(".", ",")} °C`;

// Frases hechas para no escribir con las manos ocupadas, y «Otro» para escribir.
export function Phrases({
  legend,
  options,
  value,
  onChange,
}: {
  legend: string;
  options: string[];
  value: string;
  onChange: (value: string) => void;
}) {
  const [other, setOther] = React.useState(false);
  return (
    <fieldset className="flex flex-wrap items-center gap-2">
      <legend className="mb-2 text-base font-semibold text-bad-ink">{legend} (obligatorio)</legend>
      {options.map((o) => (
        <Big
          key={o}
          aria-pressed={!other && value === o}
          onClick={() => {
            setOther(false);
            onChange(o);
          }}
        >
          {o}
        </Big>
      ))}
      <Big
        aria-pressed={other}
        onClick={() => {
          setOther(true);
          onChange("");
        }}
      >
        Otro
      </Big>
      {other ? (
        <Input
          aria-label={legend}
          autoFocus
          maxLength={500}
          value={value}
          onChange={(e) => onChange(e.target.value)}
          className="min-h-14 min-w-0 flex-1"
        />
      ) : null}
    </fieldset>
  );
}

// Carga tardía: la hora que dice el papel y por qué. Sin abrir, se guarda con la hora de ahora.
export type Late = { open: boolean; time: string; reason: string };
export const NO_LATE: Late = { open: false, time: "", reason: "" };

// Los datos para la base, o el mensaje de lo que falta.
export function lateArgs(
  late: Late,
  timeZone: string,
): { measured_at?: string; late_reason?: string } | string {
  if (!late.open) return {};
  const at = paperTime(late.time, timeZone, new Date());
  if (!at) return "Escribí la hora como en el papel: 14:30.";
  if (!late.reason) return "Elegí por qué se carga tarde.";
  return { measured_at: at, late_reason: late.reason };
}

export function LateEntry({
  late,
  timeZone,
  onChange,
}: {
  late: Late;
  timeZone: string;
  onChange: (late: Late) => void;
}) {
  const at = late.open ? paperTime(late.time, timeZone, new Date()) : null;
  // Que se vea de qué día es: una hora que todavía no llegó es de ayer.
  const day = (d: Date) => new Intl.DateTimeFormat("es-AR", { timeZone }).format(d);
  const when = at ? (day(new Date(at)) === day(new Date()) ? "de hoy" : "de AYER") : "";
  if (!late.open)
    return (
      <Big className="self-start" onClick={() => onChange({ ...NO_LATE, open: true })}>
        Lo anoté antes en papel
      </Big>
    );
  return (
    <div className="flex flex-col gap-2 rounded-md border border-line bg-surface p-3">
      <label className="flex items-center gap-3 text-base font-medium text-ink">
        Hora del papel
        <Input
          inputMode="numeric"
          placeholder="14:30"
          maxLength={5}
          value={late.time}
          onChange={(e) => onChange({ ...late, time: e.target.value })}
          className="min-h-14 w-28 text-right text-xl tabular-nums"
        />
      </label>
      {when ? <p className="text-xl text-ink">Se guarda con la hora {when}.</p> : null}
      <Phrases
        legend="Por qué se carga tarde"
        options={["Estaba en pleno servicio", "La tablet no andaba"]}
        value={late.reason}
        onChange={(reason) => onChange({ ...late, reason })}
      />
      <Big className="self-start" onClick={() => onChange(NO_LATE)}>
        Cargar con la hora de ahora
      </Big>
    </div>
  );
}
