// Cocina y Producción, Prompt 1 (ADR-0100 y 0101): temperaturas por local, la cocina en la ficha del local, la vida
// útil en la receta y la tarjeta del PIN. Las pantallas de la tablet son del Prompt 3.
import AxeBuilder from "@axe-core/playwright";
import { expect, test, type Page } from "@playwright/test";

import { DESK_SIZES, login, menuLink, noInnerScroll, noPageScroll } from "./helpers";

const PLACE = "00000000-0000-4000-8000-000000000201";
const SAUCE = "00000000-0000-4000-8000-000000001101";

async function axe(page: Page) {
  const results = await new AxeBuilder({ page })
    .withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"])
    .analyze();
  expect(results.violations).toEqual([]);
}

const shot = (page: Page, name: string) =>
  page.screenshot({ path: `docs/capturas/cocina/${name}.png` });

test("la Chef cambia una temperatura y arma la cocina desde la ficha del local", async ({
  page,
  isMobile,
}) => {
  test.setTimeout(240_000);
  await login(page, "chef@ejemplo.test");
  await page.goto(`/configuracion/cocina?local=${PLACE}`);
  await expect(
    page.getByRole("heading", { level: 1, name: "¿Con qué temperaturas se controla?" }),
  ).toBeVisible();
  const save = page.getByRole("button", { name: "Guardar cambios" });
  await expect(save).toBeDisabled();
  await axe(page);
  if (isMobile) {
    await shot(page, "temperaturas-celular-chef");
    return;
  }
  for (const size of DESK_SIZES) {
    await page.setViewportSize(size);
    await noPageScroll(page, `temperaturas en ${size.width} × ${size.height}`);
    await shot(page, `temperaturas-${size.width}x${size.height}-chef`);
  }
  await page.setViewportSize({ width: 1715, height: 843 });

  // Confirmar un valor con el bromatólogo: se marca, se guarda con motivo y queda al volver.
  const validated = page.getByRole("button", { name: /^(Validado|A validar)\s*:/ }).first();
  const before = await validated.getAttribute("aria-pressed");
  await validated.click();
  await page.getByLabel("Motivo del cambio").fill("Lo confirmó el bromatólogo");
  await save.click();
  await expect(save).toBeDisabled({ timeout: 20_000 });
  await page.reload();
  await expect(validated).toHaveAttribute("aria-pressed", before === "true" ? "false" : "true");

  await page.getByRole("link", { name: /en la ficha del local$/ }).click();
  await page.getByRole("button", { name: "Cocina", exact: true }).click();
  const dialog = page.getByRole("dialog", { name: /^Cocina de / });
  await expect(dialog.getByRole("group", { name: "Partidas del local" })).toBeVisible();
  for (const size of DESK_SIZES) {
    await page.setViewportSize(size);
    await noInnerScroll(dialog, `cocina del local en ${size.width} × ${size.height}`);
    await shot(page, `cocina-del-local-${size.width}x${size.height}-chef`);
  }
  await axe(page);

  const grill = dialog.getByRole("button", { name: /Parrilla$/ });
  const wasOn = await grill.getAttribute("aria-pressed");
  await grill.click();
  await dialog.getByRole("button", { name: "Agregar turno" }).click();
  await dialog.getByLabel("Nombre del turno").last().fill("Tarde");
  await dialog.getByLabel("Empieza Tarde").fill("16:00");
  await dialog.getByLabel("Termina Tarde").fill("19:00");
  await dialog.getByLabel("Motivo del cambio").fill("Se abre a la tarde");
  await dialog.getByRole("button", { name: "Guardar la cocina" }).click();
  await expect(dialog.getByRole("button", { name: "Guardar la cocina" })).toBeDisabled({
    timeout: 20_000,
  });
  await expect(grill).toHaveAttribute("aria-pressed", wasOn === "true" ? "false" : "true");

  // Se deja el local como estaba (otras pruebas miran sus partidas y turnos).
  await grill.click();
  await dialog.getByRole("button", { name: "Quitar el turno Tarde" }).click();
  await dialog.getByLabel("Motivo del cambio").fill("Se vuelve como estaba");
  await dialog.getByRole("button", { name: "Guardar la cocina" }).click();
  await expect(dialog.getByRole("button", { name: "Guardar la cocina" })).toBeDisabled({
    timeout: 20_000,
  });
});

test("el Auditor de procesos ve las temperaturas sin poder cambiarlas", async ({
  page,
  isMobile,
}) => {
  await login(page, "auditorprocesos@ejemplo.test");
  await page.goto(`/configuracion/cocina?local=${PLACE}`);
  await expect(page.getByText("solo lectura")).toBeVisible();
  await expect(page.getByRole("button", { name: "Guardar cambios" })).toHaveCount(0);
  await expect(page.getByRole("link", { name: /en la ficha del local$/ })).toHaveCount(0);
  await axe(page);
  if (isMobile) return;
  for (const size of DESK_SIZES) {
    await page.setViewportSize(size);
    await noPageScroll(page, `temperaturas de consulta en ${size.width} × ${size.height}`);
    await shot(page, `temperaturas-${size.width}x${size.height}-auditor`);
  }
});

test("una subreceta tiene vida útil y tipo de alimento en sus datos", async ({
  page,
  isMobile,
}) => {
  test.skip(isMobile, "Se carga en la computadora.");
  await login(page, "chefgrupo@ejemplo.test");
  await page.goto(`/recetas/${SAUCE}`);
  await page.getByRole("button", { name: /^(Editar datos|Ver todos los datos)/ }).click();
  const panel = page.getByRole("dialog", { name: "Datos generales" });
  await expect(panel.getByRole("textbox", { name: "Vida útil (horas)" })).toBeVisible();
  await expect(panel.getByRole("combobox", { name: "Tipo de alimento" })).toBeVisible();
  for (const size of DESK_SIZES) {
    await page.setViewportSize(size);
    await noInnerScroll(panel, `datos de la subreceta en ${size.width} × ${size.height}`);
    await shot(page, `datos-subreceta-${size.width}x${size.height}-chef`);
  }
  await axe(page);
});

test("quien carga en la cocina ve su PIN en Mi cuenta", async ({ page, isMobile }) => {
  await login(page, "cocinero@ejemplo.test");
  await page.goto("/mi-cuenta?seccion=seguridad");
  await page.getByText("PIN de cocina", { exact: true }).scrollIntoViewIfNeeded();
  await expect(page.getByLabel(/^Tu contraseña/)).toBeVisible();
  await axe(page);
  await shot(page, `pin-${isMobile ? "celular" : "computadora"}-cocinero`);
});

test("el Jefe de cocina llega a las temperaturas desde el menú", async ({ page, isMobile }) => {
  test.skip(isMobile, "En el celular el menú está plegado; se prueba en la computadora.");
  await login(page, "jefecocina@ejemplo.test");
  await (await menuLink(page, "Temperaturas")).click();
  await expect(
    page.getByRole("heading", { level: 1, name: "¿Con qué temperaturas se controla?" }),
  ).toBeVisible();
  await expect(page.getByRole("button", { name: "Guardar cambios" })).toHaveCount(0);
});
