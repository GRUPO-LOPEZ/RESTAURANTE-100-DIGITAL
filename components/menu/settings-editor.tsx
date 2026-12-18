"use client";

import * as React from "react";
import { useRouter } from "next/navigation";

import { saveSettingsAction } from "@/app/precios-y-carta/actions";
import { FormNotice } from "@/components/form-notice";
import { Button } from "@/components/ui/button";
import { Input, Select } from "@/components/ui/field";
import { InfoTip } from "@/components/ui/info-tip";
import { Tile } from "@/components/ui/tile";
import { useUnsavedWarning } from "@/components/use-unsaved-warning";
import type { ActionState } from "@/lib/auth/results";
import { parseListValue } from "@/lib/menu";
import type { MenuSettings } from "@/lib/menu-data";
import { cn } from "@/lib/utils";
import { isMeaningfulText, reasonMessage } from "@/lib/meaningful-text";

// Configuración de Precios y Carta (Fase 4, ADR-0075), tipo B sin scroll del boceto aprobado: políticas por rubro,
// redondeo, platos emblema y canales del local. Las casillas vacías van en amarillo: las completa Soy (mejora 6) y,
// hasta que estén, el sistema no inventa valores. Todo se guarda junto, con motivo, en una transacción
// (menu.save_settings). Los porcentajes se escriben como «28» (28 %) y se guardan como fracción.

// Cada límite con su «Atención desde» (ADR-0083): w… es el valor desde el que el plato sale amarillo.
type CatDraft = {
  target: string;
  max: string;
  minMargin: string;
  drift: string;
  spread: string;
  wMax: string;
  wMargin: string;
  wDrift: string;
  wSpread: string;
};
// Qué banda va con cada límite, y de qué lado tiene que quedar («max»: menor que el límite; «min»: mayor).
const BANDS = [
  ["max", "wMax", "max", "food cost"],
  ["minMargin", "wMargin", "min", "contribución"],
  ["drift", "wDrift", "max", "suba del costo"],
  ["spread", "wSpread", "max", "diferencia entre canales"],
] as const;
type ChanDraft = { inUse: boolean; fee: string; packaging: string };
// La metodología de la matriz (ADR-0080): factor, disponibilidad y fuga en %; unidades y meses, enteros.
type EngDraft = {
  factor: string;
  availability: string;
  units: string;
  periods: string;
  leak: string;
  leakUnits: string;
};
// [campo, columna, unidad, etiqueta (frase entera), unidad para el lector de pantalla]
const ENG_FIELDS: [keyof EngDraft, string, "%" | "u", string, string][] = [
  ["factor", "popularity_factor", "%", "Popular si vende al menos el", "por ciento de lo esperado"],
  [
    "availability",
    "min_availability_rate",
    "%",
    "En la carta al menos el",
    "por ciento de los días",
  ],
  ["units", "min_category_units", "u", "Rubro con al menos", "platos vendidos en el mes"],
  ["periods", "popularity_drop_periods", "u", "Caída de popularidad: meses seguidos", "meses"],
  ["leak", "discount_leak_rate", "%", "Fuga: se cobra menos del", "por ciento de la lista"],
  ["leakUnits", "discount_leak_min_units", "u", "Fuga: con al menos", "platos en 7 días"],
];
type Draft = {
  rounding: "00" | "50" | "";
  cats: Record<string, CatDraft>;
  iibb: string;
  payment: string;
  chans: Record<string, ChanDraft>;
  flagships: Record<string, boolean>;
  eng: EngDraft | null;
};

const pctText = (v: number | null | undefined) =>
  v === null || v === undefined ? "" : String(Math.round(v * 10000) / 100).replace(".", ",");
const moneyText = (v: number | null | undefined) =>
  v === null || v === undefined ? "" : String(Math.round(v));
// «28», «28,5», «28 %» → 0,28. Vacío → null. Otra cosa → undefined (inválido).
function parsePct(raw: string): number | null | undefined {
  const t = raw.replace("%", "").trim().replace(",", ".");
  if (t === "") return null;
  if (!/^\d{1,3}(\.\d{1,2})?$/.test(t)) return undefined;
  const n = Number(t) / 100;
  return n >= 0 && n < 1 ? n : undefined;
}
// Un entero positivo: «30». Vacío o inválido → undefined (la metodología no tiene casillas vacías).
function parseInt10(raw: string): number | undefined {
  const t = raw.trim();
  return /^\d{1,5}$/.test(t) && Number(t) > 0 ? Number(t) : undefined;
}
function parseMoney(raw: string): number | null | undefined {
  if (raw.trim() === "") return null;
  if (raw.trim() === "0") return 0;
  const v = parseListValue(raw);
  return v === null ? undefined : v;
}

// Un «Atención desde» del lado equivocado de su límite (la base tampoco lo acepta: ADR-0083).
function bandClash(limitText: string, warnText: string, dir: "max" | "min"): boolean {
  const parse = dir === "min" ? parseMoney : parsePct;
  const limit = parse(limitText);
  const warn = parse(warnText);
  if (typeof limit !== "number" || typeof warn !== "number") return false;
  return dir === "max" ? warn >= limit : warn <= limit;
}

function initialDraft(s: MenuSettings): Draft {
  const base = s.channels?.find((c) => c.is_base);
  return {
    rounding: s.group_policy?.rounding ?? "",
    cats: Object.fromEntries(
      s.categories.map((c) => [
        c.id,
        {
          target: pctText(c.target_food_cost_rate),
          max: pctText(c.max_food_cost_rate),
          minMargin: moneyText(c.min_margin_amount),
          drift: pctText(c.max_drift_rate),
          spread: pctText(c.max_channel_spread_rate),
          wMax: pctText(c.warn_food_cost_rate),
          wMargin: moneyText(c.warn_margin_amount),
          wDrift: pctText(c.warn_drift_rate),
          wSpread: pctText(c.warn_channel_spread_rate),
        },
      ]),
    ),
    iibb: pctText(base?.iibb_rate),
    payment: pctText(base?.payment_fee_rate),
    chans: Object.fromEntries(
      (s.channels ?? []).map((c) => [
        c.id,
        {
          inUse: c.is_base ? true : (c.in_use ?? false),
          fee: pctText(c.channel_fee_rate),
          packaging: moneyText(c.packaging_amount),
        },
      ]),
    ),
    flagships: Object.fromEntries(s.brands.flatMap((b) => b.items.map((i) => [i.id, i.flagship]))),
    eng: s.engineering
      ? {
          factor: pctText(s.engineering.popularity_factor),
          availability: pctText(s.engineering.min_availability_rate),
          units: String(s.engineering.min_category_units),
          periods: String(s.engineering.popularity_drop_periods),
          leak: pctText(s.engineering.discount_leak_rate),
          leakUnits: String(s.engineering.discount_leak_min_units),
        }
      : null,
  };
}

export function SettingsEditor({
  settings,
  restaurantId,
  placeName,
  pickPlace,
  periods,
}: {
  settings: MenuSettings;
  restaurantId: string | null;
  placeName: string | null;
  // Con «Todos mis locales» arriba: el pedido del local, en la tarjeta de canales.
  pickPlace?: React.ReactNode;
  // La tarjeta «Horarios de carta» (ADR-0078): se guarda aparte, cada cambio con su motivo.
  periods?: React.ReactNode;
}) {
  const router = useRouter();
  const saved = React.useMemo(() => initialDraft(settings), [settings]);
  const [draft, setDraft] = React.useState<Draft>(saved);
  const key = JSON.stringify(saved);
  const [seen, setSeen] = React.useState(key);
  if (seen !== key) {
    setSeen(key);
    setDraft(saved);
  }
  const [reason, setReason] = React.useState("");
  const [state, setState] = React.useState<ActionState>({});
  const [pending, startTransition] = React.useTransition();
  const canEdit = settings.can_edit;
  const canEditLocal = settings.can_edit_local && restaurantId !== null;

  // Lo cambiado y lo inválido.
  const errors: string[] = [];
  const changes: Record<string, unknown> = {};
  if (draft.rounding !== saved.rounding) changes.group = { rounding: draft.rounding || null };
  const cats: Record<string, unknown>[] = [];
  for (const c of settings.categories) {
    const d = draft.cats[c.id]!;
    const s0 = saved.cats[c.id]!;
    const row: Record<string, unknown> = {};
    const fields: [keyof CatDraft, string, (r: string) => number | null | undefined][] = [
      ["target", "target_food_cost_rate", parsePct],
      ["max", "max_food_cost_rate", parsePct],
      ["minMargin", "min_margin_amount", parseMoney],
      ["drift", "max_drift_rate", parsePct],
      ["spread", "max_channel_spread_rate", parsePct],
      ["wMax", "warn_food_cost_rate", parsePct],
      ["wMargin", "warn_margin_amount", parseMoney],
      ["wDrift", "warn_drift_rate", parsePct],
      ["wSpread", "warn_channel_spread_rate", parsePct],
    ];
    for (const [k, col, parse] of fields) {
      if (d[k] === s0[k]) continue;
      const v = parse(d[k]);
      if (v === undefined) errors.push(`${c.name}: un valor no es válido`);
      else row[col] = v;
    }
    const target = parsePct(d.target);
    const max = parsePct(d.max);
    if (typeof target === "number" && typeof max === "number" && max < target)
      errors.push(`${c.name}: el food cost máximo es menor que el objetivo`);
    if (BANDS.some(([lim, warn, dir]) => bandClash(d[lim], d[warn], dir)))
      errors.push(`${c.name}: un «Atención desde» quedó del otro lado de su límite`);
    if (Object.keys(row).length > 0) cats.push({ category_id: c.id, ...row });
  }
  if (cats.length > 0) changes.categories = cats;
  const local: Record<string, unknown> = {};
  if (draft.iibb !== saved.iibb) {
    const v = parsePct(draft.iibb);
    if (v === undefined || v === null) errors.push("El IIBB no es válido");
    else local.iibb_rate = v;
  }
  if (draft.payment !== saved.payment) {
    const v = parsePct(draft.payment);
    if (v === undefined || v === null) errors.push("El medio de pago no es válido");
    else local.payment_fee_rate = v;
  }
  if (Object.keys(local).length > 0) changes.local = local;
  const chans: Record<string, unknown>[] = [];
  for (const c of settings.channels ?? []) {
    const d = draft.chans[c.id]!;
    const s0 = saved.chans[c.id]!;
    if (d.inUse === s0.inUse && d.fee === s0.fee && d.packaging === s0.packaging) continue;
    const fee = parsePct(d.fee);
    const pack = parseMoney(d.packaging);
    if (fee === undefined || pack === undefined) {
      errors.push(`${c.name}: un valor no es válido`);
      continue;
    }
    chans.push({
      channel_id: c.id,
      in_use: d.inUse,
      channel_fee_rate: fee ?? 0,
      packaging_amount: pack ?? 0,
    });
  }
  if (chans.length > 0) changes.channels = chans;
  const on = Object.keys(draft.flagships).filter(
    (id) => draft.flagships[id] && !saved.flagships[id],
  );
  const off = Object.keys(draft.flagships).filter(
    (id) => !draft.flagships[id] && saved.flagships[id],
  );
  if (on.length > 0 || off.length > 0) changes.flagships = { on, off };
  const eng: Record<string, number> = {};
  if (draft.eng && saved.eng) {
    for (const [k, col, unit, label] of ENG_FIELDS) {
      if (draft.eng[k] === saved.eng[k]) continue;
      const v = unit === "%" ? parsePct(draft.eng[k]) : parseInt10(draft.eng[k]);
      if (v === undefined || v === null) errors.push(`Metodología: «${label}» no es válido`);
      else eng[col] = v;
    }
  }
  if (Object.keys(eng).length > 0) changes.engineering = eng;
  const count =
    (changes.group ? 1 : 0) +
    cats.length +
    Object.keys(local).length +
    chans.length +
    on.length +
    off.length +
    Object.keys(eng).length;
  useUnsavedWarning(count > 0);

  const save = () => {
    if (count === 0) return;
    if (errors.length > 0) {
      setState({ status: "bad", message: errors[0] });
      return;
    }
    if (!isMeaningfulText(reason)) {
      setState({ status: "bad", message: reasonMessage(reason) });
      document.getElementById("config-motivo")?.focus();
      return;
    }
    startTransition(async () => {
      const result = await saveSettingsAction({
        groupId: settings.group_id,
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

  const setCat = (id: string, patch: Partial<CatDraft>) =>
    setDraft((d) => ({ ...d, cats: { ...d.cats, [id]: { ...d.cats[id]!, ...patch } } }));
  const setChan = (id: string, patch: Partial<ChanDraft>) =>
    setDraft((d) => ({ ...d, chans: { ...d.chans, [id]: { ...d.chans[id]!, ...patch } } }));

  return (
    <div className="flex flex-col gap-4 desk:min-h-0 desk:flex-[1_1_0px]">
      <div className="grid gap-4 desk:min-h-0 desk:flex-[1_1_0px] desk:grid-cols-[3fr_2fr] desk:grid-rows-[minmax(0,1fr)_minmax(0,1.5fr)_minmax(0,1fr)]">
        <Tile
          title="Políticas por rubro de menú"
          aside={
            <span className="flex items-center gap-1 text-xs text-ink-muted">
              food cost sobre precio neto · contribución en pesos · «desde» (≥ ≤): amarillo
              <InfoTip label="«Atención desde»" className="-my-2 desk:size-8">
                Debajo de cada límite va el valor desde el que el plato sale en amarillo, «cerca del
                límite». Pasar el límite es siempre rojo. Vacío: no hay amarillo para ese límite.
              </InfoTip>
            </span>
          }
          scroll
          className="desk:row-span-3"
        >
          {draft.eng && saved.eng ? (
            <section
              aria-labelledby="config-metodologia"
              className="mb-3 flex flex-col gap-2 border-b border-line pb-3 text-sm"
            >
              <div className="flex items-center gap-1">
                <h3 id="config-metodologia" className="font-medium text-ink">
                  Metodología de la matriz
                </h3>
                <InfoTip label="Metodología de la matriz" className="desk:size-8">
                  Con qué reglas se arma la matriz de cada rubro. Un plato es popular si vende al
                  menos ese porcentaje de lo que le tocaría si todos vendieran igual. Queda afuera
                  si estuvo en la carta menos días que el mínimo, y el rubro no arma matriz con
                  menos platos vendidos. La caída de popularidad avisa tras esos meses seguidos; la
                  fuga, cuando en 7 días se cobra menos que ese porcentaje de la lista.
                </InfoTip>
              </div>
              <div className="grid grid-cols-[repeat(auto-fill,minmax(14rem,1fr))] gap-x-4 gap-y-2">
                {ENG_FIELDS.map(([k, , unit, label, spoken]) => {
                  const value = draft.eng![k];
                  const changed = value !== saved.eng![k];
                  const invalid =
                    (unit === "%" ? (parsePct(value) ?? undefined) : parseInt10(value)) ===
                    undefined;
                  return (
                    <label key={k} className="flex items-center justify-between gap-2 text-ink">
                      <span>{label}</span>
                      <span className="inline-flex items-center gap-1">
                        <Input
                          aria-invalid={invalid || undefined}
                          aria-label={`${label} (${spoken})${changed ? ", cambio sin guardar" : ""}`}
                          inputMode={unit === "%" ? "decimal" : "numeric"}
                          autoComplete="off"
                          disabled={!canEdit}
                          value={value}
                          onChange={(e) =>
                            setDraft((d) => ({
                              ...d,
                              eng: d.eng ? { ...d.eng, [k]: e.target.value } : d.eng,
                            }))
                          }
                          className={cn(
                            "w-16 text-right tabular-nums",
                            changed && "border-2 border-dashed border-ink",
                            invalid && "border-2 border-bad-ink",
                          )}
                        />
                        <span aria-hidden="true" className="w-6 text-ink-muted">
                          {unit === "%" ? "%" : k === "periods" ? "" : "u."}
                        </span>
                      </span>
                    </label>
                  );
                })}
              </div>
            </section>
          ) : null}
          <table className="w-full border-collapse text-sm">
            <caption className="sr-only">Políticas por rubro de menú</caption>
            <thead>
              <tr className="border-b border-line text-ink-muted">
                <th scope="col" className="py-1 text-left font-medium">
                  Rubro
                </th>
                <th scope="col" className="py-1 pl-3 text-right font-medium">
                  Food cost objetivo
                </th>
                <th scope="col" className="py-1 pl-3 text-right font-medium">
                  Food cost máximo
                </th>
                <th scope="col" className="py-1 pl-3 text-right font-medium">
                  Contribución mínima
                </th>
                <th scope="col" className="py-1 pl-3 text-right font-medium">
                  Suba máxima del costo
                </th>
                <th scope="col" className="py-1 pl-3 text-right font-medium">
                  Diferencia máxima entre canales
                </th>
              </tr>
            </thead>
            <tbody>
              {settings.categories.map((c) => {
                const d = draft.cats[c.id]!;
                const s0 = saved.cats[c.id]!;
                const t = parsePct(d.target);
                const mx = parsePct(d.max);
                const clash = typeof t === "number" && typeof mx === "number" && mx < t;
                const bandBad = BANDS.filter(([lim, warn, dir]) => bandClash(d[lim], d[warn], dir));
                return (
                  <tr key={c.id} className="border-b border-line last:border-0">
                    <th scope="row" className="py-1 text-left font-normal">
                      {c.name}
                      {clash ? (
                        <span className="block text-xs text-bad-ink">
                          El máximo es menor que el objetivo
                        </span>
                      ) : null}
                      {bandBad.map(([, key, dir, what]) => (
                        <span
                          key={what}
                          id={`banda-${c.id}-${key}`}
                          className="block text-xs text-bad-ink"
                        >
                          {what.charAt(0).toUpperCase() + what.slice(1)}: «desde» tiene que ser{" "}
                          {dir === "max" ? "menor que el máximo" : "mayor que la mínima"}
                        </span>
                      ))}
                    </th>
                    {(
                      [
                        ["target", "%", `Food cost objetivo de ${c.name}`],
                        ["max", "%", `Food cost máximo de ${c.name}`],
                        ["minMargin", "$", `Contribución mínima de ${c.name}`],
                        ["drift", "%", `Suba máxima del costo de ${c.name}`],
                        ["spread", "%", `Diferencia máxima entre canales de ${c.name}`],
                      ] as const
                    ).map(([k, unit, label]) => {
                      const band = BANDS.find(([lim]) => lim === k);
                      return (
                        <td key={k} className="py-1 pl-3 text-right align-top">
                          <Cell
                            label={label}
                            unit={unit}
                            value={d[k]}
                            changed={d[k] !== s0[k]}
                            disabled={!canEdit}
                            onChange={(v) => setCat(c.id, { [k]: v })}
                          />
                          {band ? (
                            <span className="mt-1 flex items-center justify-end gap-1 text-ink-muted">
                              {/* Debajo de 1700 px la palabra no entra al costado (5 columnas): va el signo. */}
                              <span aria-hidden="true" className="text-xs wide:hidden">
                                {band[2] === "max" ? "≥" : "≤"}
                              </span>
                              <span aria-hidden="true" className="hidden text-xs wide:inline">
                                desde
                              </span>
                              <Cell
                                label={`Atención desde (${band[3]}) de ${c.name}`}
                                unit={unit}
                                value={d[band[1]]}
                                changed={d[band[1]] !== s0[band[1]]}
                                disabled={!canEdit}
                                optional
                                clash={bandClash(d[band[0]], d[band[1]], band[2])}
                                describedBy={`banda-${c.id}-${band[1]}`}
                                onChange={(v) => setCat(c.id, { [band[1]]: v })}
                              />
                            </span>
                          ) : null}
                        </td>
                      );
                    })}
                  </tr>
                );
              })}
            </tbody>
          </table>
          <div className="mt-3 flex flex-wrap items-center gap-3 text-sm">
            <span id="config-redondeo" className="font-medium text-ink">
              Redondeo del precio
            </span>
            <div role="group" aria-labelledby="config-redondeo" className="flex gap-1.5">
              {(
                [
                  ["00", "A $ 100 («00»)"],
                  ["50", "A $ 50 («50»)"],
                ] as const
              ).map(([v, label]) => (
                <button
                  key={v}
                  type="button"
                  disabled={!canEdit}
                  aria-pressed={draft.rounding === v}
                  onClick={() => setDraft((d) => ({ ...d, rounding: d.rounding === v ? "" : v }))}
                  className={cn(
                    "inline-flex min-h-touch items-center rounded-sm border px-3 text-sm desk:min-h-control-sm",
                    "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary disabled:opacity-60",
                    draft.rounding === v
                      ? "border-primary bg-nav-active font-medium text-nav-active-ink"
                      : "border-line bg-surface text-ink hover:bg-line/50",
                    draft.rounding !== saved.rounding && "border-dashed border-ink",
                  )}
                >
                  {label}
                </button>
              ))}
            </div>
            <span className="text-ink-muted">
              {settings.group_policy?.grace_days
                ? `Gracia de un plato nuevo: ${settings.group_policy.grace_days} días`
                : "Gracia de un plato nuevo: sin cargar"}
            </span>
          </div>
        </Tile>

        <Tile title="Platos emblema de cada marca" scroll>
          <p className="mb-2 text-xs text-ink-muted">
            Nunca se sugiere su baja, aunque vendan poco.
          </p>
          <ul className="flex flex-col gap-2">
            {settings.brands.map((b) => {
              const chosen = b.items.filter((i) => draft.flagships[i.id]);
              const rest = b.items.filter((i) => !draft.flagships[i.id]);
              return (
                <li key={b.id} className="flex flex-col gap-1 text-sm">
                  <span className="font-medium text-ink">{b.name}</span>
                  <span className="flex flex-wrap items-center gap-1.5">
                    {chosen.length === 0 ? (
                      <span className="text-ink-muted">Sin platos emblema.</span>
                    ) : null}
                    {chosen.map((i) => (
                      <span
                        key={i.id}
                        className={cn(
                          "inline-flex items-center gap-1 rounded-sm bg-info px-2 text-info-ink",
                          !saved.flagships[i.id] && "border border-dashed border-ink",
                        )}
                      >
                        {i.name}
                        {b.can_edit ? (
                          <button
                            type="button"
                            className="inline-flex min-h-touch min-w-8 items-center justify-center desk:min-h-8"
                            aria-label={`Quitar ${i.name} de los emblemas`}
                            onClick={() =>
                              setDraft((d) => ({
                                ...d,
                                flagships: { ...d.flagships, [i.id]: false },
                              }))
                            }
                          >
                            ✕
                          </button>
                        ) : null}
                      </span>
                    ))}
                    {b.can_edit && rest.length > 0 ? (
                      <Select
                        aria-label={`Agregar un plato emblema de ${b.name}`}
                        value=""
                        className="h-8 w-auto"
                        onChange={(e) =>
                          e.target.value &&
                          setDraft((d) => ({
                            ...d,
                            flagships: { ...d.flagships, [e.target.value]: true },
                          }))
                        }
                      >
                        <option value="">+ Agregar</option>
                        {rest.map((i) => (
                          <option key={i.id} value={i.id}>
                            {i.name}
                          </option>
                        ))}
                      </Select>
                    ) : null}
                  </span>
                </li>
              );
            })}
          </ul>
        </Tile>

        <Tile
          title="Canales y costos de venta del local"
          aside={
            placeName ? <span className="text-xs text-ink-muted">{placeName}</span> : undefined
          }
          scroll
        >
          {restaurantId === null || settings.channels === null ? (
            (pickPlace ?? (
              <p className="text-sm text-ink-muted">Elegí el local arriba para ver sus canales.</p>
            ))
          ) : (
            <div className="flex flex-col gap-2">
              <table className="w-full border-collapse text-sm">
                <caption className="sr-only">Canales del local</caption>
                <thead>
                  <tr className="border-b border-line text-ink-muted">
                    <th scope="col" className="py-1 text-left font-medium">
                      Canal
                    </th>
                    <th scope="col" className="py-1 text-left font-medium">
                      Lo usa
                    </th>
                    <th scope="col" className="py-1 text-right font-medium">
                      Comisión
                    </th>
                    <th scope="col" className="py-1 text-right font-medium">
                      Packaging
                    </th>
                  </tr>
                </thead>
                <tbody>
                  {settings.channels.map((c) => {
                    const d = draft.chans[c.id]!;
                    const s0 = saved.chans[c.id]!;
                    return (
                      <tr key={c.id} className="border-b border-line last:border-0">
                        <th scope="row" className="py-1 text-left font-normal">
                          {c.name}
                        </th>
                        <td className="py-1">
                          <button
                            type="button"
                            disabled={!canEditLocal || c.is_base}
                            aria-pressed={d.inUse}
                            aria-label={`${c.name}: ${d.inUse ? "lo usa" : "no lo usa"}${d.inUse !== s0.inUse ? " (cambio sin guardar)" : ""}`}
                            onClick={() => setChan(c.id, { inUse: !d.inUse })}
                            className={cn(
                              "inline-flex min-h-touch min-w-11 items-center justify-center rounded-sm text-sm font-medium desk:min-h-8",
                              "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary disabled:opacity-60",
                              d.inUse ? "bg-ok text-ok-ink" : "bg-bad text-bad-ink",
                              d.inUse !== s0.inUse && "border-2 border-dashed border-ink",
                            )}
                          >
                            {d.inUse ? "✓" : "✕"}
                          </button>
                        </td>
                        <td className="py-1 text-right">
                          {c.is_base ? (
                            "—"
                          ) : (
                            <Cell
                              label={`Comisión de ${c.name}`}
                              unit="%"
                              value={d.fee}
                              changed={d.fee !== s0.fee}
                              disabled={!canEditLocal || !d.inUse}
                              onChange={(v) => setChan(c.id, { fee: v })}
                            />
                          )}
                        </td>
                        <td className="py-1 text-right">
                          {c.is_base ? (
                            "—"
                          ) : (
                            <Cell
                              label={`Packaging de ${c.name}`}
                              unit="$"
                              value={d.packaging}
                              changed={d.packaging !== s0.packaging}
                              disabled={!canEditLocal || !d.inUse}
                              onChange={(v) => setChan(c.id, { packaging: v })}
                            />
                          )}
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
              <div className="flex flex-wrap items-center gap-3 text-sm">
                <span className="flex items-center gap-1.5">
                  IIBB
                  <Cell
                    label="IIBB del local"
                    unit="%"
                    value={draft.iibb}
                    changed={draft.iibb !== saved.iibb}
                    disabled={!canEditLocal}
                    onChange={(v) => setDraft((d) => ({ ...d, iibb: v }))}
                  />
                </span>
                <span className="flex items-center gap-1.5">
                  Medio de pago
                  <Cell
                    label="Comisión del medio de pago del local"
                    unit="%"
                    value={draft.payment}
                    changed={draft.payment !== saved.payment}
                    disabled={!canEditLocal}
                    onChange={(v) => setDraft((d) => ({ ...d, payment: v }))}
                  />
                </span>
              </div>
              <p className="text-xs text-ink-muted">
                El IIBB y el medio de pago valen para todos los canales del local.
              </p>
            </div>
          )}
        </Tile>
        {periods}
      </div>

      {canEdit || canEditLocal ? (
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
            <label htmlFor="config-motivo" className="text-sm font-medium text-ink">
              Motivo<span className="sr-only"> de los cambios</span>
            </label>
            <span aria-hidden="true" className="-ml-1 text-sm font-medium text-ink">
              *
            </span>
            <Input
              id="config-motivo"
              placeholder="Por qué cambia la regla"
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

// Una casilla de la planilla: vacía va en amarillo (la completa Soy); cambiada, con borde punteado.
function Cell({
  label,
  unit,
  value,
  changed,
  disabled,
  optional = false,
  clash = false,
  describedBy,
  onChange,
}: {
  label: string;
  unit: "%" | "$";
  value: string;
  changed: boolean;
  disabled: boolean;
  // Opcional (el «Atención desde»): vacío es válido, sin banda; no va en amarillo como lo que falta completar.
  optional?: boolean;
  // Un «Atención desde» del lado equivocado de su límite: se marca la casilla y se enlaza el mensaje.
  clash?: boolean;
  describedBy?: string;
  onChange: (v: string) => void;
}) {
  const invalid = (unit === "%" ? parsePct(value) : parseMoney(value)) === undefined;
  return (
    <span className="inline-flex items-center gap-1">
      {unit === "$" ? (
        <span aria-hidden="true" className="text-ink-muted">
          $
        </span>
      ) : null}
      <Input
        aria-label={`${label}${value.trim() === "" ? " (sin cargar)" : ""}${changed ? " (cambio sin guardar)" : ""}`}
        aria-invalid={invalid || clash || undefined}
        aria-describedby={clash ? describedBy : undefined}
        inputMode="decimal"
        autoComplete="off"
        disabled={disabled}
        value={value}
        placeholder={unit === "%" ? "__" : "____"}
        onChange={(e) => onChange(e.target.value)}
        className={cn(
          unit === "%" ? "w-16 text-right tabular-nums" : "w-20 text-right tabular-nums",
          value.trim() === "" &&
            !optional &&
            "border-dashed border-warn-ink bg-warn placeholder:text-warn-ink",
          value.trim() === "" && optional && "border-dashed",
          changed && "border-2 border-dashed border-ink",
          (invalid || clash) && "border-2 border-bad-ink",
        )}
      />
      {invalid ? <span className="text-xs text-bad-ink">No es válido</span> : null}
      {unit === "%" ? (
        <span aria-hidden="true" className="text-ink-muted">
          %
        </span>
      ) : null}
    </span>
  );
}
