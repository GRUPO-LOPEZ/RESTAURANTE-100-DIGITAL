import { cache } from "react";
import { cacheLife, cacheTag } from "next/cache";
import { redirect } from "next/navigation";
import { z } from "zod";

import { createClient, createPrivateCacheClient } from "@/lib/supabase/server";

// Capa de acceso a la sesión (Data Access Layer de Next): una sola lectura por pedido.
// La seguridad real está en la base; esto solo decide a qué pantalla mandar a la persona.
const mySessionSchema = z.object({
  signed_in: z.boolean(),
  session_active: z.boolean().optional(),
  user_id: z.string().uuid().optional(),
  has_profile: z.boolean().optional(),
  status: z.enum(["active", "suspended", "deactivated"]).nullable().optional(),
  deleted: z.boolean().optional(),
  locked: z.boolean().optional(),
  first_name: z.string().nullable().optional(),
  last_name: z.string().nullable().optional(),
  email: z.string().nullable().optional(),
  aal: z.string().nullable().optional(),
  requires_mfa: z.boolean().optional(),
  has_roles: z.boolean().optional(),
  can_operate: z.boolean().optional(),
});
export type MySession = z.infer<typeof mySessionSchema>;

export const getMySession = cache(async (): Promise<MySession> => {
  const supabase = await createClient();
  const { data, error } = await supabase.schema("core").rpc("my_session");
  if (error || !data) return { signed_in: false };
  const parsed = mySessionSchema.safeParse(data);
  return parsed.success ? parsed.data : { signed_in: false };
});

export function displayName(session: MySession): string {
  const name = [session.first_name, session.last_name].filter(Boolean).join(" ");
  return name || session.email || "Persona";
}

// Exige una sesión que pueda operar; si no, manda a la pantalla que corresponde.
export async function requireOperable(): Promise<MySession> {
  const session = await getMySession();
  // Una sesión cerrada desde otro dispositivo (o por una baja) vuelve a ingresar.
  if (!session.signed_in || session.session_active === false) redirect("/ingresar");
  if (!session.has_profile || session.deleted || session.status !== "active" || session.locked)
    redirect("/sin-acceso");
  if (session.requires_mfa && session.aal !== "aal2") redirect("/ingresar/doble-verificacion");
  if (!session.has_roles || !session.can_operate) redirect("/sin-acceso");
  return session;
}

// Permisos que pregunta el menú (Prompt 1 de las mejoras del sistema): van todos juntos a la base en una sola
// llamada (core.my_menu_permissions), que por dentro usa las mismas has_permission_anywhere y permitted_group_ids.
// check() y groupWide() solo aceptan los de estas listas: si falta uno, no compila.
const ANYWHERE = [
  "users.view",
  "users.invite",
  "approvals.view",
  "audit.view",
  "audit.export",
  "permissions.manage",
  "catalog.view",
  "yields.record",
  "recipes.view",
  "recipes.draft",
  "imports.run",
  "imports.approve",
  "org.manage",
  "prices.view",
  "prices.propose",
  "recipes.view_costs",
  "scenarios.manage",
  "reports.export",
  "purchasing.view_suppliers",
  "purchasing.view_payment_terms",
  "purchasing.view_price_lists",
  "catalog.map_articles",
  "purchasing.view_orders",
  "purchasing.create_orders",
  "purchasing.record_order_news",
  "purchasing.approve_orders",
  "purchasing.receive",
  "inventory.view",
  "purchasing.view_invoices",
  "purchasing.manage_invoices",
  "purchasing.approve_invoices",
  "purchasing.view_payments",
  "purchasing.pay",
  "purchasing.view_dashboard",
  "menu.view",
  "menu.manage_items",
  "menu.propose_prices",
  "menu.manage_policies",
  "menu.view_margins",
  "sales.view",
  "production.view",
  "production.manage_settings",
] as const;
// El catálogo es de todo el grupo: la base pide catalog.manage para el grupo entero, así que el
// menú usa la misma regla (no basta tenerlo en una marca o un local).
const GROUP_WIDE = [
  "catalog.manage",
  "yields.approve",
  "recipes.draft",
  "org.manage",
  "prices.configure",
  "recipes.manage_categories",
  "purchasing.manage_suppliers",
  "purchasing.manage_price_lists",
  "catalog.create_ingredients",
  "org.mail_accounts",
  "ops.view_health",
] as const;

const menuPermissionsSchema = z.object({
  anywhere: z.record(z.string(), z.boolean()),
  group_wide: z.record(z.string(), z.boolean()),
});

// Qué menús mostrar. SOLO para la interfaz: cada acción la vuelve a validar la base.
// Si la consulta falla o la respuesta no es válida, todo en false (denegar por defecto).
// Guardado por persona, 60 s (ADR-0090): volver a una pantalla no vuelve a preguntar. Lo renueva updateTag("menus").
// Sin cache() de React: el guardado privado ya evita repetirla dentro del pedido, y envuelto rompe el armado.
export async function getMenus() {
  "use cache: private";
  cacheTag("menus");
  cacheLife({ stale: 60 });
  const supabase = await createPrivateCacheClient();
  const { data, error } = await supabase
    .schema("core")
    .rpc("my_menu_permissions", { p_anywhere: [...ANYWHERE], p_group_wide: [...GROUP_WIDE] });
  const parsed = error ? null : menuPermissionsSchema.safeParse(data);
  const granted = parsed?.success ? parsed.data : { anywhere: {}, group_wide: {} };
  const check = (permission: (typeof ANYWHERE)[number]) => granted.anywhere[permission] === true;
  const groupWide = (permission: (typeof GROUP_WIDE)[number]) =>
    granted.group_wide[permission] === true;
  const [
    users,
    invite,
    approvals,
    audit,
    auditExport,
    roles,
    catalog,
    catalogManage,
    yieldsRecord,
    yieldsApprove,
    recipes,
    recipesDraft,
    recipesSettings,
    importsRun,
    importsApprove,
    orgManage,
    orgManageGroup,
    pricesView,
    pricesPropose,
    pricesConfigure,
    costs,
    scenarios,
    reports,
    rubrosRecipes,
    suppliers,
    suppliersManage,
    supplierPayment,
    priceLists,
    priceListsManage,
    mapArticles,
    orders,
    ordersCreate,
    orderNews,
    ordersApprove,
    receive,
    inventory,
    invoices,
    invoicesManage,
    invoicesApprove,
    payments,
    pay,
    purchasingBoard,
    createIngredients,
    menu,
    menuManage,
    menuPropose,
    menuPolicies,
    menuMargins,
    sales,
    mailAccounts,
    systemHealth,
    kitchenView,
    kitchenSettings,
  ] = [
    check("users.view"),
    check("users.invite"),
    check("approvals.view"),
    check("audit.view"),
    check("audit.export"),
    check("permissions.manage"),
    check("catalog.view"),
    groupWide("catalog.manage"),
    // Ensayos y propuestas de rendimiento: en su local o su marca (la base controla dónde).
    check("yields.record"),
    // Procesos de rendimiento: los administra quien aprueba estándares para todo el grupo.
    groupWide("yields.approve"),
    // Recetas: en cualquier alcance (la base controla qué receta ve y dónde escribe).
    check("recipes.view"),
    check("recipes.draft"),
    groupWide("recipes.draft"),
    // Importar el recetario (ADR-0027): sube quien importa en una marca; confirma la cocina
    // (imports.approve) y las materias primas nuevas, Compras (catalog.manage en el grupo).
    check("imports.run"),
    check("imports.approve"),
    // Panel de control de la estructura (ADR-0031): marcas, locales y áreas donde la persona administra;
    // las marcas nuevas y las razones sociales, solo quien administra todo el grupo.
    check("org.manage"),
    groupWide("org.manage"),
    // Precios (ADR-0029): ver, proponer y configurar (este último, para todo el grupo).
    check("prices.view"),
    check("prices.propose"),
    groupWide("prices.configure"),
    // Costos de recetas: en cualquier local (la base controla cuáles).
    check("recipes.view_costs"),
    // Escenarios de costo: simular en algún local.
    check("scenarios.manage"),
    // Reportes: en algún local (la base controla cada reporte).
    check("reports.export"),
    // Rubros de sub-recetas y menú (ADR-0038): permiso propio, para todo el grupo.
    groupWide("recipes.manage_categories"),
    // Proveedores (ADR-0050): ver en cualquier alcance; administrar, para todo el grupo (como la base); el pago lo ve
    // quien administra o quien tiene purchasing.view_payment_terms (Controller y Dirección).
    check("purchasing.view_suppliers"),
    groupWide("purchasing.manage_suppliers"),
    check("purchasing.view_payment_terms"),
    // Listas de precios (ADR-0052): ver en cualquier alcance; cargar y aceptar, para todo el grupo (como la base).
    check("purchasing.view_price_lists"),
    groupWide("purchasing.manage_price_lists"),
    // La cola de mapeo la resuelven también los chefs de una marca o de un local (Joaco, 2026-11-16): cualquier alcance.
    check("catalog.map_articles"),
    // Órdenes de compra (ADR-0053): ver, pedir y registrar novedades, en algún local (la base controla en cuál).
    check("purchasing.view_orders"),
    check("purchasing.create_orders"),
    check("purchasing.record_order_news"),
    check("purchasing.approve_orders"),
    // Recepción e inventario (ADR-0056): en algún local (la base controla en cuál).
    check("purchasing.receive"),
    check("inventory.view"),
    // Facturas (ADR-0058): ver, cargar y dar por conforme, en algún local (la base controla en cuál).
    check("purchasing.view_invoices"),
    check("purchasing.manage_invoices"),
    check("purchasing.approve_invoices"),
    // Pagos y tablero de compras (ADR-0060): ver pagos, pagar y ver el tablero, en algún local.
    check("purchasing.view_payments"),
    check("purchasing.pay"),
    check("purchasing.view_dashboard"),
    groupWide("catalog.create_ingredients"),
    // Precios y Carta (Fase 4, ADR-0075): ver la carta, dar de alta platos, proponer precios y configurar, en algún
    // alcance (la base controla dónde).
    check("menu.view"),
    check("menu.manage_items"),
    check("menu.propose_prices"),
    check("menu.manage_policies"),
    check("menu.view_margins"),
    // Ventas del POS (ADR-0077): la pestaña Ventas de Precios y Carta.
    check("sales.view"),
    // Correos de salida (ADR-0086): los administra quien tiene org.mail_accounts para todo el grupo.
    groupWide("org.mail_accounts"),
    // Salud del sistema (Prompt 5.2, ADR-0093): la ven quienes tienen ops.view_health para todo el grupo.
    groupWide("ops.view_health"),
    // Cocina (ADR-0100): ver sus temperaturas o cambiarlas, en algún local.
    check("production.view"),
    check("production.manage_settings"),
  ];
  return {
    users,
    invite,
    approvals,
    audit,
    auditExport,
    roles,
    catalog,
    catalogManage,
    // Crear una materia prima desde la receta (ADR-0064): nombre, rubro y unidad, para todo el grupo.
    createIngredients: catalogManage || createIngredients,
    // Sectores, partidas y equipos: quién los agrega sin salir de la receta (la regla de catalog.can_manage_list).
    kitchenLists: catalogManage || rubrosRecipes,
    yieldsRecord,
    yieldsApprove,
    // Configuración del catálogo: categorías (catalog.manage), procesos (yields.approve) o
    // categorías de recetas (recipes.draft para todo el grupo), o las listas de la cocina (catalog.manage o
    // recipes.manage_categories, ADR-0063).
    catalogSettings: catalogManage || yieldsApprove || recipesSettings || rubrosRecipes,
    recipes,
    recipesDraft,
    recipesSettings,
    // Rubros (ADR-0038): los ve quien ve materias primas o recetas. Los de compra los administra Compras
    // (catalog.manage) o Dirección (prices.configure); los de sub-recetas y menú, recipes.manage_categories.
    // Todo para el grupo entero, la misma regla que recipes.can_manage_category.
    rubros: catalog || recipes,
    rubrosPurchase: catalogManage || pricesConfigure,
    rubrosRecipes,
    importsRun,
    importsApprove,
    imports: importsRun || importsApprove || catalogManage,
    orgManage,
    orgManageGroup,
    pricesView,
    pricesPropose,
    pricesConfigure,
    // La estructura del grupo: org.manage, la configuración de precios o los correos.
    structure: orgManage || pricesConfigure || mailAccounts,
    // El panel de control: la estructura o las temperaturas de cocina (ADR-0100: el Chef entra solo a eso).
    panel: orgManage || pricesConfigure || mailAccounts || kitchenSettings,
    mailAccounts,
    systemHealth,
    costs,
    // La base pide los dos permisos: sin ver costos, el menú no se muestra.
    scenarios: scenarios && costs,
    // Calidad de datos: la misma regla que costing.quality_allowed. El cocinero no entra.
    quality: recipesDraft || costs || pricesView,
    reports,
    suppliers,
    suppliersManage,
    supplierPayment: supplierPayment || suppliersManage,
    priceLists,
    priceListsManage,
    mapArticles,
    unmappedQueue: mapArticles || priceLists,
    orders,
    ordersCreate,
    orderNews,
    ordersApprove,
    receive,
    inventory,
    invoices,
    invoicesManage,
    invoicesApprove,
    payments,
    pay,
    purchasingBoard,
    menu,
    menuManage,
    menuPropose,
    menuPolicies,
    menuMargins,
    sales,
    kitchen: kitchenView || kitchenSettings,
  };
}

export type Menus = Awaited<ReturnType<typeof getMenus>>;

// Pantallas con menú propio: si la persona no tiene ese menú, va a «Sin permiso» (ADR-0084). Solo interfaz:
// los datos ya los filtra la base. Usa los mismos menús, sin repetir la lógica de permisos.
export async function requireMenu(menu: keyof Menus): Promise<MySession> {
  const session = await requireOperable();
  const menus = await getMenus();
  if (!menus[menu]) redirect(`/sin-permiso?pantalla=${menu}`);
  return session;
}
