// M3 de la revisión de Soy: el código del proveedor en la ficha y el más barato entre proveedores.
import { describe, expect, it } from "vitest";

import { cheapestProducts, type ProductPrice } from "@/lib/prices";
import { productChanges, type ProductFormValues } from "@/lib/purchase-product";

const price = (
  productId: string,
  unitCost: number | null,
  extra: Partial<ProductPrice> = {},
): ProductPrice => ({
  productId,
  priceRecordId: unitCost === null ? null : `r-${productId}`,
  priceLevel: "group",
  inherited: true,
  validFrom: "2026-12-01",
  packageCost: unitCost,
  unitCost,
  baseUnit: "g",
  stale: false,
  daysOld: 9,
  status: unitCost === null ? "missing_price" : "ok",
  isActive: true,
  origin: null,
  ...extra,
});

describe("cheapestProducts", () => {
  it("marca el de menor precio por unidad", () => {
    expect([...cheapestProducts([price("a", 3), price("b", 2.5), price("c", 4)])]).toEqual(["b"]);
  });
  it("si empatan, marca los dos", () => {
    expect([...cheapestProducts([price("a", 2), price("b", 2), price("c", 4)])].sort()).toEqual([
      "a",
      "b",
    ]);
  });
  it("con uno solo no hay nada que comparar", () => {
    expect(cheapestProducts([price("a", 2), price("b", null)]).size).toBe(0);
  });
  it("no cuenta los desactualizados ni los que ya no se compran", () => {
    expect([
      ...cheapestProducts([
        price("a", 1, { stale: true }),
        price("b", 1.5, { isActive: false }),
        price("c", 3),
        price("d", 4),
      ]),
    ]).toEqual(["c"]);
  });
});

describe("el código del proveedor en la edición", () => {
  const original: ProductFormValues = {
    description: "Tomate perita, cajón de 10 kg",
    brand_name: "",
    supplier_id: "s1",
    supplier_sku: "",
    notes: "",
    is_active: "true",
  };
  it("viaja solo si cambió", () => {
    expect(productChanges(original, { ...original })).toEqual({});
    expect(productChanges(original, { ...original, supplier_sku: " tom10k " })).toEqual({
      supplier_sku: "tom10k",
    });
  });
});
