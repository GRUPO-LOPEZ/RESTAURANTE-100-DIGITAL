// La fuente «archivo» (ADR-0077): ventas INVENTADAS, con la forma de la API, para las pruebas y para staging. Staging
// nunca llama a la API real: sus tiendas son de esta fuente y no tiene la clave. Los tickets salen siempre iguales para
// la misma tienda y fecha (así se prueba que pedir dos veces no duplica): llegan esa madrugada y son de la noche
// anterior. Las otras tablas vuelven vacías hasta conocer su estructura (5B).
import type { SalesQuery, SalesResult, SalesSource } from "./source.ts";

const TYPES = ["Salon", "Salon", "Salon", "Delivery", "Take away"] as const;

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

export function fileTickets(store: string, date: string): Record<string, unknown>[] {
  const seed = seedOf(`${store}|${date}`);
  const count = 4 + (seed % 5);
  const day = previousDay(date);
  return Array.from({ length: count }, (_, i) => {
    const minutes = 20 * 60 + 10 + i * 23;
    const hh = String(Math.floor(minutes / 60) % 24).padStart(2, "0");
    const mm = String(minutes % 60).padStart(2, "0");
    const tipo = TYPES[(seed + i) % TYPES.length] ?? "Salon";
    const covers = tipo === "Salon" ? 1 + ((seed + i) % 4) : 1;
    return {
      groupid: store,
      ticketid: `${store}-${date.replaceAll("-", "")}-${i + 1}`,
      ticketdate: `${day}T${hh}:${mm}:00-03:00`,
      uploaddate: `${date}T01:05:00-03:00`,
      mesaname: tipo === "Salon" ? `Mesa ${1 + ((seed + i) % 12)}` : "",
      tiponame: tipo,
      total: covers * (12_000 + ((seed * (i + 3)) % 9) * 1_000),
      comensales: covers,
      factura: "",
    };
  });
}

export function fileSource(): SalesSource {
  return {
    async fetch(query: SalesQuery): Promise<SalesResult> {
      if (query.table === "tickets" && query.date)
        return {
          result: "ok",
          httpStatus: 200,
          payload: { tickets: fileTickets(query.store, query.date) },
        };
      return { result: "ok", httpStatus: 200, payload: { [query.table]: [] } };
    },
  };
}
