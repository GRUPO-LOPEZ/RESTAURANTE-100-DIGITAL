import { notFound } from "next/navigation";
import { Suspense, cache } from "react";

import { AppShell, Loading } from "@/components/app-shell";
import { BackLink } from "@/components/back-link";
import { PrintButton } from "@/components/print-button";
import { Badge } from "@/components/ui/badge";
import { Notice } from "@/components/ui/notice";
import { requireMenu } from "@/lib/auth/session";
import { UUID, formatDate, formatDateTime } from "@/lib/data";
import { formatMoney } from "@/lib/money";
import { PO_STATUS, type PoStatus, paymentTermsText, receivingText } from "@/lib/purchase-orders";
import { getOrderDocument, type OrderDocument } from "@/lib/purchase-orders-data";

// C4 (revisión de staging de Soy, e07): la orden de compra completa para imprimir o guardar en PDF y mandarla.
// El precio es el de la lista aceptada al enviarla (congelado) y solo lo ve quien ve listas de precios: la base no lo
// manda a los demás. Las OC no tienen versiones: en su lugar, el estado y la fecha de envío (decisión de Joaco).
type Props = PageProps<"/compras/ordenes/[id]/imprimir">;

const docById = cache(async (id: string) => {
  await requireMenu("orders");
  return getOrderDocument(id);
});

async function load(params: Props["params"]) {
  const { id } = await params;
  if (!UUID.test(id)) return { id, doc: null };
  return { id, doc: await docById(id) };
}

export default function ImprimirOrdenPage({ params }: Props) {
  return (
    <AppShell
      title="Orden de compra para imprimir"
      heading={
        <Suspense fallback="Orden de compra">
          <Heading params={params} />
        </Suspense>
      }
      back={
        <Suspense fallback={null}>
          <Back params={params} />
        </Suspense>
      }
      actions={<PrintButton label="Imprimir o guardar en PDF" />}
    >
      <Suspense fallback={<Loading kind="sheet" />}>
        <Sheet params={params} />
      </Suspense>
    </AppShell>
  );
}

async function Heading({ params }: { params: Props["params"] }) {
  const { doc } = await load(params);
  return doc ? `Orden de compra ${doc.number}` : "Orden de compra";
}

async function Back({ params }: { params: Props["params"] }) {
  const { id } = await params;
  return (
    <BackLink
      href={UUID.test(id) ? `/compras/ordenes/${id}` : "/compras/ordenes"}
      label="Volver a la orden"
    >
      La orden
    </BackLink>
  );
}

function Field({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <div className="flex flex-col">
      <dt className="text-xs font-medium text-ink-muted">{label}</dt>
      <dd className="text-sm text-ink">{children}</dd>
    </div>
  );
}

async function Sheet({ params }: { params: Props["params"] }) {
  const { doc } = await load(params);
  if (!doc) notFound();
  const s = PO_STATUS[doc.status as PoStatus] ?? { label: doc.status, status: "none" as const };
  const missing = doc.missing_prices ?? 0;
  const draft = doc.status === "draft" || doc.status === "pending_approval";
  return (
    <article
      aria-label={`Orden de compra ${doc.number}`}
      className="flex flex-col gap-4 rounded-md border border-line bg-surface p-6 print:border-0 print:p-0"
    >
      <header className="flex flex-wrap items-baseline justify-between gap-3">
        <div className="flex flex-col">
          <p className="text-xl font-semibold text-ink">Orden de compra {doc.number}</p>
          <p className="text-sm text-ink-muted">
            Emitida el {formatDate(doc.created_at)}
            {doc.sent_at ? ` · enviada el ${formatDateTime(doc.sent_at)}` : " · todavía sin enviar"}
          </p>
        </div>
        <Badge status={s.status}>{s.label}</Badge>
      </header>

      {draft ? (
        <p className="rounded-sm border border-line px-3 py-2 text-sm font-semibold text-ink">
          Borrador: no es válida hasta que se envíe.
        </p>
      ) : null}

      {doc.prices && missing > 0 ? (
        <Notice status="warn" className="print:hidden">
          {missing === 1
            ? "1 renglón sin precio en la lista vigente."
            : `${missing} renglones sin precio en la lista vigente.`}
        </Notice>
      ) : null}

      <div className="grid gap-4 desk:grid-cols-2 print:grid-cols-2">
        <section
          aria-label="Pide"
          className="flex flex-col gap-2 rounded-sm border border-line p-3"
        >
          <h2 className="text-sm font-semibold text-ink">Pide</h2>
          <dl className="grid grid-cols-2 gap-2">
            <Field label="Razón social">{doc.restaurant.legal_name ?? "—"}</Field>
            <Field label="CUIT">{doc.restaurant.tax_id ?? "—"}</Field>
            <Field label="Local">{doc.restaurant.name}</Field>
            <Field label="Dirección">
              {[doc.restaurant.address, doc.restaurant.locality].filter(Boolean).join(", ") || "—"}
            </Field>
            <Field label="Horario de entrega">
              {receivingText(doc.restaurant.receiving_from, doc.restaurant.receiving_to)}
            </Field>
            <Field label="Contacto">{doc.restaurant.phone ?? "—"}</Field>
          </dl>
        </section>
        <section
          aria-label="Proveedor"
          className="flex flex-col gap-2 rounded-sm border border-line p-3"
        >
          <h2 className="text-sm font-semibold text-ink">Proveedor</h2>
          <dl className="grid grid-cols-2 gap-2">
            <Field label="Razón social">{doc.supplier.name}</Field>
            <Field label="CUIT">{doc.supplier.tax_id ?? "—"}</Field>
            <Field label="Condición de pago">{paymentTermsText(doc.payment)}</Field>
            <Field label="Entrega">{formatDate(doc.expected_on)}</Field>
            <Field label="N.º de cliente">{doc.restaurant.customer_number ?? "—"}</Field>
          </dl>
        </section>
      </div>

      <Lines doc={doc} />

      <dl className="grid gap-3 sm:grid-cols-3 print:grid-cols-3">
        <Field label="Observaciones">{doc.notes ?? "—"}</Field>
        <Field label="Emitió">{doc.issued_by ?? "—"}</Field>
        <Field label="Aprobó">
          {doc.approved_by
            ? `${doc.approved_by}${doc.approved_at ? `, el ${formatDate(doc.approved_at)}` : ""}`
            : doc.status === "pending_approval"
              ? "Pendiente de aprobación"
              : "No requiere aprobación"}
        </Field>
      </dl>
    </article>
  );
}

function Lines({ doc }: { doc: OrderDocument }) {
  return (
    <table className="w-full text-sm">
      <caption className="sr-only">Renglones de la orden</caption>
      <thead>
        <tr className="border-b border-line text-left text-xs text-ink-muted">
          <th scope="col" className="py-2 pr-2 font-medium">
            Código
          </th>
          <th scope="col" className="py-2 pr-2 font-medium">
            Descripción
          </th>
          <th scope="col" className="py-2 pr-2 text-right font-medium">
            Cantidad
          </th>
          <th scope="col" className="py-2 pr-2 font-medium">
            Unidad
          </th>
          {doc.prices ? (
            <>
              <th scope="col" className="py-2 pr-2 text-right font-medium">
                Precio
              </th>
              <th scope="col" className="py-2 text-right font-medium">
                Subtotal
              </th>
            </>
          ) : null}
        </tr>
      </thead>
      <tbody>
        {doc.lines.map((l) => (
          <tr
            key={l.line_order}
            className="border-b border-line align-top print:break-inside-avoid"
          >
            <td className="py-2 pr-2 tabular-nums">{l.sku ?? "—"}</td>
            <td className="py-2 pr-2">
              {l.name}
              {l.note ? <span className="block text-xs text-ink-muted">{l.note}</span> : null}
            </td>
            <td className="py-2 pr-2 text-right tabular-nums">
              {l.quantity.toLocaleString("es-AR", { maximumFractionDigits: 3 })}
            </td>
            <td className="py-2 pr-2">{l.unit ?? "—"}</td>
            {doc.prices ? (
              <>
                <td className="py-2 pr-2 text-right tabular-nums">
                  {l.unit_price == null ? "—" : formatMoney(l.unit_price)}
                </td>
                <td className="py-2 text-right tabular-nums">
                  {l.subtotal == null ? "—" : formatMoney(l.subtotal)}
                </td>
              </>
            ) : null}
          </tr>
        ))}
      </tbody>
      {doc.prices ? (
        <tfoot>
          <tr>
            <th scope="row" colSpan={5} className="py-2 pr-2 text-right font-semibold">
              Total{(doc.missing_prices ?? 0) > 0 ? " (sin los renglones sin precio)" : ""}
            </th>
            <td className="py-2 text-right font-semibold tabular-nums">
              {doc.total == null ? "—" : formatMoney(doc.total)}
            </td>
          </tr>
        </tfoot>
      ) : null}
    </table>
  );
}
