// M8 de la revisión de Soy (c13): imprimir varias recetas juntas. Desde Recetas, «Imprimir varias» trae marcadas las del
// filtro con versión vigente; se elige la ficha y si van una por hoja o juntas, y la vista previa tiene una ficha por
// receta, cada una con su encabezado. Sin precios. Con el Chef (edita) y el cocinero (solo lee).
import AxeBuilder from "@axe-core/playwright";
import { expect, test, type Page } from "@playwright/test";

import { DESK_SIZES, login } from "./helpers";

const LOCAL = "00000000-0000-4000-8000-000000000201";

async function openDialog(page: Page) {
  await page.goto(`/recetas?local=${LOCAL}`);
  await page.getByRole("button", { name: "Imprimir varias" }).click();
  const dialog = page.getByRole("dialog", { name: "Imprimir varias recetas" });
  await expect(dialog).toBeVisible();
  // Las recetas se leen al abrir: se espera a que lleguen antes de contarlas.
  await expect(dialog.getByRole("checkbox").first()).toBeVisible();
  return dialog;
}

for (const who of [
  { name: "quien edita", email: "chefgrupo@ejemplo.test" },
  { name: "quien solo lee", email: "cocinero@ejemplo.test" },
]) {
  test(`imprime varias recetas juntas (${who.name})`, async ({ page, isMobile }) => {
    test.setTimeout(150_000);
    await login(page, who.email);
    const dialog = await openDialog(page);
    const boxes = dialog.getByRole("checkbox");
    const total = await boxes.count();
    expect(total).toBeGreaterThan(1);
    // Vienen todas marcadas; se destilda la primera.
    for (let i = 0; i < total; i++) await expect(boxes.nth(i)).toBeChecked();
    await boxes.first().uncheck();
    await dialog.getByText("Servicio", { exact: true }).click();
    await dialog.getByText("Juntas", { exact: true }).click();

    if (!isMobile) {
      const axe = await new AxeBuilder({ page })
        .include('[role="dialog"]')
        .withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"])
        .analyze();
      expect(axe.violations).toEqual([]);
      // El modal entra sin scroll en las cuatro pantallas.
      for (const size of DESK_SIZES) {
        await page.setViewportSize(size);
        const overflow = await dialog.evaluate((el) => el.scrollHeight - el.clientHeight);
        expect(overflow, `modal sin scroll en ${size.width}×${size.height}`).toBeLessThanOrEqual(0);
      }
    }

    await dialog.getByRole("link", { name: "Ver para imprimir" }).click();
    await expect(page).toHaveURL(/\/recetas\/imprimir\?ids=.+&ver=servicio&modo=juntas/);
    const sheets = page.getByRole("region", { name: /^Ficha de / });
    await expect(sheets).toHaveCount(total - 1);
    await expect(page.getByRole("button", { name: `Imprimir ${total - 1} fichas` })).toBeVisible();
    // Ningún valor económico en lo que se imprime.
    await expect(page.locator("main")).not.toContainText("$");

    if (isMobile) {
      const button = page.getByRole("button", { name: /^Imprimir \d+ fichas$/ });
      expect((await button.boundingBox())?.height).toBeGreaterThanOrEqual(44);
    }
  });
}

test("una por hoja: en el papel, cada receta empieza en una hoja nueva", async ({
  page,
  isMobile,
}) => {
  test.skip(isMobile, "El papel es el mismo.");
  test.setTimeout(150_000);
  await login(page, "chefgrupo@ejemplo.test");
  const dialog = await openDialog(page);
  await dialog.getByRole("link", { name: "Ver para imprimir" }).click();
  await expect(page).toHaveURL(/modo=hoja/);
  await page.emulateMedia({ media: "print" });
  const sheets = page.getByRole("region", { name: /^Ficha de / });
  await expect(sheets.nth(1)).toBeVisible();
  await expect(sheets.first()).toHaveCSS("break-before", "auto");
  await expect(sheets.nth(1)).toHaveCSS("break-before", "page");
  // Volver lleva a la lista.
  await page.emulateMedia({ media: "screen" });
  await page.getByRole("link", { name: "Volver a recetas" }).click();
  await expect(page).toHaveURL(/\/recetas(\?|$)/);
});
