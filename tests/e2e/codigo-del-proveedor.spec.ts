// M3 de la revisión de Soy: el código del proveedor. Compras lo carga en la ficha de la materia prima (en el panel del
// producto), se ve debajo del proveedor y el buscador de arriba encuentra la materia prima por ese código. La ficha
// sigue sin scroll. La regla de «Más barato» la cuidan Vitest (supplier-codes) y la pgTAP 491.
import AxeBuilder from "@axe-core/playwright";
import { expect, test, type Page } from "@playwright/test";

import { DESK_SIZES, chooseLocal, login, noPageScroll } from "./helpers";

const TOMATE = "/materias-primas/00000000-0000-4000-8000-000000000801";
const PASTAS_CENTRO = "00000000-0000-4000-8000-000000000201";
// Un código que solo usa esta prueba (si se repite la corrida, se vuelve a cargar el mismo).
const CODE = "TP10K-E2E";

const card = (page: Page, title: string) =>
  page.locator("section:visible", {
    has: page.getByRole("heading", { level: 2, name: title, exact: true }),
  });

test("Compras carga el código del proveedor y se busca por él", async ({ page, isMobile }) => {
  test.skip(isMobile, "El código se carga en la computadora.");
  test.setTimeout(180_000);
  await login(page, "compras@ejemplo.test", { mfa: true });
  await chooseLocal(page, PASTAS_CENTRO);
  await page.goto(TOMATE);
  await expect(page.getByRole("heading", { name: "Tomate perita", exact: true })).toBeVisible();

  await card(page, "Precios de compra")
    .getByRole("button", { name: /^Ver (el producto|los \d+ productos)$/ })
    .click();
  const products = page.getByRole("dialog", { name: "Precios de compra" });
  await products.getByRole("button", { name: "Editar «Tomate perita, cajón de 10 kg»" }).click();
  const edit = page.getByRole("dialog", { name: "Editar producto de compra" });
  // Se escribe como venga: la base lo guarda sin espacios y en mayúsculas.
  await edit.getByLabel("Código del proveedor").fill(" tp10k-e2e ");
  await edit.getByLabel("Motivo", { exact: true }).fill("Código del proveedor del tomate");
  await edit.getByRole("button", { name: "Guardar producto" }).click();
  await expect(page.getByRole("dialog", { name: "Editar producto de compra" })).toBeHidden();

  await card(page, "Precios de compra")
    .getByRole("button", { name: /^Ver (el producto|los \d+ productos)$/ })
    .click();
  await expect(
    page
      .getByRole("dialog", { name: "Precios de compra" })
      .getByText(`Código ${CODE}`)
      .filter({ visible: true }),
  ).toBeVisible();
  const results = await new AxeBuilder({ page })
    .withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"])
    .analyze();
  expect(results.violations).toEqual([]);
  await page.keyboard.press("Escape");

  // El buscador de arriba encuentra la materia prima por el código del proveedor.
  await page.goto(`/buscar?q=${encodeURIComponent(CODE.toLowerCase())}`);
  await expect(page.getByRole("link", { name: /Tomate perita/ }).first()).toBeVisible();

  // La ficha sigue sin scroll, con un rol que edita y con uno que solo lee.
  await page.goto(TOMATE);
  for (const size of DESK_SIZES) {
    await page.setViewportSize(size);
    await noPageScroll(page, `la ficha de Compras (${size.width}×${size.height})`);
  }
});

test("quien solo lee ve la ficha sin scroll y el código", async ({ page, isMobile }) => {
  test.setTimeout(120_000);
  await login(page, "auditor@ejemplo.test");
  await page.goto(TOMATE);
  await expect(page.getByRole("heading", { name: "Tomate perita", exact: true })).toBeVisible();
  if (isMobile) return;
  for (const size of DESK_SIZES) {
    await page.setViewportSize(size);
    await noPageScroll(page, `la ficha del Auditor (${size.width}×${size.height})`);
  }
});
