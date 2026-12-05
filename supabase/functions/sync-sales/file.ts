// La fuente «archivo» (ADR-0077 y ADR-0079): ventas INVENTADAS, con la forma real de TapTapChef
// (docs/fases/fase-4-taptapchef-estructura.md), para las pruebas y para staging. Staging nunca llama a la API real: sus
// tiendas son de esta fuente y no tiene la clave. Todo sale siempre igual para la misma tienda y fecha de llegada (así
// se prueba que pedir dos veces no duplica): las ventas son de la noche anterior y llegan esa madrugada.
// Lo que trae para probar la 5B:
//   - renglones que suman su ticket, con un producto que no está en la carta web («Pasta del día», sin plato);
//   - dos turnos: el A siempre cierra; el B, uno de cada tres días, no (el informe dice $1.500 más);
//   - una factura del primer ticket y, con 6 tickets o más, una nota de crédito que anula el último;
//   - la carta web (productosweb) bajo la clave «productos», como la manda TapTapChef.
import type { SalesQuery, SalesResult, SalesSource } from "./source.ts";

const TYPES = ["salon", "salon", "salon", "delivery", "web"] as const;

type Product = { codigo: string; name: string; rubro: string; price: number; web: boolean };
// Los mismos códigos en todas las tiendas: el mapeo de un local sugiere el del otro.
export const FILE_PRODUCTS: readonly Product[] = [
  { codigo: "1001", name: "Spaghetti al fileto", rubro: "Pastas", price: 12_000, web: true },
  { codigo: "1002", name: "Ñoquis de papa", rubro: "Pastas", price: 11_000, web: true },
  { codigo: "1003", name: "Ravioles de ricota", rubro: "Pastas", price: 13_000, web: true },
  { codigo: "1004", name: "Lasaña bolognesa", rubro: "Pastas", price: 14_000, web: true },
  { codigo: "1005", name: "Tiramisú de la casa", rubro: "Postres", price: 6_000, web: true },
  { codigo: "1006", name: "Agua mineral", rubro: "Bebidas", price: 2_500, web: true },
  { codigo: "1099", name: "Pasta del día", rubro: "Pastas", price: 10_000, web: false },
];

function previousDay(iso: string): string {
  const d = new Date(`${iso}T12:00:00Z`);
  d.setUTCDate(d.getUTCDate() - 1);
  return d.toISOString().slice(0, 10);
}

// Un número estable para la tienda y la fecha: la misma consulta devuelve lo mismo.
function seedOf(text: string): number {
  let h = 7;
  for (const ch of text) h = (h * 31 + ch.charCodeAt(0)) % 100_003;
  return h;
}

type Row = Record<string, unknown>;
type Day = { tickets: Row[]; ventas: Row[]; turnos: Row[]; fiscales: Row[] };

const compact = (iso: string) => iso.replaceAll("-", "");

// El turno de un ticket: A los pares, B los impares. El id lleva la fecha de llegada, para poder pedirlo por turno.
export function fileShiftId(date: string, ticketIndex: number): string {
  return `${compact(date)}${ticketIndex % 2 === 0 ? "A" : "B"}`;
}

export function fileDay(store: string, date: string): Day {
  const seed = seedOf(`${store}|${date}`);
  const count = 4 + (seed % 5);
  const day = previousDay(date);
  const uploaded = `${date}T01:05:00-03:00`;
  const tickets: Row[] = [];
  const ventas: Row[] = [];
  for (let i = 0; i < count; i++) {
    const minutes = 20 * 60 + 10 + i * 23;
    const hh = String(Math.floor(minutes / 60) % 24).padStart(2, "0");
    const mm = String(minutes % 60).padStart(2, "0");
    const at = `${day}T${hh}:${mm}:00-03:00`;
    const tipo = TYPES[(seed + i) % TYPES.length] ?? "salon";
    const covers = tipo === "salon" ? 1 + ((seed + i) % 4) : 1;
    const ticketid = `${store}-${compact(date)}-${i + 1}`;
    const turnoid = fileShiftId(date, i);
    let total = 0;
    const lines = 1 + ((seed + i) % 3);
    for (let j = 0; j < lines; j++) {
      const p = FILE_PRODUCTS[(seed + i * 3 + j) % FILE_PRODUCTS.length] ?? FILE_PRODUCTS[0]!;
      const qty = 1 + ((seed + j) % 2);
      total += qty * p.price;
      ventas.push({
        groupid: store,
        uploaddate: uploaded,
        orderdate: at,
        turnoid,
        mesaname: tipo === "salon" ? `Mesa ${1 + ((seed + i) % 12)}` : "",
        tiponame: tipo,
        productocode: p.codigo,
        productoname: p.name,
        cantidad: qty,
        unitario: p.price,
        total: qty * p.price,
        ticketid,
        rubroname: p.rubro,
        headid: `${ticketid}-H1`,
        bodyid: `${ticketid}-${j + 1}`,
        tienda: store,
      });
    }
    tickets.push({
      groupid: store,
      ticketid,
      ticketdate: at,
      uploaddate: uploaded,
      turnoid,
      mesaname: tipo === "salon" ? `Mesa ${1 + ((seed + i) % 12)}` : "",
      tiponame: tipo,
      total,
      comensales: covers,
      factura: "",
      tienda: store,
    });
  }
  const sum = (shift: string) =>
    tickets.filter((t) => t.turnoid === shift).reduce((a, t) => a + Number(t.total), 0);
  const shiftA = fileShiftId(date, 0);
  const shiftB = fileShiftId(date, 1);
  const turnos: Row[] = [shiftA, shiftB].map((id, k) => ({
    turnoid: id,
    desde: `${day}T${k === 0 ? "19:00" : "21:30"}:00-03:00`,
    hasta: `${day}T${k === 0 ? "21:29" : "23:59"}:00-03:00`,
    uploaddate: uploaded,
    createdate: uploaded,
    info: {
      sales: {
        totalmonto: sum(id) + (k === 1 && seed % 3 === 0 ? 1_500 : 0),
        salonseats: tickets
          .filter((t) => t.turnoid === id && t.tiponame === "salon")
          .reduce((a, t) => a + Number(t.comensales), 0),
      },
    },
  }));
  const fiscal = (type: string, n: number, t: Row, total: number): Row => ({
    groupid: store,
    uploaddate: uploaded,
    fiscaldate: t.ticketdate,
    turnoid: t.turnoid,
    codigocte: type,
    factura: `0003-${String(seed * 10 + n).padStart(8, "0")}`,
    totalneto: Math.round((total / 1.21) * 100) / 100,
    totaliva: Math.round((total - total / 1.21) * 100) / 100,
    total,
    ticketid: t.ticketid,
    cae: `7${String(seed).padStart(13, "0")}`,
    caefecha: date,
  });
  const fiscales: Row[] = [];
  const first = tickets[0];
  const last = tickets[tickets.length - 1];
  if (first) fiscales.push(fiscal("FCB", 1, first, Number(first.total)));
  if (last && tickets.length >= 6) fiscales.push(fiscal("NCB", 2, last, -Number(last.total)));
  return { tickets, ventas, turnos, fiscales };
}

export function fileTickets(store: string, date: string): Row[] {
  return fileDay(store, date).tickets;
}

// productosweb: la carta web (sin la «Pasta del día», que solo aparece en las ventas).
export function fileProducts(): Row[] {
  return FILE_PRODUCTS.filter((p) => p.web).map((p) => ({
    rubro: p.rubro,
    codigo: p.codigo,
    name: p.name,
    price: p.price,
    price2: 0,
    comments: "",
    enabled: true,
    ventasinprecio: false,
  }));
}

export function fileSource(): SalesSource {
  return {
    async fetch(query: SalesQuery): Promise<SalesResult> {
      const ok = (payload: Record<string, unknown>): SalesResult => ({
        result: "ok",
        httpStatus: 200,
        payload,
      });
      if (query.table === "productosweb") return ok({ productos: fileProducts() });
      if (query.table === "cobros") return ok({ cobros: [] });
      // Por turno: el de esa fecha de llegada (los ids llevan la fecha).
      const shiftDate = query.shift?.match(/^(\d{4})(\d{2})(\d{2})[AB]$/);
      const date = shiftDate ? `${shiftDate[1]}-${shiftDate[2]}-${shiftDate[3]}` : query.date;
      if (!date) return ok({ [query.table]: [] });
      const rows = fileDay(query.store, date)[query.table];
      return ok({
        [query.table]: query.shift ? rows.filter((r) => r.turnoid === query.shift) : rows,
      });
    },
  };
}
