// Precios y Carta (Fase 4, Prompt 2, ADR-0075): la pestaña Platos con la repreciación en planilla, la aprobación del
// lote por Dirección General (nunca quien propuso), la excepción del local y la vuelta al precio de la marca, quién ve
// qué, el alta en modal, la ficha del plato, Configuración y las pantallas sin scroll. Con axe.
// Seed: Pastas Centro (…0201) con 15 platos de Pastas; Spaghetti (…2001) $ 12.100, Ravioles (…2002) $ 13.900,
// Ñoquis (…2003) $ 11.500, Lasaña (…2004) $ 14.800.
import AxeBuilder from "@axe-core/playwright";
import { expect, test, type Page } from "@playwright/test";

import { DESK_SIZES, login, logout, noPageScroll } from "./helpers";

const CENTRO = "00000000-0000-4000-8000-000000000201";
const PLATOS = `/precios-y-carta/platos?local=${CENTRO}`;
const SPAGHETTI = "00000000-0000-4000-8000-000000002001";
const LASANA = "00000000-0000-4000-8000-000000002004";
const ficha = (id: string) => `/precios-y-carta/platos/${id}?local=${CENTRO}`;

async function axe(page: Page) {
  const results = await new AxeBuilder({ page })
    .withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"])
    .analyze();
  expect(results.violations).toEqual([]);
}
async function heading(page: Page, name: string | RegExp) {
  await expect(page.getByRole("heading", { level: 1, name })).toBeVisible();
  await expect(page.getByText("Cargando…")).toHaveCount(0);
}
const priceCell = (page: Page, plate: string) =>
  page.getByRole("textbox", { name: new RegExp(`^Precio de carta de ${plate}`) });

test.describe("en la computadora", () => {
  test.skip(({ isMobile }) => isMobile, "Solo en la computadora.");

  test("el Director de Marca reprecia 3 platos y Dirección los aprueba juntos", async ({
    page,
  }) => {
    test.setTimeout(90_000);
    await page.setViewportSize({ width: 1440, height: 900 });
    await login(page, "director@ejemplo.test", { mfa: true });
    await page.goto(PLATOS);
    await heading(page, "¿Qué platos ganan poco y a cuánto hay que venderlos?");
    await expect(page.getByRole("navigation", { name: "Rubros de menú" })).toContainText("Pastas");
    await priceCell(page, "Spaghetti al fileto").fill("13300");
    await priceCell(page, "Ravioles de ricota y nuez").fill("15200");
    await priceCell(page, "Ñoquis de papa").fill("11900");
    await expect(page.getByRole("status").filter({ hasText: "3 precios cambiados" })).toBeVisible();
    await expect(page.getByText("antes $ 12.100")).toBeVisible();
    await axe(page);
    await page.getByLabel(/^Motivo/).fill("Suba de harina de diciembre");
    await page.getByRole("button", { name: "Enviar a aprobación" }).click();
    await expect(
      page.getByText("Se enviaron 3 precios a aprobación de Dirección General."),
    ).toBeVisible();
    await expect(
      page.getByRole("region", { name: /tabla/ }).getByText("Pendiente de aprobación").first(),
    ).toBeVisible();
    await logout(page);

    await login(page, "direccion@ejemplo.test", { mfa: true });
    await page.goto("/aprobaciones");
    const batch = page
      .getByRole("listitem")
      .filter({ hasText: "3 precios de carta para decidir juntos" });
    await expect(batch).toContainText("Spaghetti al fileto: $ 12.100 → $ 13.300");
    await expect(batch).toContainText("precio de la marca");
    await batch.getByRole("button", { name: "Aprobar los 3" }).click();
    // El aviso no queda a la vista (la tarjeta del lote sale de Pendientes al refrescar): se mira que ya no espere.
    await expect(batch).toHaveCount(0);
    await page.goto(PLATOS);
    await heading(page, "¿Qué platos ganan poco y a cuánto hay que venderlos?");
    await expect(
      page.getByRole("row").filter({ hasText: "Spaghetti al fileto" }).first(),
    ).toContainText("$ 13.300");
  });

  test("el Gerente pone el precio de su local y después vuelve al de la marca", async ({
    page,
  }) => {
    test.setTimeout(90_000);
    await page.setViewportSize({ width: 1440, height: 900 });
    await login(page, "gerente@ejemplo.test", { mfa: true });
    await page.goto(PLATOS);
    await heading(page, "¿Qué platos ganan poco y a cuánto hay que venderlos?");
    await expect(page.getByText("Precio de este local: la marca sigue igual.")).toBeVisible();
    await priceCell(page, "Lasaña bolognesa").fill("15600");
    await page.getByLabel(/^Motivo/).fill("Centro paga más alquiler");
    await page.getByRole("button", { name: "Enviar a aprobación" }).click();
    await expect(
      page.getByText("Se envió el precio a aprobación de Dirección General."),
    ).toBeVisible();
    await logout(page);

    await login(page, "direccion2@ejemplo.test", { mfa: true });
    await page.goto("/aprobaciones");
    const request = page
      .getByRole("listitem")
      .filter({ hasText: "Lasaña bolognesa" })
      .filter({ has: page.getByRole("button", { name: "Aprobar" }) });
    await request.getByRole("button", { name: "Aprobar" }).click();
    // El aviso de la decisión no queda a la vista (la tarjeta pasa a «Resueltas»): se mira que ya no espere.
    await expect(request).toHaveCount(0);
    await logout(page);

    await login(page, "gerente@ejemplo.test", { mfa: true });
    await page.goto(ficha(LASANA));
    await heading(page, "Lasaña bolognesa");
    await expect(page.getByText("Precio propio de este local: $ 15.600.")).toBeVisible();
    await page.getByRole("button", { name: "Volver al precio de la marca" }).click();
    await page
      .getByRole("dialog")
      .getByLabel(/Motivo/)
      .fill("Volvemos a la carta de la marca");
    await page.getByRole("dialog").getByRole("button", { name: "Enviar a aprobación" }).click();
    // El modal se cierra al enviar: la propuesta queda en la historia, en revisión.
    await expect(page.getByText("Volver al precio de la marca").first()).toBeVisible();
    await expect(page.getByText("Hay un cambio en revisión")).toBeVisible();
  });

  test("el Chef ve márgenes sin editar precios; Compras ve precios sin márgenes", async ({
    page,
  }) => {
    test.setTimeout(90_000);
    await page.setViewportSize({ width: 1440, height: 900 });
    await login(page, "chef@ejemplo.test");
    await page.goto(PLATOS);
    await heading(page, "¿Qué platos ganan poco y a cuánto hay que venderlos?");
    await expect(page.getByRole("columnheader", { name: "Food cost" })).toBeVisible();
    await expect(page.getByRole("textbox", { name: /^Precio de carta de/ })).toHaveCount(0);
    await expect(page.getByRole("button", { name: "Enviar a aprobación" })).toHaveCount(0);
    await logout(page);

    await login(page, "compras@ejemplo.test", { mfa: true });
    await page.goto(PLATOS);
    await heading(page, "¿Qué platos ganan poco y a cuánto hay que venderlos?");
    await expect(page.getByRole("columnheader", { name: "Precio de carta" })).toBeVisible();
    await expect(page.getByRole("columnheader", { name: "Costo" })).toHaveCount(0);
    await expect(page.getByRole("columnheader", { name: "Contribución" })).toHaveCount(0);
    await axe(page);
  });

  test("alta de un plato en el modal: crea y abre la ficha", async ({ page }) => {
    await page.setViewportSize({ width: 1440, height: 900 });
    await login(page, "director@ejemplo.test", { mfa: true });
    await page.goto(PLATOS);
    await heading(page, "¿Qué platos ganan poco y a cuánto hay que venderlos?");
    await page.getByRole("link", { name: "Nuevo plato" }).click();
    const dialog = page.getByRole("dialog");
    const recipe = dialog.getByLabel(/Receta de tipo plato/);
    const value = await recipe
      .locator("option", { hasText: "Sorrentinos de zapallo" })
      .getAttribute("value");
    await recipe.selectOption(value ?? "");
    await dialog.getByLabel(/Nombre de fantasía/).fill("Sorrentinos de la nonna");
    await dialog.getByLabel(/Precio de carta en salón/).fill("14900");
    await dialog.getByRole("button", { name: "Crear y abrir la ficha" }).click();
    await heading(page, "Sorrentinos de la nonna");
    await expect(page.getByText(/quedó en la carta «En prueba»/)).toBeVisible();
    await expect(page.getByText("En revisión").first()).toBeVisible();
  });

  test("la ficha se edita donde se ve y se guarda con motivo", async ({ page }) => {
    await page.setViewportSize({ width: 1440, height: 900 });
    await login(page, "director@ejemplo.test", { mfa: true });
    await page.goto(ficha(SPAGHETTI));
    await heading(page, "Spaghetti al fileto");
    await page
      .getByLabel("Descripción")
      .fill("Spaghetti con salsa de tomates perita, albahaca y aceite de oliva.");
    await page.getByLabel("Agregar una etiqueta").selectOption({ label: "Tractor" });
    await expect(
      page.getByRole("status").filter({ hasText: "2 cambios sin guardar" }),
    ).toBeVisible();
    await page.getByLabel(/^Motivo/).fill("Descripción para la carta de verano");
    await page.getByRole("button", { name: "Guardar cambios" }).click();
    await expect(page.getByText("Cambios guardados.")).toBeVisible();
    await expect(page.getByRole("button", { name: "Quitar la etiqueta Tractor" })).toBeVisible();
    await axe(page);
  });

  test("el Controller carga una política y las condiciones del local", async ({ page }) => {
    await page.setViewportSize({ width: 1440, height: 900 });
    await login(page, "controller@ejemplo.test", { mfa: true });
    await page.goto(`/precios-y-carta/configuracion?local=${CENTRO}`);
    await heading(page, "¿Con qué reglas se mide cada plato?");
    await page.getByLabel("Food cost objetivo de Carnes").fill("30");
    await page.getByLabel("Food cost máximo de Carnes").fill("34");
    // El «Atención desde» va debajo del límite (ADR-0083): del lado equivocado, no deja guardar.
    const band = page.getByLabel("Atención desde (food cost) de Carnes");
    await band.fill("36");
    // El mensaje dice cuál límite falló y la casilla queda marcada, con el mensaje enlazado.
    const clash = page.getByText("Food cost: «desde» tiene que ser menor que el máximo");
    await expect(clash).toBeVisible();
    await expect(band).toHaveAttribute("aria-invalid", "true");
    await expect(band).toHaveAccessibleDescription(
      "Food cost: «desde» tiene que ser menor que el máximo",
    );
    await band.fill("31");
    await expect(clash).toHaveCount(0);
    await expect(band).not.toHaveAttribute("aria-invalid", "true");
    await page.getByLabel("IIBB del local").fill("3,5");
    await page.getByLabel(/^Motivo/).fill("Políticas de Carnes y suba de IIBB");
    await page.getByRole("button", { name: "Guardar cambios" }).click();
    await expect(page.getByText("Cambios guardados.")).toBeVisible();
    await expect(page.getByLabel("Food cost objetivo de Carnes")).toHaveValue("30");
    await expect(band).toHaveValue("31");
    await axe(page);
  });

  for (const who of [
    { email: "director@ejemplo.test", mfa: true, label: "quien edita" },
    { email: "auditor@ejemplo.test", mfa: false, label: "quien solo lee" },
  ]) {
    test(`sin scroll de página, ${who.label}`, async ({ page }) => {
      test.setTimeout(120_000);
      await login(page, who.email, { mfa: who.mfa });
      for (const path of [
        PLATOS,
        ficha(SPAGHETTI),
        `/precios-y-carta/configuracion?local=${CENTRO}`,
      ]) {
        for (const size of DESK_SIZES) {
          await page.setViewportSize(size);
          await page.goto(path);
          await expect(page.getByRole("heading", { level: 1 })).toBeVisible();
          await expect(page.getByText("Cargando…")).toHaveCount(0);
          await noPageScroll(page, `${who.label} en ${path} (${size.width}×${size.height})`);
          if (path === PLATOS) {
            // La tabla tampoco se corta a lo ancho: el estado de cada plato se lee entero (criterio 13).
            await page.locator("table tbody tr").first().waitFor();
            const overflow = await page
              .locator("table")
              .first()
              .evaluate((t) => t.parentElement!.scrollWidth - t.parentElement!.clientWidth);
            expect(overflow, `tabla de Platos a lo ancho (${size.width}×${size.height})`).toBe(0);
          }
          if (path.includes("configuracion")) {
            // Las cinco columnas de límites, con su «Atención desde», entran sin cortarse (ADR-0083).
            const overflow = await page
              .getByRole("table", { name: "Políticas por rubro de menú" })
              .evaluate((t) => {
                let worst = 0;
                for (let el = t.parentElement; el && el !== document.body; el = el.parentElement)
                  if (getComputedStyle(el).overflowX !== "visible")
                    worst = Math.max(worst, el.scrollWidth - el.clientWidth);
                return worst;
              });
            expect(overflow, `políticas por rubro a lo ancho (${size.width}×${size.height})`).toBe(
              0,
            );
          }
        }
      }
    });
  }
});

test.describe("en el celular", () => {
  test.skip(({ isMobile }) => !isMobile, "Solo en el celular.");

  test("Platos y la ficha se consultan, sin editar", async ({ page }) => {
    await login(page, "director@ejemplo.test", { mfa: true });
    await page.goto(PLATOS);
    await expect(page.getByRole("list", { name: /Platos de la carta/ })).toBeVisible();
    await expect(page.getByRole("button", { name: "Enviar a aprobación" })).toBeHidden();
    await page.goto(ficha(SPAGHETTI));
    await expect(
      page.getByRole("heading", { level: 1, name: "Spaghetti al fileto" }),
    ).toBeVisible();
    await axe(page);
  });
});
