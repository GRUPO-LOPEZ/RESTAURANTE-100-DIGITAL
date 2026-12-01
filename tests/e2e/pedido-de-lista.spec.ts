// Pedido de la lista nueva (ADR-0072): con la lista vencida, la ficha del proveedor y la de la lista muestran cómo va
// el pedido por mail y «Pedir por WhatsApp», que abre WhatsApp con el mensaje armado. Con axe y sin scroll de página.
import AxeBuilder from "@axe-core/playwright";
import { expect, test, type Page } from "@playwright/test";

import { DESK_SIZES, login, noPageScroll } from "./helpers";

const COMPRAS = "compras@ejemplo.test";
// La lista del seed de la Verdulería (1304) está vencida; su WhatsApp de pedidos es +54 11 5000-0001.
const VERDULERIA = "00000000-0000-4000-8000-000000000901";
const VENCIDA = "00000000-0000-4000-8000-000000001304";

async function axe(page: Page) {
  const results = await new AxeBuilder({ page })
    .withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"])
    .analyze();
  expect(results.violations).toEqual([]);
}

test.describe("en la computadora", () => {
  test.skip(({ isMobile }) => isMobile, "Solo en la computadora.");

  test("la lista vencida se pide por WhatsApp con el mensaje armado", async ({ page }) => {
    await page.setViewportSize({ width: 1440, height: 900 });
    await login(page, COMPRAS, { mfa: true });
    await page.goto(`/proveedores/${VERDULERIA}`);
    const metric = page.locator('[data-slot="kpi"]', { hasText: "Lista de precios vigente" });
    await expect(metric).toContainText("Vencida");
    const whatsapp = metric.getByRole("link", { name: /Pedir por WhatsApp/ });
    await expect(whatsapp).toHaveAttribute(
      "href",
      /^https:\/\/wa\.me\/5491150000001\?text=Hola%2C%20Verduler/,
    );
    await expect(whatsapp).toHaveAttribute("target", "_blank");
    // Un solo renglón: el estado del mail va en la ficha de la lista, no en el indicador.
    await expect(metric.getByText(/Pedido por mail|Sin pedir por mail/)).toHaveCount(0);
    for (const size of DESK_SIZES) {
      await page.setViewportSize(size);
      await noPageScroll(
        page,
        `la ficha del proveedor con el pedido (${size.width} × ${size.height})`,
      );
    }
    await page.setViewportSize({ width: 1440, height: 900 });
    await axe(page);

    // La ficha de la lista vencida lo dice arriba, con el mismo botón.
    await page.goto(`/listas-de-precios/${VENCIDA}`);
    await expect(page.getByText("Venció: hay que pedirle la lista nueva.")).toBeVisible();
    // Cómo va el pedido por mail (el trabajo diario lo encola; sin correr, todavía no salió).
    await expect(page.getByText(/Sin pedir por mail|Pedido por mail/)).toBeVisible();
    await expect(page.getByRole("link", { name: /Pedir por WhatsApp/ })).toHaveAttribute(
      "href",
      /^https:\/\/wa\.me\/5491150000001/,
    );
    await noPageScroll(page, "la ficha de la lista vencida");
    await axe(page);
  });
});

// La función que manda los mails (dispatch-messages): solo la llama el disparador de la base, con su clave.
test.describe("la función de envío", () => {
  test.skip(({ isMobile }) => isMobile, "Una sola vez.");
  const URL = `${process.env.NEXT_PUBLIC_SUPABASE_URL ?? "http://127.0.0.1:54321"}/functions/v1/dispatch-messages`;

  test("rechaza todo lo que no trae la clave del disparador", async ({ request }) => {
    expect((await request.get(URL)).status()).toBe(405);
    expect((await request.post(URL)).status()).toBe(401);
    expect((await request.post(URL, { headers: { "x-dispatch-secret": "otra" } })).status()).toBe(
      401,
    );
    // Con la clave de prueba de la máquina local (solo vale con la base local, kong:8000) corre la cola.
    const ok = await request.post(URL, {
      headers: { "x-dispatch-secret": "solo-para-desarrollo-local" },
    });
    expect(ok.status()).toBe(200);
    expect(await ok.json()).toMatchObject({ failed: 0 });
  });
});
