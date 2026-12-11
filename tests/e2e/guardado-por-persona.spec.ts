// Guardado en memoria por persona (ADR-0090, Prompt 3): el menú, los locales y los catálogos se recuerdan 60 s en el
// navegador de cada persona. Nunca se comparten entre personas, quien cambia algo lo ve enseguida y los demás, al recargar.
import { expect, test, type Page } from "@playwright/test";

import { chooseLocal, login, logout, menuLink, notice } from "./helpers";

const NORTE = "00000000-0000-4000-8000-000000000202";

const localOptions = (page: Page) =>
  page.getByLabel("Local activo").locator("visible=true").locator("option");

test("dos personas en el mismo navegador no ven los locales ni el menú de la otra", async ({
  page,
}) => {
  test.setTimeout(120_000);
  // Nora gerencia Centro y Norte de Demo Pastas.
  await login(page, "gerente2@ejemplo.test", { mfa: true });
  await expect(localOptions(page).filter({ hasText: "Demo Pastas Norte" })).toHaveCount(1);
  await logout(page);

  // Gonzalo gerencia solo Centro: con un local no hay selector (AppShell). Si lo recordado de Nora le llegara, lo vería.
  await login(page, "gerente@ejemplo.test", { mfa: true });
  await expect(page.getByLabel("Local activo").locator("visible=true")).toHaveCount(0);
  await logout(page);

  // La superadmin ve «Usuarios»; la cocinera, que entra después, no.
  await login(page, "superadmin@ejemplo.test", { mfa: true });
  await expect(await menuLink(page, "Usuarios")).toHaveCount(1);
  await logout(page);
  await login(page, "cocinero@ejemplo.test");
  await expect(await menuLink(page, "Usuarios")).toHaveCount(0);
});

test("un rubro nuevo lo ve enseguida quien lo crea y los demás al recargar", async ({
  browser,
  page,
}, testInfo) => {
  test.setTimeout(180_000);
  const name = `Guardado ${testInfo.project.name} ${Date.now() % 1_000_000}`;

  // Dirección ya tiene los rubros recordados antes del alta.
  const other = await browser.newContext({ viewport: page.viewportSize() });
  const otherPage = await other.newPage();
  await login(otherPage, "direccion@ejemplo.test", { mfa: true });
  await otherPage.goto("/rubros");
  await expect(otherPage.getByRole("heading", { name: "Rubros", level: 1 })).toBeVisible();
  await expect(otherPage.getByText(name)).toHaveCount(0);

  await login(page, "compras@ejemplo.test", { mfa: true });
  await page.goto("/rubros");
  await page.getByRole("button", { name: "Nuevo rubro" }).click();
  const dialog = page.getByRole("dialog", { name: "Nuevo rubro" });
  await dialog.locator("#rub-alta-nombre").fill(name);
  await dialog.locator("#rub-alta-motivo").fill("Prueba del guardado por persona");
  await dialog.getByRole("button", { name: "Crear rubro" }).click();
  await expect(notice(page)).toContainText("Rubro creado");
  await page.keyboard.press("Escape");
  // Quien lo crea lo ve sin recargar ni esperar los 60 s.
  await expect(
    page
      .getByRole("navigation", { name: "Rubros de compra", exact: true })
      .getByText(name, { exact: false })
      .first(),
  ).toBeAttached();

  // La otra persona lo ve al recargar.
  await otherPage.reload();
  await expect(
    otherPage
      .getByRole("navigation", { name: "Rubros de compra", exact: true })
      .getByText(name, { exact: false })
      .first(),
  ).toBeAttached();
  await other.close();
});

test("el local elegido arriba se ve en la pantalla siguiente", async ({ page }) => {
  test.setTimeout(120_000);
  await login(page, "gerente2@ejemplo.test", { mfa: true });
  const select = page.getByLabel("Local activo").locator("visible=true");
  // El que tenía elegido, para dejarlo igual al final (ver «Local elegido entre pruebas»).
  const before = await select.inputValue();
  // Por el id: la opción dice el local y su marca («Demo Pastas Norte · …»).
  await chooseLocal(page, NORTE);
  await (await menuLink(page, "Recetas")).click();
  await expect(page).toHaveURL(/\/recetas/);
  await expect(select).toHaveValue(NORTE);
  await expect(select.locator("option:checked")).toContainText("Demo Pastas Norte");
  if (before !== NORTE) await chooseLocal(page, before);
});
