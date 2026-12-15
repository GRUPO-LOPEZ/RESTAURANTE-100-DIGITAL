// Errores y avisos de una receta (pedido de Joaco, 2026-12-15): lo que impide pedir la revisión sale en rojo, con su
// explicación y dónde se arregla; el botón «Enviar a revisión» no envía y abre la lista; y el listado de Recetas marca
// el borrador con errores. Se prueba con una receta nueva (vacía: sin ingredientes, sin pasos y sin rendimiento).
import { expect, test, type Page } from "@playwright/test";

import { chooseLocal, fillSheetRow, login } from "./helpers";

const uuid = (n: number) => `00000000-0000-4000-8000-${String(n).padStart(12, "0")}`;
const PASTAS_CENTRO = uuid(201);
const SIZES = [
  { width: 1440, height: 900 },
  { width: 1600, height: 900 },
  { width: 1715, height: 843 },
  { width: 1920, height: 1080 },
];

async function newDish(page: Page, name: string) {
  await page.goto("/recetas/nueva");
  await page.locator("#rec-alta-alcance").selectOption({ label: "De la marca Demo Pastas" });
  await page.getByRole("group", { name: "Tipo" }).getByText("Plato", { exact: true }).click();
  await page.locator("#rec-alta-categoria").selectOption({ label: "Pastas" });
  await page.locator("#rec-alta-nombre").fill(name);
  await page.locator("#rec-alta-motivo").fill("Prueba de errores de la receta");
  await page.getByRole("button", { name: "Crear receta" }).click();
  await expect(page.getByRole("heading", { name, exact: true })).toBeVisible();
}

test.describe("en la computadora", () => {
  test.skip(({ isMobile }) => isMobile, "La ficha se carga en la computadora (ADR-0036).");

  test("una receta vacía dice qué le falta y dónde se arregla, y el listado la marca", async ({
    page,
  }) => {
    test.setTimeout(180_000);
    const name = `Receta con errores ${Date.now() % 1_000_000}`;
    await login(page, "director@ejemplo.test", { mfa: true });
    await chooseLocal(page, PASTAS_CENTRO);
    await newDish(page, name);

    // La franja roja nombra los tres errores y el botón de enviar no envía: abre la lista.
    const strip = page.getByRole("status").filter({ hasText: "No se puede enviar a revisión" });
    await expect(strip).toContainText("3 errores");
    await expect(strip).toContainText("Sin ingredientes, Sin pasos y 1 más");
    for (const size of SIZES) {
      await page.setViewportSize(size);
      const overflow = await page.evaluate(
        () => document.documentElement.scrollHeight - window.innerHeight,
      );
      await page.screenshot({
        path: `docs/capturas/errores-de-la-receta/${size.width}x${size.height}.png`,
      });
      expect(overflow, `sin scroll de página en ${size.width}×${size.height}`).toBeLessThanOrEqual(
        0,
      );
    }
    await page.setViewportSize({ width: 1600, height: 900 });
    await page.getByRole("button", { name: "Enviar a revisión (hay errores)" }).click();
    const panel = page.getByRole("dialog", { name: "Antes de enviar a revisión" });
    await expect(panel).toBeVisible();
    await page.screenshot({ path: "docs/capturas/errores-de-la-receta/panel.png" });
    await expect(panel.getByText("Sin pasos", { exact: true })).toBeVisible();
    await expect(panel.getByText("La receta necesita al menos un paso.")).toBeVisible();

    // Cada error lleva a donde se arregla: «Agregar un paso» abre el procedimiento con un paso nuevo.
    await panel.getByRole("button", { name: "Agregar un paso →" }).click();
    await expect(page.getByRole("dialog", { name: "Procedimiento" })).toBeVisible();
    await page.getByRole("button", { name: "Listo" }).click();
    // Con un paso cargado (aunque no se guardó) el error ya no está.
    await expect(strip).toContainText("2 errores");
    await expect(strip).not.toContainText("Sin pasos");

    // Un ingrediente completo saca el error de los ingredientes.
    await fillSheetRow(page, 1, "DEMO-ING-027", /Harina 000/, "100", "g");
    await expect(strip).toContainText("1 error");
    await expect(strip).not.toContainText("Sin ingredientes");

    // El listado marca el borrador, con el primer error.
    await page.goto(`/recetas?q=${encodeURIComponent(name)}`);
    const row = page.getByRole("row").filter({ hasText: name }).first();
    await expect(row).toContainText("3 errores");
    await expect(row).toContainText("La receta no tiene ingredientes.");
  });
});
