// Pantallas de carga (Prompt 2 de las mejoras del sistema): al tocar el menú, la pantalla nueva muestra su forma al
// instante aunque los datos tarden, sin volver a dibujar la barra lateral, sin scroll y accesible.
import AxeBuilder from "@axe-core/playwright";
import { expect, test, type Page, type Route } from "@playwright/test";

import { login, menuLink, noPageScroll } from "./helpers";

test.describe.configure({ timeout: 120_000 });

const DELAY_MS = 2_500;

// Demora la respuesta de los datos de una ruta (no su precarga): así se ve qué muestra la pantalla mientras espera.
async function delayData(page: Page, path: string): Promise<() => void> {
  let release: () => void = () => {};
  const gate = new Promise<void>((resolve) => (release = resolve));
  await page.route(
    (url) => url.pathname === path,
    async (route: Route) => {
      if (route.request().headers()["next-router-prefetch"]) return route.continue();
      await Promise.race([gate, new Promise((r) => setTimeout(r, DELAY_MS))]);
      return route.continue();
    },
  );
  return release;
}

// Cuánto tarda en verse el esqueleto desde el clic, medido adentro del navegador.
async function clickAndTimeSkeleton(page: Page, linkName: string): Promise<number> {
  const link = await menuLink(page, linkName);
  await page.evaluate(() => {
    const w = window as unknown as { __skeletonAt?: number; __clickAt?: number };
    delete w.__skeletonAt;
    new MutationObserver((_m, obs) => {
      if (document.querySelector("main [data-skeleton]")) {
        w.__skeletonAt = performance.now();
        obs.disconnect();
      }
    }).observe(document.body, { childList: true, subtree: true });
    document.addEventListener("click", () => (w.__clickAt = performance.now()), {
      capture: true,
      once: true,
    });
  });
  await link.click();
  await expect(page.locator("main [data-skeleton]:visible")).toBeVisible();
  return page.evaluate(() => {
    const w = window as unknown as { __skeletonAt: number; __clickAt: number };
    return w.__skeletonAt - w.__clickAt;
  });
}

for (const [linkName, path, kind] of [
  ["Recetas", "/recetas", "list"],
  ["Materias primas", "/materias-primas", "list"],
  ["Inicio", "/", "panel"],
] as const) {
  test(`al tocar «${linkName}» se ve su forma al instante, con la barra lateral entera`, async ({
    page,
  }, info) => {
    test.skip(info.project.name !== "computadora", "La barra lateral es de la computadora.");
    await login(page, "controller@ejemplo.test", { mfa: true });
    if (path === "/") await page.goto("/recetas");
    await expect(page.getByRole("button", { name: /^Salir/ })).toBeVisible();
    // Next precarga el armazón de cada ruta cuando su enlace aparece: se le da tiempo, como a una persona.
    await page.waitForTimeout(1_500);

    const release = await delayData(page, path);
    const ms = await clickAndTimeSkeleton(page, linkName);
    expect(ms, `esqueleto de ${linkName} en ${Math.round(ms)} ms`).toBeLessThan(200);

    const skeleton = page.locator(`main [data-skeleton="${kind}"]:visible`);
    await expect(skeleton).toHaveAttribute("aria-busy", "true");
    await expect(skeleton.getByText("Cargando…")).toBeAttached();
    // Mientras esperan los datos, la barra lateral ya está entera (Next guarda ocultas las pantallas anteriores,
    // cada una con la suya: se mira la visible).
    await expect(
      page.locator("aside:visible").getByRole("button", { name: /^Salir/ }),
    ).toBeVisible();
    await noPageScroll(page, `el esqueleto de ${linkName}`);
    const results = await new AxeBuilder({ page })
      .withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"])
      .analyze();
    expect(results.violations).toEqual([]);

    release();
    await expect(page.locator("main [data-skeleton]:visible")).toHaveCount(0, { timeout: 30_000 });
  });
}

test("el esqueleto no genera scroll en 1715 × 843", async ({ page }, info) => {
  test.skip(info.project.name !== "computadora", "Medida de la computadora.");
  await page.setViewportSize({ width: 1715, height: 843 });
  await login(page, "controller@ejemplo.test", { mfa: true });
  await page.waitForTimeout(1_500);
  const release = await delayData(page, "/materias-primas");
  await clickAndTimeSkeleton(page, "Materias primas");
  await noPageScroll(page, "el esqueleto del listado en 1715 × 843");
  release();
});
