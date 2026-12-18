/**
 * CUIT con dígito verificador. Dice si el número está BIEN ESCRITO, no si existe ni si está activo en ARCA
 * (para eso está el servicio ws_sr_constancia_inscripcion de ARCA).
 */

const PESOS = [5, 4, 3, 2, 7, 6, 5, 4, 3, 2];

/** "30-12345678-1" → "30123456781". Lo que no son dígitos se saca. */
export function soloDigitos(cuit: string | null | undefined): string {
  return String(cuit ?? "").replace(/\D/g, "");
}

/** El dígito verificador de los 10 primeros dígitos (módulo 11). 11 → 0; 10 → no existe (null). */
export function digitoVerificador(diez: string): number | null {
  if (!/^\d{10}$/.test(diez)) return null;
  const suma = PESOS.reduce((s, p, i) => s + p * Number(diez[i]), 0);
  const resto = 11 - (suma % 11);
  if (resto === 11) return 0;
  if (resto === 10) return null;
  return resto;
}

/** ¿Es un CUIT válido? 11 dígitos, prefijo conocido y el verificador correcto. */
export function cuitValido(cuit: string | null | undefined): boolean {
  const d = soloDigitos(cuit);
  if (d.length !== 11) return false;
  if (!["20", "23", "24", "25", "26", "27", "30", "33", "34"].includes(d.slice(0, 2))) return false;
  const v = digitoVerificador(d.slice(0, 10));
  return v !== null && v === Number(d[10]);
}

/** "30123456781" → "30-12345678-1". Si no tiene 11 dígitos, se devuelve como vino. */
export function formatearCuit(cuit: string | null | undefined): string {
  const d = soloDigitos(cuit);
  if (d.length !== 11) return String(cuit ?? "");
  return `${d.slice(0, 2)}-${d.slice(2, 10)}-${d[10]}`;
}
