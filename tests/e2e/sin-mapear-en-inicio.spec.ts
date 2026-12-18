// M6 de la revisión de Soy (c08): los artículos sin mapear no se olvidan. Quien los mapea (el Chef) los ve en
// «Requiere atención» del Inicio, con un enlace a la cola, hasta que se resuelvan. Compras ve la cola, pero no es su
// tarea: no le suma el aviso.
import { expect, test } from "@playwright/test";

import { login } from "./helpers";

// Los de alcance grupo ven el tablero del Inicio con un local elegido.
const HOME = "/?local=00000000-0000-4000-8000-000000000201";
const UNMAPPED = /^\d+ artículos? sin mapear$/;

test("el Chef ve en el Inicio los artículos sin mapear y llega a la cola", async ({ page }) => {
  test.setTimeout(120_000);
  await login(page, "chefgrupo@ejemplo.test", { mfa: false });
  await page.goto(HOME);
  const attention = page.getByRole("region", { name: "Requiere atención" });
  const link = attention.getByRole("link", { name: UNMAPPED });
  await expect(link).toBeVisible({ timeout: 30_000 });
  await link.click();
  await expect(page).toHaveURL(/\/materias-primas\/sin-mapear$/);
  await expect(page.getByRole("heading", { level: 1, name: "Artículos sin mapear" })).toBeVisible();
});

test("a Compras no le suma el aviso de los artículos sin mapear", async ({ page }) => {
  test.setTimeout(120_000);
  await login(page, "compras@ejemplo.test", { mfa: true });
  await page.goto(HOME);
  await expect(page.locator('[data-slot="kpi"]').first()).toBeVisible({ timeout: 30_000 });
  await expect(page.getByRole("link", { name: UNMAPPED })).toHaveCount(0);
});
