import { describe, expect, it } from "vitest";

import { mailStatus, whatsappLink, whatsappNumber } from "@/lib/price-list-request";

// El pedido de la lista nueva (ADR-0072): el número de WhatsApp, el enlace y el estado del mail.
describe("el número de WhatsApp", () => {
  it("pasa los formatos de acá a 549 + característica + número", () => {
    expect(whatsappNumber("11 5000-0001")).toBe("5491150000001");
    expect(whatsappNumber("+54 11 5000-0001")).toBe("5491150000001");
    expect(whatsappNumber("+54 9 11 5000-0001")).toBe("5491150000001");
    expect(whatsappNumber("011 15 5000-0001")).toBe("5491150000001");
    expect(whatsappNumber("0351 15 412-3456")).toBe("5493514123456");
    expect(whatsappNumber("00 54 9 351 412 3456")).toBe("5493514123456");
  });
  it("lo que no es un número no da enlace", () => {
    expect(whatsappNumber("")).toBeNull();
    expect(whatsappNumber(null)).toBeNull();
    expect(whatsappNumber("123")).toBeNull();
    expect(whatsappLink("123", "hola")).toBeNull();
  });
  it("el enlace lleva el texto codificado", () => {
    expect(whatsappLink("11 5000-0001", "Hola, ¿nos mandan la lista?")).toBe(
      "https://wa.me/5491150000001?text=Hola%2C%20%C2%BFnos%20mandan%20la%20lista%3F",
    );
  });
});

describe("el estado del pedido por mail", () => {
  const base = { sent_at: null, attempts: 0, created_at: "2026-11-27T09:45:00Z" };
  it("con palabra en cada caso", () => {
    expect(mailStatus(null, null)).toEqual({ label: "Sin correo cargado", status: "none" });
    expect(mailStatus(null, "a@b.test").label).toBe("Sin pedir por mail");
    expect(mailStatus({ ...base, status: "queued" }, "a@b.test")).toEqual({
      label: "Pedido por mail: en cola",
      status: "none",
    });
    expect(mailStatus({ ...base, status: "queued", attempts: 2 }, "a@b.test").status).toBe("warn");
    expect(
      mailStatus({ ...base, status: "sent", sent_at: "2026-11-27T10:00:00Z" }, "a@b.test").label,
    ).toBe("Pedido por mail el 27/11");
    // A las 22 h de la Argentina (1:30 del día siguiente en UTC) es el mismo día acá.
    expect(
      mailStatus({ ...base, status: "sent", sent_at: "2026-11-28T01:30:00+00:00" }, "a@b.test"),
    ).toEqual({ label: "Pedido por mail el 27/11", status: "info" });
    expect(mailStatus({ ...base, status: "failed" }, "a@b.test")).toEqual({
      label: "No salió: revisá el correo del proveedor",
      status: "bad",
    });
  });
});
