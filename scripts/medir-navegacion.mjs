// Mide cuánto tarda cada pantalla al navegar, con la red de un local (Prompt 4; guía en docs/guias/medir-velocidad-en-staging.md).
// Uso: node scripts/medir-navegacion.mjs <url> <etiqueta> [vueltas]
// Abre un navegador a la vista: la persona entra a mano (con su doble verificación) y el script mide solo. Ninguna clave pasa
// por el script. Recorre Recetas → Materias primas → Costos → Proveedores → Facturas → Precios y Carta → Inicio y anota, por
// pantalla, el tiempo desde el clic hasta que llegó todo lo que pidió (medio segundo sin pedidos pendientes).
import { chromium } from "@playwright/test";

const [base, label = "medición", roundsArg = "3"] = process.argv.slice(2);
if (!base) {
  console.error("Uso: node scripts/medir-navegacion.mjs <url> <etiqueta> [vueltas]");
  process.exit(1);
}
const ROUNDS = Number(roundsArg);
const SCREENS = [
  "Recetas",
  "Materias primas",
  "Costos",
  "Proveedores",
  "Facturas",
  "Precios y Carta",
  "Inicio",
];

const browser = await chromium.launch({ headless: false });
const page = await browser.newPage({ viewport: { width: 1600, height: 900 } });
const cdp = await page.context().newCDPSession(page);
// Red de un local: 150 ms de ida y vuelta, 5 Mbps de bajada y 2 de subida.
await cdp.send("Network.emulateNetworkConditions", {
  offline: false,
  latency: 150,
  downloadThroughput: (5 * 1024 * 1024) / 8,
  uploadThroughput: (2 * 1024 * 1024) / 8,
});

await page.goto(new URL("/ingresar", base).toString());
console.log(
  "Entrá a mano en la ventana que se abrió. Cuando aparezca «Hola, …», empieza la medición.",
);
await page.getByRole("heading", { level: 1, name: /^Hola, / }).waitFor({ timeout: 300_000 });
await page.waitForTimeout(3000);

let inflight = 0;
let lastEnd = 0;
page.on("request", () => inflight++);
const finished = () => {
  inflight--;
  lastEnd = Date.now();
};
page.on("requestfinished", finished);
page.on("requestfailed", finished);

async function settled() {
  for (;;) {
    await page.waitForTimeout(100);
    if (inflight <= 0 && Date.now() - lastEnd > 500) return;
  }
}

async function click(name) {
  const link = page
    .getByRole("navigation", { name: "Menú principal" })
    .getByRole("link", { name, exact: true })
    .locator("visible=true")
    .first();
  if (!(await link.isVisible())) {
    // Grupo plegado (ADR-0057): se abre, como lo haría la persona.
    const group = page
      .locator("aside:visible details")
      .filter({ has: page.getByRole("link", { name, exact: true, includeHidden: true }) })
      .first();
    if (await group.count()) await group.locator("summary").click();
  }
  await link.click();
}

const results = Object.fromEntries(SCREENS.map((s) => [s, []]));
for (let r = 0; r < ROUNDS; r++) {
  for (const name of SCREENS) {
    const start = Date.now();
    await click(name);
    await settled();
    results[name].push(Math.max(0, lastEnd - start));
    await page.waitForTimeout(1500);
  }
}

const median = (xs) => [...xs].sort((a, b) => a - b)[Math.floor(xs.length / 2)];
console.log(`\n${label} (${ROUNDS} vueltas, mediana en segundos):`);
for (const name of SCREENS)
  console.log(`  ${name}: ${(median(results[name]) / 1000).toFixed(2)} s`);
await browser.close();
