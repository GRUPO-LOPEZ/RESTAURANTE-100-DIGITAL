// Lector de facturas con IA (C1 de Soy, ADR-0087), de punta a punta con la lectura de MENTIRA: en la máquina de desarrollo y
// en CI la función `leer-factura` no tiene clave de la API y lee una factura inventada, siempre la misma (sin llamar a nadie
// ni gastar). Compras sube una foto en el alta, «Leer con la IA» precarga el comprobante y avisa qué revisar, crea la
// factura y la ficha muestra «La leyó la IA»; al guardar un cambio queda confirmada. Una persona sin el permiso de cargar
// facturas ni siquiera ve la pantalla. Con axe.
import AxeBuilder from "@axe-core/playwright";
import { expect, test, type Page } from "@playwright/test";

import { login } from "./helpers";

const COMPRAS = "compras@ejemplo.test";

async function axe(page: Page) {
  await expect(page).toHaveTitle(/\S/);
  const results = await new AxeBuilder({ page })
    .withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"])
    .analyze();
  expect(results.violations).toEqual([]);
}

// Una foto inventada: una captura JPEG de la pantalla.
async function photo(page: Page) {
  return {
    name: "factura-inventada.jpg",
    mimeType: "image/jpeg",
    buffer: await page.screenshot({ type: "jpeg", quality: 60 }),
  };
}

test.describe("en la computadora", () => {
  test.skip(({ isMobile }) => isMobile, "Solo en la computadora.");
  test("Compras lee una factura con la IA de mentira, la revisa, la crea y la ficha lo dice", async ({
    page,
  }) => {
    test.setTimeout(240_000);
    await page.setViewportSize({ width: 1440, height: 900 });
    // El número de la lectura de mentira (00001234) se pisa con uno que no se repite entre corridas.
    const number = String(700000 + (Date.now() % 200000));

    await login(page, COMPRAS, { mfa: true });
    await page.goto("/compras/facturas");
    await page.getByRole("link", { name: "Nueva factura" }).click();
    const dialog = page.getByRole("dialog", { name: "Nueva factura" });

    // Sin foto, no hay nada que leer: lo dice en palabras.
    await dialog.getByRole("button", { name: "Leer con la IA" }).click();
    await expect(dialog.getByText("Subí primero la foto o el PDF.")).toBeVisible();

    const supplier = dialog.getByLabel("Proveedor");
    const value = await supplier
      .locator("option", { hasText: "Verdulería Demo" })
      .getAttribute("value");
    await supplier.selectOption(value ?? "");
    await dialog.getByLabel("Foto o PDF de la factura").setInputFiles(await photo(page));
    await dialog.getByRole("button", { name: "Leer con la IA" }).click();

    // La lectura de mentira trae un aviso a propósito (no figura el vencimiento): hay algo para revisar.
    await expect(dialog.getByText(/La leyó la IA\. Revisá antes de crear/)).toBeVisible({
      timeout: 90_000,
    });
    await expect(dialog.getByLabel("Punto de venta")).toHaveValue("00003");
    await expect(dialog.getByLabel("Número", { exact: true })).toHaveValue("00001234");
    await axe(page);

    // Con la lectura hecha y su aviso, el modal sigue sin scroll en las cuatro pantallas (criterio 4 de Soy).
    for (const [width, height] of [
      [1440, 900],
      [1600, 900],
      [1715, 843],
      [1920, 1080],
    ] as const) {
      await page.setViewportSize({ width, height });
      const overflow = await dialog.evaluate((el) => {
        const scroller = [el, ...Array.from(el.querySelectorAll<HTMLElement>("*"))].find(
          (n) =>
            n.scrollHeight > n.clientHeight + 1 &&
            /(auto|scroll)/.test(getComputedStyle(n).overflowY),
        );
        return scroller
          ? scroller.tagName + " " + scroller.scrollHeight + ">" + scroller.clientHeight
          : "";
      });
      expect(overflow, `modal con scroll en ${width}×${height}`).toBe("");
    }
    await page.setViewportSize({ width: 1440, height: 900 });

    await dialog.getByLabel("Número", { exact: true }).fill(number);
    await dialog.getByRole("button", { name: "Crear y abrir la factura" }).click();

    // La ficha trae el renglón leído (ADR-0105): su precio sin IVA, con el nombre del papel.
    await expect(page.getByLabel("Precio sin IVA de Harina 000")).toHaveValue("100");
    // La ficha dice que la leyó la IA y cuántos puntos quedan por revisar.
    await expect(page.getByText(/La leyó la IA · quedan \d+ por revisar/)).toBeVisible();
    await page.getByRole("button", { name: /Ver cuáles/ }).click();
    const panel = page.getByRole("dialog", { name: "Qué hay que corregir" });
    await expect(panel.getByText("Dudas de la lectura con IA")).toBeVisible();
    await axe(page);
  });

  test("sin el permiso de cargar facturas no se ve el alta", async ({ page }) => {
    await login(page, "cocinero@ejemplo.test", { mfa: false });
    await page.goto("/compras/facturas/nueva");
    await expect(page.getByRole("button", { name: "Leer con la IA" })).toHaveCount(0);
  });
});
