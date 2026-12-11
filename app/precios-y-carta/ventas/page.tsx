import { Suspense } from "react";

import { AppShell, Loading } from "@/components/app-shell";
import { MenuTabs } from "@/components/menu/menu-tabs";
import { SalesSyncEditor } from "@/components/menu/sales-sync-editor";
import { Badge } from "@/components/ui/badge";
import { Metric } from "@/components/ui/metric";
import { Notice } from "@/components/ui/notice";
import { EmptyState } from "@/components/ui/states";
import { requireMenu } from "@/lib/auth/session";
import { first } from "@/lib/data";
import {
  STORE_STATUS,
  dailyUsage,
  dateTimeAr,
  olderThanHours,
  queueMinutes,
  shortWhen,
  syncSummary,
} from "@/lib/sales";
import { getSalesGroupId, getSyncOverview } from "@/lib/sales-data";
import { menuPlaceOf } from "@/lib/menu-place";

// Precios y Carta, pestaña Ventas (Prompt 5A, ADR-0077): ¿llegan las ventas de cada local? El estado de la
// sincronización con TapTapChef, el ID de tienda de cada local, las equivalencias de canal, la cola y el tope diario de
// la clave (50 consultas, ADR-0079). Una pantalla sin scroll (tipo B, ADR-0046). La ven quienes tienen sales.view; la
// sincronización y las equivalencias las cambia quien tiene menu.manage_policies, y el ID de tienda solo Dirección
// (sales.manage_stores, decisión de Joaco del 2026-12-03).
type Params = PageProps<"/precios-y-carta/ventas">["searchParams"];

export default function VentasPage({ searchParams }: PageProps<"/precios-y-carta/ventas">) {
  return (
    <AppShell
      title="Ventas"
      heading="¿Llegan las ventas de cada local?"
      fill
      meta={
        <span className="text-sm text-ink-muted">
          Todos tus locales · desde TapTapChef, una consulta por vez
        </span>
      }
    >
      <Suspense fallback={null}>
        <SalesTabs searchParams={searchParams} />
      </Suspense>
      <Suspense fallback={<Loading kind="table" />}>
        <Sales searchParams={searchParams} />
      </Suspense>
    </AppShell>
  );
}

async function SalesTabs({ searchParams }: { searchParams: Params }) {
  const raw = await searchParams;
  return <MenuTabs current="ventas" local={first(raw.local)} />;
}

async function Sales({ searchParams }: { searchParams: Params }) {
  await requireMenu("sales");
  const raw = await searchParams;
  const groupId = await getSalesGroupId();
  const overview = groupId ? await getSyncOverview(groupId) : null;
  if (!overview)
    return <EmptyState title="No ves las ventas">Pedile acceso a Dirección.</EmptyState>;

  const s = syncSummary(overview.stores);
  const lastSync = overview.stores
    .map((x) => x.last_sync_at)
    .filter((x): x is string => x !== null)
    .sort()
    .at(-1);
  const lastSyncStale = lastSync
    ? olderThanHours(lastSync, overview.settings.stale_after_hours)
    : false;
  const minutes = queueMinutes(overview.queued_total, overview.settings.interval_seconds);
  // La pestaña es del grupo (la credencial y la cola son una por grupo): el local de arriba solo marca su fila.
  const { place } = await menuPlaceOf(first(raw.local));
  const failing = overview.stores.filter((x) => x.status === "failing").length;
  const usage = dailyUsage(overview.daily_used, overview.daily_limit, overview.daily_reserve);
  const queued =
    overview.queued_total > 0
      ? `${overview.queued_total} en cola (unos ${minutes} min)`
      : "nada en cola";

  return (
    <div className="flex flex-col gap-4 desk:min-h-0 desk:flex-[1_1_0px]">
      {s.bad > 0 ? (
        <Notice status="bad">
          <span className="font-medium">Requiere atención: </span>
          {s.bad === 1
            ? "un local no está recibiendo sus ventas."
            : `${s.bad} locales no están recibiendo sus ventas.`}{" "}
          Revisá su estado en la tabla.
        </Notice>
      ) : null}

      <div className="grid gap-3 sm:grid-cols-2 desk:grid-cols-4 desk:gap-4">
        <Metric
          compact
          label="Locales al día"
          value={s.ok}
          total={s.total}
          emptyLabel="Sin locales"
          status={s.bad > 0 ? "bad" : s.pending > 0 || s.ok === 0 ? "warn" : "ok"}
          statusLabel={s.bad > 0 ? "Crítico" : s.pending > 0 || s.ok === 0 ? "Atención" : "Al día"}
          comparison={`de ${s.total} ${s.total === 1 ? "local" : "locales"}`}
        />
        <Metric
          compact
          label="Última sincronización"
          value={lastSync ? shortWhen(lastSync) : null}
          missingReason="Todavía no llegó ninguna venta"
          emptyLabel="Sin ventas"
          stale={lastSyncStale}
          asOf={lastSync ? dateTimeAr(lastSync) : null}
          comparison={lastSync ? dateTimeAr(lastSync) : undefined}
          status="ok"
          statusLabel="Al día"
        />
        <Metric
          compact
          label="Consultas a TapTapChef"
          value={overview.daily_used}
          total={s.syncing}
          emptyLabel="Sin locales sincronizando"
          period="24 h"
          status={
            usage.tone === "ok" || usage.tone === "warn" || usage.tone === "bad"
              ? usage.tone
              : "info"
          }
          statusLabel={usage.label}
          comparison={
            overview.daily_limit === null
              ? queued
              : `de ${overview.daily_limit} por día · ${queued}`
          }
        />
        <Metric
          compact
          label="Consultas fallidas"
          value={s.failed}
          total={s.syncing}
          emptyLabel="Sin locales sincronizando"
          period="7 días"
          status={failing > 0 ? "bad" : s.failed > 0 ? "warn" : "ok"}
          statusLabel={failing > 0 ? "Crítico" : s.failed > 0 ? "Atención" : "Al día"}
          comparison={
            failing > 0
              ? `${failing} ${failing === 1 ? "local sigue" : "locales siguen"} con errores`
              : s.failed > 0
                ? "Ya se recuperaron"
                : undefined
          }
        />
      </div>

      {/* En el celular, de consulta (ADR-0036): cada local con su estado. La configuración, en la computadora. */}
      <div className="flex flex-col gap-2 desk:hidden">
        <Notice status="info">La configuración se carga en la computadora.</Notice>
        <ul className="flex flex-col gap-2">
          {overview.stores.map((x) => {
            const st = STORE_STATUS[x.status];
            return (
              <li
                key={x.restaurant_id}
                className="flex min-h-touch items-center justify-between gap-3 rounded-md border border-line bg-surface px-3 py-2 text-sm"
              >
                <span>
                  <span className="block font-medium text-ink">{x.name}</span>
                  <span className="block text-ink-muted">
                    {x.last_ticket_at
                      ? `Último ticket: ${dateTimeAr(x.last_ticket_at)}`
                      : "Sin tickets"}
                  </span>
                </span>
                <Badge status={st.tone}>{st.label}</Badge>
              </li>
            );
          })}
        </ul>
      </div>
      <div className="hidden desk:contents">
        <SalesSyncEditor overview={overview} highlight={place?.id ?? null} />
      </div>
    </div>
  );
}
