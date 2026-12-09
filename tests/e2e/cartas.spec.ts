// Precios y Carta, pestaña Cartas (Prompt 7, ADR-0078): el circuito entero con la pantalla (el Controller agrega un
// horario; el Director de Marca arma una carta en el modal, saca un plato con motivo y la manda; Dirección la aprueba
// en Aprobaciones y queda publicada; la carta para imprimir dice la versión, quién aprobó y los alérgenos), sin scroll
// en las 4 medidas con quien edita y con quien solo lee, axe y el celular de consulta.
// Seed: «Carta de salón» de Pastas (CARTA-PAS-001) publicada; «Carta de mediodía» de Pastas Centro (CARTA-PAS-002) en
// borrador. Cada corrida agrega un horario propio («Prueba …»): así se puede repetir sin recrear la base.
import AxeBuilder from "@axe-core/playwright";
import { expect, test, type Page } from "@playwright/test";

import { DESK_SIZES, login, logout, noPageScroll, pickChoice } from "./helpers";

const CENTRO = "00000000-0000-4000-8000-000000000201";
const NORTE = "00000000-0000-4000-8000-000000000202";
const CARTAS = "/precios-y-carta/cartas";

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
// La ficha de una carta del seed, desde el listado.
async function openMenu(page: Page, name: string, local = CENTRO) {
  await page.goto(`${CARTAS}?local=${local}`);
  await ready(page);
  await page
    .getByRole("region", { name: "Cartas (tabla)" })
    .getByRole("link", { name, exact: true })
    .click();
  // La ficha arma la carta entera (máquina lenta): más que los 5 s de siempre.
  await expect(page.getByRole("heading", { level: 1, name })).toBeVisible({ timeout: 20_000 });
  await ready(page);
}

test.describe("en la computadora", () => {
  test.skip(({ isMobile }) => isMobile, "Solo en la computadora.");

  test("el listado: cada carta con dónde vale y su estado", async ({ page }) => {
    test.setTimeout(90_000);
    await page.setViewportSize({ width: 1440, height: 900 });
    await login(page, "director@ejemplo.test", { mfa: true });
    await page.goto(`${CARTAS}?local=${CENTRO}`);
    await expect(
      page.getByRole("heading", { level: 1, name: "¿Qué carta vale en cada local y canal?" }),
    ).toBeVisible();
    await ready(page);
    await expect(
      page
        .getByRole("navigation", { name: "Secciones de Precios y Carta" })
        .getByRole("link", { name: "Cartas" }),
    ).toHaveAttribute("aria-current", "page");
    const table = page.getByRole("region", { name: "Cartas (tabla)" });
    await expect(table.getByRole("row", { name: /Carta de salón/ })).toContainText(
      "Toda la marca Demo Pastas",
    );
    await expect(table.getByRole("row", { name: /Carta de salón/ })).toContainText("Publicada");
    await expect(table.getByRole("row", { name: /Carta de mediodía/ })).toContainText(
      "Solo Demo Pastas Centro",
    );
    await expect(table.getByRole("row", { name: /Carta de mediodía/ })).toContainText("Borrador");
    // El panel de estados filtra.
    await page
      .getByRole("navigation", { name: "Estados" })
      .getByRole("link", { name: /Borradores/ })
      .click();
    await expect(table.getByRole("row", { name: /Carta de salón/ })).toHaveCount(0);
    await expect(table.getByRole("row", { name: /Carta de mediodía/ })).toBeVisible();
    await axe(page);
  });

  test("el circuito: horario nuevo, carta nueva, aprobación e impresión", async ({ page }) => {
    test.setTimeout(240_000);
    await page.setViewportSize({ width: 1440, height: 900 });
    const period = `Prueba ${Date.now().toString(36)}`;
    const name = `Carta ${period}`;

    // 1. El Controller agrega un horario en Configuración (lista del catálogo, criterio 9).
    await login(page, "controller@ejemplo.test", { mfa: true });
    await page.goto(`/precios-y-carta/configuracion?local=${CENTRO}`);
    await ready(page);
    const periods = page.getByRole("region", { name: "Horarios de carta" });
    await periods.getByRole("button", { name: "Agregar un horario de carta" }).click();
    const add = page.getByRole("dialog", { name: "Horario de carta nuevo" });
    await add.getByLabel("Nombre").fill(period);
    await add.getByLabel(/Motivo/).fill("Horario de la prueba automática");
    await add.getByRole("button", { name: "Agregar horario" }).click();
    await expect(add.getByText("Horarios guardados.")).toBeVisible();
    await page.keyboard.press("Escape");
    await expect(periods.getByText(period)).toBeVisible();
    await logout(page);

    // 2. El Director arma la carta de Norte en el modal: se crea el borrador y abre la ficha.
    await login(page, "director@ejemplo.test", { mfa: true });
    await page.goto(`${CARTAS}?local=${NORTE}`);
    await ready(page);
    await page.getByRole("link", { name: "Nueva carta" }).click();
    const modal = page.getByRole("dialog", { name: "Nueva carta" });
    await expect(modal.getByRole("radio", { name: "Solo Demo Pastas Norte" })).toBeChecked();
    await pickChoice(modal, "Canal", "Salón");
    await pickChoice(modal, "Horario", period);
    await modal.getByLabel("Nombre").fill(name);
    await modal.getByRole("button", { name: "Crear y abrir la carta" }).click();
    await expect(page.getByRole("heading", { level: 1, name })).toBeVisible();
    await ready(page);
    const url = page.url().split("?")[0] ?? page.url();
    await expect(page.getByText("Versión 1: Borrador")).toBeVisible();

    // 3. Saca un plato con motivo (Norte no vende los Sorrentinos: no entraron solos).
    await expect(page.getByRole("button", { name: "Quitar Sorrentinos de zapallo" })).toHaveCount(
      0,
    );
    await page.getByRole("button", { name: "Quitar Ñoquis de papa" }).click();
    await expect(
      page.getByRole("status").filter({ hasText: "1 cambio sin guardar" }),
    ).toBeVisible();
    // Con cambios sin guardar no se manda (se mandaría lo guardado).
    await expect(page.getByRole("button", { name: "Mandar a aprobar" })).toHaveAttribute(
      "aria-disabled",
      "true",
    );
    // La fila que sale (fondo pastel) también pasa axe: el texto va en su tono oscuro.
    await axe(page);
    await page.getByRole("button", { name: "Guardar cambios" }).click();
    await expect(page.getByText("Escribí el motivo del cambio (al menos 3 letras).")).toBeVisible();
    await page.locator("#carta-motivo").fill("En Norte no salen los ñoquis");
    await page.getByRole("button", { name: "Guardar cambios" }).click();
    await expect(page.getByText("Cambios guardados.")).toBeVisible();
    await expect(page.getByRole("button", { name: "Quitar Ñoquis de papa" })).toHaveCount(0);

    // 4. La manda a aprobar.
    await page.getByRole("button", { name: "Mandar a aprobar" }).click();
    const submit = page.getByRole("dialog", { name: /Mandar a aprobar/ });
    await submit.getByLabel(/Motivo/).fill("Carta de la prueba automática");
    await submit.getByRole("button", { name: "Mandar a aprobar" }).click();
    // Al quedar en revisión la ficha ya no ofrece mandarla: el modal se cierra y lo dice el aviso de arriba.
    // Mandarla crea la solicitud y revalida la ficha: en una máquina lenta tarda más de 5 s.
    await expect(page.getByText(/espera la aprobación de Dirección General/)).toBeVisible({
      timeout: 20_000,
    });
    await page.reload();
    await expect(page.getByText("Versión 1: En revisión")).toBeVisible();
    await expect(page.getByRole("button", { name: /^Quitar / })).toHaveCount(0);
    await logout(page);

    // 5. Dirección la aprueba en Aprobaciones y queda publicada en el mismo acto.
    await login(page, "direccion@ejemplo.test", { mfa: true });
    await page.goto("/aprobaciones");
    const request = page
      .getByRole("listitem")
      .filter({ hasText: name })
      .filter({ has: page.getByRole("button", { name: "Aprobar" }) })
      .first();
    await expect(request).toContainText("Es la primera versión de la carta.");
    await request.getByRole("button", { name: "Aprobar" }).click();
    await expect(page.getByRole("heading", { name: /Resueltas/ })).toBeVisible();
    // «Resueltas» ya puede estar de pedidos anteriores: se espera a que esta quede aprobada antes de ir a la ficha.
    await expect(
      page.getByRole("listitem").filter({ hasText: name }).filter({ hasText: "Aprobada" }).first(),
    ).toBeVisible({ timeout: 20_000 });
    await page.goto(url);
    await ready(page);
    await expect(page.getByText("Versión 1: Publicada")).toBeVisible();
    await expect(page.getByRole("button", { name: "Versión nueva" })).toBeVisible();

    // 6. La carta para imprimir: secciones, precio, alérgenos y, al pie, la versión y quién la aprobó.
    await page.getByRole("link", { name: "Imprimir" }).click();
    await expect(page.getByRole("button", { name: "Imprimir / Guardar como PDF" })).toBeVisible();
    await expect(page.getByText("BORRADOR: no publicar")).toHaveCount(0);
    // El pie de la hoja (el encabezado repetido solo se ve al imprimir).
    await expect(page.getByText(/Aprobó Diego Dirección el/).last()).toBeVisible();
    await expect(page.getByText(/Contiene: cereales con gluten/).first()).toBeVisible();
    await expect(page.getByText("Ñoquis de papa")).toHaveCount(0);
    await axe(page);
  });

  test("un borrador se imprime marcado y sin costos", async ({ page }) => {
    test.setTimeout(90_000);
    await page.setViewportSize({ width: 1440, height: 900 });
    await login(page, "compras@ejemplo.test", { mfa: true });
    await openMenu(page, "Carta de mediodía");
    // Compras ve la carta pero no el impacto.
    await expect(page.getByText("No ves costos ni márgenes en este local.").first()).toBeVisible();
    await page.getByRole("link", { name: "Imprimir" }).click();
    await expect(page.getByText("BORRADOR: no publicar")).toBeVisible();
    await expect(page.getByText("Sin aprobar").first()).toBeVisible();
    // En la carta (no en el menú lateral, que tiene «Costos»).
    await expect(page.getByRole("main").getByText(/costo|margen/i)).toHaveCount(0);
  });

  for (const who of [
    { email: "controller@ejemplo.test", mfa: true, label: "quien edita" },
    { email: "auditor@ejemplo.test", mfa: false, label: "quien solo lee" },
  ]) {
    test(`Cartas sin scroll de página, ${who.label}`, async ({ page }) => {
      test.setTimeout(150_000);
      await login(page, who.email, { mfa: who.mfa });
      await openMenu(page, "Carta de mediodía");
      const sheet = page.url();
      for (const size of DESK_SIZES) {
        await page.setViewportSize(size);
        await page.goto(`${CARTAS}?local=${CENTRO}`);
        await ready(page);
        await noPageScroll(page, `${who.label} en Cartas (${size.width}×${size.height})`);
        await page.goto(sheet);
        await ready(page);
        await expect(page.getByRole("region", { name: "Platos", exact: true })).toBeVisible();
        await noPageScroll(page, `${who.label} en la ficha (${size.width}×${size.height})`);
      }
      if (who.label === "quien solo lee") {
        await expect(page.getByRole("button", { name: "Guardar cambios" })).toHaveCount(0);
        await expect(page.getByRole("button", { name: "Mandar a aprobar" })).toHaveCount(0);
      } else {
        await expect(page.getByRole("button", { name: "Mandar a aprobar" })).toBeVisible();
      }
      await axe(page);
    });
  }
});

test.describe("en el celular", () => {
  test.skip(({ isMobile }) => !isMobile, "Solo en el celular.");

  test("las cartas y su ficha, de consulta", async ({ page }) => {
    await login(page, "direccion@ejemplo.test", { mfa: true });
    await page.goto(`${CARTAS}?local=${CENTRO}`);
    await ready(page);
    const card = page.getByRole("listitem").filter({ hasText: "Carta de salón" }).first();
    await expect(card).toContainText("Publicada");
    await axe(page);
    await card.getByRole("link", { name: "Carta de salón" }).click();
    await ready(page);
    await expect(page.getByRole("list", { name: "Platos de la carta" })).toContainText(
      "Spaghetti al fileto",
    );
    await expect(page.getByRole("button", { name: "Guardar cambios" })).toHaveCount(0);
    await axe(page);
  });
});
