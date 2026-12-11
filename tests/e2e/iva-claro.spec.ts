// M4 de la revisión de Soy: el IVA lo define el rubro y se ve dónde. Compras lo cambia en la ficha del rubro (con motivo
// y en el lote de la barra), la ficha de cada materia prima lo muestra con el enlace a su rubro, y al proponer un precio
// la alícuota es la del rubro. Las dos fichas siguen sin scroll. Al final el rubro vuelve a su IVA.
import AxeBuilder from "@axe-core/playwright";
import { expect, test, type Page } from "@playwright/test";

import { DESK_SIZES, login, noPageScroll } from "./helpers";

const ACEITES = "00000000-0000-4000-8000-000000000706";
const ACEITE_DE_OLIVA = "/materias-primas/00000000-0000-4000-8000-000000000833";

const sheet = (page: Page) =>
  page.getByRole("region", { name: "Ficha de Aceites y grasas", exact: true });

async function setVat(page: Page, rate: string, reason: string) {
  await page.goto(`/rubros?rubro=${ACEITES}`);
  const card = sheet(page);
  await expect(card).toBeVisible();
  await card.getByRole("combobox", { name: /IVA del rubro/ }).selectOption(rate);
  await card.getByLabel("Motivo de los cambios").fill(reason);
  await card.getByRole("button", { name: "Guardar cambios" }).click();
  await expect(card.getByText("Cambios guardados.")).toBeVisible();
}

test("el IVA del rubro se cambia en su ficha y llega a la materia prima y al precio", async ({
  page,
  isMobile,
}) => {
  test.skip(isMobile, "El rubro se edita en la computadora.");
  test.setTimeout(180_000);
  await login(page, "compras@ejemplo.test", { mfa: true });

  await setVat(page, "10.5", "Prueba del IVA del rubro");
  const results = await new AxeBuilder({ page })
    .withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"])
    .analyze();
  expect(results.violations).toEqual([]);
  for (const size of DESK_SIZES) {
    await page.setViewportSize(size);
    await noPageScroll(page, `la ficha del rubro (${size.width}×${size.height})`);
  }

  // La ficha de la materia prima dice de dónde sale el IVA y lleva al rubro.
  await page.goto(ACEITE_DE_OLIVA);
  const vat = page.getByRole("link", { name: "IVA 10,5 %, lo define el rubro Aceites y grasas" });
  await expect(vat).toBeVisible();
  for (const size of DESK_SIZES) {
    await page.setViewportSize(size);
    await noPageScroll(page, `la ficha de la materia prima (${size.width}×${size.height})`);
  }

  // Al proponer un precio, la alícuota es la del rubro, y sin factura no hay IVA.
  await page.getByRole("button", { name: "Proponer precio" }).filter({ visible: true }).click();
  const panel = page.getByRole("dialog", { name: "Proponer precio" });
  await expect(panel.locator("#precio-iva")).toHaveValue("10.5");
  await expect(
    panel.getByText("Sale del rubro Aceites y grasas; podés cambiarla para este precio."),
  ).toBeVisible();
  await panel.getByText("Sin factura", { exact: true }).click();
  await expect(panel.locator("#precio-iva")).toBeHidden();
  await page.keyboard.press("Escape");

  await vat.click();
  await expect(sheet(page)).toBeVisible();
  await setVat(page, "21", "Vuelve a su IVA después de la prueba");
});

test("quien solo lee ve el IVA del rubro en la ficha de la materia prima", async ({ page }) => {
  test.setTimeout(120_000);
  await login(page, "auditor@ejemplo.test");
  await page.goto(ACEITE_DE_OLIVA);
  await expect(
    page.getByRole("link", { name: /^IVA [\d,]+ %, lo define el rubro Aceites y grasas$/ }),
  ).toBeVisible();
});
