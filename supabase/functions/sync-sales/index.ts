// Trae las ventas del POS (ADR-0077). La llama solo el disparador de la base (sales.trigger_sync, cada minuto, si hay
// algo en cola), con su clave propia (SYNC_SECRET). Cualquier otra llamada recibe 401.
//   1) Pide la siguiente consulta con sales.next_sync_request: la base decide qué y cuándo, y lleva el reloj del
//      límite de la credencial (un rechazo también reinicia la espera).
//   2) La hace con la fuente de la tienda: TapTapChef (solo con TAPTAPCHEF_API_SECRET, que existe solo en los secretos
//      de producción) o «archivo» (ventas inventadas, para las pruebas y staging).
//   3) Registra el resultado con sales.record_sync_result (lo crudo, los tickets y los avisos los hace la base).
//   Sigue hasta 50 segundos o hasta vaciar la cola; lo que quede sigue en el próximo minuto.
import { SUPABASE_URL, json, serviceHeaders } from "../_shared/http.ts";
import { safeError, sameSecret, usableSecret } from "../_shared/guard.ts";
import { fileSource } from "./file.ts";
import { taptapchefSource, type PosTable, type SalesResult, type SalesSource } from "./source.ts";

// Solo en la máquina de desarrollo (la base local se llama kong:8000) vale la clave de prueba.
const LOCAL = SUPABASE_URL.startsWith("http://kong:8000");
const SECRET = usableSecret(
  Deno.env.get("SYNC_SECRET") ?? (LOCAL ? "solo-para-desarrollo-local" : ""),
  LOCAL,
);
const API_SECRET = Deno.env.get("TAPTAPCHEF_API_SECRET") ?? "";
const BUDGET_MS = 50_000;

// Las ventas inventadas solo existen donde no está la clave real (staging y la máquina local): en producción, una tienda
// «archivo» da error en lugar de cargar ventas falsas.
const sources: Record<string, SalesSource> = {
  taptapchef: taptapchefSource(API_SECRET, (url, init) => fetch(url, init)),
  ...(API_SECRET ? {} : { file: fileSource() }),
};

async function rpc(fn: string, args: Record<string, unknown>): Promise<unknown> {
  const res = await fetch(`${SUPABASE_URL}/rest/v1/rpc/${fn}`, {
    method: "POST",
    headers: {
      ...serviceHeaders(),
      "content-type": "application/json",
      "content-profile": "sales",
    },
    body: JSON.stringify(args),
  });
  if (!res.ok) throw new Error(`${fn}: ${res.status} ${(await res.text()).slice(0, 160)}`);
  return res.json();
}

type Next =
  | { empty: true }
  | { wait_seconds: number }
  | {
      id: string;
      source: string;
      store: string;
      table: PosTable;
      date: string | null;
      shift: string | null;
    };

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

Deno.serve(async (req) => {
  if (req.method !== "POST") return json(405, { error: "method_not_allowed" });
  if (!sameSecret(req.headers.get("x-sync-secret") ?? "", SECRET))
    return json(401, { error: "unauthorized" });

  const deadline = Date.now() + BUDGET_MS;
  const done: Record<string, number> = {};
  while (Date.now() < deadline) {
    let next: Next;
    try {
      next = (await rpc("next_sync_request", {})) as Next;
    } catch (e) {
      return json(500, { error: "no_queue", message: safeError(e, [API_SECRET]) });
    }
    if ("empty" in next) break;
    if ("wait_seconds" in next) {
      const ms = Math.max(1, next.wait_seconds) * 1000;
      if (Date.now() + ms >= deadline) break;
      await sleep(ms);
      continue;
    }
    const source = sources[next.source];
    const result: SalesResult = source
      ? await source.fetch({
          store: next.store,
          table: next.table,
          date: next.date,
          shift: next.shift,
        })
      : { result: "error", httpStatus: null, message: `Fuente desconocida: ${next.source}` };
    try {
      await rpc("record_sync_result", {
        p_id: next.id,
        p_result: result.result,
        p_http_status: result.httpStatus,
        p_payload: result.result === "ok" ? result.payload : null,
        p_error: result.result === "ok" ? null : safeError(result.message, [API_SECRET]),
      });
    } catch (e) {
      // Si no se pudo registrar, la consulta queda «pedida» y la base la devuelve a la cola a los 10 minutos.
      console.error(`sync-sales: no se pudo registrar ${next.id}: ${safeError(e, [API_SECRET])}`);
      break;
    }
    done[result.result] = (done[result.result] ?? 0) + 1;
  }
  return json(200, { done });
});
