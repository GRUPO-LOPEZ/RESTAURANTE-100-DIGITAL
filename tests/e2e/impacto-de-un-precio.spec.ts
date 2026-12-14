// M2 de la revisión de Soy (2026-12-08): el impacto de un precio, a la vista y antes de aprobarlo.
// 1) Compras, al proponer, ve «Si se aprueba, cambia el costo de N recetas» (sin montos: no ve costos).
// 2) El Controller lo ve en Aprobaciones antes de decidir, con las que más cambian.
// 3) «Ver el impacto» está a la vista en la ficha, sin abrir el panel de los productos.
// La propuesta se rechaza al final: así no mueve los costos de las otras pruebas. Con axe.
import AxeBuilder from "@axe-core/playwright";
import { expect, test, type Page } from "@playwright/test";

import { chooseLocal, login, logout, notice, pickChoice } from "./helpers";

async function axe(page: Page) {
  const results = await new AxeBuilder({ page })
    .withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"])
    .analyze();
  expect(results.violations).toEqual([]);
}

const uuid = (n: number) => `00000000-0000-4000-8000-${String(n).padStart(12, "0")}`;

test("el impacto de un precio se ve al proponer y antes de aprobar", async ({ page }, testInfo) => {
  test.setTimeout(180_000);
  // Una materia prima por proyecto, las dos con recetas de costo completo: aceite de oliva y cebolla.
  const ingredient = testInfo.project.name === "celular" ? uuid(802) : uuid(833);
  const reason = `Impacto antes de aprobar ${testInfo.project.name} ${Date.now() % 1_000_000}`;

  // 1. Compras propone y ve cuántas recetas cambian.
  await login(page, "compras@ejemplo.test", { mfa: true });
  await page.goto(`/materias-primas/${ingredient}?seccion=compra`);
  const panel = page.getByRole("dialog", { name: /Proponer precio/ });
  await expect(async () => {
    if (!(await panel.isVisible())) {
      await page.getByRole("button", { name: "Proponer precio" }).filter({ visible: true }).click();
    }
    await expect(panel).toBeVisible({ timeout: 2_000 });
  }).toPass({ timeout: 30_000 });
  await panel.getByRole("group", { name: "Qué producto" }).locator("label").first().click();
  await pickChoice(panel, "Para quién vale", "Todos los locales (Grupo Demo)");
  await panel.locator("#precio-envase").fill("99999");
  await expect(
    panel.getByText(/Si se aprueba, cambia el costo de \d+ recetas? en \d+ locale?s?\./),
  ).toBeVisible({
    timeout: 20_000,
  });
  // Compras no ve costos: sin la mayor suba.
  await expect(panel.getByText(/La que más sube/)).toHaveCount(0);
  await axe(page);
  await panel.locator("#precio-motivo").fill(reason);
  await panel.getByRole("button", { name: "Proponer precio" }).click();
  await expect(notice(page).filter({ hasText: "Precio propuesto." })).toBeVisible();
  await page.keyboard.press("Escape");
  await logout(page);

  // 2. El Controller lo ve en Aprobaciones antes de aprobar.
  await login(page, "controller@ejemplo.test", { mfa: true });
  await page.goto("/aprobaciones");
  const request = page
    .getByRole("listitem")
    .filter({ hasText: reason })
    .filter({ has: page.getByRole("button", { name: "Aprobar" }) })
    .first();
  const impact = request.getByRole("region", { name: "Impacto en las recetas" });
  await expect(
    impact.getByText(/Si se aprueba, cambia el costo de \d+ recetas? en \d+ locale?s?\./),
  ).toBeVisible({
    timeout: 30_000,
  });
  // Las que más cambian, con antes → después y la variación con signo.
  await expect(
    impact.getByRole("list", { name: "Recetas que más cambian" }).getByRole("listitem").first(),
  ).toContainText(/→ .*\(\+[\d,]+ %\)/);
  await axe(page);

  // 3. «Ver el impacto» a la vista en la ficha (del precio que vale en el local elegido).
  await page.goto(`/materias-primas/${ingredient}?seccion=compra`);
  await chooseLocal(page, uuid(201));
  await expect(
    page.getByRole("link", { name: /^Ver el impacto/ }).filter({ visible: true }),
  ).toBeVisible();
  // Se deja como estaba: el local elegido queda guardado para el usuario y lo usan otras pruebas.
  await chooseLocal(page, { label: "Todos mis locales" });

  // Se rechaza: no cambia ningún costo.
  await page.goto("/aprobaciones");
  await request.getByLabel("Comentario").fill("Era una prueba del impacto");
  await request.getByRole("button", { name: "Rechazar" }).click();
  await expect(
    page.getByRole("listitem").filter({ hasText: reason }).filter({ hasText: "Rechazada" }).first(),
  ).toBeVisible();
  await logout(page);
});

test("la Cocinera no ve el impacto en ningún lado", async ({ page }) => {
  await login(page, "cocinero@ejemplo.test");
  await page.goto("/aprobaciones");
  await expect(page.getByRole("region", { name: "Impacto en las recetas" })).toHaveCount(0);
});
