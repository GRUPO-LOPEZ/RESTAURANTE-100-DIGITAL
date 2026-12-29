import type { Uso } from "./leerConIA.ts";

// La lectura de mentira: una factura INVENTADA, siempre la misma, sin llamar a ninguna IA ni gastar nada. index.ts solo
// la usa en la máquina de desarrollo y cuando no hay clave de la API (staging y producción sin clave contestan «no
// configurado»). Sirve para probar de punta a punta el alta, la pantalla partida y los «Revisar».
const FACTURA_INVENTADA = {
  es_comprobante: true,
  motivo: "",
  tipo: "factura",
  letra: "A",
  emisor_razon_social: "Proveedor de Ejemplo SA",
  emisor_cuit: "30-12345678-1",
  punto_venta: "00003",
  numero: "00001234",
  fecha_emision: "2026-12-10",
  fecha_vencimiento: "",
  neto_gravado: 1000,
  no_gravado: 0,
  exento: 0,
  iva: [{ alicuota: 21, base: 1000, importe: 210 }],
  percepciones: [{ detalle: "IIBB CABA", importe: 30, tipo: "iibb", jurisdiccion: "CABA" }],
  receptor_cuit: "",
  cae_vencimiento: "2026-12-20",
  numero_pedido: "",
  impuestos_internos: 0,
  descuento: 0,
  otros_impuestos: 0,
  total: 1240,
  cae: "86450123456789",
  remitos: [],
  renglones: [
    {
      codigo: "A1",
      descripcion: "Harina 000",
      cantidad: 10,
      unidad: "kg",
      precio_unitario: 100,
      subtotal: 1000,
      alicuota: 21,
      bonificacion_pct: 0,
      clase: "mercaderia",
    },
  ],
  dudas: "El vencimiento no figura en el comprobante (lectura de mentira).",
};

export function lecturaDeMentira(): { texto: string; uso: Uso } {
  return {
    texto: JSON.stringify(FACTURA_INVENTADA),
    uso: { modelo: "lectura-de-mentira", entrada: 0, salida: 0, usd: 0 },
  };
}
