import { Suspense } from "react";

import { AppShell, Loading } from "@/components/app-shell";
import { PanelTabs } from "@/components/panel-tabs";
import { Badge } from "@/components/ui/badge";
import { DataTable, type DataColumn } from "@/components/ui/data-table";
import { Metric } from "@/components/ui/metric";
import { Notice } from "@/components/ui/notice";
import { EmptyState } from "@/components/ui/states";
import { requireMenu } from "@/lib/auth/session";
import { formatDateTime } from "@/lib/data";
import {
  HEALTH_STATE,
  everyLabel,
  healthDetail,
  healthMetrics,
  sortHealth,
  type HealthRow,
} from "@/lib/system-health";
import { getSystemHealth } from "@/lib/system-health-data";

// Salud del sistema (Prompt 5.2, ADR-0093), tipo A: «¿Las tareas automáticas andan a tiempo?». 4 indicadores arriba
// (al día, atención, crítico y sin datos) y una tabla con cada tarea: cada cuánto corre, la última vez que anduvo bien,
// su estado con palabra y qué le pasa. Lo crítico va primero. La ven el Superadministrador y Dirección
// (ops.view_health); la base vuelve a controlar el permiso en core.system_health(). Cuando una pasa a «Crítico» llega
// un aviso a la campana y por mail, una sola vez.
export default function SaludPage() {
  return (
    <AppShell
      title="Salud del sistema"
      heading="¿Las tareas automáticas andan a tiempo?"
      meta={<span className="text-sm text-ink-muted">se revisa cada 5 minutos</span>}
      fill
    >
      <Suspense fallback={null}>
        <PanelTabs current="salud" />
      </Suspense>
      <Suspense fallback={<Loading kind="table" />}>
        <Health />
      </Suspense>
    </AppShell>
  );
}

async function Health() {
  await requireMenu("systemHealth");
  const health = await getSystemHealth();
  if (!health.ok)
    return (
      <Notice status="bad">
        No pudimos leer cómo vienen las tareas. Probá de nuevo en un momento.
      </Notice>
    );
  // Después de leer lo de la base: el reloj de la pantalla es el del pedido.
  const now = new Date();
  const rows = sortHealth(health.rows);
  const metrics = healthMetrics(rows);

  const columns: DataColumn<HealthRow>[] = [
    {
      key: "tarea",
      header: "Tarea",
      wrap: true,
      mobile: "title",
      cell: (r) => <span className="font-medium text-ink">{r.name}</span>,
    },
    {
      key: "estado",
      header: "Estado",
      mobile: "status",
      cell: (r) => (
        <Badge status={HEALTH_STATE[r.state].status}>{HEALTH_STATE[r.state].label}</Badge>
      ),
    },
    {
      key: "cada",
      header: "Cada cuánto corre",
      cell: (r) => everyLabel(r.everySeconds),
    },
    {
      key: "ultima",
      header: "Última vez que anduvo bien",
      cell: (r) => (r.lastOkAt ? formatDateTime(r.lastOkAt) : "Nunca"),
    },
    {
      key: "detalle",
      header: "Qué pasa",
      wrap: true,
      cell: (r) => healthDetail(r, now) || "—",
    },
  ];

  return (
    <div className="flex flex-col gap-4 desk:min-h-0 desk:flex-[1_1_0px]">
      {/* Métricas confiables (lib/metrics.ts): sin tareas anotadas, «Sin tareas», nunca «Todas al día». */}
      <div className="grid gap-3 desk:grid-cols-4">
        {metrics.map((m) => (
          <Metric
            key={m.key}
            compact
            label={m.label}
            value={m.value}
            total={m.total}
            emptyLabel="Sin tareas anotadas"
            comparison={`de ${m.total}`}
            status={m.status}
            statusLabel={m.statusLabel}
          />
        ))}
      </div>
      <section
        aria-label="Tareas automáticas"
        className="flex flex-col gap-3 rounded-md border border-line bg-surface p-4 desk:min-h-0 desk:flex-[1_1_0px]"
      >
        <DataTable
          caption="Tareas automáticas"
          scroll
          columns={columns}
          rows={rows}
          rowKey={(r) => r.code}
          empty={
            <EmptyState title="Todavía no hay tareas anotadas.">
              Las tareas automáticas se anotan con las migraciones de la base.
            </EmptyState>
          }
        />
      </section>
    </div>
  );
}
