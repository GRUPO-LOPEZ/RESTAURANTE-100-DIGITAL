// Las comprobaciones de las funciones que llama un disparador de la base (dispatch-messages, sync-sales), sin Deno ni red:
// se prueban con Vitest (tests/unit/dispatch-guard.test.ts).

// Fuera de la máquina de desarrollo, la clave del disparador tiene que ser larga (se genera al azar, ADR-0072): una
// corta se adivina probando, y la dirección de la función es pública.
export const MIN_SECRET_LENGTH = 32;

// La clave que vale: en local, la de prueba; en staging y producción, solo si es larga. Si no, ninguna (todo da 401).
export function usableSecret(secret: string, local: boolean): string {
  return local || secret.length >= MIN_SECRET_LENGTH ? secret : "";
}

// Compara dos textos en tiempo constante (la clave del disparador no se adivina midiendo cuánto tarda). Una clave
// vacía no coincide nunca.
export function sameSecret(a: string, b: string): boolean {
  const x = new TextEncoder().encode(a);
  const y = new TextEncoder().encode(b);
  let diff = x.length ^ y.length;
  for (let i = 0; i < Math.max(x.length, y.length); i++) diff |= (x[i] ?? 0) ^ (y[i] ?? 0);
  return diff === 0 && a.length > 0;
}

// btoa no acepta caracteres fuera de Latin-1: esos se pasan por UTF-8 antes.
function base64(s: string): string {
  let bin = "";
  for (const byte of new TextEncoder().encode(s)) bin += String.fromCharCode(byte);
  return btoa(bin);
}

// El error que se guarda: un renglón corto y sin datos de la cuenta (el usuario, la contraseña, ni la contraseña en
// base64, que es como viaja en el AUTH del SMTP).
export function safeError(e: unknown, secrets: string[]): string {
  let text = e instanceof Error ? e.message : String(e);
  const hidden = secrets
    .filter((s) => s.length > 0)
    .flatMap((s) => [s, base64(s)])
    .filter((s) => s.length > 0)
    .sort((a, b) => b.length - a.length);
  for (const s of hidden) text = text.split(s).join("[oculto]");
  return text.replace(/\s+/g, " ").trim().slice(0, 300) || "Error de envío";
}
