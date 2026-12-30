import type { Menus } from "@/lib/auth/session";

// Qué pantalla abre cada menú y qué permiso la habilita (ADR-0084, pedido de Soy: «No tenés acceso a
// Pagos. Necesitás el permiso Ver pagos. Pedíselo a tu jefe»). Repite en palabras la regla de getMenus:
// si getMenus cambia, se cambia acá. Con más de un permiso, alcanza con cualquiera de ellos, salvo
// `all` (los necesita todos). Es un Record sobre las claves de Menus: un menú nuevo sin entrada no compila.
export type MenuAccess = { screen: string; permissions: string[]; all?: boolean };

export const MENU_ACCESS: Record<keyof Menus, MenuAccess> = {
  users: { screen: "Usuarios", permissions: ["users.view"] },
  invite: { screen: "Invitar usuarios", permissions: ["users.invite"] },
  approvals: { screen: "Aprobaciones", permissions: ["approvals.view"] },
  audit: { screen: "Auditoría", permissions: ["audit.view"] },
  auditExport: { screen: "Exportar la auditoría", permissions: ["audit.export"] },
  roles: { screen: "Roles y permisos", permissions: ["permissions.manage"] },
  catalog: { screen: "Materias primas", permissions: ["catalog.view"] },
  catalogManage: { screen: "Administrar materias primas", permissions: ["catalog.manage"] },
  createIngredients: {
    screen: "Crear materias primas",
    permissions: ["catalog.manage", "catalog.create_ingredients"],
  },
  kitchenLists: {
    screen: "Listas de la cocina",
    permissions: ["catalog.manage", "recipes.manage_categories"],
  },
  yieldsRecord: { screen: "Ensayos de rendimiento", permissions: ["yields.record"] },
  yieldsApprove: { screen: "Procesos de rendimiento", permissions: ["yields.approve"] },
  catalogSettings: {
    screen: "Configuración del catálogo",
    permissions: ["catalog.manage", "yields.approve", "recipes.draft", "recipes.manage_categories"],
  },
  recipes: { screen: "Recetas", permissions: ["recipes.view"] },
  recipesDraft: { screen: "Editar recetas", permissions: ["recipes.draft"] },
  recipesSettings: { screen: "Configuración de recetas", permissions: ["recipes.draft"] },
  rubros: { screen: "Rubros", permissions: ["catalog.view", "recipes.view"] },
  rubrosPurchase: {
    screen: "Rubros de compra",
    permissions: ["catalog.manage", "prices.configure"],
  },
  rubrosRecipes: { screen: "Rubros de recetas", permissions: ["recipes.manage_categories"] },
  importsRun: { screen: "Importar el recetario", permissions: ["imports.run"] },
  importsApprove: { screen: "Confirmar importaciones", permissions: ["imports.approve"] },
  imports: {
    screen: "Importaciones",
    permissions: ["imports.run", "imports.approve", "catalog.manage"],
  },
  orgManage: { screen: "Estructura del grupo", permissions: ["org.manage"] },
  orgManageGroup: { screen: "Marcas y razones sociales", permissions: ["org.manage"] },
  pricesView: { screen: "Precios", permissions: ["prices.view"] },
  pricesPropose: { screen: "Proponer precios", permissions: ["prices.propose"] },
  pricesConfigure: { screen: "Configuración de precios", permissions: ["prices.configure"] },
  structure: {
    screen: "Estructura del grupo",
    permissions: ["org.manage", "prices.configure", "org.mail_accounts"],
  },
  panel: {
    screen: "Panel de control",
    permissions: [
      "org.manage",
      "prices.configure",
      "org.mail_accounts",
      "production.manage_settings",
    ],
  },
  mailAccounts: { screen: "Correos de salida", permissions: ["org.mail_accounts"] },
  systemHealth: { screen: "Salud del sistema", permissions: ["ops.view_health"] },
  costs: { screen: "Costos", permissions: ["recipes.view_costs"] },
  scenarios: {
    screen: "Escenarios de costo",
    permissions: ["scenarios.manage", "recipes.view_costs"],
    all: true,
  },
  quality: {
    screen: "Calidad de datos",
    permissions: ["recipes.draft", "recipes.view_costs", "prices.view"],
  },
  reports: { screen: "Reportes", permissions: ["reports.export"] },
  suppliers: { screen: "Proveedores", permissions: ["purchasing.view_suppliers"] },
  suppliersManage: {
    screen: "Administrar proveedores",
    permissions: ["purchasing.manage_suppliers"],
  },
  supplierPayment: {
    screen: "Condiciones de pago",
    permissions: ["purchasing.view_payment_terms", "purchasing.manage_suppliers"],
  },
  priceLists: { screen: "Listas de precios", permissions: ["purchasing.view_price_lists"] },
  priceListsManage: {
    screen: "Cargar listas de precios",
    permissions: ["purchasing.manage_price_lists"],
  },
  mapArticles: { screen: "Vincular artículos", permissions: ["catalog.map_articles"] },
  unmappedQueue: {
    screen: "Artículos sin vincular",
    permissions: ["catalog.map_articles", "purchasing.view_price_lists"],
  },
  orders: { screen: "Órdenes de compra", permissions: ["purchasing.view_orders"] },
  ordersCreate: { screen: "Nueva orden de compra", permissions: ["purchasing.create_orders"] },
  orderNews: { screen: "Novedades de órdenes", permissions: ["purchasing.record_order_news"] },
  ordersApprove: { screen: "Aprobar órdenes", permissions: ["purchasing.approve_orders"] },
  receive: { screen: "Recepción", permissions: ["purchasing.receive"] },
  inventory: { screen: "Inventario", permissions: ["inventory.view"] },
  invoices: { screen: "Facturas", permissions: ["purchasing.view_invoices"] },
  invoicesManage: { screen: "Cargar facturas", permissions: ["purchasing.manage_invoices"] },
  invoicesApprove: { screen: "Aprobar facturas", permissions: ["purchasing.approve_invoices"] },
  payments: { screen: "Pagos", permissions: ["purchasing.view_payments"] },
  pay: { screen: "Registrar pagos", permissions: ["purchasing.pay"] },
  purchasingBoard: { screen: "Tablero de compras", permissions: ["purchasing.view_dashboard"] },
  menu: { screen: "Precios y Carta", permissions: ["menu.view"] },
  menuManage: { screen: "Platos de la carta", permissions: ["menu.manage_items"] },
  menuPropose: { screen: "Proponer precios de la carta", permissions: ["menu.propose_prices"] },
  menuPolicies: { screen: "Políticas de la carta", permissions: ["menu.manage_policies"] },
  menuMargins: { screen: "Márgenes", permissions: ["menu.view_margins"] },
  sales: { screen: "Ventas", permissions: ["sales.view"] },
  kitchen: { screen: "Cocina", permissions: ["production.view", "production.manage_settings"] },
};

export function menuAccess(key: string | undefined): MenuAccess | null {
  if (!key || !Object.hasOwn(MENU_ACCESS, key)) return null;
  return MENU_ACCESS[key as keyof Menus];
}
