// Un motivo o comentario que se entiende (S6 de Soy, ADR-0085): al menos 2 palabras de 2 letras o más con vocal, o
// una de 6 letras o más. Es la misma regla que core.is_meaningful_text en la base, que es la que manda.
const WORD = /\p{L}{2,}/gu;
const VOWEL = /[aeiouáéíóúü]/;

export function isMeaningfulText(text: string): boolean {
  const words = (text.toLowerCase().match(WORD) ?? []).filter((w) => VOWEL.test(w));
  return words.length >= 2 || words.some((w) => w.length >= 6);
}

export const MEANINGFUL_MESSAGE =
  "Escribí un motivo que se entienda (por ejemplo, «Cambio de proveedor»).";

// El aviso de un motivo que falta o que no se entiende, igual en todas las pantallas.
export function reasonMessage(reason: string): string {
  return reason.trim() === "" ? "Escribí el motivo de los cambios." : MEANINGFUL_MESSAGE;
}
