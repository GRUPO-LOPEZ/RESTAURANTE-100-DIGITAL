"use client";

import { useId, useMemo, useState, useTransition } from "react";
import { Plus } from "lucide-react";

import { registerPaymentOrderAction } from "@/app/compras/pagos/actions";
import { FormNotice } from "@/components/form-notice";
import { OrderLineFields } from "@/components/register-payment";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { ScrollFocus } from "@/components/ui/scroll-focus";
import { DateInput } from "@/components/ui/date-input";
import { Field, Textarea } from "@/components/ui/field";
import type { ActionState } from "@/lib/auth/results";
import { todayInArgentina } from "@/lib/forms/schemas";
import { numberText, readNumber, shortDate } from "@/lib/invoices";
import { formatMoney } from "@/lib/money";
import {
  accountKindFor,
  emptyLine,
  linesForBase,
  needsSupplierAccount,
  paymentOrderSchema,
  type OrderLine,
} from "@/lib/payment-orders";
import type { Payable } from "@/lib/payments-data";
import { DUE_LABELS, checkAllocations, distribute } from "@/lib/payments";
import { cn } from "@/lib/utils";

// Pagos: elegir las facturas y pagar en la misma pantalla (boceto de Soy, regla 3). En el medio, las facturas del
// proveedor con su casilla; a la derecha, el panel «Pagar»: de dónde sale la plata, cómo se paga, la fecha, el total y
// el motivo. Una orden de pago puede cancelar varias facturas del mismo proveedor. Las observadas se ven sin elegir, con
// su motivo; las elige solo quien tiene el permiso mayor (lo decide la base: purchasing.pay_observed). Todo llama a la
// misma función de la base que el panel «Registrar pago»: purchasing.register_payment_order.
type Row = {
  invoice_id: string;
  label: string;
  due_on: string;
  balance: number;
  due_state: "ok" | "warn" | "bad" | "none";
  observed_reason?: string | null;
  observed: boolean;
};

export function PaymentWorkspace({
  restaurant,
  supplierId,
  payable,
}: {
  restaurant: { id: string; name: string };
  supplierId: string;
  payable: Payable;
}) {
  const prefix = useId();
  const rows: Row[] = useMemo(
    () =>
      [
        ...payable.invoices.map((i) => ({ ...i, observed: false })),
        ...payable.observed.map((o) => ({
          ...o,
          due_state: "none" as const,
          observed: true,
        })),
      ].sort((a, b) => a.due_on.localeCompare(b.due_on)),
    [payable],
  );
  const [selected, setSelected] = useState<Record<string, boolean>>({});
  const [lines, setLines] = useState<OrderLine[]>(() => [preset(emptyLine(), payable)]);
  const [paidOn, setPaidOn] = useState(todayInArgentina());
  const [reason, setReason] = useState("");
  const [state, setState] = useState<ActionState>({});
  const [pending, startSaving] = useTransition();

  const companyAccounts = payable.company_accounts;
  const transferAccounts = payable.accounts.filter((a) => a.method === "transfer");
  const chosen = rows.filter((r) => selected[r.invoice_id]);
  const toPay = Math.round(chosen.reduce((s, r) => s + r.balance, 0) * 100) / 100;
  const total = Math.round(lines.reduce((s, l) => s + (readNumber(l.amount) ?? 0), 0) * 100) / 100;

  // Un medio nuevo arranca con la primera caja o cuenta del tipo que le toca y la primera cuenta del proveedor.
  function preset(line: OrderLine, p: Payable): OrderLine {
    const kind = accountKindFor(line.method);
    const own = p.company_accounts.find((a) => a.kind === kind);
    const theirs = p.accounts.find((a) => a.method === "transfer");
    return {
      ...line,
      companyAccountId: kind ? (own?.id ?? "") : "",
      supplierAccountId: needsSupplierAccount(line.method) ? (theirs?.id ?? "") : "",
    };
  }
  function setLine(i: number, patch: Partial<OrderLine>) {
    setLines((all) =>
      all.map((l, j) =>
        j === i ? (patch.method ? preset({ ...l, ...patch }, payable) : { ...l, ...patch }) : l,
      ),
    );
  }
  // Al elegir facturas, el importe de un solo medio se completa con lo que suman (se puede cambiar: pago parcial).
  function toggle(id: string, on: boolean) {
    const next = { ...selected, [id]: on };
    setSelected(next);
    const sum =
      Math.round(rows.filter((r) => next[r.invoice_id]).reduce((s, r) => s + r.balance, 0) * 100) /
      100;
    if (lines.length === 1) setLine(0, { amount: sum > 0 ? numberText(sum) : "" });
  }

  const split = distribute(total, chosen);
  const allocations = Object.fromEntries(
    chosen.map((r) => [r.invoice_id, numberText(split.allocations[r.invoice_id] ?? 0)]),
  );
  const check = checkAllocations(
    total > 0 ? total : null,
    allocations,
    Object.fromEntries(chosen.map((r) => [r.invoice_id, r.balance])),
  );
  const retained = 0;

  function submit() {
    const base = linesForBase(lines);
    const fields = paymentOrderSchema.safeParse({ paidOn, notes: "", reason });
    const problem =
      chosen.length === 0
        ? "Elegí qué facturas pagás."
        : !base.ok
          ? base.message
          : !check.ok
            ? check.message
            : !fields.success
              ? (fields.error.issues[0]?.message ?? "Revisá el pago.")
              : null;
    if (problem || !base.ok || !check.ok) {
      setState({ status: "bad", message: problem ?? "Revisá el pago." });
      return;
    }
    startSaving(async () => {
      try {
        const form = new FormData();
        form.set("restaurantId", restaurant.id);
        form.set("supplierId", supplierId);
        if (payable.payer) form.set("legalEntityId", payable.payer.id);
        form.set("paidOn", paidOn);
        form.set("notes", "");
        form.set("reason", reason);
        form.set("lines", JSON.stringify(base.lines));
        form.set("allocations", JSON.stringify(check.lines));
        // Si sale bien, la acción abre la orden de pago; si no, vuelve con el motivo.
        setState(await registerPaymentOrderAction(form));
      } catch (e) {
        if (e instanceof Error && e.message.includes("NEXT_REDIRECT")) throw e;
        setState({ status: "bad", message: "No pudimos registrar el pago: probá de nuevo." });
      }
    });
  }

  return (
    <div className="flex flex-col gap-4 desk:min-h-0 desk:flex-[1_1_0px] desk:flex-row">
      <section
        aria-label="Facturas para pagar"
        className="relative flex min-w-0 flex-col gap-2 desk:min-h-0 desk:flex-1 desk:overflow-y-auto"
      >
        {rows.length === 0 ? (
          <p className="text-sm text-ink-muted">Este proveedor no tiene facturas con saldo.</p>
        ) : (
          <ul className="flex flex-col divide-y divide-line rounded-sm border border-line">
            {rows.map((r) => {
              const locked = r.observed && !payable.can_pay_observed;
              const id = `${prefix}-f-${r.invoice_id}`;
              return (
                <li
                  key={r.invoice_id}
                  className={cn(
                    "flex items-start gap-3 px-3 py-2",
                    selected[r.invoice_id] && "bg-app",
                  )}
                >
                  <input
                    id={id}
                    type="checkbox"
                    className="mt-1 size-5 shrink-0 accent-primary"
                    checked={selected[r.invoice_id] ?? false}
                    disabled={locked}
                    onChange={(e) => toggle(r.invoice_id, e.target.checked)}
                  />
                  <label htmlFor={id} className="flex min-w-0 flex-1 flex-col text-sm text-ink">
                    <span className="font-medium [overflow-wrap:break-word]">
                      {r.label}
                      <span className="sr-only">
                        {" "}
                        saldo {formatMoney(r.balance)}
                        {locked ? ", observada: no podés pagarla" : ""}
                      </span>
                    </span>
                    <span className="flex flex-wrap items-center gap-2 tabular-nums">
                      Vence el {shortDate(r.due_on)}
                      {r.observed ? (
                        <Badge status="warn">Observada</Badge>
                      ) : (
                        <Badge status={DUE_LABELS[r.due_state].status}>
                          {DUE_LABELS[r.due_state].label}
                        </Badge>
                      )}
                    </span>
                    {r.observed ? (
                      <span className="text-bad-ink">
                        {r.observed_reason ?? "No pasó el control."}
                        {locked ? " La paga solo quien tiene el permiso mayor." : ""}
                      </span>
                    ) : null}
                  </label>
                  <span className="shrink-0 text-sm font-medium text-ink tabular-nums">
                    {formatMoney(r.balance)}
                  </span>
                </li>
              );
            })}
          </ul>
        )}
        {payable.credits.length > 0 ? (
          <p className="text-sm text-ink">
            Ya tiene {formatMoney(payable.credits.reduce((s, c) => s + c.unapplied, 0))} a cuenta de
            pagos anteriores. Las notas de crédito ya vienen descontadas.
          </p>
        ) : null}
      </section>

      <section
        aria-label="Pagar"
        className="flex flex-col gap-3 rounded-md border border-line bg-surface p-4 desk:min-h-0 desk:w-[400px] desk:shrink-0"
      >
        <h2 className="text-xl font-semibold text-ink">Pagar</h2>
        <div className="relative flex flex-col gap-3 desk:min-h-0 desk:flex-1 desk:overflow-y-auto">
          <ScrollFocus />
          {payable.payer ? (
            <p className="text-sm text-ink-muted">Paga {payable.payer.name}.</p>
          ) : (
            <p className="text-sm text-bad-ink">
              El local no tiene razón social: cargala en el Panel de control para poder pagar.
            </p>
          )}
          {companyAccounts.length === 0 && payable.payer ? (
            <p className="text-sm text-ink">
              {payable.payer.name} no tiene cajas ni cuentas cargadas: las carga quien administra el
              grupo.
            </p>
          ) : null}
          <ul aria-label="Medios de pago" className="flex flex-col gap-3">
            {lines.map((l, i) => (
              <li key={i} className="flex flex-col gap-3 rounded-sm border border-line p-3">
                <OrderLineFields
                  prefix={prefix}
                  i={i}
                  line={l}
                  count={lines.length}
                  companyAccounts={companyAccounts}
                  transferAccounts={transferAccounts}
                  setLine={setLine}
                  onRemove={() => setLines((all) => all.filter((_, j) => j !== i))}
                />
              </li>
            ))}
          </ul>
          {lines.length < 5 ? (
            <Button
              type="button"
              variant="outline"
              size="sm"
              className="self-start"
              onClick={() => setLines((all) => [...all, preset(emptyLine("own_check"), payable)])}
            >
              <Plus aria-hidden="true" />
              Pagar parte con otro medio
            </Button>
          ) : null}
          <Field id={`${prefix}-fecha`} label="Fecha del pago" required>
            <DateInput max={todayInArgentina()} value={paidOn} onChange={setPaidOn} />
          </Field>
          <dl className="flex flex-col gap-1 text-sm tabular-nums">
            <div className="flex justify-between gap-2">
              <dt className="text-ink-muted">Facturas elegidas</dt>
              <dd className="text-ink">
                {chosen.length} · {formatMoney(toPay)}
              </dd>
            </div>
            <div className="flex justify-between gap-2">
              <dt className="text-ink-muted">Retenciones</dt>
              <dd className="text-ink">{formatMoney(retained)}</dd>
            </div>
            <div className="flex justify-between gap-2" aria-live="polite">
              <dt className="text-ink-muted">Queda a cuenta</dt>
              <dd className="text-ink">{check.ok ? formatMoney(check.left) : "—"}</dd>
            </div>
            <div className="flex justify-between gap-2">
              <dt className="text-ink-muted">Total de la orden</dt>
              <dd className="text-base font-semibold text-ink">{formatMoney(total)}</dd>
            </div>
          </dl>
          <Field id={`${prefix}-motivo`} label="Motivo" hint="Queda en el historial." required>
            <Textarea
              rows={2}
              maxLength={500}
              value={reason}
              onChange={(e) => setReason(e.target.value)}
            />
          </Field>
          <FormNotice state={state} />
        </div>
        <Button type="button" disabled={pending || !payable.payer} onClick={submit}>
          {pending ? "Registrando…" : "Pagar y generar la orden de pago"}
        </Button>
      </section>
    </div>
  );
}
