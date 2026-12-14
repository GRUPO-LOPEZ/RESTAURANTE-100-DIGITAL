// Tope de velocidad (Prompt 4 de las mejoras, aprobado por Soy el 2026-12-09): desde el clic hasta ver el contenido
// principal, cada pantalla tarda menos de 1 s en CI, con la base local. Si una no llega, no se sube el tope: se arregla la
// pantalla o se anota en el PR.
// Cada pantalla se mide 3 veces y vale la mediana: una fluctuación del runner compartido de GitHub (el 12/12 dio
// 1002 a 1054 ms en pantallas que estaban justo en el tope) no tumba la prueba, y una pantalla lenta de verdad sigue
// fallando, porque lo es en las 3 vueltas. El tope no se toca.
// «Contenido principal visible»: el título de la pantalla a la vista y ningún esqueleto de carga (components/ui/skeleton.tsx).
import { expect, test, type Page } from "@playwright/test";

import { login, menuLink } from "./helpers";

const LIMIT_MS = 1000;
const ROUNDS = 3;

function median(values: number[]): number {
  const sorted = [...values].sort((a, b) => a - b);
  return sorted[Math.floor(sorted.length / 2)] ?? 0;
}

type Step = { name: string; go: (page: Page) => Promise<void>; title: RegExp; url: RegExp };

const byMenu = (label: string) => async (page: Page) => {
  // Visible: Next guarda ocultas las pantallas anteriores, cada una con su menú.
  await (await menuLink(page, label)).locator("visible=true").first().click();
};

const STEPS: Step[] = [
  { name: "Recetas", go: byMenu("Recetas"), title: /^Recetas$/, url: /\/recetas(\?|$)/ },
  {
    name: "Ficha de receta",
    // La primera receta que se ve: Next guarda ocultas las pantallas anteriores, y la tabla tiene también la vista
    // de celular (tarjetas), oculta en la computadora.
    go: (page) =>
      page
        .locator('main a[href^="/recetas/"][href*="volver="]')
        .locator("visible=true")
        .first()
        .click(),
    title: /./,
    url: /\/recetas\/[0-9a-f-]{36}/,
  },
  {
    name: "Materias primas",
    go: byMenu("Materias primas"),
    title: /^Materias primas$/,
    url: /\/materias-primas(\?|$)/,
  },
  { name: "Costos", go: byMenu("Costos"), title: /cuesta cada receta/, url: /\/costos(\?|$)/ },
  {
    name: "Proveedores",
    go: byMenu("Proveedores"),
    title: /^Proveedores$/,
    url: /\/proveedores(\?|$)/,
  },
  {
    name: "Facturas",
    go: byMenu("Facturas"),
    // El título es la pregunta de la pantalla, no su nombre.
    title: /^¿Qué facturas hay para revisar y pagar\?$/,
    url: /\/compras\/facturas(\?|$)/,
  },
  {
    name: "Precios y Carta",
    go: byMenu("Precios y Carta"),
    // La pregunta con el local: «Precios y Carta» es solo lo que se ve mientras carga.
    title: /^¿Cómo está la rentabilidad de /,
    url: /\/precios-y-carta(\?|$)/,
  },
  { name: "Inicio", go: byMenu("Inicio"), title: /^Hola, /, url: /\/(\?|$)/ },
];

// Espera el contenido principal: la dirección, el título y ningún esqueleto de carga a la vista.
// Devuelve cuánto tardó el título en verse desde `since` (lo demás es esperar a que se arme el resto).
async function shown(page: Page, step: Step, since = Date.now()): Promise<number> {
  await expect(page).toHaveURL(step.url, { timeout: 30_000 });
  await expect(page.locator("h1:visible").filter({ hasText: step.title }).first()).toBeVisible({
    timeout: 30_000,
  });
  const titleMs = Date.now() - since;
  await expect(page.locator('[role="status"][aria-busy="true"]:visible')).toHaveCount(0, {
    timeout: 30_000,
  });
  return titleMs;
}

type Timing = { name: string; ms: number; titleMs: number; navs: number; rsc: number };

async function round(page: Page): Promise<Timing[]> {
  const times: Timing[] = [];
  for (const step of STEPS) {
    // Lo que el menú necesita para el clic (abrir un grupo plegado) no cuenta: el reloj arranca en el clic.
    // Cuántas veces cambió la dirección y cuántos pedidos de pantalla (_rsc) hubo: una pantalla que navega dos
    // veces (por ejemplo, un filtro que se aplica solo) tarda el doble sin que la base tenga que ver.
    let navs = 0;
    let rsc = 0;
    const onNav = () => navs++;
    const onRequest = (r: { url(): string }) => {
      if (r.url().includes("_rsc=")) rsc++;
    };
    page.on("framenavigated", onNav);
    page.on("request", onRequest);
    const start = Date.now();
    await step.go(page);
    const titleMs = await shown(page, step, start);
    const ms = Date.now() - start;
    page.off("framenavigated", onNav);
    page.off("request", onRequest);
    times.push({ name: step.name, ms, titleMs, navs, rsc });
  }
  return times;
}

test("cada pantalla principal muestra su contenido en menos de 1 s", async ({ page }, testInfo) => {
  test.skip(testInfo.project.name === "celular", "El tope se mide en la computadora (ADR-0036).");
  test.setTimeout(240_000);
  await login(page, "superadmin@ejemplo.test", { mfa: true });
  await shown(page, STEPS[STEPS.length - 1]!);

  // La primera vuelta arma cada pantalla por primera vez en el servidor recién levantado: no es lo que vive una persona.
  const warm = await round(page);
  testInfo.annotations.push({
    type: "Primera vuelta (no frena)",
    description: warm.map((t) => `${t.name}: ${t.ms} ms`).join(" · "),
  });

  const rounds: Timing[][] = [];
  for (let i = 0; i < ROUNDS; i++) rounds.push(await round(page));
  const times = STEPS.map((step, i) => ({
    name: step.name,
    ms: median(rounds.map((r) => r[i]?.ms ?? 0)),
  }));
  testInfo.annotations.push({
    type: "Tiempos medidos (mediana de 3 vueltas)",
    description: times
      .map((t, i) => `${t.name}: ${t.ms} ms (${rounds.map((r) => r[i]?.ms).join(", ")})`)
      .join(" · "),
  });
  // En el registro de GitHub se ven todos los tiempos, no solo el que pasó el tope (las notas del informe no salen ahí).
  console.log(
    `Tiempos (mediana de ${ROUNDS} vueltas): ` +
      times
        .map(
          (t, i) =>
            `${t.name} ${t.ms} ms [título a los ${median(rounds.map((r) => r[i]?.titleMs ?? 0))} ms] (${rounds.map((r) => r[i]?.ms).join(", ")}) {cambios de dirección ${rounds.map((r) => r[i]?.navs).join("/")}, pedidos ${rounds.map((r) => r[i]?.rsc).join("/")}}`,
        )
        .join(" · "),
  );
  for (const t of times) {
    expect.soft(t.ms, `${t.name}: ${t.ms} ms (tope ${LIMIT_MS} ms)`).toBeLessThan(LIMIT_MS);
  }
});
