import { Suspense } from "react";
import Link from "next/link";
import { Link2Off, UtensilsCrossed } from "lucide-react";

import { AppShell, Loading } from "@/components/app-shell";
import { CreateModal } from "@/components/create-modal";
import { ReliabilityFilter } from "@/components/costs/reliability-filter";
import { MenuTabs } from "@/components/menu/menu-tabs";
import { NewItemForm } from "@/components/menu/new-item-form";
import { PickPlace } from "@/components/menu/pick-place";
import { RepricingTable, type RepricingRow } from "@/components/menu/repricing-table";
import { UnmappedTable } from "@/components/menu/unmapped-table";
import { Field, Input } from "@/components/ui/field";
import { FilterBar } from "@/components/ui/filter-bar";
import { GroupPanel } from "@/components/ui/group-panel";
import { Metric } from "@/components/ui/metric";
import { Notice } from "@/components/ui/notice";
import { EmptyState } from "@/components/ui/states";
import { getMenus, requireMenu } from "@/lib/auth/session";
import { first, uuidOrUndefined } from "@/lib/data";
import { listHref, plainParams } from "@/lib/list-params";
import { thresholdState } from "@/lib/metrics";
import { SETTINGS_WHERE, outOfPolicy, percent, platesMetrics, type MenuTag } from "@/lib/menu";
import {
  canSeeMargins,
  getCategoryCounts,
  getItemMargins,
  getMenuSettings,
  getInvoiceNotice,
  getNewItemCandidates,
  getOpenTags,
  getPlaceInfo,
  getRestaurantChannels,
  proposeScope,
} from "@/lib/menu-data";
import type { VatCondition } from "@/lib/menu-math";
import { menuPlaceOf as placeOf } from "@/lib/menu-place";
import { getUnmappedProducts } from "@/lib/sales-data";

// Precios y Carta, pestaña Platos (Fase 4, ADR-0075), listado tipo C del boceto aprobado: ¿qué platos ganan poco y a
// cuánto hay que venderlos? A la izquierda, los rubros de menú; arriba, 4 indicadores; la tabla con su propio scroll y
// la repreciación en planilla (mejora 1). El local sale del selector de arriba; con «Todos mis locales» se pide acá.
// Debajo de los rubros, «Sin mapear en TapTapChef» (Prompt 5B, ADR-0079): los productos vendidos que no tienen plato.
const PATH = "/precios-y-carta/platos";
// Dónde se cambian los parámetros del semáforo (tooltip de cada indicador, ADR-0082).
const PLATES_HEADING = "¿Qué platos ganan poco y a cuánto hay que venderlos?";

export default function PlatosPage({ searchParams }: PageProps<"/precios-y-carta/platos">) {
  return (
    <AppShell
      title="Platos"
      heading={
        <Suspense fallback={PLATES_HEADING}>
          <Heading searchParams={searchParams} />
        </Suspense>
      }
      fill
      meta={
        <Suspense fallback={null}>
          <Meta searchParams={searchParams} />
        </Suspense>
      }
      actions={
        <Suspense fallback={null}>
          <Actions searchParams={searchParams} />
        </Suspense>
      }
    >
      <Suspense fallback={null}>
        <PlatesTabs searchParams={searchParams} />
      </Suspense>
      <Suspense fallback={<Loading kind="list" />}>
        <Plates searchParams={searchParams} />
      </Suspense>
    </AppShell>
  );
}

async function PlatesTabs({
  searchParams,
}: {
  searchParams: PageProps<"/precios-y-carta/platos">["searchParams"];
}) {
  const raw = await searchParams;
  return <MenuTabs current="platos" local={first(raw.local)} />;
}

// Cuántos platos tiene la carta del local, y de cuál (como el boceto).
// Con «Sin mapear en TapTapChef», la pantalla responde otra pregunta.
async function Heading({
  searchParams,
}: {
  searchParams: PageProps<"/precios-y-carta/platos">["searchParams"];
}) {
  const raw = await searchParams;
  return first(raw.estado) === "sin-mapear"
    ? "¿Qué se vendió en TapTapChef sin plato de la carta?"
    : PLATES_HEADING;
}

async function Meta({
  searchParams,
}: {
  searchParams: PageProps<"/precios-y-carta/platos">["searchParams"];
}) {
  const raw = await searchParams;
  const { place } = await placeOf(first(raw.local));
  if (!place) return null;
  const counts = await getCategoryCounts(place.id);
  const total = counts.reduce((a, c) => a + c.item_count, 0);
  return (
    <span className="text-sm text-ink-muted">
      {`${total === 1 ? "1 plato" : `${total} platos`} en la carta de ${place.name} · costos del Recetario de hoy`}
    </span>
  );
}

async function Actions({
  searchParams,
}: {
  searchParams: PageProps<"/precios-y-carta/platos">["searchParams"];
}) {
  const menus = await getMenus();
  if (!menus.menuManage) return null;
  const raw = await searchParams;
  const { place } = await placeOf(first(raw.local));
  if (!place) return null;
  const [candidates, info] = await Promise.all([
    getNewItemCandidates(place.id),
    getPlaceInfo(place.id),
  ]);
  const canPropose = info ? (await proposeScope(place.id, info.brandId)) !== null : false;
  const none = candidates.length === 0;
  return (
    <CreateModal
      href={`${PATH}/nuevo?local=${place.id}`}
      label="Nuevo plato"
      title="Nuevo plato en la carta"
      description={`Para ${place.name}. El código se pone solo.`}
    >
      {none ? (
        <Notice status="info">
          Todas las recetas de plato ya están en la carta. Creá una receta nueva primero:{" "}
          <Link href="/recetas" className="font-medium text-primary underline">
            ir a Recetas
          </Link>
          .
        </Notice>
      ) : (
        <NewItemForm restaurantId={place.id} candidates={candidates} canPropose={canPropose} />
      )}
    </CreateModal>
  );
}

const STATES = [
  { value: "", label: "Todos" },
  { value: "fuera", label: "Fuera de política" },
  { value: "sin-datos", label: "Sin datos" },
] as const;

async function Plates({
  searchParams,
}: {
  searchParams: PageProps<"/precios-y-carta/platos">["searchParams"];
}) {
  await requireMenu("menu");
  const raw = await searchParams;
  const { places, place, blockedActive } = await placeOf(first(raw.local));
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
        <PickPlace places={places} path={PATH} question="¿De qué local querés ver los platos?" />
      </div>
    );
  }
  const params = Object.fromEntries(
    Object.entries(plainParams(raw)).filter(([k]) => k !== "aviso"),
  );
  const info = await getPlaceInfo(place.id);
  const [counts, channels, margins, unmapped] = await Promise.all([
    getCategoryCounts(place.id),
    getRestaurantChannels(place.id),
    canSeeMargins(place.id),
    getUnmappedProducts(place.id),
  ]);
  const categoryId = uuidOrUndefined(first(raw.rubro));
  const category = counts.find((c) => c.category_id === categoryId);
  const channel = channels.find((c) => c.channel_id === first(raw.canal) && !c.is_base);
  const search = (first(raw.q) ?? "").trim().slice(0, 80);
  const stateRaw = first(raw.estado) ?? "";
  const unmappedView = stateRaw === "sin-mapear" && unmapped !== null;
  // Desde el aviso de una factura (mejora 2): los platos de este local que pasaron la deriva con ella.
  const noticeId = uuidOrUndefined(first(raw.factura));
  const notice = noticeId && margins ? await getInvoiceNotice(noticeId, place.id) : null;
  const stateFilter = STATES.find((s) => s.value === stateRaw)?.value ?? "";

  const [all, scope, settings] = await Promise.all([
    getItemMargins(place.id, channel?.channel_id, category?.category_id, search),
    info ? proposeScope(place.id, info.brandId) : Promise.resolve(null),
    margins && info ? getMenuSettings(info.groupId, place.id) : Promise.resolve(null),
  ]);
  const tags = await getOpenTags(all.map((r) => r.menu_item_id));
  const rows: RepricingRow[] = all
    .filter((r) => !notice || notice.itemIds.includes(r.menu_item_id))
    .filter((r) =>
      stateFilter === "fuera"
        ? outOfPolicy(r)
        : stateFilter === "sin-datos"
          ? r.list_value === null ||
            (margins && (r.cost_value === null || r.reliability === "incomplete"))
          : true,
    )
    .map((r) => ({ ...r, tags: (tags.get(r.menu_item_id) ?? []) as MenuTag[] }));
  const m = platesMetrics(all, margins);
  // El semáforo único (regla 2 de Soy, ADR-0082): por encima del máximo, rojo; desde el «Atención desde», amarillo
  // (ADR-0083).
  const foodCostState = thresholdState({
    value: m.foodCost,
    limit: m.maxFoodCost,
    direction: "max",
    warnAt: m.warnFoodCost,
  });
  // La suba máxima del costo es del grupo: la misma en todos los platos (y su «Atención desde»).
  const driftRow = all.find((r) => r.max_drift_rate !== null);
  const maxDrift = driftRow?.max_drift_rate ?? null;
  const warnDrift = driftRow?.warn_drift_rate ?? null;
  // «Máximo 32,0 % · atención desde 30,0 %»: el parámetro y su banda, para los tooltips.
  const limitText = (word: string, limit: number, warn: number | null) =>
    warn === null
      ? `${word} ${percent(limit)}`
      : `${word} ${percent(limit)} · atención desde ${percent(warn)}`;
  // Ningún plato fuera de política, pero alguno cerca de un límite: «Atención» (ADR-0083).
  const policyState =
    m.outOfPolicy > 0
      ? ({ status: "bad", label: "Crítico" } as const)
      : m.nearPolicy > 0
        ? ({ status: "warn", label: "Atención" } as const)
        : ({ status: "ok", label: "Al día" } as const);
  // Lo mismo para la suba del costo, en su propio indicador.
  const driftState =
    m.lostMargin > 0
      ? ({ status: "bad", label: "Crítico" } as const)
      : m.nearDrift > 0
        ? ({ status: "warn", label: "Atención" } as const)
        : ({ status: "ok", label: "Al día" } as const);

  // Las condiciones del canal de la tabla, para recalcular la contribución mientras se edita.
  const terms = settings?.channels?.find(
    (c) => c.id === (channel?.channel_id ?? settings.channels?.find((x) => x.is_base)?.id),
  );
  const channelTerms =
    terms && terms.iibb_rate !== null && terms.payment_fee_rate !== null
      ? {
          iibbRate: terms.iibb_rate,
          paymentFeeRate: terms.payment_fee_rate,
          channelFeeRate: terms.channel_fee_rate ?? 0,
          packaging: terms.packaging_amount ?? 0,
        }
      : null;
  const anyPriced = all.find((r) => r.list_value !== null && r.net_value !== null);
  const vatCondition: VatCondition | null = anyPriced
    ? Math.abs((anyPriced.net_value ?? 0) - (anyPriced.list_value ?? 0)) < 0.01
      ? "monotax"
      : "registered"
    : null;

  const remove = (key: string) => listHref(PATH, params, { [key]: undefined });
  const active = [
    search ? { label: `Buscar: «${search}»`, removeHref: remove("q") } : null,
    category ? { label: `Rubro: ${category.name}`, removeHref: remove("rubro") } : null,
    notice ? { label: `Del aviso: ${notice.title}`, removeHref: remove("factura") } : null,
  ].filter((x): x is { label: string; removeHref: string } => x !== null);
  const here = listHref(PATH, params, {});
  const keep = (omit: string) =>
    Object.fromEntries(
      Object.entries(params).filter(([k, v]) => k !== omit && typeof v === "string"),
    ) as Record<string, string>;
  const rubroLabel = category ? `de ${category.name}` : "de la carta";
  const panel = (
    <GroupPanel
      label="Rubros de menú"
      icon={UtensilsCrossed}
      allLabel="Todos"
      allCount={counts.reduce((a, c) => a + c.item_count, 0)}
      items={counts.map((c) => ({ id: c.category_id, name: c.name, count: c.item_count }))}
      selected={category ? { id: category.category_id, name: category.name } : undefined}
      hrefFor={(id) =>
        listHref(PATH, params, {
          rubro: id,
          estado: stateFilter || undefined,
        })
      }
      unit={{ one: "plato", many: "platos" }}
      extra={
        unmapped
          ? {
              href: listHref(PATH, { local: place.id }, { estado: "sin-mapear" }),
              current: unmappedView,
              icon: Link2Off,
              name: "Sin mapear en TapTapChef",
              value: unmapped.total,
              unit: { one: "producto", many: "productos" },
            }
          : undefined
      }
    />
  );

  if (unmappedView) {
    const menus = await getMenus();
    const create =
      menus.menuManage && unmapped.can_create && info
        ? {
            candidates: await getNewItemCandidates(place.id),
            canPropose: (await proposeScope(place.id, info.brandId)) !== null,
          }
        : null;
    return (
      <div className="flex flex-col gap-4 desk:min-h-0 desk:flex-[1_1_0px]">
        <UnmappedTable
          restaurantId={place.id}
          placeName={place.name}
          data={unmapped}
          panel={panel}
          create={create}
        />
      </div>
    );
  }

  return (
    <div className="flex flex-col gap-4 desk:min-h-0 desk:flex-[1_1_0px]">
      {first(raw.aviso) === "baja" ? (
        <Notice status="ok">El plato quedó de baja: ya no está en la carta.</Notice>
      ) : null}
      <div className="grid gap-3 sm:grid-cols-2 desk:grid-cols-4 desk:gap-4">
        <Metric
          compact
          label={`Food cost teórico ${rubroLabel}`}
          value={m.foodCost === null ? null : percent(m.foodCost)}
          total={margins ? m.foodCostBase : 0}
          emptyLabel={margins ? "Sin platos con costo y precio" : "Sin datos de costo para vos"}
          status={foodCostState.status}
          statusLabel={foodCostState.label}
          policy={{
            text:
              m.maxFoodCost !== null
                ? limitText("Máximo", m.maxFoodCost, m.warnFoodCost)
                : "Sin máximo cargado",
            where: SETTINGS_WHERE,
          }}
          comparison={
            m.maxFoodCost !== null
              ? `Máximo del rubro ${percent(m.maxFoodCost)} · sin ventas, cada plato pesa igual`
              : "Sin ventas todavía: cada plato pesa igual"
          }
        />
        <Metric
          compact
          label="Fuera de política"
          value={margins ? m.outOfPolicy : null}
          total={margins ? m.withPolicy : 0}
          emptyLabel={
            margins ? "Sin política: cargala en Configuración" : "Sin datos de costo para vos"
          }
          status={policyState.status}
          statusLabel={policyState.label}
          policy={{
            text: "El food cost máximo y la contribución mínima que fija cada rubro, con su «Atención desde»",
            where: SETTINGS_WHERE,
          }}
          comparison={
            m.nearPolicy > 0
              ? `de ${m.withPolicy} con política · ${m.nearPolicy} cerca del límite`
              : `de ${m.withPolicy} con política`
          }
          action={
            m.outOfPolicy > 0 ? (
              <a
                className="inline-flex min-h-touch items-center text-sm text-primary underline-offset-4 hover:underline desk:min-h-8"
                href={listHref(PATH, params, { estado: "fuera" })}
              >
                Ver cuáles
              </a>
            ) : undefined
          }
        />
        <Metric
          compact
          label="Perdieron margen por costo"
          value={margins ? m.lostMargin : null}
          total={margins ? m.withDrift : 0}
          emptyLabel={
            margins
              ? "Sin suba máxima del costo o sin costo al fijar"
              : "Sin datos de costo para vos"
          }
          status={driftState.status}
          statusLabel={driftState.label}
          policy={
            margins
              ? {
                  text:
                    maxDrift !== null
                      ? limitText("Suba máxima del costo", maxDrift, warnDrift)
                      : "Sin suba máxima del costo cargada",
                  where: SETTINGS_WHERE,
                }
              : undefined
          }
          comparison={
            m.nearDrift > 0
              ? `el costo subió más que la suba máxima · ${m.nearDrift} cerca`
              : "el costo subió más que la suba máxima"
          }
        />
        <Metric
          compact
          label="Sin precio o sin costo"
          value={m.missing}
          total={m.total}
          emptyLabel="Sin platos en la carta"
          status={m.missing > 0 ? "none" : "ok"}
          statusLabel={m.missing > 0 ? "Sin datos" : "Al día"}
          comparison={`de ${m.total} platos`}
          action={
            m.missing > 0 ? (
              <a
                className="inline-flex min-h-touch items-center text-sm text-primary underline-offset-4 hover:underline desk:min-h-8"
                href={listHref(PATH, params, { estado: "sin-datos" })}
              >
                Ver cuáles
              </a>
            ) : undefined
          }
        />
      </div>
      <RepricingTable
        rows={rows}
        caption={`Platos ${rubroLabel} en ${place.name}${channel ? `, canal ${channel.name}` : ""}`}
        canSeeMargins={margins}
        canEdit={scope !== null}
        scope={scope ?? "local"}
        restaurantId={place.id}
        channelId={channel?.channel_id ?? null}
        vatCondition={vatCondition}
        terms={channelTerms}
        detailQuery={`?local=${place.id}&volver=${encodeURIComponent(here)}`}
        panel={panel}
        filters={
          <>
            <FilterBar label="Filtros de platos" active={active}>
              <form method="get" action={PATH} className="flex flex-wrap items-end gap-3">
                {Object.entries(keep("q")).map(([k, v]) => (
                  <input key={k} type="hidden" name={k} value={v} />
                ))}
                <Field label="Buscar plato" id="carta-q">
                  <Input type="search" name="q" defaultValue={search} className="w-56" />
                </Field>
              </form>
              {channels.length > 1 ? (
                <ReliabilityFilter
                  path={PATH}
                  name="canal"
                  label="Canal"
                  keep={keep("canal")}
                  options={channels.map((c) => ({
                    value: c.is_base ? "" : c.channel_id,
                    label: c.name,
                    href: listHref(PATH, params, { canal: c.is_base ? undefined : c.channel_id }),
                    current: c.is_base ? !channel : channel?.channel_id === c.channel_id,
                  }))}
                />
              ) : null}
              {margins ? (
                <ReliabilityFilter
                  path={PATH}
                  name="estado"
                  label="Estado"
                  keep={keep("estado")}
                  options={STATES.map((s) => ({
                    value: s.value,
                    label: s.label,
                    href: listHref(PATH, params, { estado: s.value || undefined }),
                    current: stateFilter === s.value,
                  }))}
                />
              ) : null}
            </FilterBar>
            <p className="text-xs text-ink-muted">Montos sin IVA salvo «Precio de carta».</p>
          </>
        }
        empty={
          <EmptyState title="No hay platos con estos filtros">
            {all.length === 0
              ? "La carta de este local todavía no tiene platos."
              : "Probá con otro rubro o estado."}
          </EmptyState>
        }
      />
    </div>
  );
}
