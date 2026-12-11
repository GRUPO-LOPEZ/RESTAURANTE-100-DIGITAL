// M5 de la revisión de Soy: al tocar un rubro de compra, sus materias primas a la vista en un subpanel que se desplaza
// por dentro, sin mover la página ni ir a otra pantalla. Con un rol que edita (Compras) y uno que solo lee (el Chef).
import AxeBuilder from "@axe-core/playwright";
import { expect, test, type Page } from "@playwright/test";

import { DESK_SIZES, login, noPageScroll } from "./helpers";

const VERDURAS = "00000000-0000-4000-8000-000000000701";
const ACEITES = "00000000-0000-4000-8000-000000000706";

const list = (page: Page, rubro: string) =>
  page.getByRole("list", { name: `Materias primas de ${rubro}` });

for (const who of [
  { name: "quien edita", email: "compras@ejemplo.test", mfa: true },
  { name: "quien solo lee", email: "chefgrupo@ejemplo.test", mfa: false },
]) {
  test(`el rubro muestra sus materias primas al lado de la ficha (${who.name})`, async ({
    page,
    isMobile,
  }) => {
    test.setTimeout(150_000);
    await login(page, who.email, { mfa: who.mfa });
    await page.goto(`/rubros?rubro=${VERDURAS}`);
    const verduras = list(page, "Verduras y frutas");
    await expect(verduras.getByRole("listitem")).toHaveCount(11);
    await expect(verduras.getByRole("link", { name: /Cebolla/ })).toBeVisible();
    // Ya no hace falta ir a otra pantalla para verlas.
    await expect(page.getByRole("link", { name: /^Ver sus \d+ materias primas$/ })).toHaveCount(0);

    if (isMobile) {
      const first = verduras.getByRole("link").first();
      expect((await first.boundingBox())?.height).toBeGreaterThanOrEqual(44);
      return;
    }

    const results = await new AxeBuilder({ page })
      .withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"])
      .analyze();
    expect(results.violations).toEqual([]);
    for (const size of DESK_SIZES) {
      await page.setViewportSize(size);
      await noPageScroll(page, `los rubros con sus materias primas (${size.width}×${size.height})`);
      // La ficha, más angosta con la tercera columna, tampoco desborda a lo ancho.
      const ficha = page.getByRole("region", { name: "Ficha de Verduras y frutas", exact: true });
      expect(
        await ficha.evaluate((el) =>
          Math.max(...[el, ...Array.from(el.children)].map((e) => e.scrollWidth - e.clientWidth)),
        ),
        `la ficha no desborda a lo ancho (${size.width}×${size.height})`,
      ).toBeLessThanOrEqual(0);
    }

    // Otro rubro, otra lista.
    await page.goto(`/rubros?rubro=${ACEITES}`);
    await expect(list(page, "Aceites y grasas").getByRole("listitem")).toHaveCount(2);

    // Tocar una abre su ficha.
    await page.goto(`/rubros?rubro=${VERDURAS}`);
    await verduras.getByRole("link", { name: /Cebolla/ }).click();
    await expect(page).toHaveURL(/\/materias-primas\/[0-9a-f-]+$/);
    await expect(page.getByRole("heading", { level: 1, name: "Cebolla" })).toBeVisible();
  });
}
