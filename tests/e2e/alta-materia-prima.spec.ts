// M1 de la revisión de Soy (2026-12-08): el alta de una materia prima con sus criterios. Un «?» con tooltip en cada
// dato, «Ver los criterios» con ejemplos de bien y mal, y el aviso de parecidas al escribir el nombre, para no
// duplicar. El modal sigue sin scroll en 1440 × 900, 1600 × 900, 1715 × 843 y 1920 × 1080, también con los criterios abiertos. Con axe.
import AxeBuilder from "@axe-core/playwright";
import { expect, test, type Page } from "@playwright/test";

import { login, noInnerScroll } from "./helpers";

async function axe(page: Page) {
  const results = await new AxeBuilder({ page })
    .withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"])
    .analyze();
  expect(results.violations).toEqual([]);
}

async function openNew(page: Page) {
  await page.goto("/materias-primas");
  await page.getByRole("link", { name: "Nueva materia prima" }).click();
  const dialog = page.getByRole("dialog", { name: "Nueva materia prima" });
  await expect(dialog).toBeVisible();
  return dialog;
}

test("el alta muestra los criterios y avisa si ya hay una parecida", async ({ page }) => {
  test.setTimeout(90_000);
  await login(page, "compras@ejemplo.test", { mfa: true });
  const dialog = await openNew(page);

  // Un «?» por dato: Rubro, Nombre, Se usa en recetas en y Motivo.
  for (const label of ["Rubro", "Nombre", "Se usa en recetas en", "Motivo"]) {
    await expect(dialog.getByRole("button", { name: `Más información: ${label}` })).toBeVisible();
  }
  await dialog.getByRole("button", { name: "Más información: Nombre" }).hover();
  await expect(page.getByRole("tooltip")).toContainText("sin marca");

  // Los criterios, cerrados hasta que se piden.
  const criteria = dialog.getByText("Ver los criterios");
  await expect(dialog.getByText("Tomates peritas")).toBeHidden();
  await criteria.click();
  await expect(dialog.getByText("Tomates peritas")).toBeVisible();

  // Las parecidas: por nombre con un error de tipeo y por alias.
  const name = dialog.locator("#mp-alta-nombre");
  await name.fill("Mozarela");
  const warning = dialog.getByText("¿Es alguna de estas? Ya existen:");
  await expect(warning).toBeVisible();
  await expect(dialog.getByRole("link", { name: /^Mozzarella \(/ })).toBeVisible();
  await name.fill("muzza");
  await expect(dialog.getByRole("link", { name: /^Mozzarella \(/ })).toBeVisible();
  // Con un nombre que no se parece a nada, el aviso se va.
  await name.fill("Zzqx nada parecido");
  await expect(warning).toBeHidden();
  await name.fill("Mozzarel");
  await expect(warning).toBeVisible();
  await axe(page);
});

test.describe("en la computadora", () => {
  test("el modal entra sin scroll, también con los criterios y las parecidas", async ({ page }) => {
    test.skip(test.info().project.name !== "computadora", "Se mide en la computadora.");
    test.setTimeout(90_000);
    await login(page, "compras@ejemplo.test", { mfa: true });
    for (const [width, height] of [
      [1440, 900],
      [1600, 900],
      [1715, 843],
      [1920, 1080],
    ] as const) {
      await page.setViewportSize({ width, height });
      const dialog = await openNew(page);
      await dialog.getByText("Ver los criterios").click();
      await dialog.locator("#mp-alta-nombre").fill("Mozzarel");
      // Con la unidad elegida aparece su aviso (en qué la calculan las recetas): el caso más alto.
      await dialog.locator("#mp-alta-unidad").selectOption({ label: "Kilogramo (kg)" });
      await expect(dialog.getByText("¿Es alguna de estas? Ya existen:")).toBeVisible();
      await noInnerScroll(dialog, `el alta en ${width} × ${height}`);
      await page.keyboard.press("Escape");
    }
  });
});
