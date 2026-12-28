// Las cuentas del PIN de cocina (ADR-0101), sin Deno ni red: se prueban con Vitest (tests/unit/kitchen-pin.test.ts).
// El PIN nunca llega a la base: llega su HMAC con un secreto que solo vive en las funciones (PIN_PEPPER). Con la tabla
// filtrada y sin el secreto, los 10.000 PIN posibles no se pueden probar.

export const PIN_PATTERN = /^[0-9]{4}$/;

// En local, una clave de prueba; en staging y producción, solo una larga. Sin clave que valga, no se guarda ni se
// comprueba ningún PIN.
export function usablePepper(secret: string | undefined, local: boolean): string {
  if (local) return secret || "solo-para-desarrollo-local";
  return secret && secret.length >= 32 ? secret : "";
}

const hex = (bytes: ArrayBuffer) =>
  Array.from(new Uint8Array(bytes), (b) => b.toString(16).padStart(2, "0")).join("");

// El id de la persona entra en la cuenta: dos personas con el mismo PIN no tienen la misma huella.
export async function pinHash(pepper: string, userId: string, pin: string): Promise<string> {
  const encoder = new TextEncoder();
  const key = await crypto.subtle.importKey(
    "raw",
    encoder.encode(pepper),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  return hex(
    await crypto.subtle.sign("HMAC", key, encoder.encode(`${userId.toLowerCase()}:${pin}`)),
  );
}

// La huella de una llave al azar (tablet o sesión): la base guarda esto y nunca la llave.
export async function tokenHash(token: string): Promise<string> {
  return hex(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(token)));
}

export function newToken(): string {
  return hex(crypto.getRandomValues(new Uint8Array(32)).buffer);
}
