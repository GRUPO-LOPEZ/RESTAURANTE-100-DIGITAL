// Precios y Carta, mapeo de TapTapChef (Prompt 5B, ADR-0079): el panel «Sin mapear en TapTapChef» de Platos, la quinta
// tarjeta del Inicio (cobertura) y la línea de TapTapChef en la ficha del plato. El Gerente mapea con un lote y motivo;
// quien solo lee ve lo mismo sin poder cambiarlo. Sin scroll de página en las 4 medidas, axe y el celular de consulta.
// Seed: Demo Pastas Centro (…0201) vendió ayer 4 tickets; 4 productos tienen plato y «Tiramisú de la casa» y «Pasta del
// día» no (cobertura 82,4 %, Crítico). Spaghetti al fileto (…2001) está mapeado a «Spaghetti al fileto» (código 1001).
import AxeBuilder from "@axe-core/playwright";
import { expect, test, type Page } from "@playwright/test";

import { DESK_SIZES, login, noPageScroll } from "./helpers";

const CENTRO = "00000000-0000-4000-8000-000000000201";
const SIN_MAPEAR = `/precios-y-carta/platos?local=${CENTRO}&estado=sin-mapear`;
const INICIO = `/precios-y-carta?local=${CENTRO}`;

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
const table = (page: Page) =>
  page.getByRole("region", { name: /Productos de TapTapChef sin plato.*\(tabla\)/ });

test.describe("en la computadora", () => {
  test.skip(({ isMobile }) => isMobile, "Solo en la computadora.");

  test("el Inicio muestra la cobertura y lleva a los productos sin plato", async ({ page }) => {
    test.setTimeout(90_000);
    await page.setViewportSize({ width: 1440, height: 900 });
    await login(page, "gerente@ejemplo.test", { mfa: true });
    await page.goto(INICIO);
    await ready(page);
    await expect(page.getByText("Cobertura de datos", { exact: true })).toBeVisible();
    await expect(page.getByText(/ventas hasta ayer · TapTapChef sincronizado/)).toBeVisible();
    await page.getByRole("link", { name: "Ver cuáles" }).last().click();
    await expect(page).toHaveURL(/estado=sin-mapear/);
    await ready(page);
    await expect(page.getByRole("heading", { level: 1 })).toHaveText(
      "¿Qué se vendió en TapTapChef sin plato de la carta?",
    );
    await expect(table(page)).toBeVisible();
    await expect(
      page
        .getByRole("navigation", { name: "Rubros de menú" })
        .getByRole("link", { name: /Sin mapear en TapTapChef/ }),
    ).toHaveAttribute("aria-current", "true");
  });

  test("el Gerente mapea un producto, con motivo, y sale de la lista", async ({ page }) => {
    test.setTimeout(90_000);
    await page.setViewportSize({ width: 1440, height: 900 });
    await login(page, "gerente@ejemplo.test", { mfa: true });
    await page.goto(SIN_MAPEAR);
    await ready(page);
    const rows = table(page).locator("tbody tr");
    const before = await rows.count();
    expect(before).toBeGreaterThan(0);
    const first = rows.first();
    const name = (await first.locator("td").first().locator("span").first().textContent()) ?? "";
    await first.getByRole("combobox").selectOption({ label: "Spaghetti al pesto" });
    await expect(page.getByRole("status").filter({ hasText: "1 mapeo sin guardar" })).toBeVisible();
    // Sin motivo no se guarda.
    await page.getByRole("button", { name: "Guardar cambios" }).click();
    await expect(page.getByText("Escribí el motivo de los cambios.")).toBeVisible();
    await page.getByLabel(/Motivo/).fill("Es el plato del día de la casa");
    await page.getByRole("button", { name: "Guardar cambios" }).click();
    await expect(page.getByText("Mapeo guardado.")).toBeVisible({ timeout: 20_000 });
    await expect(rows).toHaveCount(before - 1);
    await expect(table(page)).not.toContainText(name);
  });

  test("la ficha del plato dice cómo está en TapTapChef", async ({ page }) => {
    test.setTimeout(90_000);
    await page.setViewportSize({ width: 1440, height: 900 });
    await login(page, "gerente@ejemplo.test", { mfa: true });
    await page.goto(`/precios-y-carta/platos/00000000-0000-4000-8000-000000002001?local=${CENTRO}`);
    await ready(page);
    const tile = page.getByRole("region", { name: "Cómo se vende" });
    await expect(tile).toContainText("En TapTapChef: «Spaghetti al fileto»");
    await expect(tile).toContainText("Mapeado");
    // Con las ventas del seed (ADR-0080): lo vendido por canal y el cuadrante del mes cerrado, con la matriz a un clic.
    await expect(tile.getByRole("list", { name: /^Ventas de / })).toContainText("Salón");
    await expect(tile.getByRole("list", { name: /^Matriz de / })).toContainText(
      "Caballo de batalla",
    );
    await expect(tile.getByRole("link", { name: "Ver la matriz" })).toBeVisible();
  });

  for (const who of [
    { email: "gerente@ejemplo.test", mfa: true, label: "quien edita" },
    { email: "auditor@ejemplo.test", mfa: false, label: "quien solo lee" },
  ]) {
    test(`«Sin mapear» sin scroll de página, ${who.label}`, async ({ page }) => {
      test.setTimeout(120_000);
      await login(page, who.email, { mfa: who.mfa });
      for (const size of DESK_SIZES) {
        await page.setViewportSize(size);
        await page.goto(SIN_MAPEAR);
        await ready(page);
        await expect(
          page.getByRole("navigation", { name: "Rubros de menú" }).getByRole("link", {
            name: /Sin mapear en TapTapChef/,
          }),
        ).toBeVisible();
        await noPageScroll(page, `${who.label} en Sin mapear (${size.width}×${size.height})`);
        await page.goto(INICIO);
        await ready(page);
        await expect(page.getByText("Cobertura de datos", { exact: true })).toBeVisible();
        await noPageScroll(page, `${who.label} en el Inicio (${size.width}×${size.height})`);
      }
      if (who.label === "quien solo lee") {
        await page.goto(SIN_MAPEAR);
        await ready(page);
        await expect(page.getByRole("button", { name: "Guardar cambios" })).toHaveCount(0);
        await expect(page.getByRole("combobox", { name: /Otro plato/ })).toHaveCount(0);
        await axe(page);
      } else {
        await page.goto(SIN_MAPEAR);
        await ready(page);
        await axe(page);
      }
    });
  }
});

test.describe("en el celular", () => {
  test.skip(({ isMobile }) => !isMobile, "Solo en el celular.");

  test("los productos sin plato, de consulta", async ({ page }) => {
    await login(page, "gerente@ejemplo.test", { mfa: true });
    await page.goto(SIN_MAPEAR);
    await ready(page);
    await expect(
      page.getByRole("list", { name: /Productos de TapTapChef sin plato/ }).getByRole("listitem"),
    ).not.toHaveCount(0);
    // De consulta: la sugerencia se lee, pero se confirma y se guarda en la computadora (ahí está la barra).
    await expect(page.getByRole("button", { name: /^Confirmar/ })).toHaveCount(0);
    await axe(page);
  });
});
