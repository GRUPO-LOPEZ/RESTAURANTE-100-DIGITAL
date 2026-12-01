// El pedido de la lista nueva (ADR-0072; decisiones 14 y 15 de Soy): el enlace de WhatsApp con el mensaje armado y la
// palabra del estado del pedido por mail. Sin acceso a la base; se prueba con Vitest.

// Un número de WhatsApp de la Argentina en el formato de wa.me: 54 + 9 + característica + número, solo dígitos.
// «11 5000-0001», «+54 11 5000-0001», «011 15 5000-0001» → «5491150000001». Null si no parece un número.
export function whatsappNumber(raw: string | null | undefined): string | null {
  if (!raw) return null;
  let d = raw.replace(/\D/g, "");
  if (d.startsWith("00")) d = d.slice(2);
  let local: string;
  if (d.startsWith("54")) local = d.slice(2);
  else local = d;
  local = local.replace(/^0/, "");
  if (local.startsWith("9")) local = local.slice(1);
  // El «15» de los celulares, después de la característica de 2 a 4 números (11 15 5000-0001): se saca.
  const fifteen = /^(\d{2,4})15(\d{6,8})$/.exec(local);
  if (fifteen && fifteen[1] && fifteen[2] && (fifteen[1] + fifteen[2]).length === 10)
    local = fifteen[1] + fifteen[2];
  if (local.length !== 10) return null;
  return `549${local}`;
}

// El enlace que abre WhatsApp con el mensaje escrito (no hay API paga: la persona aprieta Enviar).
export function whatsappLink(raw: string | null | undefined, text: string): string | null {
  const n = whatsappNumber(raw);
  return n ? `https://wa.me/${n}?text=${encodeURIComponent(text)}` : null;
}

export type MailRequest = {
  status: "queued" | "sent" | "failed" | "cancelled";
  sent_at: string | null;
  attempts: number;
  created_at: string;
} | null;

// El día y el mes en la hora de la Argentina (la base devuelve la hora en UTC: un mail de las 22 h es del mismo día acá).
const shortDay = (iso: string) =>
  new Intl.DateTimeFormat("es-AR", {
    timeZone: "America/Argentina/Buenos_Aires",
    day: "2-digit",
    month: "2-digit",
  }).format(new Date(iso));

// Cómo va el pedido por mail, siempre con palabra.
export function mailStatus(
  mail: MailRequest,
  email: string | null,
): { label: string; status: "ok" | "info" | "warn" | "bad" | "none" } {
  if (!mail)
    return email
      ? { label: "Sin pedir por mail", status: "none" }
      : { label: "Sin correo cargado", status: "none" };
  if (mail.status === "sent")
    return {
      label: `Pedido por mail el ${shortDay(mail.sent_at ?? mail.created_at)}`,
      // Lo que está al día es el pedido, no la lista: información, no verde.
      status: "info",
    };
  if (mail.status === "failed")
    return { label: "No salió: revisá el correo del proveedor", status: "bad" };
  if (mail.status === "cancelled") return { label: "Pedido por mail cancelado", status: "none" };
  return mail.attempts > 0
    ? { label: "Pedido por mail: reintentando", status: "warn" }
    : { label: "Pedido por mail: en cola", status: "none" };
}
