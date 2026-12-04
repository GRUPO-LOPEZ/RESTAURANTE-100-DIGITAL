// Precios y Carta, pestaña Ventas (Prompt 5A, ADR-0077): ¿llegan las ventas de cada local? Los 4 indicadores, cada
// local con su estado en palabras, el ID de tienda que carga quien administra el local (ida y vuelta, para no dejar
// datos), sin scroll en las 4 medidas con quien edita y con quien solo lee, axe y el celular de consulta. Y la función
// sync-sales: solo responde al disparador, con su clave.
// Seed: Pastas Centro (…0201) tiene la tienda «demo-pce» (ventas de prueba) con 4 tickets; Pastas Norte (…0202), no.
// La tercera tarjeta es el tope diario de la clave de TapTapChef (50 consultas, ADR-0079).
import AxeBuilder from "@axe-core/playwright";
import { expect, test, type Page } from "@playwright/test";

import { DESK_SIZES, login, noPageScroll } from "./helpers";

const CENTRO = "00000000-0000-4000-8000-000000000201";
const VENTAS = `/precios-y-carta/ventas?local=${CENTRO}`;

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
const row = (page: Page, name: string) =>
  page.getByRole("region", { name: "Locales" }).getByRole("row", { name: new RegExp(name) });

test.describe("en la computadora", () => {
  test.skip(({ isMobile }) => isMobile, "Solo en la computadora.");

  test("Dirección ve cada local con su estado y configura la sincronización", async ({ page }) => {
    test.setTimeout(90_000);
    await page.setViewportSize({ width: 1440, height: 900 });
    await login(page, "direccion@ejemplo.test", { mfa: true });
    await page.goto(VENTAS);
    await expect(
      page.getByRole("heading", { level: 1, name: "¿Llegan las ventas de cada local?" }),
    ).toBeVisible();
    await ready(page);
    await expect(
      page
        .getByRole("navigation", { name: "Secciones de Precios y Carta" })
        .getByRole("link", { name: "Ventas" }),
    ).toHaveAttribute("aria-current", "page");
    for (const label of [
      "Locales al día",
      "Última sincronización",
      "Consultas a TapTapChef",
      "Consultas fallidas",
    ])
      await expect(page.getByText(label, { exact: true })).toBeVisible();
    await expect(row(page, "Demo Pastas Centro")).toContainText("Al día");
    await expect(row(page, "Demo Pastas Centro")).toContainText("Ventas de prueba");
    // El tope diario de la clave (ADR-0079).
    await expect(page.getByText(/de 50 por día/)).toBeVisible();
    await expect(row(page, "Demo Pastas Norte")).toContainText("Sin ID de tienda");
    // El ID de tienda lo carga Dirección (decisión de Joaco del 2026-12-03).
    await expect(page.getByLabel("ID de tienda de Demo Pastas Centro")).toBeEnabled();
    // La sincronización sí, con botones a la vista; un cambio cuenta en la barra.
    const sync = page.getByRole("region", { name: "Sincronización" });
    await expect(sync.getByText(/la noche lleva unos \d+ min/)).toBeVisible();
    // (pickChoice no sirve acá: al cambiar, el grupo pasa a llamarse «… (cambio sin guardar)»).
    await sync.locator("label", { hasText: "Una cada 10 segundos" }).click();
    await expect(sync.getByRole("radio", { name: "Una cada 10 segundos" })).toBeChecked();
    await expect(
      page.getByRole("status").filter({ hasText: "1 cambio sin guardar" }),
    ).toBeVisible();
    await page.getByRole("button", { name: "Descartar" }).click();
    await expect(page.getByRole("status").filter({ hasText: "Sin cambios" })).toBeVisible();
    // El tipo de venta que llegó sin canal, a la vista.
    await expect(page.getByRole("region", { name: "Equivalencias de canal" })).toContainText(
      "Delivery",
    );
    await axe(page);
  });

  test("el Director de Marca ve los locales de su marca, sin cambiar la sincronización ni el ID", async ({
    page,
  }) => {
    test.setTimeout(90_000);
    await page.setViewportSize({ width: 1440, height: 900 });
    await login(page, "director@ejemplo.test", { mfa: true });
    await page.goto(VENTAS);
    await ready(page);
    await expect(page.getByRole("region", { name: "Locales" }).getByRole("row")).toHaveCount(3);
    await expect(
      page.getByRole("region", { name: "Sincronización" }).getByText("Límite de la credencial"),
    ).toBeVisible();
    await expect(page.getByRole("radio", { name: "Una cada 10 segundos" })).toHaveCount(0);
    await expect(page.getByLabel(/ID de tienda de Demo Pastas Norte/)).toBeDisabled();
  });

  test("Dirección carga el ID de tienda de un local, con motivo, y lo vuelve a sacar", async ({
    page,
  }) => {
    test.setTimeout(90_000);
    await page.setViewportSize({ width: 1440, height: 900 });
    await login(page, "direccion@ejemplo.test", { mfa: true });
    await page.goto(VENTAS);
    await ready(page);

    const id = page.getByLabel(/ID de tienda de Demo Pastas Norte/);
    await id.fill("mal código");
    await expect(
      page.getByText("Solo letras, números, guiones y puntos (hasta 64)."),
    ).toBeVisible();
    await id.fill("e2e-pno");
    await page.getByRole("button", { name: "Guardar cambios" }).click();
    await expect(page.getByText("Escribí el motivo del cambio (al menos 3 letras).")).toBeVisible();
    await page.getByLabel(/Motivo/).fill("TapTapChef nos pasó el ID de Norte");
    await page.getByRole("button", { name: "Guardar cambios" }).click();
    await expect(page.getByText("Cambios guardados.")).toBeVisible();
    await expect(row(page, "Demo Pastas Norte")).toContainText("Sin ventas todavía");

    // Ida y vuelta: sin ID, la tienda se da de baja y el local vuelve a «Sin ID de tienda».
    await page.getByLabel(/ID de tienda de Demo Pastas Norte/).fill("");
    await page.getByLabel(/Motivo/).fill("Era una prueba");
    await page.getByRole("button", { name: "Guardar cambios" }).click();
    await expect(row(page, "Demo Pastas Norte")).toContainText("Sin ID de tienda");
  });

  for (const who of [
    { email: "controller@ejemplo.test", mfa: true, label: "quien edita" },
    { email: "auditor@ejemplo.test", mfa: false, label: "quien solo lee" },
  ]) {
    test(`Ventas sin scroll de página, ${who.label}`, async ({ page }) => {
      test.setTimeout(120_000);
      await login(page, who.email, { mfa: who.mfa });
      for (const size of DESK_SIZES) {
        await page.setViewportSize(size);
        await page.goto(VENTAS);
        await ready(page);
        await expect(row(page, "Demo Pastas Centro")).toBeVisible();
        await noPageScroll(page, `${who.label} en Ventas (${size.width}×${size.height})`);
      }
      if (who.label === "quien solo lee") {
        await expect(page.getByRole("button", { name: "Guardar cambios" })).toHaveCount(0);
        await axe(page);
      }
    });
  }
});

test.describe("en el celular", () => {
  test.skip(({ isMobile }) => !isMobile, "Solo en el celular.");

  test("cada local con su estado, de consulta", async ({ page }) => {
    await login(page, "direccion@ejemplo.test", { mfa: true });
    await page.goto(VENTAS);
    await ready(page);
    await expect(page.getByText("La configuración se carga en la computadora.")).toBeVisible();
    await expect(
      page.getByRole("listitem").filter({ hasText: "Demo Pastas Centro" }).first(),
    ).toContainText("Al día");
    await axe(page);
  });
});

// La función que trae las ventas (sync-sales): solo la llama el disparador de la base, con su clave.
test.describe("la función de ventas", () => {
  test.skip(({ isMobile }) => isMobile, "Una sola vez.");
  const URL = `${process.env.NEXT_PUBLIC_SUPABASE_URL ?? "http://127.0.0.1:54321"}/functions/v1/sync-sales`;

  test("rechaza todo lo que no trae la clave del disparador", async ({ request }) => {
    expect((await request.get(URL)).status()).toBe(405);
    expect((await request.post(URL)).status()).toBe(401);
    expect((await request.post(URL, { headers: { "x-sync-secret": "otra" } })).status()).toBe(401);
    // Con la clave de prueba de la máquina local (solo vale con la base local, kong:8000) corre la cola.
    const ok = await request.post(URL, {
      headers: { "x-sync-secret": "solo-para-desarrollo-local" },
      timeout: 70_000,
    });
    expect(ok.status()).toBe(200);
    expect(await ok.json()).toHaveProperty("done");
  });
});
