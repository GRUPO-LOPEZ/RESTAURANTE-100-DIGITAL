// (Va al final del orden a propósito: da por conforme una observada del seed, y la prueba del listado de facturas.spec
// necesita las suyas.)
// Facturas con la regla 3 de Soy, «menos pantallas, más botones» (boceto del 2026-12-09): 4 indicadores arriba, la
// acción que toca en cada renglón y, al tocar el comprobante, la vista previa al costado sin salir del listado. Con
// ella abierta la tabla muestra menos columnas; sin ella, todas. Sin scroll de página en las cuatro pantallas, para quien
// edita (Compras) y para quien solo lee (Auditor). El Controller da por conforme desde la vista previa y se queda en el
// listado. En el celular, de consulta. Con axe.
import AxeBuilder from "@axe-core/playwright";
import { expect, test, type Page } from "@playwright/test";

import { DESK_SIZES, localSettled, login, noPageScroll, notice } from "./helpers";

const COMPRAS = "compras@ejemplo.test";
const CONTROLLER = "controller@ejemplo.test";
const AUDITOR = "auditor@ejemplo.test";
// Demo Parrilla Centro: las facturas del seed (liberadas y observadas).
const PARRILLA = "00000000-0000-4000-8000-000000000203";
const LIST = `/compras/facturas?local=${PARRILLA}&fecha=todas`;

async function axe(page: Page) {
  const results = await new AxeBuilder({ page })
    .withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"])
    .analyze();
  expect(results.violations).toEqual([]);
}

function table(page: Page) {
  return page.getByRole("table", { name: "Facturas" }).locator("visible=true");
}

function preview(page: Page) {
  return page
    .getByRole("complementary", { name: /^Vista previa: Factura/ })
    .locator("visible=true");
}

// La acción del renglón: un enlace con el verbo y el comprobante («Ver qué pasa: Factura A 0001-…»).
function rowAction(page: Page, verb: string) {
  return table(page)
    .getByRole("link", { name: new RegExp(`^${verb}: `) })
    .locator("visible=true");
}

test.describe("en la computadora", () => {
  test.skip(({ isMobile }) => isMobile, "Solo en la computadora.");

  test("los 4 indicadores, la acción en el renglón y la vista previa al costado, sin salir del listado", async ({
    page,
  }) => {
    test.setTimeout(120_000);
    await page.setViewportSize(DESK_SIZES[0]);
    await login(page, COMPRAS, { mfa: true });
    await page.goto(LIST);
    await localSettled(page);

    // Los 4 indicadores de arriba, cada uno con su palabra de estado.
    const kpis = page.getByRole("region", { name: "Indicadores de facturas" });
    for (const label of ["Para revisar", "Observadas", "Vencidas", "Vencen esta semana"]) {
      await expect(kpis.getByText(label, { exact: true })).toBeVisible();
    }

    // Cada renglón trae la acción que toca; con la lista cerrada, la tabla muestra todas las columnas.
    await expect(table(page).getByRole("columnheader", { name: "Qué hacer" })).toBeVisible();
    await expect(table(page).getByRole("columnheader", { name: "Vence" })).toBeVisible();
    await expect(preview(page)).toHaveCount(0);

    // «Ver qué pasa» (una observada) abre la vista previa al costado: misma pantalla, la lista a la vista.
    const watch = rowAction(page, "Ver qué pasa").first();
    await expect(watch).toBeVisible();
    await watch.click();
    await expect(page).toHaveURL(/\/compras\/facturas\?.*\bver=[0-9a-f-]{36}/);
    const pane = preview(page);
    await expect(pane).toBeVisible();
    await expect(pane.getByRole("heading", { name: "Controles" })).toBeVisible();
    await expect(pane.getByText("Observada", { exact: true })).toBeVisible();
    await expect(table(page)).toBeVisible();
    // Con la vista previa abierta la tabla muestra menos columnas; la fila abierta queda marcada.
    await expect(table(page).getByRole("columnheader", { name: "Vence" })).toHaveCount(0);
    await expect(table(page).locator("tr[aria-current='true']")).toHaveCount(1);
    await axe(page);

    // «Cerrar» vuelve a la misma lista, con sus filtros.
    await pane.getByRole("link", { name: "Cerrar" }).click();
    await expect(page).not.toHaveURL(/\bver=/);
    await expect(preview(page)).toHaveCount(0);
    await expect(table(page).getByRole("columnheader", { name: "Vence" })).toBeVisible();
    await expect(page).toHaveURL(/fecha=todas/);

    // «Abrir completa» lleva a la ficha, solo cuando hace falta.
    await rowAction(page, "Ver qué pasa").first().click();
    await preview(page)
      .getByRole("link", { name: /^(Abrir completa|Revisar)$/ })
      .click();
    await expect(page).toHaveURL(/\/compras\/facturas\/[0-9a-f-]{36}/);
    await expect(page.getByRole("heading", { level: 1, name: /^Factura / })).toBeVisible();
  });

  test("una liberada trae «Pagar» en el renglón, que lleva a Pagos con el proveedor elegido", async ({
    page,
  }) => {
    await page.setViewportSize(DESK_SIZES[0]);
    await login(page, COMPRAS, { mfa: true });
    await page.goto(`${LIST}&estado=conformes`);
    await localSettled(page);
    const pay = rowAction(page, "Pagar").first();
    await expect(pay).toBeVisible();
    await pay.click();
    await expect(page).toHaveURL(/\/compras\/pagos\?.*proveedor=[0-9a-f-]{36}/);
  });

  test("el Controller da por conforme desde la vista previa y se queda en el listado", async ({
    page,
  }) => {
    test.setTimeout(180_000);
    await page.setViewportSize(DESK_SIZES[0]);
    await login(page, CONTROLLER, { mfa: true });
    const url = `/compras/facturas?local=${PARRILLA}&fecha=todas&estado=observadas`;
    await page.goto(url);
    await localSettled(page);
    const count = await rowAction(page, "Ver qué pasa").count();
    expect(count, "observadas en el seed").toBeGreaterThan(0);
    let approved = false;
    let blocked = 0;
    // Algunas observadas no se pueden dar por conformes todavía (un artículo sin mapear): la base lo dice en el mismo
    // modal y se prueba con la que sigue.
    for (let i = 0; i < count && !approved; i++) {
      await page.goto(url);
      await localSettled(page);
      await rowAction(page, "Ver qué pasa").nth(i).click();
      await preview(page).getByRole("button", { name: "Dar conforme igual" }).click();
      const dialog = page.getByRole("dialog", { name: "Dar conforme igual" });
      // Sin un motivo que se entienda, no se da (lo controla también la base).
      await dialog.getByRole("button", { name: "Dar conforme" }).click();
      await expect(dialog).toBeVisible();
      await dialog
        .getByLabel("Por qué la das por conforme")
        .fill("El proveedor aceptó la diferencia y manda la nota de crédito");
      await dialog.getByRole("button", { name: "Dar conforme" }).click();
      const done = notice(page).filter({ hasText: "Quedó conforme y liberada a pago" }).first();
      const stopped = dialog.getByText(/Primero hay que mapear/);
      await expect(done.or(stopped)).toBeVisible();
      if (await done.isVisible()) approved = true;
      else blocked++;
    }
    expect(approved, `una observada que se pueda dar por conforme (${blocked} frenadas)`).toBe(
      true,
    );
    // Se queda donde estaba: el listado con su vista previa y el aviso, sin saltar a la ficha.
    await expect(page).toHaveURL(/\/compras\/facturas\?.*estado=observadas/);
    await expect(page).toHaveURL(/\bver=/);
    await expect(preview(page).getByText("Liberada", { exact: true })).toBeVisible();
  });

  for (const [who, email, edits] of [
    ["Compras, que edita", COMPRAS, true],
    ["el Auditor, que solo lee", AUDITOR, false],
  ] as const) {
    test(`${who}: la lista y la vista previa entran sin scroll de página en 1440, 1600, 1715 × 843 y 1920`, async ({
      page,
    }) => {
      test.setTimeout(180_000);
      await login(page, email, { mfa: edits });
      await page.setViewportSize(DESK_SIZES[0]);
      await page.goto(LIST);
      await localSettled(page);
      const open = await table(page)
        .locator("a[href*='ver=']")
        .locator("visible=true")
        .first()
        .getAttribute("href");
      expect(open, "un comprobante que abra su vista previa").not.toBeNull();
      for (const size of DESK_SIZES) {
        await page.setViewportSize(size);
        for (const path of [LIST, open!]) {
          await page.goto(path);
          await localSettled(page);
          await expect(page.getByRole("region", { name: "Indicadores de facturas" })).toBeVisible();
          await noPageScroll(page, `${who} en ${path} (${size.width} × ${size.height})`);
        }
        if (!edits) {
          // Quien solo lee no ve botones para dar conforme ni para pagar.
          await expect(
            preview(page).getByRole("button", { name: "Dar conforme igual" }),
          ).toHaveCount(0);
          await expect(preview(page).getByRole("link", { name: "Pagar" })).toHaveCount(0);
        }
      }
    });
  }
});

test.describe("en el celular", () => {
  test.skip(({ isMobile }) => !isMobile, "Solo en el celular.");

  test("la vista previa va arriba de la lista, con controles de 44 px", async ({ page }) => {
    await login(page, COMPRAS, { mfa: true });
    await page.goto(LIST);
    await localSettled(page);
    await page.locator("a[href*='ver=']").locator("visible=true").first().click();
    const pane = preview(page);
    await expect(pane).toBeVisible();
    const close = pane.getByRole("link", { name: "Cerrar" });
    expect((await close.boundingBox())?.height ?? 0).toBeGreaterThanOrEqual(44);
    await axe(page);
  });
});
