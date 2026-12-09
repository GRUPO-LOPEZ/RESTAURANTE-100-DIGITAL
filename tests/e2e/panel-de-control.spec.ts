// Panel de control (P1 de Soy, revisión de staging): lo que se administra, en solapas arriba, y un solo nombre para la
// configuración del catálogo.
import AxeBuilder from "@axe-core/playwright";
import { expect, test, type Page } from "@playwright/test";

import { login, logout, noPageScroll } from "./helpers";

async function axe(page: Page) {
  const results = await new AxeBuilder({ page })
    .withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"])
    .analyze();
  expect(results.violations).toEqual([]);
}

const SIZES = [
  { width: 1440, height: 900 },
  { width: 1600, height: 900 },
  { width: 1715, height: 843 },
  { width: 1920, height: 1080 },
] as const;

const TABS = [
  ["Estructura", "/configuracion"],
  ["Usuarios", "/usuarios"],
  ["Roles y permisos", "/roles"],
  ["Configuración del catálogo", "/materias-primas/configuracion"],
] as const;

test("el Superadministrador recorre el Panel por sus solapas, sin la fila del pie", async ({
  page,
  isMobile,
}) => {
  test.setTimeout(180_000);
  await login(page, "superadmin@ejemplo.test", { mfa: true });
  for (const [label, href] of TABS) {
    await page.goto(href);
    const tabs = page.getByRole("navigation", { name: "Secciones del Panel de control" });
    for (const [other] of TABS) await expect(tabs.getByRole("link", { name: other })).toBeVisible();
    await expect(tabs.getByRole("link", { name: label })).toHaveAttribute("aria-current", "page");
    await expect(page.getByText("También en el Panel:")).toHaveCount(0);
    // La configuración de precios es de Dirección General: al Superadministrador no le aparece.
    await expect(tabs.getByRole("link", { name: "Configuración de precios" })).toHaveCount(0);
    await axe(page);
  }
  // Las pantallas sin scroll siguen sin scroll con las solapas (en la computadora).
  if (!isMobile)
    for (const size of SIZES) {
      await page.setViewportSize(size);
      for (const href of ["/configuracion", "/usuarios", "/materias-primas/configuracion"]) {
        await page.goto(href);
        await expect(
          page.getByRole("navigation", { name: "Secciones del Panel de control" }),
        ).toBeVisible();
        await noPageScroll(page, `${href} en ${size.width} × ${size.height}`);
      }
    }
  await logout(page);
});

test("Dirección General ve la solapa de la configuración de precios", async ({ page }) => {
  await login(page, "direccion@ejemplo.test", { mfa: true });
  await page.goto("/configuracion/precios");
  const tabs = page.getByRole("navigation", { name: "Secciones del Panel de control" });
  await expect(tabs.getByRole("link", { name: "Configuración de precios" })).toHaveAttribute(
    "aria-current",
    "page",
  );
  await axe(page);
  await logout(page);
});

test("la configuración del catálogo se llama igual desde Recetas y Materias primas", async ({
  page,
}) => {
  await login(page, "superadmin@ejemplo.test", { mfa: true });
  for (const from of ["/recetas", "/materias-primas"]) {
    await page.goto(from);
    await expect(page.getByRole("link", { name: "Categorías", exact: true })).toHaveCount(0);
    await page.getByRole("link", { name: "Configuración del catálogo" }).first().click();
    await expect(
      page.getByRole("heading", { level: 1, name: "Configuración del catálogo" }),
    ).toBeVisible();
  }
  await logout(page);
});
