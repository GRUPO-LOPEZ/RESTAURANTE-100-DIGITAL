// C4 (revisión de staging de Soy, e07): la orden de compra completa para imprimir o guardar en PDF. Compras ve los
// precios y el total; la cocinera ve la misma hoja sin importes. La OC enviada del seed no tiene precios congelados
// (se mandó antes de C4): la hoja lo avisa. Congelar el precio al enviar lo prueba la pgTAP 496. Con axe.
import AxeBuilder from "@axe-core/playwright";
import { expect, test, type Page } from "@playwright/test";

import { login } from "./helpers";

const COCINERA = "cocinero@ejemplo.test";
const COMPRAS = "compras@ejemplo.test";
const PCE = "00000000-0000-4000-8000-000000000201";

async function axe(page: Page) {
  const results = await new AxeBuilder({ page })
    .withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"])
    .analyze();
  expect(results.violations).toEqual([]);
}

async function openPrint(page: Page, number: string) {
  await page.goto(`/compras/ordenes?estado=todas&local=${PCE}`);
  await page
    .getByRole("table", { name: "Órdenes de compra" })
    .getByRole("link", { name: new RegExp(number) })
    .first()
    .click();
  await page.getByRole("link", { name: "Ver para imprimir" }).click();
  await expect(
    page.getByRole("heading", { level: 1, name: `Orden de compra ${number}` }),
  ).toBeVisible();
}

test.describe("la orden de compra para imprimir", () => {
  test.skip(({ isMobile }) => isMobile, "La hoja se arma en la computadora (ADR-0036).");

  test("Compras ve la hoja completa con precios y total", async ({ page }) => {
    await login(page, COMPRAS, { mfa: true });
    await openPrint(page, "PCE-0003");
    const sheet = page.getByRole("article", { name: "Orden de compra PCE-0003" });
    await expect(sheet.getByRole("region", { name: "Pide" })).toContainText("CUIT");
    await expect(sheet.getByRole("region", { name: "Proveedor" })).toContainText(
      "Condición de pago",
    );
    await expect(sheet.getByRole("columnheader", { name: "Precio" })).toBeVisible();
    await expect(sheet.getByRole("rowheader", { name: /^Total/ })).toBeVisible();
    await expect(sheet.getByText("Emitió")).toBeVisible();
    await expect(page.getByRole("button", { name: "Imprimir o guardar en PDF" })).toBeVisible();
    await axe(page);
  });

  test("la cocinera ve la misma hoja sin importes", async ({ page }) => {
    await login(page, COCINERA);
    await openPrint(page, "PCE-0003");
    const sheet = page.getByRole("article", { name: "Orden de compra PCE-0003" });
    await expect(sheet.getByRole("columnheader", { name: "Descripción" })).toBeVisible();
    await expect(sheet.getByRole("columnheader", { name: "Precio" })).toHaveCount(0);
    await expect(sheet.getByRole("rowheader", { name: /^Total/ })).toHaveCount(0);
    await axe(page);
  });
});
