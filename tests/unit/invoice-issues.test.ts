import { describe, expect, it } from "vitest";

import { invoiceIssues, issuesSummary, type InvoiceIssueInput } from "@/lib/invoice-issues";
import type { CheckRow, InvoiceDraft, LineDraft } from "@/lib/invoices";

const line = (over: Partial<LineDraft> = {}): LineDraft => ({
  key: "l1",
  id: "l1",
  line_class: "product",
  purchase_product_id: "p1",
  purchase_order_line_id: null,
  product: "Tomate",
  raw_name: "Tomate perita",
  supplier_sku: "",
  units: "",
  billed_quantity: "2",
  list_price: null,
  bonus1_pct: 0,
  bonus2_pct: 0,
  bonus_per_unit_amount: 0,
  unit_price: "937",
  vat_rate: "10.5",
  is_exempt: false,
  internal_tax_amount: "0",
  by_weight: false,
  ...over,
});

const draft = (lines = [line()], header: Partial<InvoiceDraft["header"]> = {}): InvoiceDraft => ({
  header: {
    invoice_class: "invoice_a",
    point_of_sale: "1",
    number: "10",
    authorization_kind: "cae",
    authorization_code: "75000000000099",
    issuer_tax_id: "30-71000000-1",
    receiver_tax_id: "30-70000000-2",
    issued_on: "2027-01-02",
    due_on: "",
    net_amount: "1874",
    exempt_amount: "0",
    vat_amount: "196,77",
    internal_tax_amount: "0",
    perception_amount: "0",
    discount_amount: "0",
    rounding_amount: "0",
    total_amount: "2070,77",
    ...header,
  },
  lines,
  taxes: [],
});

const input = (over: Partial<InvoiceIssueInput> = {}): InvoiceIssueInput => ({
  draft: draft(),
  checks: [],
  photos: 1,
  legalEntityTaxId: "30700000002",
  orders: [{ id: "o1", number: "PAR-0005" }],
  supplierId: "s1",
  aiNotes: [],
  canEdit: true,
  canMap: true,
  canSeeOrders: true,
  canSeeSuppliers: true,
  ...over,
});

const check = (over: Partial<CheckRow>): CheckRow => ({
  kind: "price",
  lineId: "l1",
  passed: false,
  explanation: "La lista dice $ 937,00 y la factura $ 940,00.",
  expected: 937,
  actual: 940,
  ...over,
});

const ids = (over: Partial<InvoiceIssueInput>) => invoiceIssues(input(over)).map((i) => i.id);

describe("qué hay que corregir en una factura", () => {
  it("una factura completa no muestra nada", () => {
    expect(ids({})).toEqual([]);
  });

  it("antes de controlar, avisa lo que lo frenaría", () => {
    const found = ids({
      photos: 0,
      draft: draft([line({ purchase_product_id: null, unit_price: "0" })], {
        authorization_code: "",
        receiver_tax_id: "",
        total_amount: "0",
      }),
    });
    expect(found).toEqual(["photo", "cae", "no-price", "mapping", "legal", "no-total"]);
    expect(ids({ draft: draft([]) })).toEqual(["lines"]);
    expect(ids({ orders: [] })).toEqual(["order"]);
  });

  it("después de controlar, explica cada control que no pasó, con su renglón", () => {
    const issues = invoiceIssues(
      input({
        checks: [
          check({}),
          check({ kind: "quantity", explanation: "Facturaron 3 y se recibieron 2." }),
          check({ kind: "totals", lineId: null, expected: null }),
          check({ kind: "order", lineId: null, expected: null }),
          check({ kind: "price", passed: true }),
        ],
      }),
    );
    expect(issues.map((i) => i.id)).toEqual(["quantity", "price", "totals", "order"]);
    expect(issues[3]?.severity).toBe("warn");
    expect(issues[0]?.items).toEqual(["Tomate perita: Facturaron 3 y se recibieron 2."]);
    expect(issues[0]?.link?.href).toBe("/compras/ordenes/o1?seccion=recepcion");
    expect(issues[1]?.link?.href).toBe("/proveedores/s1");
  });

  it("sin lista de precios es algo para revisar, y la doble firma un error", () => {
    const issues = invoiceIssues(
      input({
        checks: [
          check({ expected: null }),
          check({ lineId: null, expected: null, explanation: "La lista la cargó quien controla." }),
        ],
      }),
    );
    expect(issues.map((i) => [i.id, i.severity])).toEqual([
      ["signature", "error"],
      ["no-list", "warn"],
    ]);
    expect(issuesSummary(issues)).toBe("1 error y 1 cosa para revisar");
  });

  it("con notas que cubren la diferencia no pide otra, y sin cubrir no la repite", () => {
    const notes = { kind: "notes" as const, lineId: null, expected: 6, actual: 6 };
    expect(ids({ checks: [check({}), check({ ...notes, passed: true }), check(notes)] })).toEqual([
      "notes",
    ]);
    const issues = invoiceIssues(
      input({
        checks: [check({}), check({ ...notes, explanation: "Diferencia de $ 6,00." })],
      }),
    );
    expect(issues.map((i) => i.id)).toEqual(["price"]);
    expect(issues[0]?.detail).toContain("Diferencia de $ 6,00.");
  });

  it("no repite lo que ya dice otro punto con la lectura de la IA", () => {
    const issues = invoiceIssues(
      input({
        draft: draft([line()], { authorization_code: "" }),
        aiNotes: [
          { campo: "cae", motivo: "No se leyó el CAE." },
          { campo: "vencimiento", motivo: "No se leyó el vencimiento." },
        ],
      }),
    );
    expect(issues.map((i) => i.id)).toEqual(["cae", "reading"]);
    expect(issues[1]?.items).toEqual(["No se leyó el vencimiento."]);
  });

  it("quien solo lee no recibe botones de corrección, y sin permiso de mapear no hay enlace", () => {
    const issues = invoiceIssues(
      input({
        draft: draft([line({ purchase_product_id: null })], { authorization_code: "" }),
        canEdit: false,
        canMap: false,
      }),
    );
    expect(issues.every((i) => !i.target)).toBe(true);
    expect(issues.find((i) => i.id === "mapping")?.link).toBeUndefined();
  });
});
