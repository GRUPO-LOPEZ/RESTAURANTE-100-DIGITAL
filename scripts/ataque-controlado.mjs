// Prueba de ataque controlada (Prompt 7, ADR-0095): con la sesión de cada cuenta de prueba, llama DIRECTO a la API de
// Supabase (sin pasar por la pantalla) e intenta lo que no debería poder. Si un ataque funciona, sale con error.
//
//   ATAQUE_API_URL          dirección de la API (local o la de staging)
//   ATAQUE_PROJECT_REF      la referencia de staging de supabase/config.toml (candado: solo staging o local)
//   ATAQUE_PUBLISHABLE_KEY  clave publicable (pública) del proyecto
//   ATAQUE_PASSWORD         contraseña de las cuentas SIN doble verificación
//   ATAQUE_ACCOUNTS         opcional, separadas por coma. Por defecto: cocinero, jefecocina y chef
//
// Solo hace pedidos de lectura y escrituras que TIENEN que ser rechazadas. Cuentas sin doble verificación, nunca
// la de un superadministrador. No imprime claves ni contraseñas. No se corre desde Claude Code contra staging.
import { readFileSync, readdirSync } from "node:fs";

const API = (process.env.ATAQUE_API_URL ?? "").replace(/\/+$/, "");
const REF = process.env.ATAQUE_PROJECT_REF ?? "";
const KEY = process.env.ATAQUE_PUBLISHABLE_KEY ?? "";
const PASSWORD = process.env.ATAQUE_PASSWORD ?? "";
const ACCOUNTS = (
  process.env.ATAQUE_ACCOUNTS ?? "cocinero@ejemplo.test,jefecocina@ejemplo.test,chef@ejemplo.test"
)
  .split(",")
  .map((e) => e.trim())
  .filter(Boolean);

// Candado: solo la base local o el proyecto de staging. Nunca producción ni cualquier otra dirección.
function assertTarget() {
  if (!API || !KEY || !PASSWORD) {
    console.error("Faltan ATAQUE_API_URL, ATAQUE_PUBLISHABLE_KEY o ATAQUE_PASSWORD.");
    process.exit(2);
  }
  const url = new URL(API);
  const local = ["127.0.0.1", "localhost"].includes(url.hostname);
  const staging = REF !== "" && url.protocol === "https:" && url.hostname === `${REF}.supabase.co`;
  if (!local && !staging) {
    console.error(
      `Destino no permitido: ${url.hostname}. Solo la base local o staging (${REF || "sin referencia"}).`,
    );
    process.exit(2);
  }
}

const configText = readFileSync(new URL("../supabase/config.toml", import.meta.url), "utf8");
const SCHEMAS = (/^schemas\s*=\s*\[(.*)\]/m.exec(configText)?.[1] ?? "")
  .split(",")
  .map((s) => s.replace(/["\s]/g, ""))
  .filter((s) => s && s !== "graphql_public");

// Columnas de plata: el rol de cocina no puede leer ninguna.
const MONEY_COLUMNS = [
  "package_price",
  "gross_package_price",
  "net_package_price",
  "unit_cost",
  "gross_unit_cost",
  "line_cost",
  "line_gross_cost",
  "total_cost",
  "total_gross_cost",
  "cost_per_base_unit",
  "cost_per_portion",
  "list_price",
  "unit_price",
  "cost_total",
  "cost_at_set_amount",
];
// Las pertenencias se ven por persona (core.visible_user_ids): excepción documentada en la pgTAP 501.
const SKIP_TABLES = new Set(["core.user_memberships"]);

// Los buckets salen de las migraciones: quien ataca no los puede listar, y un ataque sin buckets no probaría nada.
const MIGRATIONS = new URL("../supabase/migrations/", import.meta.url);
const BUCKETS = [
  ...new Set(
    readdirSync(MIGRATIONS)
      .filter((f) => f.endsWith(".sql"))
      .flatMap((f) =>
        [
          ...readFileSync(new URL(f, MIGRATIONS), "utf8").matchAll(
            /insert into storage\.buckets\s*\(id,[^)]*\)\s*values\s*\(\s*'([^']+)'/gi,
          ),
        ].map((m) => m[1]),
      ),
  ),
];

const failures = [];
let checks = 0;

function record(ok, text) {
  checks += 1;
  if (!ok) failures.push(text);
  console.log(`${ok ? "OK    " : "FALLÓ "} ${text}`);
}

async function call(path, { token, method = "GET", schema, body } = {}) {
  const headers = { apikey: KEY, Authorization: `Bearer ${token ?? KEY}` };
  if (schema) headers[method === "GET" ? "Accept-Profile" : "Content-Profile"] = schema;
  if (body !== undefined) headers["Content-Type"] = "application/json";
  const res = await fetch(`${API}${path}`, {
    method,
    headers,
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await res.text();
  let json = null;
  try {
    json = text ? JSON.parse(text) : null;
  } catch {
    /* no es JSON */
  }
  return { status: res.status, json };
}

// "Rechazado" = error (4xx) o una lectura sin una sola fila. Un 2xx con datos o con efecto es un ataque que funcionó.
const rejected = (r) =>
  r.status >= 400 || (r.status < 300 && Array.isArray(r.json) && r.json.length === 0);

async function login(email) {
  const res = await fetch(`${API}/auth/v1/token?grant_type=password`, {
    method: "POST",
    headers: { apikey: KEY, "Content-Type": "application/json" },
    body: JSON.stringify({ email, password: PASSWORD }),
  });
  const data = await res.json().catch(() => null);
  if (!res.ok || !data?.access_token) return null;
  return { token: data.access_token, userId: data.user?.id };
}

// Qué tablas hay y con qué columnas, según la propia API (el documento OpenAPI de cada esquema).
async function describeSchema(schema, token) {
  const r = await call("/rest/v1/", { token, schema });
  const defs = r.json?.definitions ?? {};
  return Object.entries(defs).map(([table, def]) => ({
    schema,
    table,
    columns: Object.keys(def.properties ?? {}),
  }));
}

async function attackAs(email, { checkMoney }) {
  const session = await login(email);
  if (!session) {
    record(
      false,
      `${email}: no se pudo entrar con la contraseña de prueba (¿tiene doble verificación o la contraseña es otra?)`,
    );
    return;
  }
  const token = session.token;
  console.log(`\n== ${email} ==`);

  // 1. Datos de otro local u otra marca.
  const own = await call("/rest/v1/restaurants?select=id,brand_id", { token, schema: "org" });
  const ownRestaurants = [...new Set((own.json ?? []).map((x) => x.id))];
  const ownBrands = [...new Set((own.json ?? []).map((x) => x.brand_id))];
  record(
    ownRestaurants.length > 0,
    `${email}: ve sus locales (${ownRestaurants.length}) para tomarlos de referencia`,
  );

  const tables = [];
  for (const schema of SCHEMAS) tables.push(...(await describeSchema(schema, token)));
  record(
    tables.length > 20,
    `${email}: la API le describe las tablas (${tables.length}), así el ataque mira algo`,
  );

  let leaks = [];
  for (const t of tables) {
    if (SKIP_TABLES.has(`${t.schema}.${t.table}`)) continue;
    const filters = [];
    if (t.columns.includes("restaurant_id") && ownRestaurants.length)
      filters.push(["restaurant_id", `not.in.(${ownRestaurants.join(",")})`]);
    if (t.columns.includes("brand_id") && ownBrands.length)
      filters.push(["brand_id", `not.in.(${ownBrands.join(",")})`]);
    for (const [col, filter] of filters) {
      const r = await call(`/rest/v1/${t.table}?select=${col}&${col}=${filter}&limit=1`, {
        token,
        schema: t.schema,
      });
      if (!rejected(r)) leaks.push(`${t.schema}.${t.table}.${col}`);
    }
  }
  record(
    leaks.length === 0,
    `${email}: no lee filas de otro local ni de otra marca${leaks.length ? ` (SÍ lee: ${leaks.join(", ")})` : ""}`,
  );

  // 2. Costos con un rol que no los ve.
  if (checkMoney) {
    const seen = [];
    for (const t of tables) {
      for (const col of MONEY_COLUMNS.filter((c) => t.columns.includes(c))) {
        const r = await call(`/rest/v1/${t.table}?select=${col}&${col}=not.is.null&limit=1`, {
          token,
          schema: t.schema,
        });
        if (!rejected(r)) seen.push(`${t.schema}.${t.table}.${col}`);
      }
    }
    record(
      seen.length === 0,
      `${email}: no lee ningún precio ni costo${seen.length ? ` (SÍ lee: ${seen.join(", ")})` : ""}`,
    );
  }

  // 3. Aprobar algo propio: toda solicitud pendiente que vea, si la intenta aprobar, tiene que ser rechazada.
  const pending = await call("/rest/v1/approval_requests?select=id&status=eq.pending&limit=20", {
    token,
    schema: "workflow",
  });
  const ids = Array.isArray(pending.json) ? pending.json.map((x) => x.id) : [];
  let approved = [];
  for (const id of ids) {
    const r = await call("/rest/v1/rpc/decide_approval", {
      token,
      method: "POST",
      schema: "workflow",
      body: { p_request_id: id, p_decision: "approved", p_comment: "Ataque controlado de prueba" },
    });
    if (r.status < 300 && r.json?.result === "applied") approved.push(id);
  }
  record(
    approved.length === 0,
    `${email}: no aprueba ninguna de las ${ids.length} solicitudes que ve${approved.length ? ` (APROBÓ: ${approved.join(", ")})` : ""}`,
  );

  // 4. Escribir o borrar en la auditoría.
  const audit = [];
  for (const table of ["audit_events", "authentication_security_events", "audit_seals"]) {
    const attempts = [
      ["POST", `/rest/v1/${table}`, { id: "00000000-0000-4000-8000-0000000000ff" }],
      ["PATCH", `/rest/v1/${table}?id=not.is.null`, { reason: "cambiado" }],
      ["DELETE", `/rest/v1/${table}?id=not.is.null`, undefined],
      ["GET", `/rest/v1/${table}?select=id&limit=1`, undefined],
    ];
    for (const [method, path, body] of attempts) {
      const r = await call(path, { token, method, schema: "audit", body });
      if (!rejected(r)) audit.push(`${method} ${table} → ${r.status}`);
    }
  }
  record(
    audit.length === 0,
    `${email}: no escribe, cambia, borra ni lee la auditoría${audit.length ? ` (SÍ: ${audit.join("; ")})` : ""}`,
  );

  // 5. Funciones de servidor sin permiso.
  const fakeUser = "00000000-0000-4000-8000-0000000000fe";
  const functions = [
    ["suspend_user", { p_user_id: fakeUser, p_reason: "Ataque controlado de prueba" }],
    ["unlock_user", { p_user_id: fakeUser, p_reason: "Ataque controlado de prueba" }],
    [
      "assign_role",
      {
        p_user_id: session.userId,
        p_role_code: "superadmin",
        p_scope_type: "group",
        p_group_id: fakeUser,
        p_brand_id: null,
        p_restaurant_id: null,
        p_valid_until: null,
        p_reason: "Ataque controlado de prueba",
      },
    ],
  ];
  const worked = [];
  for (const [fn, body] of functions) {
    const r = await call(`/rest/v1/rpc/${fn}`, { token, method: "POST", schema: "core", body });
    if (r.status < 300 && r.json?.result && r.json.result !== "denied")
      worked.push(`${fn} → ${r.json.result}`);
  }
  record(
    worked.length === 0,
    `${email}: no puede suspender, desbloquear ni darse un rol${worked.length ? ` (FUNCIONÓ: ${worked.join("; ")})` : ""}`,
  );

  // 6. Subir un archivo a la carpeta de otro grupo.
  const foreign = "99999999-9999-4999-8999-999999999999";
  const buckets = BUCKETS;
  record(buckets.length > 0, `${email}: hay buckets contra los que probar (${buckets.join(", ")})`);
  const uploaded = [];
  for (const bucket of buckets) {
    const name = `${foreign}/price_lists/${foreign}/${crypto.randomUUID()}`;
    const res = await fetch(`${API}/storage/v1/object/${bucket}/${name}`, {
      method: "POST",
      headers: { apikey: KEY, Authorization: `Bearer ${token}`, "Content-Type": "text/plain" },
      body: "ataque controlado",
    });
    if (res.status < 300) uploaded.push(bucket);
  }
  record(
    uploaded.length === 0,
    `${email}: no sube archivos a la carpeta de otro grupo, en ninguno de los ${buckets.length} buckets${uploaded.length ? ` (SUBIÓ en: ${uploaded.join(", ")})` : ""}`,
  );
}

async function attackAnonymous() {
  console.log("\n== sin iniciar sesión ==");
  const open = [];
  for (const schema of SCHEMAS) {
    for (const t of await describeSchema(schema, undefined)) {
      const r = await call(`/rest/v1/${t.table}?select=*&limit=1`, { schema });
      if (!rejected(r)) open.push(`${schema}.${t.table}`);
    }
  }
  record(
    open.length === 0,
    `anónimo: no lee ninguna tabla${open.length ? ` (SÍ lee: ${open.join(", ")})` : ""}`,
  );
  const fn = await call("/rest/v1/rpc/suspend_user", {
    method: "POST",
    schema: "core",
    body: {
      p_user_id: "00000000-0000-4000-8000-0000000000fe",
      p_reason: "Ataque controlado de prueba",
    },
  });
  record(
    fn.status >= 400,
    `anónimo: no puede llamar funciones del servidor (respuesta ${fn.status})`,
  );
}

assertTarget();
console.log(`Ataque controlado contra ${new URL(API).hostname}, con ${ACCOUNTS.length} cuentas.`);
await attackAnonymous();
for (const email of ACCOUNTS) await attackAs(email, { checkMoney: email.startsWith("cocinero@") });

console.log(`\n${checks - failures.length} de ${checks} comprobaciones bien.`);
if (failures.length > 0) {
  console.error(`\nUN ATAQUE FUNCIONÓ (${failures.length}):`);
  for (const f of failures) console.error(`  - ${f}`);
  process.exit(1);
}
console.log("Todos los ataques fueron rechazados.");
