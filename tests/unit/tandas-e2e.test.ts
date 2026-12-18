import { readdirSync } from "node:fs";
import { join } from "node:path";
import { describe, expect, it } from "vitest";

import tandas from "../e2e/tandas.json";

// Las tandas de Playwright en CI salen de tests/e2e/tandas.json (parejas por duración). Si se agrega o se borra un
// archivo de pruebas y no se anota ahí, una tanda lo correría dos veces o ninguna.
const files = readdirSync(join(__dirname, "../e2e")).filter((f) => f.endsWith(".spec.ts"));
const listed = tandas.tandas.flat();

describe("tandas de Playwright", () => {
  it("son 4", () => {
    expect(tandas.tandas).toHaveLength(4);
  });
  it("cada archivo de pruebas está en una sola tanda", () => {
    expect(listed.toSorted()).toEqual(files.toSorted());
  });
});
