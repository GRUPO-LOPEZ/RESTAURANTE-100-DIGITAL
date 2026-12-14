// Precios y Carta, Prompt 6 (ADR-0080): la pestaña Matriz. Quien ve ventas y márgenes ve la matriz de Pastas con los
// cortes, el canal y el mes la cambian, un rubro con pocas ventas dice por qué no arma matriz, y Compras no la ve. Sin
// scroll en las 4 medidas, con quien edita y con quien solo lee, axe y el celular de consulta. Siempre con ?local=.
// Seed: Pastas Centro (…0201) con ventas desde el mes anterior al pasado hasta ayer; el mes cerrado en Salón tiene
// las 4 clases y PedidosYa vende poco (pocos datos).
import AxeBuilder from "@axe-core/playwright";
import { expect, test, type Page } from "@playwright/test";

import { DESK_SIZES, login, logout, noPageScroll } from "./helpers";

const CENTRO = "00000000-0000-4000-8000-000000000201";
const MATRIZ = `/precios-y-carta/matriz?local=${CENTRO}`;

async function axe(page: Page) {
  const results = await new AxeBuilder({ page })
    .withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"])
    .analyze();
  expect(results.violations).toEqual([]);
}
async function ready(page: Page) {
  await expect(page.getByRole("heading", { level: 1 })).toBeVisible();
  await expect(page.getByText("Cargando…")).toHaveCount(0);
}

test.describe("en la computadora", () => {
  test.skip(({ isMobile }) => isMobile, "Solo en la computadora.");

  test("la matriz de Pastas del mes cerrado, con los cortes, el canal y el mes", async ({
    page,
  }) => {
    test.setTimeout(90_000);
    await page.setViewportSize({ width: 1440, height: 900 });
    await login(page, "direccion@ejemplo.test", { mfa: true });
    await page.goto(MATRIZ);
    await expect(
      page.getByRole("heading", { level: 1, name: "¿Qué platos de Pastas convienen y cuáles no?" }),
    ).toBeVisible();
    await ready(page);

    // El mes cerrado, en Salón: los cortes, los 4 cuadrantes y la acción por plato.
    const meses = page.getByRole("group", { name: "Mes" });
    await expect(meses.getByRole("button", { pressed: true })).not.toContainText("en curso");
    await expect(
      page.getByRole("group", { name: "Canal" }).getByRole("button", { name: "Salón" }),
    ).toHaveAttribute("aria-pressed", "true");
    const como = page.getByRole("region", { name: "Cómo se calculó" });
    await expect(como).toContainText("Corte de popularidad");
    await expect(como).toContainText("Sin costo confiable");
    const tabla = page.locator("figure table");
    for (const q of ["Estrella", "Caballo de batalla", "Enigma", "Perro estratégico"])
      await expect(tabla.getByRole("cell", { name: q, exact: true }).first()).toBeAttached();
    const hacer = page.getByRole("list", { name: "Acción por plato" });
    await expect(hacer.getByRole("listitem").filter({ hasText: "Lasaña para dos" })).toContainText(
      "se mantiene",
    );
    await expect(hacer).toContainText("Antes: Estrella → Enigma");
    await axe(page);

    // PedidosYa vende poco: dice por qué no arma matriz.
    await page
      .getByRole("group", { name: "Canal" })
      .getByRole("button", { name: "PedidosYa" })
      .click();
    await expect(page).toHaveURL(/canal=/);
    await expect(page.getByText(/no alcanza para comparar/)).toBeVisible();
    await expect(page.getByRole("region", { name: "Matriz de Pastas" })).toContainText(
      "Pocos datos",
    );

    // El mes en curso: otra corrida, marcada.
    const salon = page.getByRole("group", { name: "Canal" }).getByRole("button", { name: "Salón" });
    await salon.click();
    // El clic navega: esperar que la página nueva esté lista antes del siguiente (si no, se pierde).
    await expect(salon).toHaveAttribute("aria-pressed", "true");
    await ready(page);
    await meses.getByRole("button", { name: /en curso/ }).click();
    await expect(meses.getByRole("button", { name: /en curso/ })).toHaveAttribute(
      "aria-pressed",
      "true",
    );
    await ready(page);
  });

  test("Compras no ve la Matriz", async ({ page }) => {
    await page.setViewportSize({ width: 1440, height: 900 });
    await login(page, "compras@ejemplo.test", { mfa: true });
    await page.goto(`/precios-y-carta?local=${CENTRO}`);
    await ready(page);
    await expect(
      page
        .getByRole("navigation", { name: "Secciones de Precios y Carta" })
        .getByRole("link", { name: "Matriz" }),
    ).toHaveCount(0);
    await page.goto(MATRIZ);
    await expect(page).not.toHaveURL(/matriz/);
    await logout(page);
  });

  for (const who of [
    { email: "director@ejemplo.test", mfa: true, label: "quien edita" },
    { email: "auditor@ejemplo.test", mfa: false, label: "quien solo lee" },
  ]) {
    test(`Matriz sin scroll de página, ${who.label}`, async ({ page }) => {
      test.setTimeout(120_000);
      await login(page, who.email, { mfa: who.mfa });
      for (const size of DESK_SIZES) {
        await page.setViewportSize(size);
        await page.goto(MATRIZ);
        await ready(page);
        await expect(page.getByRole("region", { name: "Qué hacer" })).toBeVisible();
        await noPageScroll(page, `${who.label} en la Matriz (${size.width}×${size.height})`);
      }
    });
  }
});

test.describe("en el celular", () => {
  test.skip(({ isMobile }) => !isMobile, "Solo en el celular.");

  test("la matriz se consulta por cuadrante, sin gráfico", async ({ page }) => {
    await login(page, "direccion@ejemplo.test", { mfa: true });
    await page.goto(MATRIZ);
    await ready(page);
    await expect(page.getByRole("region", { name: "Estrellas" })).toBeVisible();
    await expect(page.getByRole("region", { name: "Qué hacer" })).toBeVisible();
    await axe(page);
  });
});
