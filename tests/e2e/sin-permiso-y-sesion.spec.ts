// Revisión de staging de Soy (2026-12-08), A4 y A5 (ADR-0084). Sin permiso: la pantalla dice cuál es y qué permiso
// pedirle al jefe, sin enlaces para pedirlo. Rol hasta una fecha desde la ficha. Bloqueo a las 8 horas sin uso: se
// desbloquea con la contraseña y NO vuelve a pedir el código; «Salir» sí lo vuelve a pedir. Con axe.
import AxeBuilder from "@axe-core/playwright";
import { expect, test, type Page } from "@playwright/test";

import { DESK_SIZES, PASSWORD, login, noPageScroll, notice } from "./helpers";

test.describe.configure({ timeout: 120_000 });

const COOK = "/usuarios/00000000-0000-4000-8000-000000000409";

async function axe(page: Page) {
  const results = await new AxeBuilder({ page })
    .withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"])
    .analyze();
  expect(results.violations).toEqual([]);
}

// Simula 8 horas sin uso: la marca de actividad, nueve horas atrás. Devuelve una pestaña nueva.
// Un pedido de la pestaña vieja que ya estaba en camino (la precarga de los enlaces del menú, que en GitHub llega
// tarde) pasa por el proxy después y vuelve a poner «actividad ahora», aunque la pestaña se cierre. Por eso: la vieja
// no manda nada más y se cierra, y la marca se vuelve a poner hasta que un segundo después siga siendo la nuestra.
async function idleFor9Hours(page: Page): Promise<Page> {
  const base = new URL(page.url());
  const context = page.context();
  const fresh = await context.newPage();
  await page.route("**/*", (route) => route.abort());
  await page.close();
  const value = String(Date.now() - 9 * 60 * 60 * 1000);
  await expect
    .poll(
      async () => {
        // La misma cookie que puso el servidor (sin dominio): con dominio serían dos con el mismo nombre.
        await context.addCookies([{ name: "lf-actividad", value, url: base.origin }]);
        await fresh.waitForTimeout(1000);
        const cookies = await context.cookies(base.origin);
        return cookies.filter((c) => c.name === "lf-actividad").map((c) => c.value);
      },
      { timeout: 30_000 },
    )
    .toEqual([value]);
  return fresh;
}

test("sin permiso: dice la pantalla, el permiso y a quién pedírselo", async ({ page }) => {
  await login(page, "cocinero@ejemplo.test");
  await page.goto("/compras/pagos");
  await expect(page).toHaveURL(/\/sin-permiso\?pantalla=payments$/);
  const main = page.locator("main");
  await expect(main.getByRole("heading", { name: "No tenés acceso a Pagos" })).toBeVisible();
  await expect(main).toContainText("Necesitás el permiso Ver pagos.");
  await expect(main).toContainText("Pedíselo a tu jefe.");
  // Sin botones para pedir ni WhatsApp: el único enlace del mensaje vuelve al Inicio.
  await expect(main.getByRole("link")).toHaveText(["← Volver al Inicio"]);
  await axe(page);

  // Una pantalla desconocida no inventa nada.
  await page.goto("/sin-permiso?pantalla=toString");
  await expect(
    main.getByRole("heading", { name: "No tenés acceso a esta pantalla" }),
  ).toBeVisible();
});

test("a las 8 horas sin uso se bloquea y se desbloquea con la contraseña, sin el código", async ({
  page: first,
}) => {
  await login(first, "compras@ejemplo.test", { mfa: true });
  const page = await idleFor9Hours(first);
  await page.goto("/compras/pagos");
  await expect(page).toHaveURL(/\/bloqueada\?volver=%2Fcompras%2Fpagos$/);
  await expect(page.getByRole("heading", { level: 1, name: "Sesión bloqueada" })).toBeVisible();
  await expect(page.getByText("después de 8 horas sin uso")).toBeVisible();
  await axe(page);

  // Bloqueada, nada pasa: ni otra pantalla ni un envío al servidor.
  await page.goto("/");
  await expect(page).toHaveURL(/\/bloqueada/);
  const post = await page.request.post("/compras/pagos", { maxRedirects: 0, data: "x" });
  expect(post.status()).toBe(303);
  expect(post.headers()["location"]).toContain("/bloqueada");
  await page.goto("/compras/pagos");
  await expect(page).toHaveURL(/\/bloqueada\?volver=%2Fcompras%2Fpagos$/);

  // Con la contraseña equivocada, no.
  await page.getByLabel("Contraseña").fill("No-Es-La-Clave-1!");
  await page.getByRole("button", { name: "Desbloquear" }).click();
  await expect(page.getByRole("alert").or(notice(page)).first()).toBeVisible();
  await expect(page).toHaveURL(/\/bloqueada/);

  // Con la buena vuelve a Pagos sin pasar por el código.
  await page.getByLabel("Contraseña").fill(PASSWORD);
  await page.getByRole("button", { name: "Desbloquear" }).click();
  await expect(page).toHaveURL(/\/compras\/pagos$/);
  await expect(page.getByRole("heading", { level: 1 })).toBeVisible();
});

test("«Salir» desde la pantalla bloqueada cierra todo y al volver pide el código", async ({
  page: first,
}) => {
  await login(first, "compras@ejemplo.test", { mfa: true });
  const page = await idleFor9Hours(first);
  await page.goto("/");
  await expect(page).toHaveURL(/\/bloqueada/);
  await page.getByRole("button", { name: "Salir" }).click();
  await expect(page).toHaveURL(/\/ingresar$/);
  // login con mfa espera la pantalla del código: si no la pide, falla.
  await login(page, "compras@ejemplo.test", { mfa: true });
});

test("se da un rol hasta una fecha, con motivo, y la ficha dice hasta cuándo", async ({
  page,
}, testInfo) => {
  test.skip(
    testInfo.project.name === "celular",
    "En el celular la ficha es de consulta (ADR-0036).",
  );
  await login(page, "gerente@ejemplo.test", { mfa: true });
  await page.goto(COOK);
  const roles = page.getByRole("list", { name: "Roles" });
  await expect(roles).toContainText("Local · Demo Pastas Centro");

  // Se cambia su rol de siempre por el mismo, hasta dentro de 3 días.
  const day = new Date(Date.now() + 3 * 86_400_000);
  const [y, m, d] = new Intl.DateTimeFormat("en-CA", { timeZone: "America/Argentina/Buenos_Aires" })
    .format(day)
    .split("-");
  await page.getByRole("button", { name: /^Quitar Cocinero/ }).click();
  await page.getByLabel("Rol", { exact: true }).selectOption("cook");
  await page
    .getByLabel("Dónde", { exact: true })
    .selectOption({ label: "Local · Demo Pastas Centro" });
  await page.getByText("Hasta una fecha", { exact: true }).click();
  await page.getByRole("button", { name: "Agregar a los cambios" }).click();
  await expect(page.getByText("Elegí hasta qué día.")).toBeVisible();
  await page.getByLabel("Hasta", { exact: true }).fill(`${d}${m}${y}`);
  // Con el control abierto, la ficha sigue sin scroll de página (ADR-0046).
  for (const size of DESK_SIZES) {
    await page.setViewportSize(size);
    await noPageScroll(page, `la ficha en ${size.width} × ${size.height}`);
  }
  await page.getByRole("button", { name: "Agregar a los cambios" }).click();
  await expect(roles).toContainText(`hasta el ${d}/${m}/${y}`);
  await page.getByLabel("Motivo de los cambios").fill("Cubre vacaciones (prueba automática)");
  await page.getByRole("button", { name: "Guardar cambios" }).click();
  await expect(notice(page).filter({ hasText: "Cambios guardados." })).toBeVisible();
  await expect(roles).toContainText(`hasta el ${d}/${m}/${y}`);
  await expect(roles).toContainText("Vence pronto");
  await axe(page);
});
