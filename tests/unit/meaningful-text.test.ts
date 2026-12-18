import { describe, expect, it } from "vitest";

import { reasonField } from "@/lib/forms/schemas";
import { isMeaningfulText } from "@/lib/meaningful-text";

// Motivos que se entienden (S6 de Soy, ADR-0085). Los mismos casos que la pgTAP 470.
const MEANINGFUL = [
  "Vacaciones",
  "Cubre vacaciones",
  "Cambio de proveedor",
  "OC duplicada",
  "Precio nuevo",
  "Envío según pedido",
];
const NOT_MEANINGFUL = ["jhjh", "...", "asd", "xx xx", "a e", "12345", "ok", "Error"];

describe("motivos que se entienden", () => {
  it.each(MEANINGFUL)("«%s» pasa", (text) => {
    expect(isMeaningfulText(text)).toBe(true);
    expect(reasonField.safeParse(text).success).toBe(true);
  });

  it.each(NOT_MEANINGFUL)("«%s» no pasa", (text) => {
    expect(isMeaningfulText(text)).toBe(false);
    expect(reasonField.safeParse(text).success).toBe(false);
  });
});
