import { interpretarLectura, type Propuesta } from "./lector.ts";
import {
  ErrorLectura,
  TIPOS_ARCHIVO,
  type Archivo,
  type CodigoError,
  type TipoArchivo,
  type Uso,
} from "./leerConIA.ts";
import { queRevisar, type Revision } from "./revisar.ts";

// SOLO SERVIDOR. Recibe la foto o el PDF y contesta la propuesta. No crea ninguna factura: la lectura queda registrada en
// ai.agent_runs y ai.agent_proposals (ADR-0087) y la persona confirma en la pantalla.

/** La API acepta hasta 10 MB por foto ya codificada: son unos 7 MB de archivo. */
export const MAX_FOTO = 7 * 1024 * 1024;
export const MAX_TOTAL = 15 * 1024 * 1024;
export const MAX_ARCHIVOS = 10;
const A_MANO = "El sistema no pudo registrar la lectura: probá de nuevo o cargala a mano.";

/** Qué le pasó a la lectura, en palabras. Textos fijos: nunca lo que respondió la API. */
export function motivoDeFalla(e: unknown): string {
  const x = e instanceof ErrorLectura ? e : null;
  const s = x?.status;
  const que =
    x?.codigo === "too_long"
      ? "La factura es demasiado larga para leerla entera."
      : x?.codigo === "refusal"
        ? "La IA no quiso leer ese archivo."
        : x?.tardo
          ? "La IA tardó demasiado en contestar. Probá de nuevo."
          : s === 401 || s === 403
            ? "La clave de la IA no sirve o venció: avisale a quien administra el sistema."
            : s === 402
              ? "La cuenta de la IA no tiene saldo: avisale a quien administra el sistema."
              : s === 404
                ? "El modelo de IA configurado no existe: avisale a quien administra el sistema."
                : s === 400 || s === 413
                  ? "La IA rechazó el pedido: puede ser el archivo o el saldo de la cuenta. Probá con otra foto; si sigue, avisale a quien administra el sistema."
                  : s === 429
                    ? "La cuenta de la IA llegó a su límite. Probá en unos minutos."
                    : s !== undefined && s >= 500
                      ? "El servicio de la IA está caído. Probá en unos minutos."
                      : "No pudimos conectarnos con la IA. Probá de nuevo.";
  return `${que} Si no, cargala a mano.`;
}
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** La respuesta de purchasing.ai_start_invoice_reading. */
export type Inicio =
  | { resultado: "ok"; corrida: string }
  | { resultado: "denied" }
  | { resultado: "busy" }
  | { resultado: "daily_limit"; alcance?: string };

/** Lo que se guarda al cerrar la lectura (purchasing.ai_finish_invoice_reading). Solo lo cierra el servidor. */
export interface Cierre {
  corrida: string;
  persona: string;
  estado: "ok" | "error";
  modelo: string | null;
  archivos: number;
  entrada: number;
  salida: number;
  usd: number | null;
  duracionMs: number;
  /** Un código fijo, nunca texto de la factura. */
  error: CodigoError | null;
  propuesta: Propuesta | null;
  revisar: Revision[] | null;
}

export interface Dependencias {
  /** ¿Hay con qué leer? false = el lector no está configurado (sin clave de la API). */
  disponible: boolean;
  modelo?: string;
  region?: "us" | "global";
  /** Quién llama (por su sesión), o null si no hay sesión. */
  persona: () => Promise<string | null>;
  /** Empieza la lectura con la sesión de la persona: permiso, tope y corrida en curso. Si no se puede, que tire error. */
  empezar: (localId: string) => Promise<Inicio>;
  /** Cierra la lectura con la clave de servidor. Devuelve el id de la propuesta si salió bien. */
  cerrar: (c: Cierre) => Promise<string | null>;
  /** Lee con la IA (o con la de mentira en la máquina de desarrollo). */
  leer: (a: Archivo[]) => Promise<{ texto: string; uso: Uso }>;
  hoy: () => string;
  ahora: () => number;
}

/** Los primeros bytes tienen que ser los del tipo que dice el archivo (PDF, JPG o PNG). */
function coincideTipo(b: Uint8Array, tipo: string): boolean {
  const empieza = (...s: number[]) => s.every((x, i) => b[i] === x);
  if (tipo === "application/pdf") return empieza(0x25, 0x50, 0x44, 0x46);
  if (tipo === "image/jpeg") return empieza(0xff, 0xd8, 0xff);
  return empieza(0x89, 0x50, 0x4e, 0x47);
}

const json = (cuerpo: unknown, status = 200) =>
  new Response(JSON.stringify(cuerpo), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store" },
  });

/** POST con form-data: `local` (el local de la factura) y uno o varios `archivo` (varios = las páginas de una misma factura, en orden). */
export async function manejarLectura(req: Request, d: Dependencias): Promise<Response> {
  let persona: string;
  try {
    const p = await d.persona();
    if (!p) return json({ error: "Tenés que ingresar." }, 401);
    persona = p;
  } catch {
    return json({ error: A_MANO }, 502);
  }
  if (!d.disponible)
    return json({ error: "El lector automático no está configurado: cargala a mano." }, 503);

  // Antes de leer el cuerpo: si no dice cuánto pesa o pesa de más, se corta (no se carga en memoria).
  const largo = Number(req.headers.get("content-length"));
  if (!Number.isFinite(largo) || largo <= 0 || largo > MAX_TOTAL + 1024 * 1024) {
    return json({ error: "Los archivos pesan más de 15 MB." }, 413);
  }
  const form = await req.formData().catch(() => null);
  const local = form?.get("local");
  if (typeof local !== "string" || !UUID.test(local))
    return json({ error: "Falta el local." }, 400);
  const recibidos = (form?.getAll("archivo") ?? []).filter((a): a is File => a instanceof File);
  if (!recibidos.length) return json({ error: "Falta el archivo." }, 400);
  if (recibidos.length > MAX_ARCHIVOS)
    return json({ error: `Hasta ${MAX_ARCHIVOS} fotos por factura.` }, 400);
  if (recibidos.reduce((t, a) => t + a.size, 0) > MAX_TOTAL)
    return json({ error: "Los archivos pesan más de 15 MB." }, 400);
  const archivos: Archivo[] = [];
  for (const a of recibidos) {
    if (!(TIPOS_ARCHIVO as readonly string[]).includes(a.type))
      return json({ error: "Tiene que ser PDF, JPG o PNG." }, 400);
    if (a.type !== "application/pdf" && a.size > MAX_FOTO)
      return json({ error: "La foto pesa más de 7 MB: achicala." }, 400);
    const bytes = new Uint8Array(await a.arrayBuffer());
    if (!coincideTipo(bytes, a.type))
      return json({ error: "El archivo no es un PDF, JPG o PNG válido." }, 400);
    archivos.push({ bytes, tipo: a.type as TipoArchivo });
  }

  // El permiso y el tope los decide la base, con la sesión de la persona. Si no responde, no se lee.
  let inicio: Inicio;
  try {
    inicio = await d.empezar(local);
  } catch {
    return json({ error: A_MANO }, 502);
  }
  if (inicio.resultado === "denied")
    return json({ error: "No tenés permiso para leer facturas con IA en este local." }, 403);
  if (inicio.resultado === "busy")
    return json({ error: "Ya tenés lecturas en curso: esperá a que terminen." }, 429);
  if (inicio.resultado === "daily_limit") {
    const hoyLlego =
      inicio.alcance === "person"
        ? "Llegaste al tope de lecturas de hoy"
        : "Se llegó al tope de lecturas de hoy";
    return json({ error: `${hoyLlego}: cargala a mano.` }, 429);
  }

  const empezo = d.ahora();
  const base = { corrida: inicio.corrida, persona, archivos: archivos.length };
  const falla = async (codigo: CodigoError, uso: Uso | null): Promise<void> => {
    await d.cerrar({
      ...base,
      estado: "error",
      modelo: uso?.modelo ?? null,
      entrada: uso?.entrada ?? 0,
      salida: uso?.salida ?? 0,
      usd: uso?.usd ?? null,
      duracionMs: d.ahora() - empezo,
      error: codigo,
      propuesta: null,
      revisar: null,
    });
  };

  let leido: { texto: string; uso: Uso };
  try {
    leido = await d.leer(archivos);
  } catch (e) {
    const codigo = e instanceof ErrorLectura ? e.codigo : "model_error";
    // Solo el código y el tipo de error: nunca la clave ni el contenido del archivo.
    console.error("lector-facturas falló:", codigo, e instanceof Error ? e.name : "error");
    try {
      await falla(codigo, null);
    } catch {
      console.error("lector-facturas: no se pudo cerrar la lectura");
    }
    return json({ error: motivoDeFalla(e) }, 502);
  }

  // Solo números: sirve para medir el costo real. Nunca el contenido de la factura.
  console.log("lector-facturas", JSON.stringify(leido.uso));
  const r = interpretarLectura(leido.texto);
  try {
    if (!r.ok) {
      await falla(r.error.startsWith("No parece") ? "not_a_comprobante" : "unreadable", leido.uso);
      return json({ error: r.error }, 422);
    }
    const revisar = queRevisar(r.propuesta, d.hoy());
    const propuestaId = await d.cerrar({
      ...base,
      estado: "ok",
      modelo: leido.uso.modelo,
      entrada: leido.uso.entrada,
      salida: leido.uso.salida,
      usd: leido.uso.usd,
      duracionMs: d.ahora() - empezo,
      error: null,
      propuesta: r.propuesta,
      revisar,
    });
    return json({
      propuesta: r.propuesta,
      revisar,
      lectura: inicio.corrida,
      propuesta_id: propuestaId,
    });
  } catch {
    console.error("lector-facturas: no se pudo cerrar la lectura");
    return json({ error: A_MANO }, 502);
  }
}
