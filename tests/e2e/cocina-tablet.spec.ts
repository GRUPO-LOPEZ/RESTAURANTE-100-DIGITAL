// Cocina y Producción, Prompt 3A (ADR-0101 a 0103): la tablet. Registrar, entrar con PIN y cargar.
import AxeBuilder from "@axe-core/playwright";
import { expect, test, type Page } from "@playwright/test";

import { DESK_SIZES, login, logout, noPageScroll, PASSWORD } from "./helpers";

const PIN = "4826";

async function axe(page: Page) {
  const results = await new AxeBuilder({ page })
    .withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"])
    .analyze();
  expect(results.violations).toEqual([]);
}

const shot = (page: Page, name: string) =>
  page.screenshot({ path: `docs/capturas/cocina/${name}.png` });

const big = (page: Page, name: string | RegExp) => page.getByRole("button", { name, exact: true });

async function type(page: Page, keys: string) {
  for (const key of keys)
    await page.getByRole("group", { name: "Teclado" }).getByRole("button", { name: key }).click();
}

test("la tablet: se registra, entra la cocinera y carga su turno", async ({ page, isMobile }) => {
  test.setTimeout(150_000);
  const device = isMobile ? "celular" : "tablet";

  await login(page, "cocinero@ejemplo.test");
  await page.goto("/mi-cuenta?seccion=seguridad");
  await page.locator("#pin-password").fill(PASSWORD);
  await page.locator("#pin").fill(PIN);
  await page.locator("#pin-repeat").fill(PIN);
  await page.getByRole("button", { name: /^(Guardar|Cambiar) el PIN$/ }).click();
  await expect(page.getByText(/ya podés usar tu PIN/)).toBeVisible({ timeout: 20_000 });
  await logout(page);

  await page.goto("/cocina");
  await expect(page.getByText("Esta tablet no está registrada.")).toBeVisible();
  await login(page, "jefecocina@ejemplo.test");
  await page.goto("/cocina/registrar");
  const place = page.getByLabel("Local y partida");
  const option = await place.locator("option", { hasText: "Caliente" }).first().textContent();
  await place.selectOption({ label: option!.trim() });
  await page.getByLabel("Nombre de la tablet").fill(`Prueba ${device}`);
  await page.getByRole("button", { name: "Registrar tablet" }).click();

  // Al registrarla se cierra la sesión de quien la registró.
  await expect(page.getByRole("heading", { name: "¿Quién está cargando?" })).toBeVisible({
    timeout: 20_000,
  });
  await axe(page);
  await shot(page, `quien-carga-${device}`);
  await page.goto("/");
  await expect(page).toHaveURL(/\/ingresar$/);
  await page.goto("/cocina");

  await page
    .getByRole("button", { name: /^Lucía/ })
    .first()
    .click();
  await type(page, "0000");
  await expect(page.getByText(/PIN incorrecto/)).toBeVisible({ timeout: 20_000 });
  await type(page, PIN);
  const home = page.getByRole("heading", { level: 1, name: /^Partida / });
  await expect(home).toBeVisible({ timeout: 20_000 });
  await axe(page);
  await shot(page, `inicio-${device}`);
  if (!isMobile) {
    for (const size of DESK_SIZES) {
      await page.setViewportSize(size);
      await noPageScroll(page, `inicio de la partida en ${size.width} × ${size.height}`);
    }
    await page.setViewportSize({ width: 1280, height: 800 });
  }

  // Checklist: un toque en «Bien» y un «Mal» con lo que se hizo.
  await page
    .getByRole("button", { name: /^Apertura de la partida/ })
    .first()
    .click();
  await expect(page.getByRole("heading", { level: 1, name: /^Checklist/ })).toBeVisible();
  const items = page.getByRole("listitem");
  const pending = items.filter({ hasNot: page.locator('[aria-pressed="true"]') });
  if ((await pending.count()) > 1) {
    const fail = pending.nth(0);
    await fail.getByRole("button", { name: "Mal", exact: true }).click();
    const value = page.getByRole("group", { name: "Teclado" });
    if (await value.isVisible()) await type(page, "4");
    await big(page, "Avisé al jefe de cocina").click();
    await big(page, "Guardar").click();
    await expect(page.getByRole("heading", { level: 1, name: /^Checklist/ })).toBeVisible();
    await expect(page.locator('[aria-pressed="true"]').first()).toBeVisible();
  }
  await axe(page);
  await shot(page, `checklist-${device}`);
  await big(page, "Volver").click();

  // Temperatura fuera de rango: no se guarda sin decir qué se hizo.
  await big(page, "Tomar temperatura").click();
  await type(page, "9");
  await expect(page.getByText("Fuera de rango")).toBeVisible();
  await expect(big(page, "Guardar temperatura")).toBeDisabled();
  await big(page, "Avisé al jefe de cocina").click();
  await axe(page);
  await shot(page, `temperatura-${device}`);
  await big(page, "Guardar temperatura").click();
  await expect(home).toBeVisible({ timeout: 20_000 });

  // Una preparación: se empieza, falta para etiquetarla y se descarta.
  await big(page, "Nueva preparación").click();
  await page.getByRole("group", { name: "Preparación" }).getByRole("button").first().click();
  await type(page, "3");
  await axe(page);
  await big(page, "Empezar").click();
  await expect(page.getByRole("heading", { name: "Preparaciones en curso" })).toBeVisible({
    timeout: 20_000,
  });
  await page.getByRole("button", { name: /L-\d+/ }).last().click();
  await axe(page);
  await shot(page, `enfriado-${device}`);
  await big(page, "Terminar lote").click();
  await expect(page.getByText("Todavía no se puede etiquetar. Falta:")).toBeVisible();
  await axe(page);
  await shot(page, `terminar-lote-${device}`);
  await big(page, "Descartar el lote").click();
  await big(page, "No quedó bien").click();
  await big(page, "Confirmar el descarte").click();
  await expect(home).toBeVisible({ timeout: 20_000 });

  await big(page, "Salir").click();
  await expect(page.getByRole("heading", { name: "¿Quién está cargando?" })).toBeVisible();
});
