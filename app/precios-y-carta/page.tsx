import Link from "next/link";
import { Suspense } from "react";

import { AppShell, Loading } from "@/components/app-shell";
import { MenuTabs } from "@/components/menu/menu-tabs";
import { PickPlace } from "@/components/menu/pick-place";
import { SalesStrip } from "@/components/menu/sales-strip";
import { Badge } from "@/components/ui/badge";
import { Metric } from "@/components/ui/metric";
import { Notice } from "@/components/ui/notice";
import { ShortList } from "@/components/ui/short-list";
import { EmptyState } from "@/components/ui/states";
import { Tile } from "@/components/ui/tile";
import { requireMenu } from "@/lib/auth/session";
import { first } from "@/lib/data";
import {
  ALERT_TABS,
  SEVERITY,
  alertsLabel,
  inTab,
  money,
  outOfPolicy,
  percent,
  perPlate,
  platesMetrics,
} from "@/lib/menu";
import { canSeeMargins, getAlerts, getHomePanel, getItemMargins } from "@/lib/menu-data";
import { menuPlaceOf } from "@/lib/menu-place";
import { coveragePercent, coverageState, shortWhen } from "@/lib/sales";

// Precios y Carta, Inicio (Prompt 3, ADR-0076): el tablero del módulo, tipo A, sin scroll. Responde las 4 preguntas
// de Soy sobre la carta del local de arriba: cómo está la rentabilidad, qué está fuera de objetivo, dónde están las
// oportunidades y qué decisiones hay pendientes. Lo que necesita ventas lo dice, nunca muestra 0. La quinta tarjeta
// es la cobertura de TapTapChef (decisión de Joaco del 2026-12-04, ADR-0079): qué parte de la venta tiene plato.
const PATH = "/precios-y-carta";
type Params = PageProps<"/precios-y-carta">["searchParams"];

// En el celular, de consulta: los enlaces y las filas, de 44 px (ADR-0045).
const LINK =
  "inline-flex min-h-touch items-center text-sm text-primary underline-offset-4 hover:underline desk:min-h-8";
const ROW = "flex min-h-touch items-center justify-between gap-3 text-sm desk:min-h-7";

export default function InicioCartaPage({ searchParams }: PageProps<"/precios-y-carta">) {
  return (
    <AppShell
      title="Precios y Carta"
      heading={
        <Suspense fallback="Precios y Carta">
          <Heading searchParams={searchParams} />
        </Suspense>
      }
      fill
      meta={
        <span className="text-sm text-ink-muted">
          <Suspense fallback="Costos del Recetario de hoy">
            <Meta searchParams={searchParams} />
          </Suspense>
        </span>
      }
    >
      <Suspense fallback={null}>
        <HomeTabs searchParams={searchParams} />
      </Suspense>
      <Suspense fallback={<Loading kind="panel" />}>
        <Home searchParams={searchParams} />
      </Suspense>
    </AppShell>
  );
}

async function Heading({ searchParams }: { searchParams: Params }) {
  const raw = await searchParams;
  const { place } = await menuPlaceOf(first(raw.local));
  return place
    ? `¿Cómo está la rentabilidad de ${place.name}?`
    : "¿Cómo está la rentabilidad de la carta?";
}

// Hasta dónde llegan los datos: los costos de hoy y las ventas hasta ayer, con la última sincronización.
async function Meta({ searchParams }: { searchParams: Params }) {
  const raw = await searchParams;
  const { place } = await menuPlaceOf(first(raw.local));
  const cov = place ? (await getHomePanel(place.id))?.coverage : null;
  if (!cov?.has_store) return "Costos del Recetario de hoy · sin ventas todavía";
  return cov.last_sync_at
    ? `Costos del Recetario de hoy · ventas hasta ayer · TapTapChef sincronizado ${shortWhen(cov.last_sync_at)}`
    : "Costos del Recetario de hoy · TapTapChef todavía no sincronizó";
}

async function HomeTabs({ searchParams }: { searchParams: Params }) {
  const raw = await searchParams;
  return <MenuTabs current="inicio" local={first(raw.local)} />;
}

async function Home({ searchParams }: { searchParams: Params }) {
  await requireMenu("menu");
  const raw = await searchParams;
  const { places, place, blockedActive } = await menuPlaceOf(first(raw.local));
  if (!place) {
    if (places.length === 0)
      return (
        <EmptyState title="No ves la carta de ningún local">Pedile acceso a Dirección.</EmptyState>
      );
    return (
      <div className="flex flex-col gap-3">
        {blockedActive ? (
          <Notice status="info">{`No ves la carta de ${blockedActive}: elegí otro local.`}</Notice>
        ) : null}
        <PickPlace places={places} path={PATH} question="¿De qué local querés ver la carta?" />
        <Suspense fallback={<Loading />}>
          <Compare places={places} />
        </Suspense>
      </div>
    );
  }

  const [rows, margins, panel] = await Promise.all([
    getItemMargins(place.id),
    canSeeMargins(place.id),
    getHomePanel(place.id),
  ]);
  const alerts = margins ? await getAlerts(place.id) : [];
  const open = alerts.filter((a) => inTab(a.status, ALERT_TABS[0]));
  const m = platesMetrics(rows, margins);
  const local = `?local=${place.id}`;
  const notice = panel?.invoice_notice;
  const cov = panel?.coverage ?? null;
  const covState = coverageState(cov?.rate ?? null);

  return (
    <div className="flex flex-col gap-4 desk:min-h-0 desk:flex-[1_1_0px]">
      {notice && notice.item_ids.length > 0 ? (
        <Notice status="warn">
          <span className="font-medium">Requiere atención: </span>
          {notice.title}.{" "}
          <Link
            href={`/precios-y-carta/platos${local}&factura=${notice.id}`}
            className="underline underline-offset-4"
          >
            Ver los platos y el precio sugerido
          </Link>
        </Notice>
      ) : null}

      <div className="grid gap-3 sm:grid-cols-2 desk:grid-cols-5 desk:gap-4">
        <Metric
          compact
          label="Food cost teórico de la carta"
          value={m.foodCost === null ? null : percent(m.foodCost)}
          total={margins ? m.foodCostBase : 0}
          emptyLabel={margins ? "Sin platos con costo y precio" : "Sin datos de costo para vos"}
          status={
            m.foodCost === null || m.maxFoodCost === null
              ? "none"
              : m.foodCost > m.maxFoodCost
                ? "warn"
                : "ok"
          }
          statusLabel={
            m.foodCost === null
              ? "Sin datos"
              : m.maxFoodCost === null
                ? m.withPolicy > 0
                  ? "Ver por rubro"
                  : "Sin política"
                : m.foodCost > m.maxFoodCost
                  ? "Atención"
                  : "Al día"
          }
          // Contra qué se mide: el máximo de la política (con rubros de máximos distintos, se ve en cada rubro).
          comparison={
            m.maxFoodCost !== null
              ? `máximo ${percent(m.maxFoodCost)}`
              : m.withPolicy > 0
                ? "un máximo por rubro"
                : undefined
          }
        />
        <Metric
          compact
          label="Platos fuera de política"
          value={margins ? m.outOfPolicy : null}
          total={margins ? m.withPolicy : 0}
          emptyLabel={
            margins ? "Sin política: cargala en Configuración" : "Sin datos de costo para vos"
          }
          status={m.outOfPolicy > 0 ? "bad" : "ok"}
          statusLabel={m.outOfPolicy > 0 ? "Crítico" : "Al día"}
          comparison={`de ${m.withPolicy} con política`}
          action={
            m.outOfPolicy > 0 ? (
              <Link className={LINK} href={`/precios-y-carta/platos${local}&estado=fuera`}>
                Ver cuáles
              </Link>
            ) : undefined
          }
        />
        <Metric
          compact
          label="Alarmas abiertas"
          value={margins ? open.length : null}
          total={margins ? rows.length : 0}
          emptyLabel={margins ? "Sin platos en la carta" : "Sin datos de costo para vos"}
          status={open.some((a) => a.severity === "red") ? "bad" : open.length > 0 ? "warn" : "ok"}
          statusLabel={
            open.some((a) => a.severity === "red")
              ? "Crítico"
              : open.length > 0
                ? "Atención"
                : "Al día"
          }
          comparison={((n) => (n === 1 ? "1 crítica" : `${n} críticas`))(
            open.filter((a) => a.severity === "red").length,
          )}
          action={
            open.length > 0 ? (
              <Link className={LINK} href={`/precios-y-carta/alarmas${local}`}>
                Ver cuáles
              </Link>
            ) : undefined
          }
        />
        <Metric
          compact
          label="Decisiones pendientes"
          value={panel ? panel.pending.reduce((a, p) => a + p.count, 0) : null}
          missingReason={panel ? undefined : "No pudimos leer las aprobaciones de este local"}
          emptyLabel="Sin aprobaciones para ver"
          status={panel && panel.pending.length > 0 ? "warn" : "ok"}
          statusLabel={panel && panel.pending.length > 0 ? "Atención" : "Al día"}
          comparison="precios esperando aprobación"
        />
        <Metric
          compact
          label="Cobertura de datos"
          value={cov && cov.rate !== null ? coveragePercent(cov.rate) : null}
          total={cov && cov.has_store && cov.rate !== null ? undefined : 0}
          emptyLabel={
            !cov
              ? "No ves las ventas de este local"
              : !cov.has_store
                ? "Sin ID de tienda de TapTapChef"
                : "Sin ventas en los últimos 7 días"
          }
          status={covState.status}
          statusLabel={covState.label}
          comparison={
            cov && cov.unmapped_count > 0
              ? `${cov.unmapped_count === 1 ? "1 producto" : `${cov.unmapped_count} productos`} sin plato en 7 días`
              : "de la venta de 7 días, con plato"
          }
          action={
            cov && cov.unmapped_count > 0 ? (
              <Link className={LINK} href={`/precios-y-carta/platos${local}&estado=sin-mapear`}>
                Ver cuáles
              </Link>
            ) : undefined
          }
        />
      </div>

      {margins && panel?.sales ? <SalesStrip sales={panel.sales} local={local} /> : null}

      {margins ? (
        <div className="grid gap-4 desk:min-h-0 desk:flex-[1_1_0px] desk:grid-cols-2 desk:grid-rows-[minmax(0,1fr)_minmax(0,1fr)]">
          <ByCategory rows={rows} local={local} />
          <Tile
            scroll
            title="¿Qué está fuera de objetivo?"
            aside={open.length > 0 ? `${alertsLabel(open.length)} · por prioridad` : undefined}
            footer={
              open.length > 4
                ? {
                    href: `/precios-y-carta/alarmas${local}`,
                    label: `Ver las ${open.length} alarmas`,
                  }
                : undefined
            }
          >
            <ShortList
              label="Alarmas abiertas, por prioridad"
              items={open}
              limit={4}
              itemKey={(a) => a.id}
              empty={
                <p className="text-sm text-ink-muted">
                  Ninguna alarma abierta: todo dentro de la política.
                </p>
              }
              renderItem={(a) => (
                <Link
                  href={`/precios-y-carta/alarmas${local}&alarma=${a.id}`}
                  className={`${ROW} underline-offset-4 hover:underline`}
                >
                  <span className="flex min-w-0 items-center gap-2">
                    <Badge status={SEVERITY[a.severity].status}>{SEVERITY[a.severity].label}</Badge>
                    <span className="min-w-0 text-ink">
                      {a.kind_label}: {a.item_name}
                      {a.channel_name ? ` (${a.channel_name})` : ""}
                    </span>
                  </span>
                  <span className="shrink-0 text-ink-muted tabular-nums">
                    {perPlate(a.per_unit_amount)}
                  </span>
                </Link>
              )}
            />
          </Tile>
          <Opportunities rows={rows} withSales={panel?.sales?.current != null} local={local} />
          <Tile
            scroll
            title="¿Qué decisiones tengo pendientes?"
            footer={
              panel && panel.pending.length > 0
                ? { href: "/aprobaciones", label: "Revisar en Aprobaciones" }
                : undefined
            }
          >
            <ShortList
              label="Precios esperando aprobación"
              items={panel?.pending ?? []}
              limit={4}
              itemKey={(p) => p.batch_id}
              empty={<p className="text-sm text-ink-muted">Nada pendiente de aprobar.</p>}
              renderItem={(p) => (
                <div className={ROW}>
                  <span className="min-w-0 text-ink">
                    {p.count === 1 ? "1 precio" : `${p.count} precios`}
                    {p.reason ? ` · ${p.reason}` : ""}
                  </span>
                  <span className="shrink-0 text-ink-muted">
                    {new Date(p.created_at).toLocaleDateString("es-AR", {
                      day: "2-digit",
                      month: "2-digit",
                      timeZone: "America/Argentina/Buenos_Aires",
                    })}
                  </span>
                </div>
              )}
            />
          </Tile>
        </div>
      ) : (
        <Notice status="info">
          Los costos, los márgenes y las alarmas los ve quien ve costos. Los precios de la carta
          están en{" "}
          <Link href={`/precios-y-carta/platos${local}`} className="underline underline-offset-4">
            Platos
          </Link>
          .
        </Notice>
      )}
    </div>
  );
}

type Rows = Awaited<ReturnType<typeof getItemMargins>>;

// ¿Cómo está la rentabilidad? El food cost teórico y los platos fuera de política de cada rubro.
function ByCategory({ rows, local }: { rows: Rows; local: string }) {
  const groups = new Map<string, { id: string | null; name: string; rows: Rows }>();
  for (const r of rows) {
    const key = r.category_id ?? "sin-rubro";
    const g = groups.get(key) ?? {
      id: r.category_id,
      name: r.category_name ?? "Sin rubro",
      rows: [],
    };
    g.rows.push(r);
    groups.set(key, g);
  }
  const list = [...groups.values()]
    .map((g) => ({ ...g, m: platesMetrics(g.rows, true), off: g.rows.filter(outOfPolicy).length }))
    .sort((a, b) => b.off - a.off || a.name.localeCompare(b.name, "es"));
  return (
    <Tile scroll title="¿Cómo está la rentabilidad?" aside="food cost teórico por rubro">
      <ShortList
        label="Food cost por rubro de menú"
        items={list}
        limit={5}
        itemKey={(g) => g.id ?? "sin-rubro"}
        empty={<p className="text-sm text-ink-muted">La carta todavía no tiene platos.</p>}
        more={
          <Link className={LINK} href={`/precios-y-carta/platos${local}`}>
            Ver los {list.length} rubros en Platos
          </Link>
        }
        renderItem={(g) => (
          <Link
            href={
              g.id
                ? `/precios-y-carta/platos${local}&rubro=${g.id}`
                : `/precios-y-carta/platos${local}`
            }
            className={`${ROW} underline-offset-4 hover:underline`}
          >
            <span className="min-w-0 text-ink">{g.name}</span>
            <span className="flex shrink-0 items-center gap-3 tabular-nums">
              <span className="text-ink">
                {g.m.foodCost === null ? "Sin datos" : percent(g.m.foodCost)}
              </span>
              {g.off > 0 ? (
                <Badge status="bad">{g.off === 1 ? "1 fuera" : `${g.off} fuera`}</Badge>
              ) : g.m.withPolicy > 0 ? (
                <Badge status="ok">Al día</Badge>
              ) : (
                <Badge status="none">Sin política</Badge>
              )}
            </span>
          </Link>
        )}
      />
    </Tile>
  );
}

// ¿Dónde están las oportunidades? Los platos que más dejan por plato; con ventas, el enlace a la matriz de cada rubro.
function Opportunities({
  rows,
  withSales,
  local,
}: {
  rows: Rows;
  withSales: boolean;
  local: string;
}) {
  const best = rows
    .filter((r) => r.net_margin !== null && r.reliability !== "incomplete")
    .sort((a, b) => (b.net_margin ?? 0) - (a.net_margin ?? 0));
  return (
    <Tile
      scroll
      title="¿Dónde están las oportunidades?"
      aside={withSales ? undefined : "sin ventas todavía"}
      footer={
        withSales
          ? { href: `/precios-y-carta/matriz${local}`, label: "Ver la matriz por rubro" }
          : undefined
      }
    >
      <p className="text-sm text-ink-muted">
        {withSales
          ? "Qué conviene empujar, sacar o reprecificar está en la matriz de cada rubro. Los que más dejan por plato:"
          : "La matriz de popularidad y contribución llega con las ventas de TapTapChef. Por ahora, los que más dejan por plato:"}
      </p>
      <ShortList
        label="Platos que más dejan por plato"
        items={best}
        limit={3}
        itemKey={(r) => r.menu_item_id}
        empty={<p className="text-sm text-ink-muted">Sin platos con contribución calculada.</p>}
        renderItem={(r) => (
          <div className={ROW}>
            <span className="min-w-0 text-ink">{r.display_name}</span>
            <span className="shrink-0 text-ink tabular-nums">{money(r.net_margin)} por plato</span>
          </div>
        )}
      />
    </Tile>
  );
}

// Con «Todos mis locales»: cómo está cada local (hasta 5), con el mismo cálculo que su Inicio.
async function Compare({ places }: { places: { id: string; name: string }[] }) {
  const shown = places.slice(0, 5);
  const data = await Promise.all(
    shown.map(async (p) => {
      const [rows, margins] = await Promise.all([getItemMargins(p.id), canSeeMargins(p.id)]);
      const alerts = margins ? await getAlerts(p.id) : [];
      return {
        ...p,
        margins,
        m: platesMetrics(rows, margins),
        open: alerts.filter((a) => inTab(a.status, ALERT_TABS[0])).length,
      };
    }),
  );
  if (!data.some((d) => d.margins)) return null;
  return (
    <Tile
      title="Cómo está cada local"
      aside={places.length > 5 ? `5 de ${places.length}` : undefined}
    >
      <table className="w-full border-collapse text-sm">
        <caption className="sr-only">Comparación entre locales</caption>
        <thead>
          <tr className="border-b border-line text-ink-muted">
            <th scope="col" className="py-1 text-left font-medium">
              Local
            </th>
            <th scope="col" className="py-1 text-right font-medium">
              Food cost teórico
            </th>
            <th scope="col" className="py-1 text-right font-medium">
              Fuera de política
            </th>
            <th scope="col" className="py-1 text-right font-medium">
              Alarmas abiertas
            </th>
          </tr>
        </thead>
        <tbody>
          {data.map((d) => (
            <tr key={d.id} className="border-b border-line last:border-0">
              <th scope="row" className="py-1 text-left font-normal">
                <Link
                  href={`${PATH}?local=${d.id}`}
                  className="inline-flex min-h-touch items-center text-primary underline-offset-4 hover:underline desk:min-h-8"
                >
                  {d.name}
                </Link>
              </th>
              <td className="py-1 text-right tabular-nums">
                {d.m.foodCost === null ? "Sin datos" : percent(d.m.foodCost)}
              </td>
              <td className="py-1 text-right tabular-nums">
                {d.margins && d.m.withPolicy > 0
                  ? `${d.m.outOfPolicy} de ${d.m.withPolicy}`
                  : "Sin política"}
              </td>
              <td className="py-1 text-right tabular-nums">{d.margins ? d.open : "—"}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </Tile>
  );
}
