import { ESQUEMA_LECTOR, INSTRUCCIONES_LECTOR } from "./lector.ts";

// SOLO SERVIDOR: la clave de la API vive en el cliente que arma index.ts. Este archivo no importa el SDK: recibe el
// cliente, así se prueba con uno de mentira y el proyecto no suma una dependencia (ADR-0087).

export const TIPOS_ARCHIVO = ["application/pdf", "image/jpeg", "image/png"] as const;
export type TipoArchivo = (typeof TIPOS_ARCHIVO)[number];
export interface Archivo {
  bytes: Uint8Array;
  tipo: TipoArchivo;
}

/** Sonnet 5.5. Se cambia con la variable LECTOR_MODELO, sin tocar el código (por ejemplo a claude-haiku-5-5). */
export const MODELO_POR_DEFECTO = "claude-sonnet-5-5";
export const TOPE_MS = 50_000;

/** Dólares por millón de tokens (lista oficial, leída el 17-dic-2026). */
const PRECIOS: Record<string, { entrada: number; salida: number }> = {
  "claude-sonnet-5-5": { entrada: 2, salida: 10 },
  "claude-haiku-5-5": { entrada: 0.1, salida: 0.5 },
  "claude-opus-5-5": { entrada: 4, salida: 20 },
};

export interface Uso {
  modelo: string;
  entrada: number;
  salida: number;
  /** Costo estimado en dólares; null si el modelo no está en la lista de precios. */
  usd: number | null;
}

/** Por qué falló una lectura. Son códigos fijos: es lo único que se guarda de un error (nunca texto de la factura). */
export type CodigoError =
  "refusal" | "too_long" | "model_error" | "not_a_comprobante" | "unreadable";
export class ErrorLectura extends Error {
  constructor(
    readonly codigo: CodigoError,
    mensaje: string,
    /** El status HTTP de la API, si respondió; sirve para decirle a la persona qué pasó. */
    readonly status?: number,
    readonly tardo = false,
  ) {
    super(mensaje);
    this.name = "ErrorLectura";
  }
}

/** Lo mínimo que se usa del cliente del SDK de Anthropic (index.ts le pasa el verdadero). */
export interface RespuestaMensaje {
  model: string;
  stop_reason: string | null;
  content: { type: string; text?: string }[];
  usage: { input_tokens: number; output_tokens: number };
}
export interface Cliente {
  beta: {
    messages: {
      create: (
        params: Record<string, unknown>,
        opciones?: { signal?: AbortSignal },
      ) => Promise<RespuestaMensaje>;
    };
  };
}

/** Base64 de unos bytes, en tandas para no pasarse del límite de argumentos. */
function aBase64(bytes: Uint8Array): string {
  let binario = "";
  for (let i = 0; i < bytes.length; i += 0x8000)
    binario += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
  return btoa(binario);
}

/**
 * Manda la factura a la API y devuelve el JSON leído (texto) y lo que gastó. Tira ErrorLectura si la API falla o no quiso
 * leer. Varios archivos = las páginas de UNA misma factura, en orden (por ejemplo, una foto por hoja).
 */
export async function leerFacturaConIA(p: {
  archivos: Archivo[];
  cliente: Cliente;
  modelo?: string;
  /** "us" = se procesa solo en Estados Unidos (+10 %). Sin valor = donde haya lugar ("global"). */
  region?: "us" | "global";
}): Promise<{ texto: string; uso: Uso }> {
  if (!p.archivos.length) throw new Error("Falta el archivo.");
  const modelo = p.modelo || MODELO_POR_DEFECTO;
  const bloques = p.archivos.map(({ bytes, tipo }) => {
    const data = aBase64(bytes);
    return tipo === "application/pdf"
      ? ({ type: "document", source: { type: "base64", media_type: tipo, data } } as const)
      : ({ type: "image", source: { type: "base64", media_type: tipo, data } } as const);
  });
  const pedido =
    bloques.length === 1
      ? "Leé este comprobante."
      : "Estos archivos son las páginas de un mismo comprobante, en orden. Leelo como uno solo.";
  // Respaldo automático si el modelo se niega a leer: Haiku no lo tiene.
  const respaldo = modelo.startsWith("claude-haiku")
    ? {}
    : { betas: ["server-side-fallback-2026-07-01"], fallbacks: "default" };
  let r: RespuestaMensaje;
  try {
    r = await p.cliente.beta.messages.create(
      {
        model: modelo,
        max_tokens: 16000,
        ...respaldo,
        ...(p.region ? { inference_geo: p.region } : {}),
        output_config: { effort: "low", format: { type: "json_schema", schema: ESQUEMA_LECTOR } },
        system: INSTRUCCIONES_LECTOR,
        messages: [{ role: "user", content: [...bloques, { type: "text", text: pedido }] }],
      },
      { signal: AbortSignal.timeout(TOPE_MS) },
    );
  } catch (e) {
    // Solo el tipo de error y el status viajan al registro: nunca el mensaje, que puede traer pedazos del pedido.
    const status = (e as { status?: number } | null)?.status;
    throw new ErrorLectura(
      "model_error",
      `La API falló (${e instanceof Error ? e.name : "error"}${status ? ` ${status}` : ""}).`,
      status,
      e instanceof Error && /abort|timeout/i.test(e.name),
    );
  }
  if (r.stop_reason === "refusal")
    throw new ErrorLectura("refusal", "El lector no quiso leer el archivo.");
  if (r.stop_reason === "max_tokens")
    throw new ErrorLectura("too_long", "El comprobante es demasiado largo para una lectura.");
  const entrada = r.usage.input_tokens;
  const salida = r.usage.output_tokens;
  const precio = PRECIOS[r.model] ?? PRECIOS[modelo];
  const extra = p.region === "us" ? 1.1 : 1;
  return {
    texto: r.content.map((c) => (c.type === "text" ? (c.text ?? "") : "")).join(""),
    uso: {
      modelo: r.model,
      entrada,
      salida,
      usd: precio ? ((entrada * precio.entrada + salida * precio.salida) / 1e6) * extra : null,
    },
  };
}
