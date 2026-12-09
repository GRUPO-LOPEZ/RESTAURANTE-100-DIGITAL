// Qué es un comprobante que se sube (factura, nota, pago) por su contenido, no por el tipo que dice el navegador (A2 de
// la revisión de Soy, 2026-12-08): en algunas computadoras un PDF llega sin tipo o con otro («application/x-pdf») y se
// trataba como foto. Una sola regla para el navegador (lib/photos.ts) y para el servidor (las acciones de Compras).

export type DocumentKind = "pdf" | "jpeg" | "png" | "webp" | "heic";

// Cuántos bytes del principio se miran: la norma de PDF admite unos bytes antes de «%PDF», hasta 1024.
export const SNIFF_BYTES = 1024;

const ascii = (bytes: Uint8Array, from: number, to: number) =>
  String.fromCharCode(...bytes.slice(from, to));

// Por los primeros bytes del archivo (hasta SNIFF_BYTES).
export function sniffDocument(head: Uint8Array): DocumentKind | null {
  if (ascii(head, 0, SNIFF_BYTES).includes("%PDF-")) return "pdf";
  if (head[0] === 0xff && head[1] === 0xd8 && head[2] === 0xff) return "jpeg";
  if (head[0] === 0x89 && ascii(head, 1, 4) === "PNG") return "png";
  if (ascii(head, 0, 4) === "RIFF" && ascii(head, 8, 12) === "WEBP") return "webp";
  // HEIC/HEIF (las fotos del iPhone): la caja «ftyp» con una marca de HEIC. mif1 y msf1 también los usa AVIF, que el
  // navegador sí abre: con «avif» entre las marcas compatibles, no es HEIC.
  if (ascii(head, 4, 8) === "ftyp") {
    const size = Math.min(
      ((head[0] ?? 0) << 24) | ((head[1] ?? 0) << 16) | ((head[2] ?? 0) << 8) | (head[3] ?? 0),
      256,
    );
    const brands = ascii(head, 8, Math.max(size, 12));
    if (/avif|avis/.test(brands)) return null;
    if (/^(heic|heix|hevc|hevx|heim|heis|mif1|msf1)$/.test(ascii(head, 8, 12))) return "heic";
  }
  return null;
}

export async function sniffBlob(file: Blob): Promise<DocumentKind | null> {
  return sniffDocument(new Uint8Array(await file.slice(0, SNIFF_BYTES).arrayBuffer()));
}

// El aviso de una foto del iPhone que el navegador no abre. «o subí un PDF», solo donde se acepta un PDF.
export function heicMessage(pdf: boolean): string {
  return `No pudimos abrir la foto: está en el formato del iPhone (HEIC). Mandala como JPG (por ejemplo, por WhatsApp a tu computadora)${pdf ? " o subí un PDF" : ""}.`;
}

export const DOCUMENT_MAX_BYTES = 3.5 * 1024 * 1024;

export const PDF_TOO_BIG = "El PDF pesa más de 3,5 MB: probá con uno más liviano o con una foto.";

// En el servidor: la foto (JPEG, ya achicada en el navegador) o el PDF, controlado por su contenido y con el tipo que
// corresponde a ese contenido (con eso se elige la extensión y el tipo con que se guarda). Si no sirve, el motivo.
export async function checkDocumentFile(
  entry: FormDataEntryValue | null,
  what: string,
): Promise<File | null | string> {
  if (!(entry instanceof File) || entry.size === 0) return null;
  if (entry.size > DOCUMENT_MAX_BYTES) return `${what} pesa más de 3,5 MB: probá con otro.`;
  const kind = await sniffBlob(entry);
  if (kind === "pdf") return new File([entry], "documento.pdf", { type: "application/pdf" });
  if (kind === "jpeg") return new File([entry], "foto.jpg", { type: "image/jpeg" });
  if (kind === "heic") return heicMessage(true);
  return `${what} tiene que ser una foto (JPG) o un PDF.`;
}
