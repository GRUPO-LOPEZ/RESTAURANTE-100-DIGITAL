import ExcelJS from "exceljs";
import { PDFDocument, StandardFonts } from "pdf-lib";

// Listas de precios inventadas para las pruebas (ADR-0071). Nunca listas reales: se arman acá, en memoria.

const ROWS = [
  ["FR007", "Albahaca fresca, por kg", 1899.72, 0, 10.5],
  ["FR008", "Perejil, por kg", 2047.68, 5, 21],
  ["FR011", "Carne picada especial, por kg", 2491.56, 0, 10.5],
] as const;

// Un Excel con una portada sin encabezados y la lista en la segunda hoja, con encabezados de otro proveedor.
export async function excelFixture(): Promise<ArrayBuffer> {
  const wb = new ExcelJS.Workbook();
  const cover = wb.addWorksheet("Portada");
  cover.addRow(["Distribuidora Ejemplo (ficticia)"]);
  cover.addRow(["Lista de noviembre"]);
  const ws = wb.addWorksheet("Precios");
  ws.addRow(["Lista de precios — ficticia"]);
  ws.addRow([]);
  ws.addRow(["Cód.", "Descripción", "Precio s/IVA", "Desc. %", "Alícuota"]);
  ws.addRow(["VERDURAS"]);
  for (const r of ROWS) ws.addRow([...r]);
  ws.addRow(["", "Total", 6438.96]);
  const buf = new Uint8Array(await wb.xlsx.writeBuffer());
  return buf.buffer.slice(buf.byteOffset, buf.byteOffset + buf.byteLength) as ArrayBuffer;
}

// Un CSV como lo guarda Excel en castellano: «;», coma decimal, puntos de miles y comillas.
export function csvFixture(): ArrayBuffer {
  const text =
    "﻿Codigo;Articulo;Precio de lista;Bonif. 1 %;IVA\r\n" +
    'FR007;"Albahaca fresca; por kg";1.899,72;0;10,5\r\n' +
    "FR008;Perejil, por kg;2.047,68;5;21\r\n";
  return new TextEncoder().encode(text).buffer as ArrayBuffer;
}

// Un PDF hecho por computadora, con la tabla en columnas (los números alineados a la derecha).
export async function pdfFixture(withText = true): Promise<ArrayBuffer> {
  const doc = await PDFDocument.create();
  const page = doc.addPage([595, 842]);
  if (withText) {
    const font = await doc.embedFont(StandardFonts.Helvetica);
    const head = ["Codigo", "Articulo", "Precio", "IVA"];
    const xs = [40, 120, 380, 480];
    head.forEach((t, i) => page.drawText(t, { x: xs[i] ?? 0, y: 760, size: 10, font }));
    ROWS.forEach((r, i) => {
      const y = 740 - i * 18;
      page.drawText(r[0], { x: 40, y, size: 10, font });
      page.drawText(r[1], { x: 120, y, size: 10, font });
      const price = r[2].toLocaleString("es-AR", { minimumFractionDigits: 2 });
      page.drawText(price, { x: 420 - font.widthOfTextAtSize(price, 10), y, size: 10, font });
      page.drawText(String(r[4]).replace(".", ","), { x: 480, y, size: 10, font });
    });
  } else {
    // Escaneado: solo un rectángulo, sin texto.
    page.drawRectangle({ x: 40, y: 600, width: 500, height: 200 });
  }
  const bytes = await doc.save();
  return bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer;
}

export const PNG_HEAD = new Uint8Array([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);

// Como las listas de vinos reales que mandó Soy (2026-12-09), con nombres y precios inventados: la tabla tiene los
// títulos partidos en varios renglones y centrados («PRECIO / CAJA / PRECIO NETO / CON IVA»), los datos alineados a la
// izquierda, un título de tabla arriba y una segunda tabla con los mismos títulos.
export async function pdfStackedFixture(): Promise<ArrayBuffer> {
  const doc = await PDFDocument.create();
  const page = doc.addPage([842, 595]);
  const font = await doc.embedFont(StandardFonts.Helvetica);
  const t = (s: string, x: number, y: number) => page.drawText(s, { x, y, size: 8, font });
  const table = (top: number, rows: string[][]) => {
    t("LINEA DE PRUEBA", 380, top + 20);
    t("PRECIO", 438, top);
    t("PRECIO", 569, top);
    t("CAJA", 443, top - 11);
    t("BOTELLA", 566, top - 11);
    t("CODIGO", 86, top - 16);
    t("VARIEDAD", 183, top - 16);
    t("PRESENTACION", 307, top - 16);
    t("PRECIO", 471, top - 30);
    t("PRECIO", 601, top - 30);
    t("PRECIO NETO", 395, top - 35);
    t("PRECIO NETO", 526, top - 35);
    t("CON IVA", 469, top - 41);
    t("CON IVA", 599, top - 41);
    rows.forEach((r, i) => {
      const y = top - 53 - i * 14;
      [81, 121, 298, 400, 470, 532, 602].forEach((x, k) => t(r[k] ?? "", x, y));
    });
  };
  table(366, [
    [
      "9001-24",
      "Parcela Uno (Pinot Noir)",
      "CAJA x 6 BOT x 750cc",
      "100.000,00",
      "121.000",
      "16.666,67",
      "20.167",
    ],
    [
      "9002-24",
      "Parcela Dos (Pinot Noir)",
      "CAJA x 6 BOT x 750cc",
      "200.000,00",
      "242.000",
      "33.333,33",
      "40.333",
    ],
  ]);
  table(200, [
    [
      "9003-21",
      "Parcela Tres (Pinot Noir)",
      "CAJA x 3 BOT x 750cc",
      "300.000,00",
      "363.000",
      "100.000,00",
      "121.000",
    ],
  ]);
  const bytes = await doc.save();
  return bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer;
}

// Como la otra lista real: secciones con su título, la columna del nombre titulada con el nombre de la línea
// («LINEA RESERVA», sin «Artículo»), la presentación aparte y los importes con «$». Nombres y precios inventados.
export async function pdfSectionsFixture(): Promise<ArrayBuffer> {
  const doc = await PDFDocument.create();
  const page = doc.addPage([595, 842]);
  const font = await doc.embedFont(StandardFonts.Helvetica);
  const t = (s: string, x: number, y: number) => page.drawText(s, { x, y, size: 5, font });
  const xs = [127, 165, 290, 354, 389, 423, 458];
  let y = 740;
  const section = (title: string, line: string, rows: string[][]) => {
    t(title, 167, y);
    y -= 12;
    ["CODIGO", line, "PRESENTACION", "PRECIO $", "IVA 21%", "TOTAL $", "$ x BOT"].forEach((s, k) =>
      t(s, xs[k] ?? 0, y),
    );
    for (const r of rows) {
      y -= 9;
      r.forEach((s, k) => t(s, xs[k] ?? 0, y));
    }
    y -= 14;
  };
  section("TINTOS", "LINEA RESERVA", [
    [
      "00100000001",
      "MALBEC",
      "6 x 750 CC",
      "$ 10.000,00",
      "$ 2.100,00",
      "$ 12.100,00",
      "$ 2.016,67",
    ],
    [
      "00100000002",
      "MALBEC",
      "12 x 375 CC",
      "$ 15.000,00",
      "$ 3.150,00",
      "$ 18.150,00",
      "$ 1.512,50",
    ],
  ]);
  section("BLANCOS", "LINEA CLASICA", [
    [
      "00100000003",
      "TORRONTES",
      "6 x 750 CC",
      "$ 8.000,00",
      "$ 1.680,00",
      "$ 9.680,00",
      "$ 1.613,33",
    ],
  ]);
  const bytes = await doc.save();
  return bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer;
}
