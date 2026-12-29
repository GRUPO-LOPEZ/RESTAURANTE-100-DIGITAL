import { cuitValido } from "./cuit.ts";
import { calcularFactura } from "./factura.ts";
import type { Propuesta } from "./lector.ts";

/**
 * Qué datos tiene que mirar la persona antes de guardar. Son controles con cuentas, sin IA: el modelo no da un
 * porcentaje de confianza confiable, así que se marca lo que falta o lo que no cierra.
 */
export interface Revision {
  campo:
    | "tipo"
    | "letra"
    | "cuit"
    | "razon_social"
    | "numero"
    | "fecha"
    | "vencimiento"
    | "total"
    | "cae"
    | "renglones"
    | "general";
  motivo: string;
}

/** `hoy` en formato AAAA-MM-DD, en hora argentina. */
export function queRevisar(p: Propuesta, hoy: string): Revision[] {
  const r: Revision[] = [];
  const falta = (campo: Revision["campo"], que: string) =>
    r.push({ campo, motivo: `No se leyó ${que}.` });
  const conCae = p.tipo === "factura" || p.tipo === "nota_credito" || p.tipo === "nota_debito";

  if (!p.tipo) falta("tipo", "el tipo de comprobante");
  if (!p.razon_social) falta("razon_social", "el proveedor");
  if (!p.cuit) falta("cuit", "el CUIT");
  else if (!cuitValido(p.cuit))
    r.push({ campo: "cuit", motivo: "El CUIT no es válido: no coincide el dígito verificador." });
  if (!p.fecha) falta("fecha", "la fecha");
  else if (p.fecha > hoy) r.push({ campo: "fecha", motivo: "La fecha es posterior a hoy." });
  if (p.fecha && p.vencimiento && p.vencimiento < p.fecha)
    r.push({ campo: "vencimiento", motivo: "El vencimiento es anterior a la fecha." });
  if (conCae) {
    if (!p.letra) falta("letra", "la letra");
    if (!p.punto_venta || !p.numero) falta("numero", "el número completo");
    if (!p.cae) falta("cae", "el CAE de 14 números");
  }
  if (!p.items.length) falta("renglones", "ningún renglón");

  if (!p.total) falta("total", "el total");
  else {
    // El neto impreso puede venir antes o después de la bonificación general: alcanza con que cierre de una forma.
    const cuenta = (total_impreso: number) =>
      calcularFactura({
        lineas: p.lineas,
        no_gravado: p.no_gravado,
        exento: p.exento,
        percepciones: p.percepciones,
        otros_impuestos: (p.otros_impuestos ?? 0) + (p.impuestos_internos ?? 0),
        total_impreso,
      }).errores;
    let errores = cuenta(p.total);
    if (errores.length && p.descuento) {
      const antes = cuenta(p.total + p.descuento);
      if (antes.length < errores.length) errores = antes;
    }
    for (const motivo of errores) r.push({ campo: "total", motivo });
  }
  // Cada renglón, y la suma de los renglones contra el neto (A) o el total (B y C).
  let suma = 0;
  p.items.forEach((it, i) => {
    const esperado = it.cantidad * it.precio_unitario * (1 - (it.bonificacion_pct ?? 0) / 100);
    const importe = it.subtotal ?? esperado;
    suma += importe;
    if (Math.abs(importe - esperado) > 1)
      r.push({
        campo: "renglones",
        motivo: `Renglón ${i + 1}: cantidad × precio no da su importe.`,
      });
  });
  const neto =
    p.letra === "A" || p.letra === "M"
      ? p.lineas.reduce((s, l) => s + l.neto, 0) + (p.no_gravado ?? 0) + (p.exento ?? 0)
      : p.total;
  if (
    p.items.length &&
    neto &&
    Math.abs(suma - (p.descuento ?? 0) - neto) > 1 &&
    Math.abs(suma - neto) > 1
  )
    r.push({ campo: "renglones", motivo: "Los renglones no suman el importe de la factura." });
  // Lo que anotó el propio modelo (algo borroso, tachado, una alícuota rara).
  for (const motivo of p.avisos) r.push({ campo: "general", motivo });
  // Tiene tope de tamaño en la base: las primeras 30, y se dice cuántas quedan.
  const tope = r.slice(0, 30).map((x) => ({ campo: x.campo, motivo: x.motivo.slice(0, 200) }));
  if (r.length > 30)
    tope.push({
      campo: "general",
      motivo: `Y ${r.length - 30} avisos más: revisá contra el papel.`,
    });
  return tope;
}
