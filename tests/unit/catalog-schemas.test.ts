// Formularios del catálogo (Fase 2, etapa 2.1 A): los mismos formatos que exige la base, para que
// la persona vea el error antes de enviar.
import { describe, expect, it } from "vitest";

import { cleanSearch } from "@/lib/catalog";
import { fieldErrors, schemas } from "@/lib/forms/schemas";

function errorsOf(name: keyof typeof schemas, values: Record<string, string>) {
  const parsed = schemas[name].safeParse(values);
  return parsed.success ? {} : fieldErrors(parsed.error);
}

const ingredient = {
  name: "Rúcula",
  category_id: "00000000-0000-4000-8000-000000000701",
  recipe_unit: "g",
  reason: "Alta nueva",
};

describe("formularios del catálogo", () => {
  it("el código no se escribe: lo arma la base y viaja solo el de la vista previa (ADR-0041)", () => {
    const parsed = schemas.ingredient.safeParse({ ...ingredient, code: "ING-0051" });
    expect(parsed.success && "code" in parsed.data).toBe(false);
    expect(errorsOf("ingredient", { ...ingredient, expected_code: "MPR-VER-0001" })).toEqual({});
    expect(errorsOf("ingredient", { ...ingredient, expected_code: "" })).toEqual({});
    expect(errorsOf("ingredient", { ...ingredient, expected_code: "mpr ver" })).toHaveProperty(
      "expected_code",
    );
    expect(errorsOf("ingredient", { ...ingredient, category_id: "" })).toEqual({
      category_id: "Elegí el rubro.",
    });
  });

  it("una materia prima se usa en recetas en cualquier medida del catálogo (la base guarda g, ml o unidad)", () => {
    expect(errorsOf("ingredient", ingredient)).toEqual({});
    expect(errorsOf("ingredient", { ...ingredient, recipe_unit: "kg" })).toEqual({});
    expect(errorsOf("ingredient", { ...ingredient, recipe_unit: "" })).toEqual({
      recipe_unit: "Elegí en qué se usa en las recetas.",
    });
    expect(errorsOf("ingredient", { ...ingredient, recipe_unit: "KG; drop" })).toHaveProperty(
      "recipe_unit",
    );
  });

  it("los números aceptan coma decimal y tienen que ser mayores que cero", () => {
    const conversion = {
      kind: "density",
      factor: "0,92",
      source: "measured",
      measured_on: "2026-10-01",
      reason: "Medición",
    };
    expect(errorsOf("conversion", conversion)).toEqual({});
    expect(errorsOf("conversion", { ...conversion, factor: "0.92" })).toEqual({});
    expect(errorsOf("conversion", { ...conversion, factor: "0" })).toEqual({
      factor: "Tiene que ser mayor que cero.",
    });
    expect(errorsOf("conversion", { ...conversion, factor: "uno" })).toEqual({
      factor: "Escribí un número, por ejemplo 0,92.",
    });
  });

  it("una conversión necesita fuente y fecha: nunca se supone", () => {
    expect(
      errorsOf("conversion", {
        kind: "density",
        factor: "0,92",
        source: "",
        reason: "Medición nueva",
      }),
    ).toEqual({
      source: "Elegí de dónde sale el dato.",
      measured_on: "Elegí la fecha de la medición.",
    });
  });

  it("un producto de compra dice cuánto trae: unidades de 1 a 10.000 y contenido positivo", () => {
    const product = {
      code: "PROD-1",
      description: "Aceite de oliva, caja de 12 × 500 ml",
      package_unit: "box",
      units_per_package: "12",
      content_per_unit: "500",
      content_unit: "ml",
      reason: "Alta nueva",
    };
    expect(errorsOf("product", product)).toEqual({});
    expect(errorsOf("product", { ...product, units_per_package: "0" })).toEqual({
      units_per_package: "De 1 a 10.000.",
    });
    expect(errorsOf("product", { ...product, content_per_unit: "" })).toHaveProperty(
      "content_per_unit",
    );
  });

  it("un alérgeno puede volver a «sin dato» (estado vacío)", () => {
    const allergen = {
      allergen_id: "00000000-0000-4000-8000-000000000951",
      status: "",
      reason: "Se corrige",
    };
    expect(errorsOf("allergen", allergen)).toEqual({});
    expect(errorsOf("allergen", { ...allergen, status: "sin_alergenos" })).toEqual({
      status: "Elegí el estado.",
    });
  });

  // ADR-0050: el código lo pone la base y el CUIT se controla con su dígito verificador.
  it("el CUIT del proveedor es opcional y, si se carga, tiene que ser válido", () => {
    const supplier = { name: "Verdulería", reason: "Alta nueva" };
    expect(errorsOf("supplier", supplier)).toEqual({});
    expect(errorsOf("supplier", { ...supplier, tax_id: "30-12345678-1" })).toEqual({});
    expect(errorsOf("supplier", { ...supplier, tax_id: "30-12345678-9" })).toEqual({
      tax_id: "El CUIT no es válido: revisá los números.",
    });
    expect(errorsOf("supplier", { ...supplier, tax_id: "CUIT" })).toEqual({
      tax_id: "El CUIT no es válido: revisá los números.",
    });
  });
});

describe("búsqueda de materias primas", () => {
  it("solo deja letras, números, espacios y guiones (arma un filtro de PostgREST)", () => {
    expect(cleanSearch("  Muzza  ")).toBe("Muzza");
    expect(cleanSearch("ñoquis,id.eq.1)")).toBe("ñoquisideq1");
    expect(cleanSearch("ING-001")).toBe("ING-001");
    expect(cleanSearch("(),%*")).toBeUndefined();
    expect(cleanSearch(undefined)).toBeUndefined();
    expect(cleanSearch("x".repeat(80))).toHaveLength(60);
  });
});
