// Revisión de staging de Soy, sección 3 (S1 a S6, ADR-0085): lo que vale para todo el sistema. Títulos más grandes sin
// scroll, paneles al doble de ancho, selector de local sin «Aplicado» a la vista, búsqueda por el código del proveedor,
// y las aprobaciones con Aprobar, Rechazar y Comentar, con motivos que se entienden.
import AxeBuilder from "@axe-core/playwright";
import { expect, test, type Page } from "@playwright/test";

import { login, logout, noPageScroll, notice } from "./helpers";

async function axe(page: Page) {
  const results = await new AxeBuilder({ page })
    .withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"])
    .analyze();
  expect(results.violations).toEqual([]);
}

const MOZZARELLA = "00000000-0000-4000-8000-000000000819";
const PASTAS_CENTRO = "00000000-0000-4000-8000-000000000201";
const SIZES = [
  { width: 1440, height: 900 },
  { width: 1600, height: 900 },
  { width: 1715, height: 843 },
  { width: 1920, height: 1080 },
] as const;

test.describe("en la computadora", () => {
  test.skip(({ isMobile }) => isMobile, "Los anchos y el scroll se miden en la computadora.");

  test("S1 y S4: títulos de 28 px sin scroll, y el selector sin «Aplicado» a la vista", async ({
    page,
  }) => {
    test.setTimeout(120_000);
    await login(page, "controller@ejemplo.test", { mfa: true });
    for (const size of SIZES) {
      await page.setViewportSize(size);
      await page.goto(`/materias-primas/${MOZZARELLA}?local=${PASTAS_CENTRO}`);
      const h1 = page.getByRole("heading", { level: 1, name: "Mozzarella" });
      await expect(h1).toBeVisible();
      expect(await h1.evaluate((el) => getComputedStyle(el).fontSize)).toBe("28px");
      await noPageScroll(page, `ficha en ${size.width} × ${size.height}`);
    }
    // El anuncio queda para el lector de pantalla; a la vista, no.
    const status = page.getByRole("banner").getByRole("status").first();
    await expect(status).toHaveText("Aplicado");
    expect(await status.evaluate((el) => el.getBoundingClientRect().width)).toBeLessThanOrEqual(1);
    await axe(page);
    await logout(page);
  });

  test("S5: la búsqueda encuentra la materia prima por el código del proveedor", async ({
    page,
  }) => {
    await login(page, "controller@ejemplo.test", { mfa: true });
    await page.setViewportSize({ width: 1440, height: 900 });
    await page.goto("/");
    // El menú del celular tiene su propio buscador, escondido en la computadora: se usa el que se ve.
    const search = page
      .getByPlaceholder("Buscar recetas, materias primas o códigos")
      .locator("visible=true");
    await search.fill("LA019");
    await search.press("Enter");
    await expect(page).toHaveURL(/\/buscar\?q=LA019/);
    await expect(
      page
        .getByRole("main")
        .getByRole("link", { name: /Mozzarella/ })
        .first(),
    ).toBeVisible();
    await axe(page);
    await logout(page);
  });

  test("S2: el panel de precios de compra va al doble de ancho y sin scroll lateral", async ({
    page,
  }) => {
    await login(page, "controller@ejemplo.test", { mfa: true });
    await page.setViewportSize({ width: 1440, height: 900 });
    await page.goto(`/materias-primas/${MOZZARELLA}?local=${PASTAS_CENTRO}`);
    await page
      .getByRole("region", { name: "Precios de compra" })
      .getByRole("button", { name: /^Ver / })
      .first()
      .click();
    const panel = page.getByRole("dialog");
    await expect(panel).toBeVisible();
    const width = await panel.evaluate((el) => el.getBoundingClientRect().width);
    expect(width).toBeGreaterThanOrEqual(1000);
    await noPageScroll(page, "con el panel abierto");
    await axe(page);
    await page.keyboard.press("Escape");
    await expect(panel).toBeHidden();
    await logout(page);
  });
});

test.describe("aprobaciones (S6)", () => {
  test("rechazar con «jhjh» no pasa; comentar deja el comentario y avisa a quien lo pidió", async ({
    page,
  }, testInfo) => {
    test.setTimeout(150_000);
    const [personId, personName] =
      testInfo.project.name === "celular"
        ? ["00000000-0000-4000-8000-000000000409", "Lucía Operadora"]
        : ["00000000-0000-4000-8000-000000000406", "Julián Cocina"];
    const reason = `Prueba de comentarios en una aprobación (${testInfo.project.name})`;

    // La directora pide dar un rol que aprueba: queda pendiente.
    await login(page, "director@ejemplo.test", { mfa: true });
    const size = page.viewportSize();
    await page.setViewportSize({ width: 1440, height: 900 });
    await page.goto(`/usuarios/${personId}?seccion=roles`);
    await expect(page.getByRole("heading", { level: 1, name: personName })).toBeVisible();
    // Un motivo que no se entiende no se guarda.
    await page.getByLabel("Rol", { exact: true }).selectOption("executive_chef");
    await page.getByLabel("Dónde", { exact: true }).selectOption({ label: "Marca · Demo Pastas" });
    await page.getByRole("button", { name: "Agregar a los cambios" }).click();
    await page.getByLabel("Motivo de los cambios").fill("asd");
    await page.getByRole("button", { name: "Guardar cambios" }).click();
    await expect(page.getByText("Escribí un motivo que se entienda").first()).toBeVisible();
    await page.getByLabel("Motivo de los cambios").fill(reason);
    await page.getByRole("button", { name: "Guardar cambios" }).click();
    await expect(notice(page)).toContainText("pendiente");
    if (size) await page.setViewportSize(size);
    await logout(page);

    // Dirección: «jhjh» no alcanza para rechazar; un comentario real queda en el pedido.
    await login(page, "direccion2@ejemplo.test", { mfa: true });
    await page.goto("/aprobaciones");
    const pending = () =>
      page
        .getByRole("listitem")
        .filter({ hasText: reason })
        .filter({ hasText: "Pendiente" })
        .first();
    await pending().getByLabel("Comentario").fill("jhjh");
    await pending().getByRole("button", { name: "Rechazar" }).click();
    await expect(pending().getByText("Escribí un motivo que se entienda")).toBeVisible();
    await pending().getByLabel("Comentario").fill("Antes de aprobar, confirmame el local");
    await pending().getByRole("button", { name: "Comentar" }).click();
    await expect(pending().getByText("1 comentario")).toBeVisible();
    await axe(page);
    // Y la cierra rechazándola con un motivo real, para no dejar permisos dados en la corrida.
    await pending().getByLabel("Comentario").fill("No corresponde por ahora");
    await pending().getByRole("button", { name: "Rechazar" }).click();
    await expect(
      page
        .getByRole("listitem")
        .filter({ hasText: reason })
        .filter({ hasText: "Rechazada" })
        .first(),
    ).toBeVisible();
    await logout(page);

    // Quien lo pidió ve el aviso del comentario.
    await login(page, "director@ejemplo.test", { mfa: true });
    await page.goto("/aprobaciones");
    await expect(
      page.getByRole("listitem").filter({ hasText: reason }).first().getByText("1 comentario"),
    ).toBeVisible();
    await logout(page);
  });
});
