// Qué está mal o hay que mirar en una factura, y cómo se corrige (pedido de Joaco, 2027-01-02; como la receta,
// ADR-0097). Solo cuentas y textos: lo que pasa o no lo decide la base (purchasing.check_invoice).
import { isFiscal, readNumber, type CheckRow, type InvoiceDraft } from "@/lib/invoices";

export type InvoiceIssueTarget = "foto" | "datos" | "lineas";
export type InvoiceIssue = {
  id: string;
  severity: "error" | "warn";
  title: string;
  // Qué pasa, en una o dos frases.
  detail: string;
  // De qué renglones o avisos se trata.
  items: string[];
  // Cómo se corrige.
  how: string;
  link?: { label: string; href: string };
  // Un tramo de la misma ficha (solo para quien edita).
  target?: { label: string; to: InvoiceIssueTarget };
};

export type InvoiceIssueInput = {
  draft: InvoiceDraft;
  checks: CheckRow[];
  photos: number;
  legalEntityTaxId: string | null;
  orders: { id: string; number: string }[];
  supplierId: string;
  aiNotes: { campo: string; motivo: string }[];
  // Qué puede hacer la persona: sin esto no se ofrece el botón ni el enlace.
  canEdit: boolean;
  canMap: boolean;
  canSeeOrders: boolean;
  canSeeSuppliers: boolean;
};

const digits = (v: string) => v.replace(/\D/g, "");

export function invoiceIssues(input: InvoiceIssueInput): InvoiceIssue[] {
  const { draft, checks, canEdit } = input;
  const issues: InvoiceIssue[] = [];
  const add = (issue: InvoiceIssue) => {
    if (!canEdit) delete issue.target;
    issues.push(issue);
  };
  const name = (lineId: string) => draft.lines.find((l) => l.id === lineId)?.raw_name ?? "Renglón";
  const toLines = { label: "Ir a los renglones", to: "lineas" } as const;
  const toHeader = { label: "Ir a los datos", to: "datos" } as const;
  const controlled = checks.length > 0;
  const header = draft.header;
  const fiscal = isFiscal(header.invoice_class as Parameters<typeof isFiscal>[0]);
  const merchandise = draft.lines.filter(
    (l) => l.line_class === "product" || l.line_class === "free_of_charge",
  );

  // Lo que frena «Controlar».
  if (input.photos === 0)
    add({
      id: "photo",
      severity: "error",
      title: "Falta la foto de la factura",
      detail: "Sin la foto o el PDF no se puede controlar.",
      items: [],
      how: "Subila en «Factura escaneada».",
      target: { label: "Ir a la factura escaneada", to: "foto" },
    });
  if (draft.lines.length === 0)
    add({
      id: "lines",
      severity: "error",
      title: "La factura no tiene renglones",
      detail: "Sin renglones no se puede controlar.",
      items: [],
      how: "Sumá lo que dice el papel, renglón por renglón.",
      target: toLines,
    });
  if (fiscal && !header.authorization_code.trim())
    add({
      id: "cae",
      severity: "error",
      title: "Falta el CAE",
      detail: "Una factura fiscal lleva su autorización (CAE, CAI o CAEA) para controlarla.",
      items: [],
      how: "Copiá los 14 números del pie del papel en «N.º de autorización» y guardá.",
      target: toHeader,
    });
  const noPrice = merchandise.filter(
    (l) => l.line_class === "product" && !((readNumber(l.unit_price) ?? 0) > 0),
  );
  if (noPrice.length > 0)
    add({
      id: "no-price",
      severity: "error",
      title: "Renglones sin precio",
      detail: "Con el precio en cero no se puede dar por conforme.",
      items: noPrice.map((l) => l.raw_name),
      how: "Escribí el precio que dice el papel y guardá. Si fue un regalo, va como bonificado.",
      target: toLines,
    });

  const unmapped = (items: string[]) =>
    add({
      id: "mapping",
      severity: "error",
      title: "Artículos sin reconocer",
      detail: "El sistema no sabe qué materia prima son, así que no puede comparar ni costear.",
      items,
      how: "El chef dice qué materia prima es cada uno. Después, «Controlar» de nuevo.",
      link: input.canMap
        ? { label: "Ir a los artículos sin mapear", href: "/materias-primas/sin-mapear" }
        : undefined,
    });
  const legalEntity = (detail: string, missingEntity: boolean) =>
    add({
      id: "legal",
      severity: "error",
      title: "La razón social no coincide",
      detail,
      items: [],
      how: missingEntity
        ? "La razón social del local la carga Dirección, en la ficha del local."
        : "Revisá el CUIT del receptor contra el papel. Si el papel dice otra razón social, pedile al proveedor la factura bien hecha.",
      target: missingEntity ? undefined : toHeader,
    });
  const recipients = input.orders.map((o) => o.number).join(" · ");

  if (!controlled) {
    // Antes de controlar: lo que el control va a marcar. La base manda.
    const unknown = merchandise.filter((l) => !l.purchase_product_id);
    if (unknown.length > 0) unmapped(unknown.map((l) => l.raw_name));
    if (fiscal) {
      if (!input.legalEntityTaxId) legalEntity("El local no tiene razón social cargada.", true);
      else if (!header.receiver_tax_id.trim()) legalEntity("Falta el CUIT del receptor.", false);
      else if (digits(header.receiver_tax_id) !== digits(input.legalEntityTaxId))
        legalEntity("El CUIT del receptor no es el del local.", false);
    }
    if ((readNumber(header.total_amount) ?? 0) === 0)
      add({
        id: "no-total",
        severity: "error",
        title: "Faltan los totales",
        detail: "El pie de la factura está en cero.",
        items: [],
        how: "Copiá neto, IVA, percepciones y total del papel, y guardá.",
        target: toLines,
      });
    if (input.orders.length === 0)
      add({
        id: "order",
        severity: "warn",
        title: "Sin orden de compra",
        detail: "No hay contra qué comparar las cantidades.",
        items: [],
        how: "Después de controlar, la da por conforme otra persona, distinta de quien la cargó.",
      });
  } else {
    const failed = checks.filter((c) => !c.passed);
    const ofLines = (kind: CheckRow["kind"]) =>
      failed.filter((c) => c.kind === kind && c.lineId !== null);
    const itemText = (c: CheckRow) => `${name(c.lineId ?? "")}: ${c.explanation}`;

    const mapping = ofLines("mapping");
    if (mapping.length > 0) unmapped(mapping.map((c) => name(c.lineId ?? "")));

    const own = (kind: CheckRow["kind"]) =>
      failed.filter((c) => c.kind === kind && c.lineId === null);
    // Las notas que cubren la diferencia: ya no se pide otra. Sin cubrir, su cuenta va en el punto de la diferencia.
    const covered = checks.some((c) => c.kind === "notes" && c.passed);
    const notesSum = covered
      ? ""
      : own("notes")
          .map((c) => " " + c.explanation)
          .join("");

    const quantity = covered ? [] : ofLines("quantity");
    if (quantity.length > 0)
      add({
        id: "quantity",
        severity: "error",
        title: "La cantidad no es la recibida",
        detail: `Lo facturado no coincide con lo que se recibió${recipients ? ` (${recipients})` : ""}.${notesSum}`,
        items: quantity.map(itemText),
        how: "Si el renglón está mal copiado, corregilo y guardá. Si el proveedor facturó de más, agregá su nota de crédito, con foto, en «Controles y notas».",
        link:
          input.canSeeOrders && input.orders[0]
            ? {
                label: "Ver lo recibido",
                href: `/compras/ordenes/${input.orders[0].id}?seccion=recepcion`,
              }
            : undefined,
        target: toLines,
      });

    const price = ofLines("price");
    const different = covered ? [] : price.filter((c) => c.expected !== null);
    const withoutList = price.filter((c) => c.expected === null);
    const supplierLink = input.canSeeSuppliers
      ? { label: "Ver la lista del proveedor", href: `/proveedores/${input.supplierId}` }
      : undefined;
    if (different.length > 0)
      add({
        id: "price",
        severity: "error",
        title: "El precio no es el de la lista",
        detail: `Lo facturado no coincide con la lista de precios vigente.${quantity.length > 0 ? "" : notesSum}`,
        items: different.map(itemText),
        how: "Si el renglón está mal copiado, corregilo. Si el precio cambió, cargá la lista nueva del proveedor. Si te cobraron de más, agregá la nota de crédito en «Controles y notas».",
        link: supplierLink,
        target: toLines,
      });
    if (withoutList.length > 0)
      add({
        id: "no-list",
        severity: "warn",
        title: "Sin lista de precios",
        detail: "No hay una lista aceptada a la fecha de la factura para comparar.",
        items: withoutList.map((c) => name(c.lineId ?? "")),
        how: "Cargá la lista del proveedor y controlá de nuevo, o que la dé por conforme otra persona.",
        link: supplierLink,
      });

    const totals = own("totals")[0];
    if (totals)
      add({
        id: "totals",
        severity: "error",
        title: "Los totales no cierran",
        detail: totals.explanation,
        items: [],
        how: "Compará renglón por renglón y el pie (IVA, internos, percepciones, descuento) contra el papel.",
        target: toLines,
      });
    const legal = own("legal_entity")[0];
    if (legal) legalEntity(legal.explanation, !input.legalEntityTaxId);
    const order = own("order")[0];
    if (order)
      add({
        id: "order",
        severity: "warn",
        title: "Sin orden de compra ni recepción",
        detail: "No hay contra qué comparar las cantidades.",
        items: [],
        how: "La da por conforme otra persona, distinta de quien la cargó.",
      });
    const notes = covered ? own("notes") : [];
    if (notes.length > 0)
      add({
        id: "notes",
        severity: "error",
        title: "Hace falta otra firma por las notas",
        detail: notes.map((c) => c.explanation).join(" "),
        items: [],
        how: "La da por conforme otra persona.",
      });
    // La doble firma de la lista de precios: viene como control de precio, sin renglón.
    const signature = own("price")[0];
    if (signature)
      add({
        id: "signature",
        severity: "error",
        title: "Hace falta otra firma",
        detail: signature.explanation,
        items: [],
        how: "La da por conforme otra persona.",
      });
  }

  // Los avisos de la lectura con IA, sin repetir lo que ya dice otro punto.
  const repeated: Record<string, string> = { cae: "cae", total: "totals" };
  const notes = input.aiNotes.filter((n) => {
    const id = repeated[n.campo];
    return !id || !issues.some((i) => i.id === id || (n.campo === "total" && i.id === "no-total"));
  });
  if (notes.length > 0)
    add({
      id: "reading",
      severity: "warn",
      title: "Dudas de la lectura con IA",
      detail: "Son datos que la IA no leyó bien o que no cierran.",
      items: notes.map((n) => n.motivo),
      how: "Comparalos con el papel, corregí lo que haga falta y guardá.",
      target: toHeader,
    });

  return issues.sort((a, b) => Number(a.severity === "warn") - Number(b.severity === "warn"));
}

// La franja: «2 errores y 1 cosa para revisar».
export function issuesSummary(issues: InvoiceIssue[]): string {
  const errors = issues.filter((i) => i.severity === "error").length;
  const warns = issues.length - errors;
  const parts = [
    errors > 0 ? `${errors} ${errors === 1 ? "error" : "errores"}` : "",
    warns > 0 ? `${warns} ${warns === 1 ? "cosa" : "cosas"} para revisar` : "",
  ];
  return parts.filter(Boolean).join(" y ");
}
