import { describe, expect, it } from "vitest";

import {
  MIN_SECRET_LENGTH,
  safeError,
  sameSecret,
  usableSecret,
} from "@/supabase/functions/dispatch-messages/guard";

// La función que manda los pedidos de lista por mail (ADR-0072): quién la puede llamar y qué error se guarda.
describe("la clave del disparador", () => {
  it("solo coincide la misma clave, y nunca una vacía", () => {
    expect(sameSecret("una-clave", "una-clave")).toBe(true);
    expect(sameSecret("una-clave", "otra-clave")).toBe(false);
    expect(sameSecret("una-clave", "una-clave-mas-larga")).toBe(false);
    expect(sameSecret("una-clave-mas-larga", "una-clave")).toBe(false);
    expect(sameSecret("", "")).toBe(false);
    expect(sameSecret("", "una-clave")).toBe(false);
  });
  it("fuera de local, una clave corta no vale", () => {
    const short = "grupolf2026";
    const long = "x".repeat(MIN_SECRET_LENGTH);
    expect(usableSecret(short, false)).toBe("");
    expect(usableSecret(long, false)).toBe(long);
    expect(usableSecret("solo-para-desarrollo-local", true)).toBe("solo-para-desarrollo-local");
    // Sin clave usable, ningún pedido pasa (ni el que manda la vacía).
    expect(sameSecret("", usableSecret(short, false))).toBe(false);
  });
});

describe("el error que se guarda", () => {
  const pass = "abcd efgh ijkl mnop";
  const user = "compras@ejemplo.test";
  it("no lleva el usuario ni la contraseña, tampoco en base64", () => {
    const text = safeError(
      new Error(`Invalid login for ${user} with ${pass} (AUTH ${btoa(pass)})`),
      [pass, user],
    );
    expect(text).not.toContain(pass);
    expect(text).not.toContain(user);
    expect(text).not.toContain(btoa(pass));
    expect(text).toContain("[oculto]");
  });
  it("es un renglón corto, y nunca vacío", () => {
    expect(safeError(new Error(`uno\n\ndos ${"x".repeat(500)}`), []).length).toBe(300);
    expect(safeError(new Error("uno\n\ndos"), [])).toBe("uno dos");
    expect(safeError(new Error("   "), [])).toBe("Error de envío");
    expect(safeError("texto suelto", ["ñandú-clave"])).toBe("texto suelto");
  });
});
