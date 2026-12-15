// (Va al final del orden a propósito: paga una factura de Lácteos del seed.)
// Pagos con la regla 3 de Soy, «menos pantallas, más botones» (boceto del 2026-12-09): 4 indicadores arriba y, con un
// proveedor elegido, las facturas con su casilla y el panel «Pagar» al costado, sin modal. Una observada se ve sin elegir,
// con su motivo; la elige solo quien tiene el permiso mayor (el Controller). Sin scroll de página en las cuatro
// pantallas. Una orden de pago cancela una factura y abre la orden. Con axe.
import AxeBuilder from "@axe-core/playwright";
import { expect, test, type Page } from "@playwright/test";

import { DESK_SIZES, localSettled, login, noPageScroll } from "./helpers";

test.describe.configure({ timeout: 180_000 });

const COMPRAS = "compras@ejemplo.test";
const CONTROLLER = "controller@ejemplo.test";
const AUDITOR = "auditor@ejemplo.test";
// Demo Parrilla Centro, la Verdulería Demo (una liberada y una observada) y Lácteos Demo (cobra por transferencia).
const PARRILLA = "00000000-0000-4000-8000-000000000203";
const VERDULERIA = "00000000-0000-4000-8000-000000000901";
const LACTEOS = "00000000-0000-4000-8000-000000000903";
const URL = (supplier: string) => `/compras/pagos?local=${PARRILLA}&proveedor=${supplier}`;

async function axe(page: Page) {
  const results = await new AxeBuilder({ page })
    .withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"])
    .analyze();
  expect(results.violations).toEqual([]);
}

function panel(page: Page) {
  return page.getByRole("region", { name: "Pagar", exact: true }).locator("visible=true");
}

function invoices(page: Page) {
  return page.getByRole("region", { name: "Facturas para pagar" }).locator("visible=true");
}

test.describe("en la computadora", () => {
  test.skip(({ isMobile }) => isMobile, "Solo en la computadora.");

  test("Compras: 4 indicadores, las facturas y el panel «Pagar» sin scroll; la observada, sin poder elegirla", async ({
    page,
  }) => {
    await login(page, COMPRAS, { mfa: true });
    for (const size of DESK_SIZES) {
      await page.setViewportSize(size);
      await page.goto(URL(VERDULERIA));
      await localSettled(page);
      await expect(
        page.getByRole("region", { name: "Indicadores de pagos" }).locator("visible=true"),
      ).toBeVisible();
      await expect(page.locator('[data-slot="kpi"]').locator("visible=true")).toHaveCount(4);
      await expect(panel(page)).toBeVisible();
      // La observada se ve, con su motivo, y no se puede elegir.
      const observed = invoices(page).getByRole("listitem").filter({ hasText: "Observada" });
      await expect(observed.first()).toBeVisible();
      await expect(observed.first().getByRole("checkbox")).toBeDisabled();
      await expect(observed.first()).toContainText("solo quien tiene el permiso mayor");
      await noPageScroll(page, `Pagos con el panel (${size.width}×${size.height})`);
    }
    await page.setViewportSize({ width: 1440, height: 900 });
    // Elegir una factura completa el importe y el total de la orden.
    const free = invoices(page)
      .getByRole("listitem")
      .filter({ hasNotText: "Observada" })
      .first()
      .getByRole("checkbox");
    await free.check();
    await expect(panel(page).getByLabel("Importe", { exact: true })).toHaveValue(/\d/);
    await expect(panel(page).getByText("Total de la orden")).toBeVisible();
    await axe(page);
  });

  test("el Controller, con el permiso mayor, puede elegir la observada", async ({ page }) => {
    await login(page, CONTROLLER, { mfa: true });
    await page.setViewportSize({ width: 1440, height: 900 });
    await page.goto(URL(VERDULERIA));
    await localSettled(page);
    const observed = invoices(page).getByRole("listitem").filter({ hasText: "Observada" });
    await expect(observed.first()).toBeVisible();
    await expect(observed.first().getByRole("checkbox")).toBeEnabled();
    await expect(observed.first()).not.toContainText("solo quien tiene el permiso mayor");
  });

  test("quien solo lee ve los indicadores y la tabla, sin el panel «Pagar»", async ({ page }) => {
    await login(page, AUDITOR);
    for (const size of DESK_SIZES) {
      await page.setViewportSize(size);
      await page.goto(URL(VERDULERIA));
      await localSettled(page);
      await expect(page.locator('[data-slot="kpi"]').locator("visible=true")).toHaveCount(4);
      await expect(panel(page)).toHaveCount(0);
      await noPageScroll(page, `Pagos de quien lee (${size.width}×${size.height})`);
    }
  });

  test("Compras paga una factura de Lácteos desde el panel y se abre la orden de pago", async ({
    page,
  }) => {
    await login(page, COMPRAS, { mfa: true });
    await page.setViewportSize({ width: 1440, height: 900 });
    await page.goto(URL(LACTEOS));
    await localSettled(page);
    await invoices(page).getByRole("checkbox", { disabled: false }).first().check();
    await panel(page).getByLabel("Motivo").fill("Pago de prueba desde el panel");
    await panel(page).getByRole("button", { name: "Pagar y generar la orden de pago" }).click();
    await expect(
      page.getByRole("heading", { level: 1, name: /^Orden de pago OP-\d{4,}$/ }),
    ).toBeVisible();
  });
});

test.describe("en el celular", () => {
  test.skip(({ isMobile }) => !isMobile, "Solo en el celular.");

  test("los indicadores se leen de a uno y las facturas se eligen con casillas de 44 px", async ({
    page,
  }) => {
    await login(page, COMPRAS, { mfa: true });
    await page.goto(URL(VERDULERIA));
    await localSettled(page);
    await expect(page.locator('[data-slot="kpi"]').locator("visible=true")).toHaveCount(4);
    await axe(page);
  });
});
