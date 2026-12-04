// La «fuente de ventas» (ADR-0077): lo que la función de sincronización le pide a un POS, sin saber cuál es. Cambiar de
// POS es sumar otra implementación de SalesSource; la cola, lo crudo y la normalización no cambian.
// TypeScript puro, sin Deno ni red: se prueba con Vitest (tests/unit/sync-sales.test.ts).

export const POS_TABLES = [
  "turnos",
  "tickets",
  "ventas",
  "fiscales",
  "cobros",
  "productosweb",
] as const;
export type PosTable = (typeof POS_TABLES)[number];

// Una consulta: la tienda, la tabla y la fecha de llegada (o el turno). productosweb no lleva ninguna.
export type SalesQuery = {
  store: string;
  table: PosTable;
  date: string | null;
  shift: string | null;
};

// Cómo terminó, en los mismos términos que sales.record_sync_result.
export type SalesResult =
  | { result: "ok"; httpStatus: number; payload: Record<string, unknown> }
  | {
      result: "rate_limited" | "unauthorized" | "no_credential" | "error";
      httpStatus: number | null;
      message: string;
    };

export interface SalesSource {
  fetch(query: SalesQuery): Promise<SalesResult>;
}

// Lo que se manda en el cuerpo: tienda y tabla siempre; fecha o turno (nunca los dos) en los historiales.
export function requestBody(query: SalesQuery): Record<string, string | number> {
  const body: Record<string, string | number> = { tienda: query.store, tabla: query.table };
  if (query.table === "productosweb") return body;
  if (query.shift) body.turnoid = /^\d+$/.test(query.shift) ? Number(query.shift) : query.shift;
  else if (query.date) body.fecha = query.date;
  return body;
}

// Lee la respuesta de la API (HTTP y JSON) y la pasa a un resultado. Un error de la API viene como
// {"status": "error", "msg": "..."}: el límite de consultas no cuenta como falla; la credencial o el local no
// autorizado no se arreglan reintentando. redact limpia el mensaje ANTES de cortarlo (si se cortara primero, un pedazo
// de la clave podría quedar sin tapar).
export function classifyResponse(
  httpStatus: number,
  body: unknown,
  redact: (text: string) => string = (t) => t,
): SalesResult {
  const obj =
    body && typeof body === "object" && !Array.isArray(body)
      ? (body as Record<string, unknown>)
      : null;
  const msg = typeof obj?.msg === "string" ? redact(obj.msg).slice(0, 200) : "";
  const isError = httpStatus >= 400 || obj?.status === "error";
  if (!isError && obj) return { result: "ok", httpStatus, payload: obj };
  if (/rate\s*limit/i.test(msg)) return { result: "rate_limited", httpStatus, message: msg };
  if (httpStatus === 401 || httpStatus === 403 || /autoriz|credencial|clave|secret/i.test(msg))
    return { result: "unauthorized", httpStatus, message: msg || "No autorizado" };
  if (!obj)
    return {
      result: "error",
      httpStatus,
      message: `Respuesta que no es JSON (HTTP ${httpStatus})`,
    };
  return { result: "error", httpStatus, message: msg || `Error del POS (HTTP ${httpStatus})` };
}

// Cuántas consultas lleva una noche y cuánto tarda (ADR-0079): por local, turnos, tickets, ventas y fiscales de ayer,
// más productosweb. Con el tope de 50 por día de la clave, 3 locales usan 15.
export const NIGHT_QUERIES_PER_STORE = 5;
export function nightMinutes(stores: number, intervalSeconds: number): number {
  return Math.ceil((stores * NIGHT_QUERIES_PER_STORE * intervalSeconds) / 60);
}

// La fuente TapTapChef (docs/fases/fase-4-taptapchef-api.md): un POST por consulta, con la clave del integrador en
// x-api-secret. La clave la carga Soy solo en los secretos de la función de PRODUCCIÓN (TAPTAPCHEF_API_SECRET): sin ella
// no se llama a nada. Nunca va al repo, al navegador, a staging ni a los errores. El fetch se recibe, para probarlo.
export const TAPTAPCHEF_URL = "https://function-gethisto-679004960826.southamerica-east1.run.app";

type Fetch = (url: string, init: RequestInit) => Promise<Response>;

export function taptapchefSource(
  apiSecret: string,
  fetchImpl: Fetch,
  url = TAPTAPCHEF_URL,
): SalesSource {
  // Lo que se guarda como error nunca lleva la clave.
  const clean = (text: string) => (apiSecret ? text.split(apiSecret).join("[oculto]") : text);
  return {
    async fetch(query: SalesQuery): Promise<SalesResult> {
      if (!apiSecret)
        return {
          result: "no_credential",
          httpStatus: null,
          message: "Sin credencial del POS cargada",
        };
      let res: Response;
      try {
        res = await fetchImpl(url, {
          method: "POST",
          headers: { "content-type": "application/json", "x-api-secret": apiSecret },
          body: JSON.stringify(requestBody(query)),
          signal: AbortSignal.timeout(40_000),
          // Una redirección llevaría x-api-secret a otro servidor (solo Authorization se quita al cambiar de origen).
          redirect: "error",
        });
      } catch (e) {
        const message = e instanceof Error ? e.message : String(e);
        return {
          result: "error",
          httpStatus: null,
          message: clean(`Sin respuesta del POS: ${message}`).slice(0, 300),
        };
      }
      const body: unknown = await res.json().catch(() => null);
      const out = classifyResponse(res.status, body, clean);
      // Lo crudo se guarda para siempre: si la respuesta trajera la clave, no se guarda.
      if (out.result === "ok" && JSON.stringify(out.payload).includes(apiSecret))
        return {
          result: "error",
          httpStatus: res.status,
          message: "La respuesta del POS traía la clave: no se guardó",
        };
      return out;
    },
  };
}
