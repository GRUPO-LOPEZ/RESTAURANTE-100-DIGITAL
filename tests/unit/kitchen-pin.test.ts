import { describe, expect, it } from "vitest";

import {
  PIN_PATTERN,
  newToken,
  pinHash,
  tokenHash,
  usablePepper,
} from "../../supabase/functions/_shared/pin";

const PEPPER = "a".repeat(40);
const ANA = "00000000-0000-4000-8000-000000000001";
const JUAN = "00000000-0000-4000-8000-000000000002";

describe("PIN de cocina", () => {
  it("fuera de local exige un secreto largo", () => {
    expect(usablePepper(undefined, false)).toBe("");
    expect(usablePepper("corto", false)).toBe("");
    expect(usablePepper(PEPPER, false)).toBe(PEPPER);
    expect(usablePepper(undefined, true)).not.toBe("");
  });

  it("la huella cambia con la persona, el PIN y el secreto", async () => {
    const base = await pinHash(PEPPER, ANA, "1234");
    expect(base).toMatch(/^[0-9a-f]{64}$/);
    expect(await pinHash(PEPPER, ANA.toUpperCase(), "1234")).toBe(base);
    expect(await pinHash(PEPPER, JUAN, "1234")).not.toBe(base);
    expect(await pinHash(PEPPER, ANA, "1235")).not.toBe(base);
    expect(await pinHash("b".repeat(40), ANA, "1234")).not.toBe(base);
  });

  it("acepta solo 4 números", () => {
    for (const bad of ["123", "12345", "12a4", " 1234", ""])
      expect(PIN_PATTERN.test(bad)).toBe(false);
    expect(PIN_PATTERN.test("0000")).toBe(true);
  });

  it("las llaves son al azar y se guardan por su huella", async () => {
    const a = newToken();
    expect(a).toMatch(/^[0-9a-f]{64}$/);
    expect(newToken()).not.toBe(a);
    expect(await tokenHash(a)).toMatch(/^[0-9a-f]{64}$/);
    expect(await tokenHash(a)).not.toBe(a);
  });
});
