import { describe, expect, it } from "vitest";

import { PRINT_MANY_LIMIT, parsePrintIds, printCard, printMode } from "@/lib/print-many";

const id = (n: number) => `00000000-0000-4000-8000-${String(n).padStart(12, "0")}`;

describe("imprimir varias recetas (M8)", () => {
  it("toma los ids válidos, sin repetir y en su orden", () => {
    expect(parsePrintIds(`${id(2)},basura,${id(1)},${id(2).toUpperCase()}`)).toEqual({
      ids: [id(2), id(1)],
      dropped: 0,
    });
    expect(parsePrintIds([id(1), id(3)])).toEqual({ ids: [id(1), id(3)], dropped: 0 });
    expect(parsePrintIds(undefined)).toEqual({ ids: [], dropped: 0 });
  });

  it("corta en el tope y cuenta las que quedaron afuera", () => {
    const many = Array.from({ length: PRINT_MANY_LIMIT + 3 }, (_, i) => id(i + 1)).join(",");
    const { ids, dropped } = parsePrintIds(many);
    expect(ids).toHaveLength(PRINT_MANY_LIMIT);
    expect(dropped).toBe(3);
  });

  it("la ficha de entrada es Servicio y el modo, una por hoja", () => {
    expect(printCard(undefined)).toBe("servicio");
    expect(printCard("cualquiera")).toBe("servicio");
    expect(printCard("foto")).toBe("foto");
    expect(printMode(undefined)).toBe("hoja");
    expect(printMode("juntas")).toBe("juntas");
  });
});
