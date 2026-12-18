// Correos de salida (P5 de Soy, ADR-0086): Dirección carga un correo en Panel de control → Correos (contra el Mailpit
// local, inbucket:1025), la contraseña no vuelve nunca a la pantalla, «Probar conexión» lo deja «Conectado» y el
// gerente lo elige en la ficha de su local. Quien no administra los correos no ve la solapa. Con axe y sin scroll.
import AxeBuilder from "@axe-core/playwright";
import { expect, test, type Page } from "@playwright/test";

import { DESK_SIZES, login, noPageScroll, notice } from "./helpers";

test.describe.configure({ timeout: 240_000 });

const DIRECCION = "direccion@ejemplo.test";
const GERENTE = "gerente@ejemplo.test";
const COCINERA = "cocinero@ejemplo.test";
// Demo Pastas Centro: el local del gerente del seed.
const CENTRO = "00000000-0000-4000-8000-000000000201";
const PASSWORD = `clave-e2e-${Date.now()}`;
const NAME = `Compras prueba ${Date.now() % 100000}`;

async function axe(page: Page) {
  const results = await new AxeBuilder({ page })
    .withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"])
    .analyze();
  expect(results.violations).toEqual([]);
}

test.describe("en la computadora", () => {
  test.skip(({ isMobile }) => isMobile, "Se administra desde la computadora.");
  test.describe.configure({ mode: "serial" });

  test("Dirección carga un correo, la contraseña no vuelve y «Probar conexión» lo deja conectado", async ({
    page,
  }) => {
    await page.setViewportSize(DESK_SIZES[0]);
    await login(page, DIRECCION, { mfa: true });
    await page.goto("/configuracion/correos");
    const tabs = page.getByRole("navigation", { name: "Secciones del Panel de control" });
    await expect(tabs.getByRole("link", { name: "Correos" })).toHaveAttribute(
      "aria-current",
      "page",
    );

    await page.getByRole("button", { name: "Nuevo correo" }).click();
    const dialog = page.getByRole("dialog", { name: "Nuevo correo de salida" });
    await dialog.getByLabel("Nombre").fill(NAME);
    await dialog.getByLabel("Remitente").fill("compras-e2e@ejemplo.test");
    await dialog.getByLabel("Usuario").fill("compras-e2e@ejemplo.test");
    await dialog.getByLabel("Contraseña de aplicación").fill(PASSWORD);
    await dialog.getByLabel("Motivo").fill("Correo de compras de la prueba");
    await dialog.getByText("Más datos: servidor y puerto").click();
    await dialog.getByLabel("Servidor").fill("inbucket");
    await dialog.getByText("1025 (prueba)").click();
    await noPageScroll(page, "el alta del correo");
    await axe(page);
    await dialog.getByRole("button", { name: "Cargar el correo" }).click();
    await expect(dialog.getByRole("status").or(dialog.getByRole("alert"))).toContainText(
      "Correo cargado",
    );
    await page.keyboard.press("Escape");

    const table = page.getByRole("table", { name: "Correos de salida" });
    const row = table.getByRole("row").filter({ hasText: NAME });
    await expect(row).toContainText("Sin probar");
    // La contraseña no está en ningún lado de la página (ni en el HTML).
    expect(await page.content()).not.toContain(PASSWORD);

    await row.getByRole("button", { name: "Probar conexión" }).click();
    await expect(row).toContainText("Conectado");
    expect(await page.content()).not.toContain(PASSWORD);

    // Al editar, la contraseña tampoco aparece: el campo viene vacío.
    await row.getByRole("button", { name: `Editar ${NAME}` }).click();
    const edit = page.getByRole("dialog", { name: `Editar ${NAME}` });
    await expect(edit.getByLabel("Contraseña de aplicación")).toHaveValue("");
    await page.keyboard.press("Escape");

    for (const size of DESK_SIZES) {
      await page.setViewportSize(size);
      await noPageScroll(page, `Correos (${size.width} × ${size.height})`);
    }
    await page.setViewportSize(DESK_SIZES[0]);
    await axe(page);
  });

  test("el gerente elige el correo de su local en la ficha", async ({ page }) => {
    await page.setViewportSize(DESK_SIZES[0]);
    await login(page, GERENTE, { mfa: true });
    await page.goto(`/configuracion/locales/${CENTRO}?local=${CENTRO}`);
    const block = page.getByRole("region", { name: "Correo de salida" });
    await expect(block).toBeVisible();
    await block.getByRole("button", { name: "Cambiar el correo de salida del local" }).click();
    const dialog = page.getByRole("dialog", { name: "Correo de salida del local" });
    // Hasta 5 correos son botones; con más (corridas anteriores), un desplegable.
    const select = dialog.getByRole("combobox", { name: "Correo" });
    if (await select.count())
      await select.selectOption({
        label: (await select.locator("option", { hasText: NAME }).textContent()) ?? NAME,
      });
    else await dialog.getByText(NAME).click();
    await dialog.getByLabel("Motivo").fill("El local usa su propio correo");
    await dialog.getByRole("button", { name: "Guardar" }).click();
    await expect(notice(page).or(dialog.getByRole("status"))).toContainText(
      "Correo del local guardado",
    );
    await page.keyboard.press("Escape");
    await expect(block).toContainText(NAME);
    await expect(block).toContainText("Conectado");
    for (const size of DESK_SIZES) {
      await page.setViewportSize(size);
      await noPageScroll(page, `la ficha del local con su correo (${size.width} × ${size.height})`);
    }
    await page.setViewportSize(DESK_SIZES[0]);
    await axe(page);
  });

  test("quien no administra los correos no los ve", async ({ page }) => {
    await page.setViewportSize(DESK_SIZES[0]);
    await login(page, COCINERA);
    await page.goto("/configuracion/correos");
    await expect(page).toHaveURL(/\/sin-permiso/);
  });
});
