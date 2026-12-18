// Lector de facturas con IA (C1 de Soy, ADR-0087). Recibe la foto o el PDF y devuelve una PROPUESTA: no crea ninguna
// factura. La persona la revisa y confirma en la pantalla.
//   1) quién llama: su sesión (getUser);
//   2) purchasing.ai_start_invoice_reading con SU sesión: permiso, tope diario y corridas en curso los decide la base;
//   3) lee con Claude (clave ANTHROPIC_API_KEY, solo en los secretos de esta función);
//   4) purchasing.ai_finish_invoice_reading con la clave de servidor: guarda la corrida y la propuesta (esquema ai).
// En la máquina de desarrollo y sin clave, lee una factura inventada (mentira.ts): no gasta ni llama a nadie.
import Anthropic from "@anthropic-ai/sdk";
import { ANON_KEY, SUPABASE_URL, serviceHeaders } from "../_shared/http.ts";
import { leerFacturaConIA, type Cliente } from "./leerConIA.ts";
import { manejarLectura, type Cierre, type Inicio } from "./manejar.ts";
import { lecturaDeMentira } from "./mentira.ts";

const LOCAL = SUPABASE_URL.startsWith("http://kong:8000");
const CLAVE = Deno.env.get("ANTHROPIC_API_KEY") ?? "";
const MODELO = Deno.env.get("LECTOR_MODELO") || undefined;
const REGION = Deno.env.get("LECTOR_REGION") === "us" ? "us" : "global";
const DISPONIBLE = CLAVE !== "" || LOCAL;
const cliente = CLAVE
  ? (new Anthropic({ apiKey: CLAVE, maxRetries: 1 }) as unknown as Cliente)
  : null;

/** Llama a una función del esquema purchasing, con la sesión de la persona o con la clave de servidor. */
async function rpcCompras(
  fn: string,
  args: Record<string, unknown>,
  token?: string,
): Promise<unknown> {
  const headers = token ? { apikey: ANON_KEY, authorization: `Bearer ${token}` } : serviceHeaders();
  const res = await fetch(`${SUPABASE_URL}/rest/v1/rpc/${fn}`, {
    method: "POST",
    headers: { ...headers, "content-type": "application/json", "content-profile": "purchasing" },
    body: JSON.stringify(args),
  });
  if (!res.ok) throw new Error(`rpc ${fn} ${res.status}`);
  return await res.json();
}

Deno.serve(async (req) => {
  if (req.method !== "POST")
    return new Response(JSON.stringify({ error: "Método no permitido." }), { status: 405 });
  const token = req.headers.get("authorization")?.replace(/^Bearer\s+/i, "") ?? "";

  return await manejarLectura(req, {
    disponible: DISPONIBLE,
    modelo: MODELO,
    region: REGION,
    persona: async () => {
      if (!token) return null;
      const res = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
        headers: { apikey: ANON_KEY, authorization: `Bearer ${token}` },
      });
      if (res.status === 401 || res.status === 403) return null;
      if (!res.ok) throw new Error("auth");
      const u = (await res.json()) as { id?: string };
      return typeof u.id === "string" ? u.id : null;
    },
    empezar: async (localId): Promise<Inicio> => {
      const r = (await rpcCompras(
        "ai_start_invoice_reading",
        { p_restaurant_id: localId },
        token,
      )) as {
        result?: string;
        run_id?: string;
        scope?: string;
      } | null;
      if (r?.result === "ok" && typeof r.run_id === "string")
        return { resultado: "ok", corrida: r.run_id };
      if (r?.result === "busy") return { resultado: "busy" };
      if (r?.result === "daily_limit") return { resultado: "daily_limit", alcance: r.scope };
      if (r?.result === "denied") return { resultado: "denied" };
      throw new Error("respuesta inesperada");
    },
    cerrar: async (c: Cierre) => {
      const r = (await rpcCompras("ai_finish_invoice_reading", {
        p_run_id: c.corrida,
        p_actor_id: c.persona,
        p_status: c.estado,
        p_model: c.modelo,
        p_file_count: c.archivos,
        p_input_tokens: c.entrada,
        p_output_tokens: c.salida,
        p_cost_usd: c.usd,
        p_duration_ms: c.duracionMs,
        p_error: c.error,
        p_proposal: c.propuesta,
        p_review: c.revisar,
      })) as { proposal_id?: string } | null;
      return r?.proposal_id ?? null;
    },
    leer: async (archivos) => {
      if (!cliente) return lecturaDeMentira();
      return await leerFacturaConIA({ archivos, cliente, modelo: MODELO, region: REGION });
    },
    hoy: () =>
      new Date().toLocaleDateString("en-CA", { timeZone: "America/Argentina/Buenos_Aires" }),
    ahora: () => Date.now(),
  });
});
