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
    const c = calcularFactura({
      lineas: p.lineas,
      no_gravado: p.no_gravado,
      exento: p.exento,
      percepciones: p.percepciones,
      otros_impuestos: p.otros_impuestos,
      total_impreso: p.total,
    });
    for (const motivo of c.errores) r.push({ campo: "total", motivo });
  }
  // Lo que anotó el propio modelo (algo borroso, tachado, una alícuota rara).
  for (const motivo of p.avisos) r.push({ campo: "general", motivo });
  return r;
}
