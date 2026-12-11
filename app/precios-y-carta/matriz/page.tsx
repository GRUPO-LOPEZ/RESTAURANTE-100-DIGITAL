import Link from "next/link";
import { Suspense } from "react";
import { Layers } from "lucide-react";

import { AppShell, Loading } from "@/components/app-shell";
import { MatrixChart } from "@/components/menu/matrix-chart";
import { MenuTabs } from "@/components/menu/menu-tabs";
import { OptionFilter } from "@/components/menu/option-filter";
import { PickPlace } from "@/components/menu/pick-place";
import { Badge } from "@/components/ui/badge";
import { InfoTip } from "@/components/ui/info-tip";
import { Notice } from "@/components/ui/notice";
import { EmptyState } from "@/components/ui/states";
import { Tile } from "@/components/ui/tile";
import { requireMenu } from "@/lib/auth/session";
import { first } from "@/lib/data";
import {
  CATEGORY_STATUS,
  COST_SOURCE,
  PAVESIC,
  QUADRANTS,
  STATUS_REASON,
  byQuadrant,
  complexityNote,
  matrixPoints,
  monthName,
  monthTitle,
  movement,
  omnesNotes,
  quadrantLabel,
} from "@/lib/matrix";
import {
  getBrandsOf,
  getMatrix,
  getMatrixCompare,
  type MatrixCompare,
  type MatrixData,
  type MatrixItem,
} from "@/lib/matrix-data";
import { money, percent } from "@/lib/menu";
import { menuPlaceOf } from "@/lib/menu-place";
import { cn } from "@/lib/utils";

// Precios y Carta, pestaña Matriz (Prompt 6, ADR-0080): ¿qué platos de un rubro convienen y cuáles no? La matriz de
// Kasavana y Smith del local de arriba, por rubro, canal y mes, leída de la corrida guardada (menu.matrix): la pantalla
// no calcula nada. Panel sin scroll (ADR-0046): rubros a la izquierda, el gráfico y tres tarjetas a la derecha. Con
// «Todos mis locales», la comparación del mismo plato entre locales de cada marca (nunca una matriz mezclada). En el
// celular, de consulta: los platos por cuadrante, sin gráfico. La ve quien ve ventas y márgenes en el local.
const PATH = "/precios-y-carta/matriz";
type Params = PageProps<"/precios-y-carta/matriz">["searchParams"];
type Raw = Awaited<Params>;

const ROW = "flex min-h-touch items-center justify-between gap-3 text-sm desk:min-h-7";
const units = new Intl.NumberFormat("es-AR");
// «30/11» y «05/12 09:30», en hora argentina.
const shortDate = (d: string) => `${d.slice(8, 10)}/${d.slice(5, 7)}`;
const dateTime = (iso: string) =>
  new Date(iso).toLocaleString("es-AR", {
    day: "2-digit",
    month: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
    timeZone: "America/Argentina/Buenos_Aires",
  });

export default function MatrizPage({ searchParams }: PageProps<"/precios-y-carta/matriz">) {
  return (
    <AppShell
      title="Matriz"
      heading={
        <Suspense fallback="Matriz de la carta">
          <Heading searchParams={searchParams} />
        </Suspense>
      }
      fill
      meta={
        <span className="text-sm text-ink-muted">
          <Suspense fallback="Ventas de TapTapChef">
            <Meta searchParams={searchParams} />
          </Suspense>
        </span>
      }
    >
      <Suspense fallback={null}>
        <MatrixTabs searchParams={searchParams} />
      </Suspense>
      <Suspense fallback={<Loading kind="list" />}>
        <Matrix searchParams={searchParams} />
      </Suspense>
    </AppShell>
  );
}

async function load(raw: Raw): Promise<MatrixData | null> {
  const { place } = await menuPlaceOf(first(raw.local));
  if (!place) return null;
  return getMatrix(
    place.id,
    first(raw.mes) ?? null,
    first(raw.canal) ?? null,
    first(raw.rubro) ?? null,
  );
}

async function Heading({ searchParams }: { searchParams: Params }) {
  const data = await load(await searchParams);
  const category = data?.categories.find((c) => c.id === data.category_id);
  return category
    ? `¿Qué platos de ${category.name} convienen y cuáles no?`
    : "¿Qué platos convienen y cuáles no?";
}

// El mes, el canal y cuántos platos se vendieron.
async function Meta({ searchParams }: { searchParams: Params }) {
  const data = await load(await searchParams);
  if (!data) return "Ventas de TapTapChef";
  const channel = data.channels.find((c) => c.id === data.channel_id);
  const sold = data.categories.find((c) => c.id === data.category_id)?.units ?? null;
  return [
    `${monthTitle(data.month)}${data.month === data.current_month ? " (en curso)" : ""}`,
    channel?.name,
    sold === null ? null : `${units.format(sold)} platos vendidos`,
    data.run
      ? `ventas hasta el ${shortDate(data.run.period_to)} · calculada el ${dateTime(data.run.computed_at)}`
      : null,
  ]
    .filter(Boolean)
    .join(" · ");
}

async function MatrixTabs({ searchParams }: { searchParams: Params }) {
  const raw = await searchParams;
  return <MenuTabs current="matriz" local={first(raw.local)} />;
}

async function Matrix({ searchParams }: { searchParams: Params }) {
  await requireMenu("menuMargins");
  const raw = await searchParams;
  const { places, place, blockedActive } = await menuPlaceOf(first(raw.local));
  if (!place) {
    if (places.length === 0)
      return (
        <EmptyState title="No ves la carta de ningún local">Pedile acceso a Dirección.</EmptyState>
      );
    return (
      <div className="flex flex-col gap-3 desk:min-h-0 desk:flex-[1_1_0px]">
        {blockedActive ? (
          <Notice status="info">{`No ves la carta de ${blockedActive}: elegí otro local.`}</Notice>
        ) : null}
        <PickPlace places={places} path={PATH} question="¿De qué local querés ver la matriz?" />
        <Suspense fallback={<Loading />}>
          <Compare placeIds={places.map((p) => p.id)} month={first(raw.mes) ?? null} />
        </Suspense>
      </div>
    );
  }

  const data = await load(raw);
  if (!data)
    return (
      <EmptyState title="No ves la matriz de este local">
        Hace falta ver las ventas, los márgenes y los costos del local. Pedile acceso a Dirección.
      </EmptyState>
    );

  const href = (change: { mes?: string; canal?: string; rubro?: string }) => {
    const q = new URLSearchParams({ local: place.id });
    const mes = change.mes ?? data.month;
    const canal = change.canal ?? data.channel_id;
    const rubro = change.rubro ?? data.category_id;
    if (mes) q.set("mes", mes);
    if (canal) q.set("canal", canal);
    if (rubro) q.set("rubro", rubro);
    return `${PATH}?${q.toString()}`;
  };
  const keep = (without: "mes" | "canal"): Record<string, string> => {
    const k: Record<string, string> = { local: place.id };
    if (without !== "mes") k.mes = data.month;
    if (without !== "canal" && data.channel_id) k.canal = data.channel_id;
    if (data.category_id) k.rubro = data.category_id;
    return k;
  };
  const channels = data.channels.filter((c) => c.units > 0 || c.id === data.channel_id);

  return (
    <div className="flex flex-col gap-3 desk:min-h-0 desk:flex-[1_1_0px]">
      <div className="flex flex-wrap items-center gap-x-6 gap-y-2">
        {channels.length > 1 ? (
          <OptionFilter
            path={PATH}
            name="canal"
            label="Canal"
            keep={keep("canal")}
            options={channels.map((c) => ({
              value: c.id,
              label: c.name,
              href: href({ canal: c.id }),
              current: c.id === data.channel_id,
            }))}
          />
        ) : null}
        <OptionFilter
          path={PATH}
          name="mes"
          label="Mes"
          keep={keep("mes")}
          options={data.months.map((m) => ({
            value: m.month,
            label: `${monthTitle(m.month)}${m.is_closed ? "" : " (en curso)"}`,
            href: href({ mes: m.month }),
            current: m.month === data.month,
          }))}
        />
      </div>

      {data.run === null ? (
        <EmptyState title={`Todavía no hay matriz de ${monthName(data.month)}`}>
          Se arma cada mañana con las ventas de TapTapChef hasta el día anterior.
        </EmptyState>
      ) : (
        <div className="flex flex-col gap-4 desk:min-h-0 desk:flex-[1_1_0px] desk:flex-row">
          <CategoryPanel data={data} hrefFor={(id) => href({ rubro: id })} />
          <Body data={data} />
        </div>
      )}
    </div>
  );
}

// Los rubros a la izquierda (criterio 7 de Soy): nombre, platos vendidos y su estado con palabra. No hay «Todos»: la
// matriz se arma por rubro (nunca se comparan platos de rubros distintos).
function CategoryPanel({ data, hrefFor }: { data: MatrixData; hrefFor: (id: string) => string }) {
  return (
    <nav
      aria-label="Rubros"
      className="relative hidden w-group-panel shrink-0 flex-col gap-1 rounded-md border border-line bg-surface p-2 desk:flex desk:min-h-0 desk:overflow-y-auto"
    >
      <h2 className="px-2 py-1 text-sm font-medium text-ink-muted">Rubros</h2>
      <ul className="flex flex-col gap-0.5">
        {data.categories.map((c) => {
          const current = c.id === data.category_id;
          const st = CATEGORY_STATUS[c.status];
          return (
            <li key={c.id}>
              <Link
                href={hrefFor(c.id)}
                aria-current={current ? "true" : undefined}
                className={cn(
                  "flex min-h-control-sm flex-wrap items-center gap-x-2 gap-y-1 rounded-sm px-2 py-1 text-sm text-ink hover:bg-line/50",
                  current && "bg-nav-active font-medium text-nav-active-ink hover:bg-nav-active",
                )}
              >
                <Layers aria-hidden="true" className="size-4 shrink-0" />
                <span className="min-w-0 flex-1 [overflow-wrap:anywhere]">{c.name}</span>
                <span className="shrink-0 tabular-nums">
                  <span aria-hidden="true">{units.format(c.units)}</span>
                  <span className="sr-only">{` (${units.format(c.units)} vendidos)`}</span>
                </span>
                {c.status === "ok" ? null : (
                  <Badge status={st.status} className="ml-6 text-xs">
                    {st.label}
                  </Badge>
                )}
              </Link>
            </li>
          );
        })}
      </ul>
    </nav>
  );
}

// En el celular, los rubros como enlaces arriba (el panel no va).
function CategoryChips({ data, hrefFor }: { data: MatrixData; hrefFor: (id: string) => string }) {
  return (
    <nav aria-label="Rubros del celular" className="flex flex-wrap gap-1.5 desk:hidden">
      {data.categories.map((c) => (
        <Link
          key={c.id}
          href={hrefFor(c.id)}
          aria-current={c.id === data.category_id ? "true" : undefined}
          className={cn(
            "inline-flex min-h-touch items-center rounded-sm border px-3 text-sm",
            c.id === data.category_id
              ? "border-primary bg-nav-active font-medium text-nav-active-ink"
              : "border-line bg-surface text-ink",
          )}
        >
          {c.name}
        </Link>
      ))}
    </nav>
  );
}

function Body({ data }: { data: MatrixData }) {
  const cuts = data.cuts;
  const category = data.categories.find((c) => c.id === data.category_id);
  if (!cuts || !category)
    return (
      <div className="flex min-w-0 flex-col gap-4 desk:min-h-0 desk:flex-[1_1_0px]">
        <EmptyState title="Este canal no vendió platos con rubro en el mes">
          Elegí otro canal o mes.
        </EmptyState>
      </div>
    );

  const points = matrixPoints(data.items);
  const classified = cuts.status === "ok" && points.length > 0;

  return (
    <div className="flex min-w-0 flex-col gap-4 desk:min-h-0 desk:flex-[1_1_0px]">
      <CategoryChips
        data={data}
        hrefFor={(id) => {
          const q = new URLSearchParams({ local: data.restaurant.id, mes: data.month, rubro: id });
          if (data.channel_id) q.set("canal", data.channel_id);
          return `${PATH}?${q.toString()}`;
        }}
      />
      <div className="grid gap-4 desk:min-h-0 desk:flex-[1_1_0px] desk:grid-cols-[minmax(0,1.6fr)_minmax(0,1fr)] desk:grid-rows-[minmax(0,1fr)]">
        <Tile
          title={`Matriz de ${category.name}`}
          titleExtra={
            <InfoTip label="Cómo leer la matriz">
              Cada plato es un punto. A la derecha de la línea vertical, los que se venden más de lo
              esperado; arriba de la horizontal, los que dejan más plata por plato que el promedio
              del rubro.
            </InfoTip>
          }
          aside={
            <Badge status={CATEGORY_STATUS[cuts.status].status}>
              {CATEGORY_STATUS[cuts.status].label}
            </Badge>
          }
          className="desk:min-h-0"
        >
          {classified && cuts.popularity_cut !== null && cuts.margin_cut !== null ? (
            <>
              <div className="hidden min-h-0 flex-1 flex-col desk:flex">
                <MatrixChart
                  points={points}
                  popularityCut={Math.round(cuts.popularity_cut * 1000) / 10}
                  marginCut={cuts.margin_cut}
                />
              </div>
              <PhoneList items={data.items} />
            </>
          ) : (
            <p className="text-sm text-ink">
              {cuts.status === "blocked" ? (
                <>
                  {`${category.name} tiene productos de TapTapChef sin mapear: hasta mapearlos, la matriz daría mal. `}
                  <Link
                    href={`/precios-y-carta/platos?local=${data.restaurant.id}&estado=sin-mapear`}
                    className="inline-flex min-h-touch items-center text-primary underline-offset-4 hover:underline desk:min-h-8"
                  >
                    Mapearlos en Platos
                  </Link>
                </>
              ) : cuts.status === "insufficient" ? (
                `${category.name} vendió ${units.format(cuts.units ?? 0)} platos en ${monthName(data.month)}: con menos de ${units.format(data.run?.settings.min_category_units ?? 30)} no alcanza para comparar.`
              ) : (
                "Ningún plato del rubro llegó a clasificarse. Mirá por qué en «Cómo se calculó»."
              )}
            </p>
          )}
        </Tile>
        <div className="grid gap-4 desk:min-h-0 desk:grid-rows-[minmax(0,1fr)_minmax(0,1.3fr)_minmax(0,1fr)]">
          <HowTile data={data} />
          <ActionsTile items={data.items} />
          <OtherReadings data={data} />
        </div>
      </div>
    </div>
  );
}

// En el celular, los platos por cuadrante en tarjetas, sin gráfico.
function PhoneList({ items }: { items: MatrixItem[] }) {
  return (
    <div className="flex flex-col gap-3 desk:hidden">
      {byQuadrant(items).map((g) =>
        g.items.length === 0 ? null : (
          <section key={g.quadrant} aria-label={QUADRANTS[g.quadrant].plural}>
            <h3 className="text-sm font-medium text-ink">{QUADRANTS[g.quadrant].plural}</h3>
            <ul className="flex flex-col divide-y divide-line">
              {g.items.map((i) => (
                <li key={i.menu_item_id} className={ROW}>
                  <span className="min-w-0 [overflow-wrap:anywhere]">{i.name}</span>
                  <span className="shrink-0 tabular-nums">{`deja ${money(i.cm_unit)} por plato`}</span>
                </li>
              ))}
            </ul>
          </section>
        ),
      )}
    </div>
  );
}

// Los cortes y quién quedó afuera, con su motivo.
function HowTile({ data }: { data: MatrixData }) {
  const cuts = data.cuts;
  const run = data.run;
  const out = data.items.filter((i) => i.status !== "classified");
  return (
    <Tile
      title="Cómo se calculó"
      titleExtra={
        <InfoTip label="El método">
          Kasavana y Smith: un plato es popular si vende al menos el{" "}
          {percent(run?.settings.popularity_factor ?? 0.7)} de lo que le tocaría si todos vendieran
          igual. La contribución se compara con el promedio ponderado del rubro. Quedan afuera los
          platos en gracia, los que estuvieron en la carta menos del{" "}
          {percent(run?.settings.min_availability_rate ?? 0.8)} de los días y los que no tienen
          costo confiable.
        </InfoTip>
      }
      aside={run ? `Versión ${run.version}` : undefined}
      scroll
    >
      <dl className="grid grid-cols-[auto_1fr] gap-x-3 gap-y-1 text-sm">
        <dt className="text-ink-muted">Corte de popularidad</dt>
        <dd className="text-right text-ink tabular-nums">{percent(cuts?.popularity_cut)}</dd>
        <dt className="text-ink-muted">Corte de contribución</dt>
        <dd className="text-right text-ink tabular-nums">{money(cuts?.margin_cut)}</dd>
        <dt className="text-ink-muted">Platos comparados</dt>
        <dd className="text-right text-ink tabular-nums">{cuts?.n ?? "—"}</dd>
      </dl>
      {run ? (
        <p className="text-xs text-ink-muted">
          Con el {COST_SOURCE[run.cost_source]}.
          {run.is_closed ? "" : " El mes está en curso: puede cambiar."}
        </p>
      ) : null}
      {/* Quién quedó afuera, agrupado por motivo. */}
      {(Object.keys(STATUS_REASON) as (keyof typeof STATUS_REASON)[]).map((why) => {
        const names = out.filter((i) => i.status === why).map((i) => i.name);
        return names.length === 0 ? null : (
          <p key={why} className="text-sm text-ink">
            <span className="font-medium">{`${STATUS_REASON[why]}: `}</span>
            {names.join(", ")}
          </p>
        );
      })}
    </Tile>
  );
}

// La acción sugerida por plato, con su movimiento contra el mes anterior. Lo que no entra se desplaza adentro.
function ActionsTile({ items }: { items: MatrixItem[] }) {
  const rows = items
    .filter((i) => i.quadrant !== null && i.action !== null)
    .sort((a, b) => (b.opportunity_amount ?? 0) - (a.opportunity_amount ?? 0));
  return (
    <Tile title="Qué hacer" aside={rows.length > 0 ? `${rows.length} platos` : undefined} scroll>
      {rows.length === 0 ? (
        <p className="text-sm text-ink-muted">Sin platos clasificados en este rubro.</p>
      ) : (
        <ul className="flex flex-col divide-y divide-line" aria-label="Acción por plato">
          {rows.map((i) => {
            const q = i.quadrant!;
            const moved = movement(i.previous_quadrant, q);
            return (
              <li key={i.menu_item_id} className="flex flex-col gap-0.5 py-1.5 text-sm">
                <span className="flex flex-wrap items-center gap-2">
                  <span className="font-medium [overflow-wrap:anywhere] text-ink">{i.name}</span>
                  <Badge status={QUADRANTS[q].status} className="text-xs">
                    {quadrantLabel(q, i.strategic_dog)}
                  </Badge>
                </span>
                <span className="text-ink">{i.action}</span>
                {moved ? <span className="text-xs text-ink-muted">{`Antes: ${moved}`}</span> : null}
              </li>
            );
          })}
        </ul>
      )}
    </Tile>
  );
}

// Pavesic, Omnes y complejidad, en una línea cada una: el nombre del negocio a la vista y el del método en el tooltip.
function OtherReadings({ data }: { data: MatrixData }) {
  const problem = data.items.filter((i) => i.pavesic === "problem").map((i) => i.name);
  const prime = data.items.filter((i) => i.pavesic === "prime").map((i) => i.name);
  const omnes = data.omnes ? omnesNotes(data.omnes) : null;
  const complexity = data.complexity ? complexityNote(data.complexity.active_items) : null;
  const times = (v: number) => v.toLocaleString("es-AR", { maximumFractionDigits: 1 });
  return (
    <Tile
      title="Otras lecturas"
      titleExtra={
        <InfoTip label="Otras lecturas">
          Costo contra margen es el método de Pavesic: cruza lo que deja cada plato con su food
          cost, contra los del rubro. Precios del rubro es el de Omnes: los precios no deberían ir
          de uno a más de 3 veces, y lo que se vende tendría que costar entre el 90 y el 100 % del
          promedio de la carta.
        </InfoTip>
      }
      scroll
    >
      <ul className="flex flex-col gap-1 text-sm text-ink">
        <li>
          <span className="font-medium">Costo contra margen: </span>
          {problem.length > 0
            ? `${PAVESIC.problem} — ${problem.join(", ")}`
            : prime.length > 0
              ? `${PAVESIC.prime} — ${prime.join(", ")}`
              : "sin platos que se destaquen"}
        </li>
        <li>
          <span className="font-medium">Precios del rubro: </span>
          {omnes === null || data.omnes?.amplitude == null
            ? "sin precios para comparar"
            : `el más caro vale ${times(data.omnes.amplitude)} veces el más barato${omnes.amplitudeHigh ? " (más de 3: muy dispersos)" : ""}${omnes.ratio === null ? "" : ` · lo que se vende cuesta el ${Math.round(omnes.ratio * 100)} % del promedio de la carta${omnes.ratioOff ? " (fuera de 90 a 100 %)" : ""}`}`}
        </li>
        <li>
          <span className="font-medium">Cantidad de platos: </span>
          {data.complexity === null
            ? "—"
            : `${data.complexity.active_items} activos${complexity === "many" ? " (más de 9: mucha carta)" : complexity === "few" ? " (menos de 5: poca opción)" : ""} · ${data.complexity.exclusive_items} con un insumo que no usa otro plato`}
        </li>
      </ul>
    </Tile>
  );
}

// Con «Todos mis locales»: el mismo plato en cada local de cada marca, marcando los que caen en cuadrantes distintos.
// Todos los platos, en una tarjeta que se desplaza adentro (la página queda quieta). En el celular, una tarjeta por
// plato (las tablas pasan a tarjetas).
async function Compare({ placeIds, month }: { placeIds: string[]; month: string | null }) {
  const brands = await getBrandsOf(placeIds);
  const compares = (await Promise.all(brands.map((b) => getMatrixCompare(b, month)))).filter(
    (c): c is MatrixCompare => c !== null && c.restaurants.length > 1 && c.items.length > 0,
  );
  if (compares.length === 0) return null;
  const cellText = (cell: MatrixCompare["items"][number]["cells"][string] | undefined) =>
    cell?.quadrant
      ? QUADRANTS[cell.quadrant].label
      : cell
        ? (STATUS_REASON[cell.status as keyof typeof STATUS_REASON] ?? "—")
        : "—";
  return (
    <div className="grid gap-4 desk:min-h-0 desk:flex-[1_1_0px] desk:auto-rows-[minmax(0,1fr)]">
      {compares.map((c) => (
        <Tile
          key={c.brand.id}
          title={`${c.brand.name}: el mismo plato en cada local`}
          aside={`${monthTitle(c.month)} · ${c.items.length} platos`}
          scroll
        >
          <table className="hidden w-full text-sm desk:table">
            <caption className="sr-only">{`Cuadrante de cada plato de ${c.brand.name} por local`}</caption>
            <thead>
              <tr className="border-b border-line text-left text-ink-muted">
                <th scope="col" className="py-1 font-medium">
                  Plato
                </th>
                {c.restaurants.map((r) => (
                  <th key={r.id} scope="col" className="py-1 font-medium">
                    {r.name}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody>
              {c.items.map((i) => (
                <tr key={i.menu_item_id} className="border-b border-line last:border-0">
                  <th scope="row" className="py-1 text-left font-normal text-ink">
                    {i.name}
                    {i.differs ? (
                      <Badge status="warn" className="ml-2 text-xs">
                        Distinto
                      </Badge>
                    ) : null}
                  </th>
                  {c.restaurants.map((r) => (
                    <td key={r.id} className="py-1 text-ink">
                      {cellText(i.cells[r.id])}
                    </td>
                  ))}
                </tr>
              ))}
            </tbody>
          </table>
          <ul
            className="flex flex-col divide-y divide-line desk:hidden"
            aria-label={`Platos de ${c.brand.name}`}
          >
            {c.items.map((i) => (
              <li key={i.menu_item_id} className="flex flex-col gap-1 py-2 text-sm">
                <span className="flex flex-wrap items-center gap-2 font-medium text-ink">
                  {i.name}
                  {i.differs ? <Badge status="warn">Distinto</Badge> : null}
                </span>
                {c.restaurants.map((r) => (
                  <span key={r.id} className="flex justify-between gap-3 text-ink">
                    <span className="text-ink-muted">{r.name}</span>
                    <span>{cellText(i.cells[r.id])}</span>
                  </span>
                ))}
              </li>
            ))}
          </ul>
        </Tile>
      ))}
    </div>
  );
}
