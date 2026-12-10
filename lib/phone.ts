// Teléfonos con el prefijo de Argentina (P3 de Soy, revisión de staging). Al guardar, un número sin «+» pasa a
// «+54 …»: se saca el 0 de la característica (011 → 11) y el resto queda como lo escribió la persona. No se toca el
// 15 del celular: para sacarlo hay que saber cuántos dígitos tiene cada característica, y un número mal convertido
// es peor que uno con el 15. Un número que ya empieza con «+» (de Argentina o de otro país) no cambia.
export function formatArPhone(value: string): string {
  const phone = value.trim().replace(/\s+/g, " ");
  if (phone === "" || phone.startsWith("+")) return phone;
  return `+54 ${phone.replace(/^0+/, "")}`;
}
