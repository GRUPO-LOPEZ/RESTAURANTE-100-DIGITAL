import Link from "next/link";
import { Suspense } from "react";
import { Check, Truck, X } from "lucide-react";

import { approveInvoiceAction } from "@/app/compras/facturas/actions";
import { ActionForm } from "@/components/action-form";
import { ActionModal } from "@/components/action-modal";
import { buttonVariants } from "@/components/ui/button";
import { FormTextarea } from "@/components/ui/form";
import { Metric } from "@/components/ui/metric";
import { Notice } from "@/components/ui/notice";
import { PreviewPane } from "@/components/ui/preview-pane";
import { CHECK_LABELS, type CheckRow, type InvoiceStatus } from "@/lib/invoices";
import { cn } from "@/lib/utils";

import { AppShell, Loading } from "@/components/app-shell";
import { CreateModal } from "@/components/create-modal";
import { NewInvoiceForm } from "@/components/new-invoice-form";
import { Badge } from "@/components/ui/badge";
import { CardTitle } from "@/components/ui/card";
import { DataTable, type DataColumn } from "@/components/ui/data-table";
import { Field, Select } from "@/components/ui/field";
import { DateInput } from "@/components/ui/date-input";
import { FilterBar } from "@/components/ui/filter-bar";
import { GroupLayout, GroupPanel } from "@/components/ui/group-panel";
import { Pagination } from "@/components/ui/pagination";
import { EmptyState } from "@/components/ui/states";
import { getMenus, requireMenu } from "@/lib/auth/session";
import { getSuppliers } from "@/lib/catalog";
import { first, getActiveRestaurantId, uuidOrUndefined } from "@/lib/data";
import { sumCounts } from "@/lib/group-counts";
import { getInvoiceSupplierCounts } from "@/lib/group-counts-data";
import {
  INVOICE_STATUS,
  INVOICE_TABS,
  dueState,
  failedLabel,
  invoiceLabel,
  invoiceTab,
  shortDate,
} from "@/lib/invoices";
import { todayInArgentina } from "@/lib/forms/schemas";
import { monthName, monthRange } from "@/lib/payment-orders";
import { ReliabilityFilter } from "@/components/costs/reliability-filter";
import {
  getInvoiceDetail,
  getInvoiceSummary,
  getInvoiceSuppliers,
  canReadInvoicesWithAi,
  getInvoiceableOrders,
  getInvoices,
  type InvoiceDetail,
  type InvoiceRow,
  type InvoiceSummary,
} from "@/lib/invoices-data";
import { listHref, parseList, plainParams } from "@/lib/list-params";
import { formatMoney } from "@/lib/money";
import { resolveOrderPlace } from "@/lib/purchase-orders-data";

// Facturas (Fase 3, Prompt 5B, ADR-0058), listado tipo C: ¿qué facturas llegaron, cuáles están observadas y por qué? Las
// del local elegido arriba (o de todos mis locales), pestañas por estado, filtros de proveedor y fecha, y 15 filas por
// página. «+ Nueva factura» abre el alta corta y lleva a la ficha. Con los criterios de Soy (ADR-0068): en una pantalla,
// los proveedores con su cantidad en el panel de la izquierda y la tabla con su propio scroll. Con la regla 3 de Soy
// (regla 3 de Soy): 4 indicadores arriba, la acción que toca en cada renglón y, al tocar el comprobante, la vista previa al
// costado (?ver=), sin salir del listado; con ella abierta, la tabla muestra menos columnas.
export default function FacturasPage({ searchParams }: PageProps<"/compras/facturas">) {
  return (
    <AppShell
      title="Facturas"
      heading="¿Qué facturas hay para revisar y pagar?"
      fill
      actions={
        <Suspense fallback={null}>
          <Actions searchParams={searchParams} />
        </Suspense>
      }
    >
      <Suspense fallback={<Loading kind="list" />}>
        <Invoices searchParams={searchParams} />
      </Suspense>
    </AppShell>
  );
}

// «+ Nueva factura»: en el local elegido arriba (o el único donde carga facturas).
async function Actions({
  searchParams,
}: {
  searchParams: PageProps<"/compras/facturas">["searchParams"];
}) {
  const [menus, session, raw] = await Promise.all([
    getMenus(),
    requireMenu("invoices"),
    searchParams,
  ]);
  if (!menus.invoicesManage) return null;
  const { place } = await resolveOrderPlace(
    session.user_id,
    first(raw.local),
    "purchasing.manage_invoices",
  );
  const [orders, suppliers] = place
    ? await Promise.all([getInvoiceableOrders(place.id), getInvoiceSuppliers()])
    : [[], []];
  const readWithAi = place ? await canReadInvoicesWithAi(place.id) : false;
  return (
    <CreateModal
      href={place ? `/compras/facturas/nueva?local=${place.id}` : "/compras/facturas/nueva"}
      label="Nueva factura"
      title="Nueva factura"
      description={
        place
          ? `En ${place.name}. Las líneas salen de lo recibido, o del papel si la lee la IA.`
          : "Las facturas se cargan de a un local."
      }
    >
      <NewInvoiceForm place={place} orders={orders} suppliers={suppliers} readWithAi={readWithAi} />
    </CreateModal>
  );
}

// El tipo en un renglón y el número entero en otro: nunca se parte en tres (el guion de «0001-00002002» no corta).
function InvoiceLabel({ label }: { label: string }) {
  const at = label.lastIndexOf(" ");
  if (at < 0) return <span className="whitespace-nowrap">{label}</span>;
  return (
    <span>
      <span className="whitespace-nowrap">{label.slice(0, at)}</span>{" "}
      <span className="block whitespace-nowrap">{label.slice(at + 1)}</span>
    </span>
  );
}

const PATH = "/compras/facturas";

async function Invoices({
  searchParams,
}: {
  searchParams: PageProps<"/compras/facturas">["searchParams"];
}) {
  const session = await requireMenu("invoices");
  const raw = await searchParams;
  const params = plainParams(raw);
  const list = parseList(raw, [], null);
  const tab = invoiceTab(first(raw.estado));
  // El local de la dirección o el elegido arriba (el selector es único y global); sin ninguno, todos los que ve.
  const local =
    uuidOrUndefined(first(raw.local)) ??
    (await getActiveRestaurantId(session.user_id)) ??
    undefined;
  const [suppliers, menus] = await Promise.all([getSuppliers(), getMenus()]);
  const canCreate = menus.invoicesManage;
  const supplierId = uuidOrUndefined(first(raw.proveedor));
  const supplier = suppliers.find((s) => s.id === supplierId);
  const date = (v: string | undefined) => (v && /^\d{4}-\d{2}-\d{2}$/.test(v) ? v : undefined);
  // La fecha: este mes, el mes pasado, todas u otras (desde y hasta). Lo que pide hacer algo (observadas, para dar
  // conforme, vencidas) arranca en todas las fechas: una vencida del mes pasado sigue pendiente.
  const today = todayInArgentina();
  const asked = first(raw.fecha);
  const period: "this" | "last" | "all" | "other" =
    asked === "mes-pasado"
      ? "last"
      : asked === "otras"
        ? "other"
        : asked === "todas" || (!asked && tab.todo)
          ? "all"
          : "this";
  const month = period === "this" || period === "last" ? monthRange(today, period) : null;
  const from = month?.from ?? (period === "other" ? date(first(raw.desde)) : undefined);
  const to = month?.to ?? (period === "other" ? date(first(raw.hasta)) : undefined);
  const selectedId = uuidOrUndefined(first(raw.ver));
  const [{ rows, total }, groups, summary, selected] = await Promise.all([
    getInvoices({
      status: tab.filter,
      supplierId: supplier?.id,
      restaurantId: local,
      from,
      to,
      page: list.page - 1,
      size: list.size,
    }),
    // El panel cuenta con los mismos filtros, menos el proveedor (pgTAP 419).
    getInvoiceSupplierCounts({ status: tab.filter, restaurantId: local, from, to }),
    getInvoiceSummary(local),
    selectedId ? getInvoiceDetail(selectedId) : Promise.resolve(null),
  ]);
  const open = selected !== null;
  // Con la vista previa abierta, las columnas que no hacen falta para elegir se esconden (regla 3 de Soy).
  const whenClosed = open ? ("hidden" as const) : undefined;
  const previewHref = (id: string) => listHref(PATH, params, { ver: id, aviso: undefined });
  const closeHref = listHref(PATH, params, { ver: undefined, aviso: undefined });

  const active = [
    ...(supplier
      ? [
          {
            label: `Proveedor: ${supplier.name}`,
            removeHref: listHref(PATH, params, { proveedor: undefined, pagina: undefined }),
          },
        ]
      : []),
    ...(period === "other" && from
      ? [
          {
            label: `Desde el ${shortDate(from)}`,
            removeHref: listHref(PATH, params, { desde: undefined, pagina: undefined }),
          },
        ]
      : []),
    ...(period === "other" && to
      ? [
          {
            label: `Hasta el ${shortDate(to)}`,
            removeHref: listHref(PATH, params, { hasta: undefined, pagina: undefined }),
          },
        ]
      : []),
  ];
  const here = listHref(PATH, params, { aviso: undefined });

  const columns: DataColumn<InvoiceRow>[] = [
    {
      key: "number",
      header: "Comprobante",
      mobile: "title",
      wrap: "narrow",
      // El comprobante y, debajo, el proveedor (boceto de Soy): tocarlo abre la vista previa al costado.
      cell: (r) => (
        <div className="flex flex-col">
          <Link
            href={previewHref(r.id)}
            scroll={false}
            aria-current={r.id === selectedId ? "true" : undefined}
            className={cn(
              "inline-flex min-h-touch items-center font-medium tabular-nums underline-offset-4 hover:underline desk:min-h-0",
              // Sobre la fila marcada, el azul de los enlaces no llega a 4,5:1: va el color del ítem activo.
              r.id === selectedId ? "text-nav-active-ink" : "text-primary",
            )}
          >
            <InvoiceLabel label={invoiceLabel(r.invoice_class, r.point_of_sale, r.number)} />
          </Link>
          <span className={cn("text-sm", r.id === selectedId ? "text-ink" : "text-ink-muted")}>
            {r.supplier_name}
          </span>
        </div>
      ),
    },
    // Con un local elegido arriba, la columna sobra (y deja lugar a «Vence»).
    ...(local
      ? []
      : [
          {
            key: "place",
            header: "Local",
            mobile: "hidden",
            wrap: "narrow",
            desk: whenClosed,
            cell: (r) => r.restaurant_name,
          } satisfies DataColumn<InvoiceRow>,
        ]),
    {
      key: "issued",
      header: "Fecha",
      mobile: "line",
      desk: whenClosed,
      cell: (r) => <span className="whitespace-nowrap tabular-nums">{shortDate(r.issued_on)}</span>,
    },
    {
      key: "total",
      header: "Total",
      align: "right",
      mobile: "line",
      // El total también está en la vista previa: con ella abierta cede el lugar a la acción del renglón.
      desk: whenClosed,
      cell: (r) => <span className="tabular-nums">{formatMoney(r.total_amount)}</span>,
    },
    {
      key: "due",
      header: "Vence",
      mobile: "line",
      desk: whenClosed,
      cell: (r) => {
        const due = ["released", "approved"].includes(r.status)
          ? dueState(r.due_on, today, r.status)
          : "none";
        return (
          <span className="inline-flex items-center gap-2 whitespace-nowrap tabular-nums">
            {shortDate(r.due_on)}
            {due === "bad" ? <Badge status="bad">Vencida</Badge> : null}
          </span>
        );
      },
    },
    {
      key: "status",
      header: "Estado",
      mobile: "status",
      // Con lo que no pasó el control debajo: una columna menos y la tabla entra sin cortarse (revisión de Soy).
      cell: (r) => (
        <div className="flex flex-col items-start gap-1">
          <Badge status={INVOICE_STATUS[r.status].status}>{INVOICE_STATUS[r.status].label}</Badge>
          {r.failed.length === 0 ? null : (
            <span className="text-sm text-ink">
              {/* Una conforme que no pasó el control la dio por conforme otra persona, a mano: se dice eso. */}
              {["approved", "released", "paid"].includes(r.status)
                ? "Conforme a mano"
                : failedLabel(r.failed)}
            </span>
          )}
        </div>
      ),
    },
    {
      key: "action",
      header: "Qué hacer",
      mobile: "action",
      cell: (r) => {
        const a = rowAction(r, {
          preview: previewHref(r.id),
          sheet: `/compras/facturas/${r.id}?volver=${encodeURIComponent(here)}`,
          canPay: menus.pay,
        });
        if (!a) return null;
        return (
          <Link
            href={a.href}
            scroll={false}
            aria-label={`${a.label}: ${invoiceLabel(r.invoice_class, r.point_of_sale, r.number)}`}
            className={cn(
              buttonVariants({ variant: a.primary ? "default" : "outline", size: "sm" }),
              "desk:min-h-8",
            )}
          >
            {a.label}
          </Link>
        );
      },
    },
  ];

  return (
    <>
      {summary ? <InvoiceKpis summary={summary} params={params} /> : null}
      <GroupLayout
        panel={
          <GroupPanel
            label="Proveedores"
            icon={Truck}
            unit={{ one: "factura", many: "facturas" }}
            allLabel="Todos los proveedores"
            allCount={sumCounts(groups)}
            items={groups}
            selected={supplier ? { id: supplier.id, name: supplier.name } : undefined}
            hrefFor={(id) => listHref(PATH, params, { proveedor: id, pagina: undefined })}
          />
        }
      >
        <FilterBar label="Filtros de facturas" active={active}>
          {/* En la computadora, el proveedor se elige en el panel; en el celular, acá. La clave lo rehace al cambiar
            (si no, el filtro de fecha mandaría el proveedor de antes). */}
          <Field id="fc-proveedor" label="Proveedor" className="w-full desk:hidden">
            <Select
              key={supplier?.id ?? "todos"}
              name="proveedor"
              defaultValue={supplier?.id ?? ""}
            >
              <option value="">Todos</option>
              {suppliers.map((s) => (
                <option key={s.id} value={s.id}>
                  {s.name}
                </option>
              ))}
            </Select>
          </Field>
          <Field id="fc-estado" label="Estado" className="w-full desk:w-48">
            <Select key={tab.value ?? "todas"} name="estado" defaultValue={tab.value ?? ""}>
              {INVOICE_TABS.map((t) => (
                <option key={t.value ?? "todas"} value={t.value ?? ""}>
                  {t.label}
                </option>
              ))}
            </Select>
          </Field>
          {period === "other" ? (
            <>
              <Field id="fc-desde" label="Desde" className="w-full desk:w-44">
                <DateInput name="desde" defaultValue={from ?? ""} />
              </Field>
              <Field id="fc-hasta" label="Hasta" className="w-full desk:w-44">
                <DateInput name="hasta" defaultValue={to ?? ""} />
              </Field>
            </>
          ) : null}
        </FilterBar>
        <div className="flex flex-col-reverse gap-4 desk:min-h-0 desk:flex-[1_1_0px] desk:flex-row">
          <section
            aria-label="Facturas"
            className="flex min-w-0 flex-col gap-3 rounded-md border border-line bg-surface p-4 desk:min-h-0 desk:flex-[1_1_0px]"
          >
            <CardTitle className="tabular-nums">
              {total === 1 ? "1 factura" : `${total.toLocaleString("es-AR")} facturas`}
              {tab.value ? ` ${tab.label.toLowerCase()}` : ""}
              {month ? ` de ${monthName(month.from)}` : ""}
            </CardTitle>
            <div className="flex flex-wrap items-center justify-between gap-2">
              <ReliabilityFilter
                path={PATH}
                name="estado"
                label="Lo que pide hacer algo"
                keep={keepExcept(params, ["estado", "pagina"])}
                options={INVOICE_TABS.filter((t) => t.todo).map((t) => ({
                  value: t.value ?? "",
                  label: t.label,
                  current: t.value === tab.value,
                  // Apretar el que está aplicado lo saca (vuelve a todas).
                  href: listHref(PATH, params, {
                    estado: t.value === tab.value ? undefined : t.value,
                    pagina: undefined,
                  }),
                }))}
              />
              <ReliabilityFilter
                path={PATH}
                name="fecha"
                label="Fecha"
                keep={keepExcept(params, ["fecha", "desde", "hasta", "pagina"])}
                options={(
                  [
                    ["este-mes", "Este mes", "this"],
                    ["mes-pasado", "El mes pasado", "last"],
                    ["todas", "Todas las fechas", "all"],
                    ["otras", "Otras fechas", "other"],
                  ] as const
                ).map(([value, label, p]) => ({
                  value,
                  label,
                  current: period === p,
                  href: listHref(PATH, params, {
                    fecha: value,
                    desde: undefined,
                    hasta: undefined,
                    pagina: undefined,
                  }),
                }))}
              />
            </div>
            {rows.length === 0 && list.page > 1 ? (
              <EmptyState title="Esa página no existe.">
                <Link
                  href={listHref(PATH, params, { pagina: undefined })}
                  className="text-primary underline-offset-4 hover:underline"
                >
                  Ir a la primera página
                </Link>
              </EmptyState>
            ) : (
              <DataTable
                caption="Facturas"
                scroll
                columns={columns}
                rows={rows}
                rowKey={(r) => r.id}
                selectedKey={selectedId}
                list={list}
                path={PATH}
                params={params}
                empty={
                  <EmptyState title="No hay facturas con esos filtros.">
                    {canCreate ? "Cargá la primera con «Nueva factura»." : "Las carga Compras."}
                  </EmptyState>
                }
              />
            )}
            {total > 0 ? (
              <Pagination
                list={list}
                total={total}
                shown={rows.length}
                path={PATH}
                params={params}
              />
            ) : null}
          </section>
          {selected ? (
            <InvoicePreview
              inv={selected}
              closeHref={closeHref}
              sheetHref={`/compras/facturas/${selected.id}?volver=${encodeURIComponent(closeHref)}`}
              returnTo={previewHref(selected.id)}
              canPay={menus.pay}
              notice={first(raw.aviso) === "conforme"}
            />
          ) : null}
        </div>
      </GroupLayout>
    </>
  );
}

// La acción que toca en el renglón, según el estado (regla 3 de Soy): una sola por fila.
function rowAction(
  r: InvoiceRow,
  to: { preview: string; sheet: string; canPay: boolean },
): { label: string; href: string; primary: boolean } | null {
  const pay = `/compras/pagos?local=${r.restaurant_id}&proveedor=${r.supplier_id}`;
  switch (r.status) {
    case "loaded":
    case "in_control":
      return { label: "Revisar", href: to.sheet, primary: true };
    case "observed":
      return { label: "Ver qué pasa", href: to.preview, primary: false };
    case "approved":
    case "released":
      return to.canPay
        ? { label: "Pagar", href: pay, primary: true }
        : { label: "Ver", href: to.preview, primary: false };
    case "paid":
    case "cancelled":
      return { label: "Ver", href: to.preview, primary: false };
    default:
      return null;
  }
}

// Los 4 indicadores (regla 3 de Soy): para revisar, observadas, vencidas (rojo: ya pasó la fecha) y lo que vence en 7 días.
// Cada uno lleva a su lista.
function InvoiceKpis({
  summary,
  params,
}: {
  summary: InvoiceSummary;
  params: Record<string, string>;
}) {
  const to = (estado: string | undefined) =>
    listHref(PATH, params, { estado, fecha: "todas", pagina: undefined, ver: undefined });
  return (
    <section
      aria-label="Indicadores de facturas"
      className="grid grid-cols-1 gap-4 desk:grid-cols-4"
    >
      <Metric
        compact
        label="Para revisar"
        value={summary.to_review}
        unit={summary.to_review === 1 ? "factura" : "facturas"}
        status={summary.to_review > 0 ? "warn" : "ok"}
        statusLabel={summary.to_review > 0 ? "Atención" : "Al día"}
        emptyLabel="Sin facturas"
        href={summary.to_review > 0 ? to("cargadas") : undefined}
        hrefLabel="Ver cuáles"
      />
      <Metric
        compact
        label="Observadas"
        value={summary.observed}
        unit={summary.observed === 1 ? "factura" : "facturas"}
        status={summary.observed > 0 ? "warn" : "ok"}
        statusLabel={summary.observed > 0 ? "Atención" : "Al día"}
        emptyLabel="Sin facturas"
        href={summary.observed > 0 ? to("observadas") : undefined}
        hrefLabel="Ver cuáles"
      />
      <Metric
        compact
        label="Vencidas"
        value={formatMoney(summary.overdue_amount)}
        comparison={summary.overdue_count === 1 ? "1 factura" : `${summary.overdue_count} facturas`}
        status={summary.overdue_count > 0 ? "bad" : "ok"}
        statusLabel={summary.overdue_count > 0 ? "Crítico" : "Al día"}
        emptyLabel="Sin facturas"
        href={summary.overdue_count > 0 ? to("vencidas") : undefined}
        hrefLabel="Ver cuáles"
      />
      <Metric
        compact
        label="Vencen esta semana"
        value={formatMoney(summary.due_week_amount)}
        comparison={
          summary.due_week_count === 1 ? "1 factura" : `${summary.due_week_count} facturas`
        }
        status={summary.due_week_count > 0 ? "warn" : "ok"}
        statusLabel={summary.due_week_count > 0 ? "Atención" : "Al día"}
        emptyLabel="Sin facturas"
        href={summary.due_week_count > 0 ? "/compras/pagos" : undefined}
        hrefLabel="Ir a pagos"
      />
    </section>
  );
}

// Cada control una sola vez, con su palabra: pasa (✓) o no pasa (✕) y, si no pasa, la primera explicación.
function checkSummary(checks: CheckRow[]) {
  const byKind = new Map<string, CheckRow[]>();
  for (const c of checks) byKind.set(c.kind, [...(byKind.get(c.kind) ?? []), c]);
  return [...byKind.entries()].map(([kind, rows]) => {
    const failedRow = rows.find((c) => !c.passed);
    return {
      kind,
      label: CHECK_LABELS[kind as keyof typeof CHECK_LABELS] ?? kind,
      passed: !failedRow,
      explanation: failedRow?.explanation ?? null,
    };
  });
}

// La vista previa al costado: la foto, los controles, lo que no cierra y los botones para decidir sin salir de la lista.
function InvoicePreview({
  inv,
  closeHref,
  sheetHref,
  returnTo,
  canPay,
  notice,
}: {
  inv: InvoiceDetail;
  closeHref: string;
  sheetHref: string;
  returnTo: string;
  canPay: boolean;
  notice: boolean;
}) {
  const label = invoiceLabel(inv.invoiceClass, inv.pointOfSale, inv.number);
  const photo = inv.files[0];
  const checks = checkSummary(inv.checks);
  // Las observadas se pagan desde Pagos, solo con el permiso mayor (la base lo valida).
  const payable: InvoiceStatus[] = ["approved", "released"];
  return (
    <PreviewPane
      title={`Factura ${label}`}
      status={
        <Badge status={INVOICE_STATUS[inv.status].status}>{INVOICE_STATUS[inv.status].label}</Badge>
      }
      meta={`${inv.supplierName} · ${shortDate(inv.issuedOn)} · ${formatMoney(inv.totalAmount)}`}
      closeHref={closeHref}
      footer={
        <>
          {inv.access.can_approve ? (
            <ActionModal
              label="Dar conforme igual"
              icon="none"
              variant="outline"
              size="sm"
              title="Dar conforme igual"
              description="No pasó el control. Si la revisaste y está bien, queda conforme y liberada a pago, y su precio pasa a ser el costo."
            >
              <ActionForm
                action={approveInvoiceAction}
                schema="invoiceReason"
                submitLabel="Dar conforme"
              >
                <input type="hidden" name="invoiceId" value={inv.id} />
                <input type="hidden" name="version" value={inv.version} />
                <input type="hidden" name="returnTo" value={returnTo} />
                <FormTextarea
                  id="fc-previa-motivo"
                  name="reason"
                  label="Por qué la das por conforme"
                  hint="Queda en el historial, con tu nombre."
                  required
                  maxLength={500}
                />
              </ActionForm>
            </ActionModal>
          ) : null}
          {canPay && payable.includes(inv.status) ? (
            <Link
              href={`/compras/pagos?local=${inv.restaurantId}&proveedor=${inv.supplierId}`}
              className={buttonVariants({ variant: "default", size: "sm" })}
            >
              Pagar
            </Link>
          ) : null}
          <Link
            href={sheetHref}
            className={buttonVariants({
              variant: ["loaded", "in_control"].includes(inv.status) ? "default" : "outline",
              size: "sm",
            })}
          >
            {["loaded", "in_control"].includes(inv.status) ? "Revisar" : "Abrir completa"}
          </Link>
        </>
      }
    >
      {notice ? (
        <Notice status="ok">
          Quedó conforme y liberada a pago. Su precio pasa a ser el costo.
        </Notice>
      ) : null}
      {photo?.url ? (
        photo.pdf ? (
          <a
            href={photo.url}
            target="_blank"
            rel="noreferrer"
            className="text-sm text-primary underline-offset-4 hover:underline"
          >
            Ver la factura (PDF)
          </a>
        ) : (
          // La foto firmada vence en 10 minutos: no pasa por el optimizador de imágenes.
          // eslint-disable-next-line @next/next/no-img-element
          <img
            src={photo.url}
            alt={`Foto de la factura ${label}`}
            className="max-h-48 w-full rounded-sm border border-line object-contain"
          />
        )
      ) : (
        <p className="text-sm text-ink-muted">Sin foto de la factura.</p>
      )}
      <section aria-label="Controles" className="flex flex-col gap-1">
        <h3 className="text-sm font-medium text-ink">Controles</h3>
        {checks.length === 0 ? (
          <p className="text-sm text-ink-muted">Todavía no se controló.</p>
        ) : (
          <ul className="flex flex-col gap-1 text-sm">
            {checks.map((c) => (
              <li key={c.kind} className="flex items-start gap-2">
                {c.passed ? (
                  <Check aria-hidden="true" className="mt-0.5 size-4 shrink-0 text-ok-ink" />
                ) : (
                  <X aria-hidden="true" className="mt-0.5 size-4 shrink-0 text-bad-ink" />
                )}
                <span className="text-ink">
                  {c.label}: {c.passed ? "pasa" : "no pasa"}
                  {c.explanation ? ` · ${c.explanation}` : ""}
                </span>
              </li>
            ))}
          </ul>
        )}
      </section>
      {inv.status === "observed" && inv.observedReason ? (
        <Notice status="bad">{inv.observedReason}</Notice>
      ) : null}
    </PreviewPane>
  );
}

// Lo que sigue igual al apretar un botón de filtro.
function keepExcept(params: Record<string, string>, drop: string[]): Record<string, string> {
  return Object.fromEntries(Object.entries(params).filter(([k]) => !drop.includes(k)));
}
