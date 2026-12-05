// Precios y Carta, Prompt 3 (ADR-0076): el Inicio del módulo (las 4 preguntas de Soy y el aviso de la factura), la
// pestaña Alarmas (por tipo y estado, gestionar con motivo) y Platos filtrada desde el aviso. Sin scroll en las 4
// medidas, con quien edita y con quien solo lee, axe, y el celular de consulta. Siempre con ?local= (el local elegido
// queda guardado por persona entre pruebas).
// Seed: Pastas Centro (…0201). El control del seed abre las alarmas (pgTAP 434) y deja el aviso de la factura-remito
// A 0003-00004567 de Lácteos Demo con el Spaghetti al fileto.
import AxeBuilder from "@axe-core/playwright";
import { expect, test, type Page } from "@playwright/test";

import { DESK_SIZES, login, logout, noPageScroll, pickChoice } from "./helpers";

const CENTRO = "00000000-0000-4000-8000-000000000201";
const INICIO = `/precios-y-carta?local=${CENTRO}`;
const ALARMAS = `/precios-y-carta/alarmas?local=${CENTRO}`;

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

  test("el Inicio responde las 4 preguntas y lleva a los platos del aviso de la factura", async ({
    page,
  }) => {
    test.setTimeout(90_000);
    await page.setViewportSize({ width: 1440, height: 900 });
    await login(page, "direccion@ejemplo.test", { mfa: true });
    await page.goto(INICIO);
    await expect(
      page.getByRole("heading", {
        level: 1,
        name: "¿Cómo está la rentabilidad de Demo Pastas Centro?",
      }),
    ).toBeVisible();
    await ready(page);
    for (const q of [
      "¿Cómo está la rentabilidad?",
      "¿Qué está fuera de objetivo?",
      "¿Dónde están las oportunidades?",
      "¿Qué decisiones tengo pendientes?",
    ])
      await expect(page.getByRole("region", { name: q })).toBeVisible();
    // Las alarmas, por prioridad: primero las críticas, con la plata por plato.
    const fuera = page.getByRole("region", { name: "¿Qué está fuera de objetivo?" });
    await expect(fuera.getByRole("listitem").first()).toContainText("Crítico");
    await expect(fuera.getByRole("listitem").first()).toContainText("por plato");
    // Con las ventas del seed (ADR-0080): la franja del mes, con la contribución por cubierto y su estado con
    // palabra, y el enlace a la matriz.
    const ventas = page.getByRole("region", { name: /^Ventas de / });
    await expect(ventas).toContainText("Contribución por cubierto");
    await expect(ventas).toContainText(/Al día|Crítico|Sin objetivo|Sin datos/);
    await expect(ventas.getByRole("link", { name: "Ver la matriz" })).toBeVisible();
    await expect(
      page.getByRole("navigation", { name: "Secciones de Precios y Carta" }).getByRole("link", {
        name: /Alarmas \d+/,
      }),
    ).toBeVisible();
    await axe(page);

    // El aviso de la factura → Platos filtrada en esos platos, con la etiqueta que se puede quitar.
    const aviso = page.getByRole("alert").filter({ hasText: "Requiere atención" });
    await expect(aviso).toContainText("Lácteos Demo");
    await aviso.getByRole("link", { name: "Ver los platos y el precio sugerido" }).click();
    await expect(
      page.getByRole("heading", {
        level: 1,
        name: "¿Qué platos ganan poco y a cuánto hay que venderlos?",
      }),
    ).toBeVisible();
    await ready(page);
    await expect(page.getByText(/Del aviso: Factura-remito/)).toBeVisible();
    const filas = page.locator("table tbody tr");
    await expect(filas).toHaveCount(1);
    await expect(filas.first()).toContainText("Spaghetti al fileto");
  });

  test("el Gerente pospone una alarma con motivo y la encuentra en Pospuestas", async ({
    page,
  }) => {
    test.setTimeout(90_000);
    await page.setViewportSize({ width: 1440, height: 900 });
    await login(page, "gerente@ejemplo.test", { mfa: true });
    // Sin ?local=: el Gerente tiene un solo local, y la dirección de vuelta se arma sin parámetros previos.
    await page.goto("/precios-y-carta/alarmas");
    await expect(
      page.getByRole("heading", { level: 1, name: "¿Qué hay que corregir en la carta?" }),
    ).toBeVisible();
    await ready(page);
    await expect(page.getByRole("navigation", { name: "Tipos de alarma" })).toContainText(
      "Precio inconsistente entre canales",
    );
    await axe(page);
    await page
      .getByRole("navigation", { name: "Tipos de alarma" })
      .getByText("Precio inconsistente entre canales")
      .click();
    const fila = page.locator("table tbody tr").filter({ hasText: "Spaghetti al fileto" });
    await expect(page).toHaveURL(/tipo=price_inconsistent/);
    await expect(fila).toContainText("un 17,4 % más que en salón");
    await fila
      .getByRole("button", {
        name: "Gestionar la alarma Precio inconsistente entre canales de Spaghetti al fileto",
      })
      .click();
    const panel = page.getByRole("dialog");
    await pickChoice(panel, "Qué hacés", "Posponer");
    await panel.getByRole("button", { name: "Guardar" }).click();
    await expect(panel.getByText("Escribí el motivo (al menos 3 letras).")).toBeVisible();
    await panel.getByLabel(/^Motivo/).fill("PedidosYa cambia la comisión en enero");
    await panel.getByRole("button", { name: "Guardar" }).click();
    // Va a Pospuestas, con el aviso en la página.
    await expect(page.getByText(/^Quedó pospuesta/)).toBeVisible();
    await expect(page).toHaveURL(/\/precios-y-carta\/alarmas\?.*estado=pospuestas/);
    const pospuesta = page.locator("table tbody tr").filter({ hasText: "Spaghetti al fileto" });
    await expect(pospuesta).toContainText("Pospuesta");
    await expect(pospuesta).toContainText("Hasta el");
  });

  test("el Auditor lee las alarmas sin poder gestionarlas; Compras no las ve", async ({ page }) => {
    await page.setViewportSize({ width: 1440, height: 900 });
    await login(page, "auditor@ejemplo.test");
    await page.goto(ALARMAS);
    await ready(page);
    await expect(page.locator("table tbody tr").first()).toBeVisible();
    await expect(page.getByRole("button", { name: /^Gestionar la alarma/ })).toHaveCount(0);
    await logout(page);
    await login(page, "compras@ejemplo.test", { mfa: true });
    await page.goto(INICIO);
    await ready(page);
    await expect(page.getByRole("link", { name: /^Alarmas/ })).toHaveCount(0);
    await expect(
      page.getByText("Los costos, los márgenes y las alarmas los ve quien ve costos."),
    ).toBeVisible();
    await page.goto(ALARMAS);
    await expect(page).not.toHaveURL(/alarmas/);
  });

  for (const who of [
    { email: "director@ejemplo.test", mfa: true, label: "quien edita" },
    { email: "auditor@ejemplo.test", mfa: false, label: "quien solo lee" },
  ]) {
    test(`Inicio y Alarmas sin scroll de página, ${who.label}`, async ({ page }) => {
      test.setTimeout(120_000);
      await login(page, who.email, { mfa: who.mfa });
      for (const path of [INICIO, ALARMAS]) {
        for (const size of DESK_SIZES) {
          await page.setViewportSize(size);
          await page.goto(path);
          await ready(page);
          await noPageScroll(page, `${who.label} en ${path} (${size.width}×${size.height})`);
          if (path === ALARMAS) {
            await page.locator("table tbody tr").first().waitFor();
            const overflow = await page
              .locator("table")
              .first()
              .evaluate((t) => t.parentElement!.scrollWidth - t.parentElement!.clientWidth);
            expect(overflow, `tabla de Alarmas a lo ancho (${size.width}×${size.height})`).toBe(0);
          }
        }
      }
    });
  }
});

test.describe("en el celular", () => {
  test.skip(({ isMobile }) => !isMobile, "Solo en el celular.");

  test("el Inicio y las Alarmas se consultan", async ({ page }) => {
    await login(page, "direccion@ejemplo.test", { mfa: true });
    await page.goto(INICIO);
    await ready(page);
    await expect(page.getByRole("region", { name: "¿Qué está fuera de objetivo?" })).toBeVisible();
    await axe(page);
    await page.goto(ALARMAS);
    await ready(page);
    await expect(
      page.getByRole("list", { name: /Alarmas abiertas de Demo Pastas Centro/ }),
    ).toBeVisible();
    await axe(page);
  });
});
