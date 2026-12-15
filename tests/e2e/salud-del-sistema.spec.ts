// Salud del sistema (Prompt 5.2, ADR-0093): la solapa nueva del Panel de control. El seed deja dos tareas de prueba, una
// atrasada a propósito («Crítico») y una que nunca corrió («Sin datos»), así la pantalla no queda toda verde. La ven el
// Superadministrador y Dirección; los demás van a «Sin permiso». Con axe y sin scroll en las cuatro computadoras.
import AxeBuilder from "@axe-core/playwright";
import { expect, test, type Page } from "@playwright/test";

import { DESK_SIZES, login, noPageScroll } from "./helpers";

test.describe.configure({ timeout: 120_000 });

const HEADING = "¿Las tareas automáticas andan a tiempo?";

async function axe(page: Page) {
  const results = await new AxeBuilder({ page })
    .withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"])
    .analyze();
  expect(results.violations).toEqual([]);
}

test.describe("en la computadora", () => {
  test.skip(
    ({ isMobile }) => isMobile,
    "La tabla es de la computadora; el celular tiene su prueba.",
  );

  test("el Superadministrador ve la tarea atrasada en Crítico y la que nunca corrió en Sin datos", async ({
    page,
  }) => {
    await page.setViewportSize(DESK_SIZES[0]);
    await login(page, "superadmin@ejemplo.test", { mfa: true });
    await page.goto("/configuracion/salud");
    await expect(page.getByRole("heading", { level: 1, name: HEADING })).toBeVisible();
    const tabs = page.getByRole("navigation", { name: "Secciones del Panel de control" });
    await expect(tabs.getByRole("link", { name: "Salud del sistema" })).toHaveAttribute(
      "aria-current",
      "page",
    );

    const table = page.getByRole("table", { name: "Tareas automáticas" });
    await expect(
      table.getByRole("row", { name: /Tarea de prueba atrasada/ }).getByText("Crítico"),
    ).toBeVisible();
    await expect(
      table.getByRole("row", { name: /Tarea de prueba que nunca corrió/ }).getByText("Sin datos"),
    ).toBeVisible();
    // Las tareas reales están anotadas: la de ventas y la de mails se ven por su nombre.
    await expect(table.getByRole("row", { name: /Ventas de TapTapChef/ })).toBeVisible();
    await expect(table.getByRole("row", { name: /Envío de mails/ })).toBeVisible();
    // Lo crítico va primero.
    await expect(table.getByRole("row").nth(1)).toContainText("Crítico");
    // Nunca «Sin datos» en verde: la palabra de una tarea que nunca corrió no es «Al día».
    await expect(
      table.getByRole("row", { name: /Tarea de prueba que nunca corrió/ }),
    ).not.toContainText("Al día");

    await axe(page);
  });

  test("entra sin scroll de página en las cuatro computadoras", async ({ page }) => {
    await login(page, "superadmin@ejemplo.test", { mfa: true });
    for (const size of DESK_SIZES) {
      await page.setViewportSize(size);
      await page.goto("/configuracion/salud");
      await expect(page.getByRole("heading", { level: 1, name: HEADING })).toBeVisible();
      await expect(page.getByRole("table", { name: "Tareas automáticas" })).toBeVisible();
      await noPageScroll(page, `Salud del sistema en ${size.width} × ${size.height}`);
    }
  });

  test("Dirección también la ve, desde la solapa del Panel de control", async ({ page }) => {
    await page.setViewportSize(DESK_SIZES[0]);
    await login(page, "direccion@ejemplo.test", { mfa: true });
    await page.goto("/configuracion");
    const tabs = page.getByRole("navigation", { name: "Secciones del Panel de control" });
    await tabs.getByRole("link", { name: "Salud del sistema" }).click();
    await expect(page).toHaveURL(/\/configuracion\/salud$/);
    await expect(page.getByRole("heading", { level: 1, name: HEADING })).toBeVisible();
    await expect(page.getByRole("table", { name: "Tareas automáticas" })).toBeVisible();
  });

  test("quien no la ve va a «Sin permiso», con el permiso que falta", async ({ page }) => {
    await login(page, "compras@ejemplo.test", { mfa: true });
    await page.goto("/configuracion/salud");
    await expect(page).toHaveURL(/\/sin-permiso\?pantalla=systemHealth$/);
    const main = page.locator("main");
    await expect(
      main.getByRole("heading", { name: "No tenés acceso a Salud del sistema" }),
    ).toBeVisible();
    await expect(main).toContainText("Ver la salud del sistema");
  });
});

test.describe("en el celular", () => {
  test.skip(({ isMobile }) => !isMobile, "Esta prueba es del celular.");

  test("se consulta en tarjetas, con el estado de cada tarea en palabras", async ({ page }) => {
    await login(page, "superadmin@ejemplo.test", { mfa: true });
    await page.goto("/configuracion/salud");
    await expect(
      page.getByRole("heading", { level: 1, name: HEADING }).locator("visible=true").first(),
    ).toBeVisible();
    await expect(
      page.getByText("Tarea de prueba atrasada").locator("visible=true").first(),
    ).toBeVisible();
    await expect(page.getByText("Crítico").locator("visible=true").first()).toBeVisible();
    await expect(page.getByText("Sin datos").locator("visible=true").first()).toBeVisible();
  });
});
