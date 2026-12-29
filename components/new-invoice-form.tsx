"use client";

import { useEffect, useRef, useState, useTransition } from "react";

import { createInvoiceAction } from "@/app/compras/facturas/actions";
import { readInvoiceAction, type LecturaState } from "@/app/compras/facturas/lector";
import { FormNotice } from "@/components/form-notice";
import { Button } from "@/components/ui/button";
import { Checkbox } from "@/components/ui/checkbox";
import { Field } from "@/components/ui/field";
import { FileUpload } from "@/components/ui/file-upload";
import { Notice } from "@/components/ui/notice";
import { FormInput, FormSelect, ServerForm, useServerForm } from "@/components/ui/form";
import { SegmentedField } from "@/components/ui/segmented-field";
import { todayInArgentina } from "@/lib/forms/schemas";
import {
  INVOICE_CLASSES,
  OTHER_INVOICE_CLASSES,
  isFiscal,
  type InvoiceClass,
} from "@/lib/invoices";
import type { InvoiceableOrder } from "@/lib/invoices-data";
import { prepareUpload, uploadMessage } from "@/lib/photos";
import { normalizeCuit } from "@/lib/suppliers";

// Alta corta de una factura (ADR-0058; criterios 3 y 11 de Soy, ADR-0070): un modal sin scroll con el proveedor, el
// comprobante (los tres de siempre como botones y «Otro»), el punto de venta y el número, y la foto si está a mano. La
// fecha arranca en hoy y el CAE se carga en la ficha: la base lo exige al controlar, no al cargar. Las líneas salen
// solas de las órdenes recibidas del proveedor, con el precio de la lista. Lo usan el modal del listado y
// /compras/facturas/nueva.
const PICKS = [
  { value: "invoice_a", label: "Factura A" },
  { value: "invoice_b", label: "Factura B" },
  { value: "invoice_remito_a", label: "Factura-remito A" },
  { value: "other", label: "Otro" },
];

export function NewInvoiceForm({
  place,
  orders,
  suppliers,
  readWithAi: canRead = false,
}: {
  place: { id: string; name: string } | null;
  orders: InvoiceableOrder[];
  suppliers: { id: string; name: string; taxId: string | null }[];
  // Quien no puede leer con IA en este local no ve el botón (la base lo controla igual).
  readWithAi?: boolean;
}) {
  const form = useServerForm({ schema: "invoiceNew", action: createInvoiceAction });
  const fileInput = useRef<HTMLInputElement>(null);
  // Sube con cada foto nueva: una lectura que llega tarde, de la foto anterior, se descarta.
  const photoTurn = useRef(0);
  // Lo que viaja en campos ocultos va en estado de React: un input oculto con defaultValue vuelve a su valor en cada
  // render y pisaría lo que cargó la lectura. La fecha se sincroniza con el formulario, que la valida.
  const [hidden, setHidden] = useState({
    proposalId: "",
    authCode: "",
    issuedOn: todayInArgentina(),
  });
  const { setValue } = form.methods;
  useEffect(() => {
    setValue("issued_on", hidden.issuedOn);
  }, [hidden.issuedOn, setValue]);
  const [photoNote, setPhotoNote] = useState("");
  // Si la foto no sirve, el botón vuelve a «Subir foto o PDF»: que no muestre un archivo que no va a viajar.
  const [uploadKey, setUploadKey] = useState(0);
  const [reading, startReading] = useTransition();
  const [lectura, setLectura] = useState<LecturaState>({ status: "idle" });
  const supplierId = String(form.methods.watch("supplierId") ?? "");
  const pick = String(form.methods.watch("class_pick") ?? "invoice_a");
  const other = String(form.methods.watch("other_class") ?? "invoice_c");
  const invoiceClass = (pick === "other" ? other : pick) as InvoiceClass;
  if (!place)
    return (
      <p className="text-base text-ink">
        Elegí arriba, en «Local», dónde se recibió la mercadería.
      </p>
    );
  const fiscal = isFiscal(invoiceClass);
  const own = orders.filter((o) => o.supplierId === supplierId);
  // Primero los proveedores con órdenes recibidas para facturar.
  const withOrders = new Set(orders.map((o) => o.supplierId));
  const sorted = [...suppliers].sort(
    (a, b) =>
      Number(withOrders.has(b.id)) - Number(withOrders.has(a.id)) ||
      a.name.localeCompare(b.name, "es"),
  );

  // La foto se achica en el navegador y viaja con el formulario (la acción la sube después de crear la factura).
  async function choose(file: File | null) {
    setPhotoNote("");
    photoTurn.current += 1;
    // Otra foto, otra lectura: la anterior ya no corresponde.
    setLectura({ status: "idle" });
    setHidden((h) => ({ ...h, proposalId: "", authCode: "" }));
    const input = fileInput.current;
    if (!input) return;
    const box = new DataTransfer();
    if (file) {
      try {
        box.items.add(await prepareUpload(file));
      } catch (e) {
        setPhotoNote(
          `${uploadMessage(e, "No pudimos leer la foto: probá con otra.")} Si creás la factura así, queda sin foto y la subís después en la ficha.`,
        );
        setUploadKey((k) => k + 1);
      }
    }
    input.files = box.files;
  }

  // «Leer con la IA» (ADR-0087): manda la foto a la función de servidor y precarga lo que leyó. Se ve y se corrige: la
  // persona crea la factura recién cuando lo revisó.
  function readWithAi() {
    const file = fileInput.current?.files?.[0];
    if (!file || !place) {
      setLectura({ status: "bad", message: "Subí primero la foto o el PDF." });
      return;
    }
    const data = new FormData();
    data.set("restaurantId", place.id);
    data.set("file", file);
    startReading(async () => {
      const turn = photoTurn.current;
      const r = await readInvoiceAction(data);
      if (turn !== photoTurn.current) return;
      setLectura(r);
      if (r.status !== "ok") return;
      const p = r.propuesta;
      const set = (name: string, value: string) =>
        form.methods.setValue(name, value, { shouldDirty: true, shouldValidate: true });
      setHidden((h) => ({
        proposalId: r.proposalId ?? "",
        authCode: p.cae ?? "",
        issuedOn: p.fecha || h.issuedOn,
      }));
      const supplier = p.cuit
        ? suppliers.find((s) => s.taxId && normalizeCuit(s.taxId) === p.cuit)
        : null;
      if (supplier) set("supplierId", supplier.id);
      if (p.letra === "A" || p.letra === "B")
        set("class_pick", p.letra === "A" ? "invoice_a" : "invoice_b");
      if (p.punto_venta) set("point_of_sale", String(p.punto_venta).padStart(5, "0"));
      if (p.numero) set("number", String(p.numero).padStart(8, "0"));
    });
  }

  // Lo que la persona tiene que mirar: lo que marcó la lectura y lo que no se pudo completar solo.
  const avisos =
    lectura.status === "ok"
      ? [
          ...lectura.revisar.map((r) => r.motivo),
          ...(supplierId ? [] : ["No encontramos el proveedor: elegilo vos."]),
          ...(String(form.methods.watch("number") ?? "") ? [] : ["Falta el número."]),
        ]
      : [];

  // Con renglones leídos, al crear van esos y no los de la orden (ADR-0105).
  const count = (n: number, one: string, many: string) => `${n} ${n === 1 ? one : many}`;
  const lines = lectura.status === "ok" ? (lectura.propuesta.items?.length ?? 0) : 0;
  const taxes = lectura.status === "ok" ? (lectura.propuesta.percepciones?.length ?? 0) : 0;
  const read =
    lines === 0
      ? "No leyó renglones."
      : `Al crear se carga lo leído: ${count(lines, "renglón", "renglones")}${taxes > 0 ? ` y ${count(taxes, "percepción", "percepciones")}` : ""}.`;

  const received = (o: InvoiceableOrder) =>
    `${o.number}${o.partial ? " (recibida en parte)" : ""}${o.receivedOn ? ` · recibida el ${o.receivedOn.split("-").reverse().join("/")}` : ""}`;

  return (
    <ServerForm form={form} className="flex flex-col gap-4">
      <input type="hidden" name="restaurantId" value={place.id} />
      <input type="hidden" name="proposalId" value={hidden.proposalId} readOnly />
      <input type="hidden" name="authorization_code" value={hidden.authCode} readOnly />
      <input type="hidden" name="issued_on" value={hidden.issuedOn} readOnly />
      <FormSelect id="fc-nueva-proveedor" name="supplierId" label="Proveedor" required>
        <option value="">Elegí el proveedor</option>
        {sorted.map((s) => {
          const n = orders.filter((o) => o.supplierId === s.id).length;
          return (
            <option key={s.id} value={s.id}>
              {n > 0
                ? `${s.name} (${n === 1 ? "1 orden recibida" : `${n} órdenes recibidas`})`
                : s.name}
            </option>
          );
        })}
      </FormSelect>

      {supplierId ? (
        own.length === 1 && own[0] ? (
          <p className="text-sm text-ink">
            <input type="hidden" name="orderId" value={own[0].id} />
            Tiene la orden {received(own[0])}:{" "}
            {lines > 0 ? "los renglones leídos se asocian a ella." : "las líneas salen de ahí."}
          </p>
        ) : own.length > 1 ? (
          // Con muchas órdenes, la lista se desplaza adentro y el modal no crece (criterio 4).
          <fieldset className="relative flex max-h-40 flex-col gap-1 overflow-y-auto">
            <legend className="mb-1 text-sm font-medium text-ink">
              {lines > 0
                ? "Órdenes recibidas: los renglones leídos se asocian a las marcadas"
                : "Órdenes recibidas: las líneas salen de las que dejes marcadas"}
            </legend>
            {own.map((o) => (
              <Checkbox
                key={o.id}
                id={`fc-nueva-oc-${o.id}`}
                name="orderId"
                value={o.id}
                defaultChecked
                label={received(o)}
              />
            ))}
          </fieldset>
        ) : (
          <p className="text-sm text-ink">
            Sin órdenes recibidas para facturar. Queda sin orden (un flete, un servicio) y la da por
            conforme otra persona.
          </p>
        )
      ) : null}

      <div className="flex flex-wrap items-end gap-3">
        <SegmentedField
          id="fc-nueva-clase"
          name="class_pick"
          label="Comprobante"
          options={PICKS}
          defaultValue="invoice_a"
        />
        {pick === "other" ? (
          <FormSelect
            id="fc-nueva-otro"
            name="other_class"
            label="Qué comprobante"
            defaultValue="invoice_c"
            className="w-44"
          >
            {INVOICE_CLASSES.filter((c) => OTHER_INVOICE_CLASSES.includes(c.value)).map((c) => (
              <option key={c.value} value={c.value}>
                {c.label}
              </option>
            ))}
          </FormSelect>
        ) : (
          <input type="hidden" defaultValue="invoice_c" {...form.methods.register("other_class")} />
        )}
      </div>
      <div className="grid gap-4 sm:grid-cols-[8rem_1fr]">
        {fiscal ? (
          <FormInput
            id="fc-nueva-pv"
            name="point_of_sale"
            label="Punto de venta"
            inputMode="numeric"
            maxLength={5}
            required
          />
        ) : (
          <input type="hidden" name="point_of_sale" value="" />
        )}
        <FormInput
          id="fc-nueva-numero"
          name="number"
          label="Número"
          inputMode="numeric"
          maxLength={8}
          required
          hint="Sin el punto de venta ni guiones."
          className={fiscal ? undefined : "sm:col-span-2"}
        />
      </div>
      <div className="flex flex-col gap-1">
        <div className="flex flex-wrap items-end gap-2">
          <Field
            id="fc-nueva-foto"
            label="Foto o PDF de la factura"
            hint={canRead ? undefined : "Opcional: si no, subila en la ficha."}
          >
            <FileUpload
              key={uploadKey}
              accept="image/*,application/pdf"
              onFile={(f) => void choose(f)}
            />
          </Field>
          {canRead ? (
            <Button type="button" variant="outline" onClick={readWithAi} disabled={reading}>
              {reading ? "Leyendo…" : "Leer con la IA"}
            </Button>
          ) : null}
        </div>
        <input
          ref={fileInput}
          type="file"
          name="file"
          tabIndex={-1}
          aria-hidden="true"
          className="hidden"
        />
        {photoNote ? <Notice status="bad">{photoNote}</Notice> : null}
        {canRead ? (
          <>
            <div aria-live="polite">
              {reading ? (
                <p className="text-sm text-ink-muted">Leyendo… puede tardar hasta un minuto.</p>
              ) : null}
              {lectura.status === "bad" ? <Notice status="bad">{lectura.message}</Notice> : null}
              {lectura.status === "ok" ? (
                <Notice status={avisos.length > 0 ? "warn" : "ok"}>
                  {avisos.length > 0
                    ? `La leyó la IA. Revisá antes de crear: ${avisos.slice(0, 2).join(" ")}${avisos.length > 2 ? ` (y ${avisos.length - 2} más).` : ""} ${read}`
                    : `La leyó la IA y los datos cierran. Igual revisalos antes de crear. ${read}`}
                </Notice>
              ) : null}
            </div>
          </>
        ) : null}
      </div>
      {lectura.status === "ok" ? null : (
        <p className="text-sm text-ink-muted">
          La fecha arranca en hoy. La fecha del papel, el CAE y los totales se completan en la
          ficha.
        </p>
      )}
      <FormNotice state={form.state} />
      <Button type="submit" disabled={form.pending} className="w-full sm:w-auto sm:self-end">
        {form.pending ? "Creando…" : "Crear y abrir la factura"}
      </Button>
    </ServerForm>
  );
}
