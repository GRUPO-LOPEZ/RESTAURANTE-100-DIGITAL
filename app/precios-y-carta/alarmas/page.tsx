import { Suspense } from "react";
import { BellRing } from "lucide-react";

import { AppShell, Loading } from "@/components/app-shell";
import { ReliabilityFilter } from "@/components/costs/reliability-filter";
import { AlertActions } from "@/components/menu/alert-actions";
import { MenuTabs } from "@/components/menu/menu-tabs";
import { PickPlace } from "@/components/menu/pick-place";
import { Badge } from "@/components/ui/badge";
import { DataTable, type DataColumn } from "@/components/ui/data-table";
import { FilterBar } from "@/components/ui/filter-bar";
import { GroupLayout, GroupPanel } from "@/components/ui/group-panel";
import { Notice } from "@/components/ui/notice";
import { EmptyState } from "@/components/ui/states";
import { requireMenu } from "@/lib/auth/session";
import { first } from "@/lib/data";
import { listHref, plainParams } from "@/lib/list-params";
import {
  ALERT_STATUS_LABELS,
  ALERT_TABS,
  SEVERITY,
  alertTab,
  alertsLabel,
  countByKind,
  inTab,
  money,
} from "@/lib/menu";
import { getAlertAssignees, getAlerts, type AlertRow } from "@/lib/menu-data";
import { menuPlaceOf } from "@/lib/menu-place";

// Precios y Carta, pestaña Alarmas (Prompt 3, ADR-0076), listado tipo C: ¿qué hay que corregir en la carta? A la
// izquierda, los tipos de alarma; arriba, el estado (Abiertas · Asignadas · Pospuestas · Resueltas); la tabla por
// prioridad, con su propio scroll. Se gestionan en un panel al costado, con motivo. La ve quien ve márgenes; la gestiona
// quien tiene menu.manage_alerts (el Auditor, sin ese permiso, solo lee).
const PATH = "/precios-y-carta/alarmas";
type Params = PageProps<"/precios-y-carta/alarmas">["searchParams"];

export default function AlarmasPage({ searchParams }: PageProps<"/precios-y-carta/alarmas">) {
  return (
    <AppShell
      title="Alarmas"
      heading="¿Qué hay que corregir en la carta?"
      fill
      meta={
        <span className="text-sm text-ink-muted">
          Sin ventas todavía: la plata es por plato vendido
        </span>
      }
    >
      <Suspense fallback={null}>
        <AlertTabs searchParams={searchParams} />
      </Suspense>
      <Suspense fallback={<Loading kind="list" />}>
        <Alerts searchParams={searchParams} />
      </Suspense>
    </AppShell>
  );
}

async function AlertTabs({ searchParams }: { searchParams: Params }) {
  const raw = await searchParams;
  return <MenuTabs current="alarmas" local={first(raw.local)} />;
}

function columns(
  assignees: { user_id: string; name: string }[],
  showActions: boolean,
  here: string,
): DataColumn<AlertRow>[] {
  const cols: DataColumn<AlertRow>[] = [
    {
      key: "severidad",
      header: "Severidad",
      mobile: "status",
      cell: (a) => (
        <span className="flex flex-col items-start gap-1">
          <Badge status={SEVERITY[a.severity].status}>{SEVERITY[a.severity].label}</Badge>
          {a.status !== "open" ? (
            <span className="text-xs text-ink-muted">{ALERT_STATUS_LABELS[a.status]}</span>
          ) : null}
        </span>
      ),
    },
    {
      key: "plato",
      header: "Plato",
      mobile: "title",
      wrap: true,
      cell: (a) => (
        <span className="flex flex-col">
          <span className="font-medium text-ink">{a.item_name}</span>
          <span className="text-xs text-ink-muted">
            {a.kind_label}
            {a.channel_name ? ` · ${a.channel_name}` : ""}
          </span>
        </span>
      ),
    },
    {
      key: "que",
      header: "Qué pasó y qué hacer",
      wrap: true,
      cell: (a) => (
        <span className="flex min-w-64 flex-col">
          <span className="text-ink">{a.summary}</span>
          {a.suggested_action ? (
            <span className="text-xs text-ink-muted">{a.suggested_action}</span>
          ) : null}
          {a.cost_reliability === "stale" ? (
            <span className="text-xs text-warn-ink">Con el costo desactualizado</span>
          ) : null}
        </span>
      ),
    },
    {
      key: "plata",
      header: "Plata por plato",
      align: "right",
      cell: (a) => <span className="tabular-nums">{money(a.per_unit_amount)}</span>,
    },
    {
      key: "quien",
      header: "Quién actúa",
      wrap: "narrow",
      cell: (a) => (
        <span className="flex flex-col">
          <span>{a.assignee_name ?? a.audience}</span>
          {a.status === "snoozed" && a.snoozed_until ? (
            <span className="text-xs text-ink-muted">
              Hasta el{" "}
              {new Date(a.snoozed_until).toLocaleDateString("es-AR", {
                timeZone: "America/Argentina/Buenos_Aires",
              })}
            </span>
          ) : null}
        </span>
      ),
    },
  ];
  if (showActions)
    cols.push({
      key: "accion",
      header: "Acción",
      mobile: "action",
      cell: (a) =>
        a.can_manage && a.status !== "resolved" ? (
          <AlertActions
            alertId={a.id}
            itemName={a.item_name}
            kindLabel={a.kind_label}
            status={a.status}
            assignees={assignees}
            here={here}
          />
        ) : null,
    });
  return cols;
}

// El aviso después de gestionar una alarma (va en la página: la alarma cambió de pestaña).
const SAVED: Record<string, string> = {
  seen: "Quedó como vista.",
  assigned: "Quedó asignada.",
  snoozed: "Quedó pospuesta: vuelve a abrirse en la fecha elegida si sigue fallando.",
  resolved: "Quedó cerrada: si el plato sigue fuera de la política, vuelve a abrirse en 7 días.",
};

async function Alerts({ searchParams }: { searchParams: Params }) {
  await requireMenu("menuMargins");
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
        <PickPlace places={places} path={PATH} question="¿De qué local querés ver las alarmas?" />
      </div>
    );
  }

  const params = Object.fromEntries(
    Object.entries(plainParams(raw)).filter(([k]) => k !== "aviso"),
  );
  const saved = SAVED[first(raw.aviso) ?? ""];
  const all = await getAlerts(place.id);
  const canManage = all.some((a) => a.can_manage);
  const assignees = canManage ? await getAlertAssignees(place.id) : [];
  const tab = alertTab(first(raw.estado));
  const inThisTab = all.filter((a) => inTab(a.status, tab));
  const kinds = countByKind(inThisTab);
  const kind = kinds.find((k) => k.id === first(raw.tipo));
  const one = all.find((a) => a.id === first(raw.alarma));
  const rows = inThisTab.filter((a) => (!kind || a.kind === kind.id) && (!one || a.id === one.id));
  const remove = (key: string) => listHref(PATH, params, { [key]: undefined });
  const keep = (omit: string) =>
    Object.fromEntries(
      Object.entries(params).filter(([k, v]) => k !== omit && typeof v === "string"),
    ) as Record<string, string>;
  const active = [
    kind ? { label: `Tipo: ${kind.name}`, removeHref: remove("tipo") } : null,
    one
      ? { label: `Alarma: ${one.kind_label} de ${one.item_name}`, removeHref: remove("alarma") }
      : null,
  ].filter((x): x is { label: string; removeHref: string } => x !== null);

  return (
    <GroupLayout
      panel={
        <GroupPanel
          label="Tipos de alarma"
          icon={BellRing}
          allLabel="Todas"
          allCount={inThisTab.length}
          items={kinds}
          selected={kind ? { id: kind.id, name: kind.name } : undefined}
          hrefFor={(id) => listHref(PATH, params, { tipo: id, alarma: undefined })}
          unit={{ one: "alarma", many: "alarmas" }}
        />
      }
    >
      {saved ? <Notice status="ok">{saved}</Notice> : null}
      <FilterBar label="Filtros de alarmas" active={active}>
        <ReliabilityFilter
          path={PATH}
          name="estado"
          label="Estado"
          keep={keep("estado")}
          options={ALERT_TABS.map((t) => ({
            value: t.value,
            label: `${t.label} (${all.filter((a) => inTab(a.status, t)).length})`,
            href: listHref(PATH, params, { estado: t.value || undefined, tipo: undefined }),
            current: tab.value === t.value,
          }))}
        />
      </FilterBar>
      <section
        aria-label="Alarmas"
        className="flex flex-col gap-3 rounded-md border border-line bg-surface p-4 desk:min-h-0 desk:flex-[1_1_0px]"
      >
        <p className="text-sm text-ink-muted">
          {`${alertsLabel(rows.length)} en ${place.name}, por prioridad: primero las críticas y, dentro de cada una, las que más plata se pierde por plato.`}
          {tab.value === "resueltas" ? " Las resueltas, de los últimos 30 días." : ""}
        </p>
        <DataTable
          caption={`Alarmas ${tab.label.toLowerCase()} de ${place.name}`}
          scroll
          columns={columns(
            assignees,
            canManage && tab.value !== "resueltas",
            listHref(PATH, params, { estado: undefined, alarma: undefined }),
          )}
          rows={rows}
          rowKey={(a) => a.id}
          empty={
            <EmptyState
              title={
                tab.value === ""
                  ? "No hay alarmas abiertas: la carta está dentro de la política."
                  : `No hay alarmas ${tab.label.toLowerCase()}.`
              }
            />
          }
        />
      </section>
    </GroupLayout>
  );
}
