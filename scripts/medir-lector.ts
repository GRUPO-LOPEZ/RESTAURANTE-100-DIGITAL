// Mide el lector de facturas con archivos de verdad: qué leyó, qué hay que revisar, cuánto tardó y cuánto costó (ADR-0087).
// Lo corre una PERSONA con su clave, nunca la integración continua: gasta plata de la cuenta de la API (centavos por factura).
// Los archivos quedan en una carpeta de tu máquina, fuera del repositorio. Empezar siempre con facturas inventadas.
//   npm install --no-save @anthropic-ai/sdk@0.124.0
//   ANTHROPIC_API_KEY=... npx tsx scripts/medir-lector.ts factura1.pdf foto2.jpg
//   Para comparar con el modelo barato: LECTOR_MODELO=claude-haiku-5-5
import { readFileSync } from "node:fs";
import { extname } from "node:path";
import { interpretarLectura } from "../supabase/functions/leer-factura/lector.ts";
import {
  leerFacturaConIA,
  type Cliente,
  type TipoArchivo,
} from "../supabase/functions/leer-factura/leerConIA.ts";
import { queRevisar } from "../supabase/functions/leer-factura/revisar.ts";

const TIPOS: Record<string, TipoArchivo> = {
  ".pdf": "application/pdf",
  ".jpg": "image/jpeg",
  ".jpeg": "image/jpeg",
  ".png": "image/png",
};
const apiKey = process.env.ANTHROPIC_API_KEY;
if (!apiKey) throw new Error("Falta ANTHROPIC_API_KEY");
// El SDK se carga recién acá: el proyecto no lo trae instalado (solo la función de servidor lo usa).
const sdk = (await import(/* @vite-ignore */ "@anthropic-ai/sdk" as string)) as {
  default: new (o: { apiKey: string }) => unknown;
};
const cliente = new sdk.default({ apiKey }) as Cliente;
const hoy = new Date().toLocaleDateString("en-CA", { timeZone: "America/Argentina/Buenos_Aires" });
let total = 0;
let leidas = 0;
for (const ruta of process.argv.slice(2)) {
  const tipo = TIPOS[extname(ruta).toLowerCase()];
  if (!tipo) {
    console.log(`${ruta}: formato no aceptado`);
    continue;
  }
  const inicio = Date.now();
  try {
    const { texto, uso } = await leerFacturaConIA({
      archivos: [{ bytes: new Uint8Array(readFileSync(ruta)), tipo }],
      cliente,
      modelo: process.env.LECTOR_MODELO || undefined,
    });
    total += uso.usd ?? 0;
    leidas++;
    const r = interpretarLectura(texto);
    console.log(
      `\n=== ${ruta} · ${((Date.now() - inicio) / 1000).toFixed(1)} s · US$ ${uso.usd?.toFixed(4) ?? "?"} (${uso.entrada} + ${uso.salida} tokens, ${uso.modelo})`,
    );
    console.log(r.ok ? JSON.stringify(r.propuesta, null, 2) : r.error);
    if (r.ok) console.log("Para revisar:", queRevisar(r.propuesta, hoy));
  } catch (e) {
    console.log(`${ruta}: falló (${e instanceof Error ? e.name : "error"})`);
  }
}
if (leidas)
  console.log(
    `\n${leidas} facturas · total US$ ${total.toFixed(4)} · promedio US$ ${(total / leidas).toFixed(4)}`,
  );
