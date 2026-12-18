import Link from "next/link";
import { Suspense } from "react";
import { BookOpen } from "lucide-react";

import { AppShell, Loading } from "@/components/app-shell";
import { CreateModal } from "@/components/create-modal";
import { MenuTabs } from "@/components/menu/menu-tabs";
import { NewMenuForm } from "@/components/menu/new-menu-form";
import { Badge } from "@/components/ui/badge";
import { CardTitle } from "@/components/ui/card";
import { DataTable, type DataColumn } from "@/components/ui/data-table";
import { FilterBar } from "@/components/ui/filter-bar";
import { GroupLayout, GroupPanel } from "@/components/ui/group-panel";
import { Notice } from "@/components/ui/notice";
import { EmptyState } from "@/components/ui/states";
import { getMenus, requireMenu } from "@/lib/auth/session";
import { first, formatDate } from "@/lib/data";
import { listHref, plainParams } from "@/lib/list-params";
import { menuPlaceOf } from "@/lib/menu-place";
import { MENU_GROUPS, VERSION_STATUS, inMenuGroup, menuScope } from "@/lib/menus";
import { getMenusOverview, type MenuRow } from "@/lib/menus-data";

// Precios y Carta, pestaña Cartas (Prompt 7, ADR-0078), listado tipo C: ¿qué carta vale en cada local y canal? A la
// izquierda, los estados con su cantidad; a la derecha, la tabla con su propio scroll. Con el local de arriba, las de
// su marca y las propias de ese local. «+ Nueva carta» abre el modal corto que crea el borrador y abre la ficha.
const PATH = "/precios-y-carta/cartas";
type Params = PageProps<"/precios-y-carta/cartas">["searchParams"];

export default function CartasPage({ searchParams }: PageProps<"/precios-y-carta/cartas">) {
  return (
    <AppShell
      title="Cartas"
      heading="¿Qué carta vale en cada local y canal?"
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
        <CardsTabs searchParams={searchParams} />
      </Suspense>
      <Suspense fallback={<Loading kind="list" />}>
        <Menus searchParams={searchParams} />
      </Suspense>
    </AppShell>
  );
}

async function CardsTabs({ searchParams }: { searchParams: Params }) {
  const raw = await searchParams;
  return <MenuTabs current="cartas" local={first(raw.local)} />;
}

async function overviewOf(searchParams: Params) {
  const raw = await searchParams;
  const { place } = await menuPlaceOf(first(raw.local));
  return { raw, place, overview: await getMenusOverview(place?.id) };
}

async function Meta({ searchParams }: { searchParams: Params }) {
  const { place } = await overviewOf(searchParams);
  return (
    <span className="text-sm text-ink-muted">
      {place
        ? `Las de la marca y las propias de ${place.name}`
        : "Todos tus locales · precios congelados al publicar"}
    </span>
  );
}

async function Actions({ searchParams }: { searchParams: Params }) {
  const menus = await getMenus();
  if (!menus.menuManage) return null;
  const { place, overview } = await overviewOf(searchParams);
  if (
    !overview ||
    overview.brands.length === 0 ||
    overview.periods.length === 0 ||
    overview.channels.length === 0
  )
    return null;
  return (
    <CreateModal
      href={`${PATH}/nueva${place ? `?local=${place.id}` : ""}`}
      label="Nueva carta"
      title="Nueva carta"
      description="Elegí dónde vale, el canal y el horario. Los platos entran solos."
    >
      <NewMenuForm
        brands={overview.brands}
        channels={overview.channels}
        periods={overview.periods}
        restaurantId={place?.id}
      />
    </CreateModal>
  );
}

async function Menus({ searchParams }: { searchParams: Params }) {
  await requireMenu("menu");
  const { raw, overview } = await overviewOf(searchParams);
  if (!overview)
    return <EmptyState title="No ves ninguna carta">Pedile acceso a Dirección.</EmptyState>;
  const params = Object.fromEntries(
    Object.entries(plainParams(raw)).filter(([k]) => k !== "aviso"),
  );
  const groupRaw = first(raw.estado);
  const group = MENU_GROUPS.find((g) => g.id === groupRaw);
  const rows = group ? overview.menus.filter((m) => inMenuGroup(m, group.id)) : overview.menus;
  const newPrices = overview.menus.filter((m) => m.new_prices).length;
  // Quien arma cartas y no ve «+ Nueva carta» sabe por qué (criterio 15: el botón no desaparece sin explicación).
  const missing =
    (await getMenus()).menuManage && overview.brands.length > 0
      ? overview.periods.length === 0
        ? "un horario de carta"
        : overview.channels.length === 0
          ? "un canal de venta"
          : null
      : null;
  const here = listHref(PATH, params, {});

  const columns: DataColumn<MenuRow>[] = [
    {
      key: "name",
      header: "Carta",
      mobile: "title",
      wrap: true,
      // El código va debajo del nombre: así la tabla entra entera en 1440 px.
      cell: (r) => (
        <span className="flex flex-col">
          <Link
            href={`${PATH}/${r.id}?volver=${encodeURIComponent(here)}`}
            className="inline-flex min-h-touch items-center font-medium text-primary underline-offset-4 hover:underline desk:min-h-0"
          >
            {r.name}
          </Link>
          <span className="text-xs text-ink-muted tabular-nums">{r.code}</span>
        </span>
      ),
    },
    { key: "scope", header: "Dónde vale", mobile: "line", wrap: true, cell: menuScope },
    {
      key: "channel",
      header: "Canal y horario",
      mobile: "line",
      cell: (r) => `${r.channel_name ?? "—"} · ${r.period_name ?? "—"}`,
    },
    {
      key: "published",
      header: "Publicada",
      mobile: "line",
      cell: (r) =>
        r.published_number === null ? (
          <span className="text-ink-muted">Todavía no</span>
        ) : (
          <span className="tabular-nums">
            {`Versión ${r.published_number}${r.published_at ? ` · ${formatDate(r.published_at)}` : ""}`}
          </span>
        ),
    },
    {
      key: "items",
      header: "Platos",
      align: "right",
      mobile: "line",
      cell: (r) => r.items.toLocaleString("es-AR"),
    },
    {
      key: "status",
      header: "Estado",
      mobile: "status",
      cell: (r) => (
        <span className="inline-flex flex-wrap items-center gap-1.5">
          {r.published_number !== null ? (
            <Badge status={VERSION_STATUS.published.tone}>Publicada</Badge>
          ) : null}
          {r.open_status ? (
            <Badge status={VERSION_STATUS[r.open_status].tone}>
              {`${r.published_number !== null ? `Versión ${r.open_number}: ` : ""}${VERSION_STATUS[r.open_status].label}`}
            </Badge>
          ) : null}
          {r.new_prices ? <Badge status="warn">Precios nuevos</Badge> : null}
        </span>
      ),
    },
  ];

  const remove = listHref(PATH, params, { estado: undefined });
  return (
    <GroupLayout
      panel={
        <GroupPanel
          label="Estados"
          icon={BookOpen}
          unit={{ one: "carta", many: "cartas" }}
          allLabel="Todas las cartas"
          allCount={overview.menus.length}
          items={MENU_GROUPS.map((g) => ({
            id: g.id,
            name: g.name,
            count: overview.counts[g.key],
          }))}
          selected={group ? { id: group.id, name: group.name } : undefined}
          hrefFor={(id) => listHref(PATH, params, { estado: id })}
        />
      }
    >
      {newPrices > 0 ? (
        <Notice status="warn">
          <span className="font-medium">Hay precios nuevos: </span>
          {newPrices === 1
            ? "una carta publicada tiene platos con otro precio. Armá una versión nueva."
            : `${newPrices} cartas publicadas tienen platos con otro precio. Armá una versión nueva de cada una.`}
        </Notice>
      ) : null}
      {missing ? (
        <Notice status="info">
          {`Para armar una carta falta ${missing}: `}
          <Link
            href="/precios-y-carta/configuracion"
            className="font-medium text-info-ink underline underline-offset-4"
          >
            agregalo en Configuración
          </Link>
          .
        </Notice>
      ) : null}
      <FilterBar
        label="Filtros de cartas"
        active={group ? [{ label: `Estado: ${group.name}`, removeHref: remove }] : []}
      >
        {/* En el celular no está el panel: los estados, como botones. */}
        <nav aria-label="Estados de las cartas" className="flex flex-wrap gap-2 desk:hidden">
          {[{ id: undefined, name: "Todas" }, ...MENU_GROUPS].map((g) => (
            <Link
              key={g.id ?? "todas"}
              href={listHref(PATH, params, { estado: g.id })}
              aria-current={group?.id === g.id ? "true" : undefined}
              className="inline-flex min-h-touch items-center rounded-sm border border-line bg-surface px-3 text-base text-ink aria-[current=true]:border-primary aria-[current=true]:bg-nav-active aria-[current=true]:font-medium aria-[current=true]:text-nav-active-ink"
            >
              {g.name}
            </Link>
          ))}
        </nav>
      </FilterBar>
      <section
        aria-label="Cartas"
        className="flex flex-col gap-3 rounded-md border border-line bg-surface p-4 desk:min-h-0 desk:flex-[1_1_0px]"
      >
        <CardTitle className="tabular-nums">
          {rows.length === 1 ? "1 carta" : `${rows.length} cartas`}
        </CardTitle>
        <DataTable
          caption="Cartas"
          scroll
          columns={columns}
          rows={rows}
          rowKey={(r) => r.id}
          empty={
            <EmptyState title={group ? "No hay cartas en ese estado." : "Todavía no hay cartas."}>
              {group
                ? "Probá con otro estado."
                : "Las arma el Director de Marca, el Controller o Dirección con «+ Nueva carta»."}
            </EmptyState>
          }
        />
      </section>
    </GroupLayout>
  );
}
