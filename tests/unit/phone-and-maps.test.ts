import { describe, expect, it } from "vitest";

import { googleMapsUrl } from "@/lib/maps";
import { formatArPhone } from "@/lib/phone";
import { whatsappNumber } from "@/lib/price-list-request";

describe("teléfonos con +54 (P3 de Soy)", () => {
  it.each([
    ["011 4000-0900", "+54 11 4000-0900"],
    ["11 4000 0900", "+54 11 4000 0900"],
    ["0351 15 555 1234", "+54 351 15 555 1234"],
    ["  011   4000-0900 ", "+54 11 4000-0900"],
    ["+54 9 11 5000-0001", "+54 9 11 5000-0001"],
    ["+598 2 900 0000", "+598 2 900 0000"],
    ["", ""],
  ])("%s → %s", (input, output) => {
    expect(formatArPhone(input)).toBe(output);
  });

  it("el número con +54 sigue armando el enlace de WhatsApp", () => {
    expect(whatsappNumber(formatArPhone("011 15 5000-0001"))).toBe("5491150000001");
  });
});

describe("Ver en Google Maps (P2 de Soy)", () => {
  it("arma la búsqueda con la dirección, la localidad, la provincia y el país", () => {
    expect(
      googleMapsUrl({ address: "Calle Ficticia 900", locality: "Monserrat", province: "CABA" }),
    ).toBe(
      "https://www.google.com/maps/search/?api=1&query=Calle%20Ficticia%20900%2C%20Monserrat%2C%20CABA%2C%20Argentina",
    );
  });

  it("codifica los caracteres especiales", () => {
    expect(googleMapsUrl({ address: "Av. Güemes 1º & 2" })).toBe(
      "https://www.google.com/maps/search/?api=1&query=Av.%20G%C3%BCemes%201%C2%BA%20%26%202%2C%20Argentina",
    );
  });

  it("sin dirección no hay enlace", () => {
    expect(googleMapsUrl({ address: "  " })).toBeNull();
  });
});

describe("CUIT de la razón social con dígito verificador (P4 de Soy)", () => {
  it("rechaza un CUIT con el dígito mal y acepta uno bueno, con o sin guiones", async () => {
    const { taxId } = await import("@/lib/forms/schemas");
    expect(taxId.safeParse("30-50000002-9").success).toBe(true);
    expect(taxId.safeParse("30500000029").success).toBe(true);
    const bad = taxId.safeParse("30-50000002-1");
    expect(bad.success).toBe(false);
    expect(bad.error?.issues[0]?.message).toBe("El CUIT no es válido: revisá los números.");
  });
});
