// Fotos que se suben desde el navegador (recetas y recepción): se achican antes de subir, sin dependencias nuevas, para
// que pesen poco en el celular y entren en el tope de la acción de servidor (4 MB) y del bucket.

import { DOCUMENT_MAX_BYTES, PDF_TOO_BIG, heicMessage, sniffBlob } from "@/lib/document-file";

// Lado más largo de la foto que se sube: suficiente para leer un remito o ver un plato, liviana para el celular.
export const PHOTO_MAX_SIDE = 1600;

// El tamaño de una foto achicada: el lado más largo hasta max, sin agrandar.
export function fitSize(
  width: number,
  height: number,
  max: number = PHOTO_MAX_SIDE,
): { width: number; height: number } {
  const scale = Math.min(1, max / Math.max(width, height));
  return { width: Math.round(width * scale), height: Math.round(height * scale) };
}

// Achica la foto en el navegador y la pasa a JPEG. Solo en el navegador (usa canvas).
export async function shrinkPhoto(file: File, max: number = PHOTO_MAX_SIDE): Promise<Blob> {
  const bitmap = await createImageBitmap(file);
  const size = fitSize(bitmap.width, bitmap.height, max);
  const canvas = document.createElement("canvas");
  canvas.width = size.width;
  canvas.height = size.height;
  // Sin contexto (celular con poca memoria y foto enorme) no se sube una imagen en blanco.
  const context = canvas.getContext("2d");
  if (!context) throw new Error("foto");
  context.drawImage(bitmap, 0, 0, canvas.width, canvas.height);
  bitmap.close();
  return new Promise((resolve, reject) =>
    canvas.toBlob((blob) => (blob ? resolve(blob) : reject(new Error("foto"))), "image/jpeg", 0.82),
  );
}

// Un error con el mensaje que ve la persona (por ejemplo, una foto HEIC que el navegador no abre).
export class UploadError extends Error {}

// El comprobante que se sube (factura, nota, pago): un PDF va tal cual, marcado como PDF aunque el navegador no lo haya
// dicho (A2 de la revisión de Soy); una foto se achica a JPEG. Qué es lo decide su contenido (lib/document-file.ts).
export async function prepareUpload(file: File, name = "foto.jpg"): Promise<File> {
  const kind = await sniffBlob(file);
  if (kind === "pdf") {
    // Más pesado, la acción lo corta antes de llegar al control (tope de 4 MB) y el motivo se perdería.
    if (file.size > DOCUMENT_MAX_BYTES) throw new UploadError(PDF_TOO_BIG);
    return new File([file], "documento.pdf", { type: "application/pdf" });
  }
  if (kind === "heic") throw new UploadError(heicMessage(true));
  return new File([await shrinkPhoto(file)], name, { type: "image/jpeg" });
}

// Solo fotos (recepción): la HEIC con su motivo (sin ofrecer un PDF, que ahí no se acepta); lo demás, achicado.
export async function preparePhoto(file: File): Promise<Blob> {
  if ((await sniffBlob(file)) === "heic") throw new UploadError(heicMessage(false));
  return shrinkPhoto(file);
}

// El mensaje para la persona: el de un UploadError o, si no, el de siempre.
export function uploadMessage(error: unknown, fallback: string): string {
  return error instanceof UploadError ? error.message : fallback;
}
