import { describe, expect, it } from "vitest";

import { checkDocumentFile, heicMessage, PDF_TOO_BIG, sniffDocument } from "@/lib/document-file";
import { preparePhoto, prepareUpload, UploadError, uploadMessage } from "@/lib/photos";

// A2 de la revisión de Soy (2026-12-08): el PDF de una factura salía «No pudimos leer la foto» cuando el navegador no
// lo marcaba como PDF. Qué es un comprobante lo decide su contenido, en el navegador y en el servidor.

const bytes = (text: string, extra: number[] = []) =>
  new Uint8Array([...Array.from(text, (c) => c.charCodeAt(0)), ...extra]);
const PDF = bytes("%PDF-1.7\n%âãÏÓ\n1 0 obj");
const JPEG = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 0, 16, 74, 70, 73, 70, 0, 1]);
// Una foto del iPhone: la caja «ftyp» con la marca heic.
const HEIC = new Uint8Array([0, 0, 0, 24, ...bytes("ftypheic"), 0, 0, 0, 0, ...bytes("mif1heic")]);

describe("qué es un comprobante, por su contenido", () => {
  it("reconoce PDF, JPEG, PNG, WEBP y HEIC por sus primeros bytes", () => {
    expect(sniffDocument(PDF)).toBe("pdf");
    expect(sniffDocument(JPEG)).toBe("jpeg");
    expect(sniffDocument(new Uint8Array([0x89, ...bytes("PNG\r\n")]))).toBe("png");
    expect(sniffDocument(bytes("RIFF\0\0\0\0WEBPVP8 "))).toBe("webp");
    expect(sniffDocument(HEIC)).toBe("heic");
    expect(sniffDocument(new Uint8Array([0, 0, 0, 24, ...bytes("ftypisom")]))).toBeNull();
    expect(sniffDocument(bytes("hola, no soy un PDF"))).toBeNull();
  });

  it("un PDF con unos bytes antes de «%PDF» (la norma lo admite) y un AVIF, que no es HEIC aunque diga mif1", () => {
    expect(sniffDocument(new Uint8Array([0xef, 0xbb, 0xbf, 0x0a, ...PDF]))).toBe("pdf");
    const avif = new Uint8Array([
      0,
      0,
      0,
      28,
      ...bytes("ftypmif1"),
      0,
      0,
      0,
      0,
      ...bytes("mif1avifmiaf"),
    ]);
    expect(sniffDocument(avif)).toBeNull();
  });
});

describe("en el navegador: prepareUpload", () => {
  it("un PDF sin tipo, o con otro tipo, va tal cual y marcado como PDF", async () => {
    for (const type of ["", "application/x-pdf", "application/octet-stream"]) {
      const file = await prepareUpload(new File([PDF], "Factura 0002.PDF", { type }));
      expect(file.type).toBe("application/pdf");
      expect(file.name).toBe("documento.pdf");
      expect(new Uint8Array(await file.arrayBuffer())).toEqual(PDF);
    }
  });

  it("una foto HEIC no se intenta abrir: avisa el motivo", async () => {
    const error = await prepareUpload(new File([HEIC], "IMG_0001.HEIC", { type: "" })).catch(
      (e: unknown) => e,
    );
    expect(error).toBeInstanceOf(UploadError);
    expect(uploadMessage(error, "otro")).toBe(heicMessage(true));
    expect(heicMessage(true)).toContain("o subí un PDF");
    // En la recepción solo van fotos: no se ofrece un PDF.
    const photoError = await preparePhoto(new File([HEIC], "IMG_0001.HEIC")).catch(
      (e: unknown) => e,
    );
    expect(uploadMessage(photoError, "otro")).toBe(heicMessage(false));
    expect(heicMessage(false)).not.toContain("PDF");
    expect(uploadMessage(new Error("canvas"), "No pudimos leer la foto.")).toBe(
      "No pudimos leer la foto.",
    );
  });
});

describe("en el servidor: checkDocumentFile", () => {
  it("acepta el PDF y la foto JPEG por su contenido, con el tipo que corresponde", async () => {
    const pdf = await checkDocumentFile(new File([PDF], "x", { type: "" }), "El archivo");
    expect(pdf).toBeInstanceOf(File);
    expect((pdf as File).type).toBe("application/pdf");
    const jpeg = await checkDocumentFile(
      new File([JPEG], "x", { type: "application/pdf" }),
      "El archivo",
    );
    expect((jpeg as File).type).toBe("image/jpeg");
  });

  it("rechaza lo que no es foto ni PDF aunque diga serlo, la HEIC con su motivo y lo que pesa de más", async () => {
    expect(
      await checkDocumentFile(
        new File([bytes("<script>x</script>")], "f.pdf", { type: "application/pdf" }),
        "El comprobante",
      ),
    ).toBe("El comprobante tiene que ser una foto (JPG) o un PDF.");
    expect(await checkDocumentFile(new File([HEIC], "f.heic"), "El archivo")).toBe(
      heicMessage(true),
    );
    const big = new Uint8Array(3.5 * 1024 * 1024 + 1);
    big.set(PDF);
    expect(await checkDocumentFile(new File([big], "f.pdf"), "El archivo")).toBe(
      "El archivo pesa más de 3,5 MB: probá con otro.",
    );
    // En el navegador, antes de mandarlo: más pesado, la acción lo cortaría sin decir por qué.
    const tooBig = await prepareUpload(new File([big], "f.pdf")).catch((e: unknown) => e);
    expect(uploadMessage(tooBig, "otro")).toBe(PDF_TOO_BIG);
    expect(await checkDocumentFile(null, "El archivo")).toBeNull();
    expect(await checkDocumentFile(new File([], "vacío.pdf"), "El archivo")).toBeNull();
  });
});
