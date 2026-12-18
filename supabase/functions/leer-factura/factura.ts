/**
 * La aritmética de una factura de proveedor, solo lo que usa el lector para controlar lo que leyó la IA.
 * Pura (sin red ni base). El total que vale lo vuelve a calcular la base al guardar la factura (purchasing.save_invoice):
 * esto solo avisa «Revisar» cuando lo leído no cierra.
 * - IVA = neto de cada alícuota x alícuota. Si el impreso difiere hasta $1, vale el impreso.
 * - Total = netos + no gravado + exento + IVA + percepciones + otros impuestos.
 * (Viene del paquete de Imanol, ADR-0087.)
 */

export const ALICUOTAS = [0, 2.5, 5, 10.5, 21, 27] as const;

export const TIPOS_COMPROBANTE = [
  "factura",
  "nota_debito",
  "nota_credito",
  "ticket",
  "otro",
] as const;
export type TipoComprobante = (typeof TIPOS_COMPROBANTE)[number];

export const LETRAS = ["A", "B", "C", "M", "E", "X"] as const;
export type Letra = (typeof LETRAS)[number];

/** Cuánto se aceptan de diferencia entre el IVA impreso y el calculado. */
export const TOLERANCIA_IVA = 1;
/** Y entre el total impreso y la suma. */
export const TOLERANCIA_TOTAL = 1;

export interface LineaIva {
  alicuota: number;
  neto: number;
  /** El IVA impreso en el comprobante. Si no viene, se calcula. */
  iva?: number | null;
}

export interface Percepcion {
  /** Id del régimen, si se eligió del catálogo. */
  regimen_id?: string | null;
  descripcion: string;
  importe: number;
}

export interface CabeceraImportes {
  lineas: LineaIva[];
  no_gravado?: number;
  exento?: number;
  percepciones?: Percepcion[];
  otros_impuestos?: number;
  /** El total impreso, para controlar contra la suma. */
  total_impreso?: number | null;
}

export interface Calculo {
  neto_gravado: number;
  iva_total: number;
  percepciones_total: number;
  total: number;
  /** Las líneas con el IVA que vale (impreso si está dentro de la tolerancia, si no el calculado). */
  lineas: { alicuota: number; neto: number; iva: number }[];
  errores: string[];
}

export const redondear = (n: number) => Math.round((n + Number.EPSILON) * 100) / 100;
const num = (n: unknown) => (typeof n === "number" && Number.isFinite(n) ? n : 0);

/** IVA de una alícuota, redondeado a centavos. */
export function ivaDe(neto: number, alicuota: number): number {
  return redondear((num(neto) * num(alicuota)) / 100);
}

export function calcularFactura(c: CabeceraImportes): Calculo {
  const errores: string[] = [];
  const lineas = (c.lineas ?? [])
    .filter((l) => num(l.neto) !== 0 || num(l.iva) !== 0)
    .map((l) => {
      const neto = redondear(num(l.neto));
      const calculado = ivaDe(neto, l.alicuota);
      let iva = calculado;
      if (l.iva !== null && l.iva !== undefined && Number.isFinite(l.iva)) {
        if (Math.abs(redondear(l.iva) - calculado) > TOLERANCIA_IVA) {
          errores.push(
            `El IVA ${l.alicuota}% impreso (${redondear(l.iva)}) no coincide con ${calculado} (neto × alícuota).`,
          );
        } else iva = redondear(l.iva);
      }
      if (!(ALICUOTAS as readonly number[]).includes(l.alicuota))
        errores.push(`La alícuota ${l.alicuota}% no existe.`);
      if (neto < 0)
        errores.push("Un neto no puede ser negativo: las notas de crédito se cargan en positivo.");
      return { alicuota: l.alicuota, neto, iva };
    });
  const alicuotasRepetidas = lineas
    .map((l) => l.alicuota)
    .filter((a, i, arr) => arr.indexOf(a) !== i);
  if (alicuotasRepetidas.length)
    errores.push(
      `La alícuota ${alicuotasRepetidas[0]}% está dos veces: va una línea por alícuota.`,
    );

  const percepciones = (c.percepciones ?? []).filter((p) => num(p.importe) !== 0);
  for (const p of percepciones) {
    if (num(p.importe) < 0) errores.push("Una percepción no puede ser negativa.");
    if (!p.descripcion?.trim() && !p.regimen_id) errores.push("Falta decir qué percepción es.");
  }
  const otros = redondear(num(c.otros_impuestos));
  const noGravado = redondear(num(c.no_gravado));
  const exento = redondear(num(c.exento));
  if (otros < 0 || noGravado < 0 || exento < 0) errores.push("Ningún importe puede ser negativo.");

  const neto_gravado = redondear(lineas.reduce((s, l) => s + l.neto, 0));
  const iva_total = redondear(lineas.reduce((s, l) => s + l.iva, 0));
  const percepciones_total = redondear(percepciones.reduce((s, p) => s + num(p.importe), 0));
  const total = redondear(
    neto_gravado + noGravado + exento + iva_total + percepciones_total + otros,
  );

  if (total <= 0) errores.push("El total tiene que ser mayor a cero.");
  if (
    c.total_impreso !== null &&
    c.total_impreso !== undefined &&
    Number.isFinite(c.total_impreso)
  ) {
    if (Math.abs(redondear(c.total_impreso) - total) > TOLERANCIA_TOTAL) {
      errores.push(
        `La suma da ${total} y el comprobante dice ${redondear(c.total_impreso)}: revisá los importes.`,
      );
    }
  }
  return { neto_gravado, iva_total, percepciones_total, total, lineas, errores };
}
