import { z } from "zod";

import { cacheLife, cacheTag } from "next/cache";
import { createClient, createPrivateCacheClient } from "@/lib/supabase/server";
import { foodCategoryLabel } from "@/lib/kitchen";
import { noticeLink } from "@/lib/notices";
import { describeCooking, formatCleaning } from "@/lib/yields";

// Lecturas para las pantallas. Todo pasa por la base con la sesión de la persona: lo que
// devuelve ya está filtrado por sus permisos (RLS y funciones de la Fase 1).
// Si una lectura falla, se corta con un error (lo muestra app/error.tsx): nunca se muestra
// "no hay datos" cuando en realidad no se pudo consultar.

function failed(what: string): never {
  throw new Error(`No pudimos cargar ${what}.`);
}

export const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export function uuidOrUndefined(value: string | undefined): string | undefined {
  return value && UUID.test(value) ? value : undefined;
}

export function first(value: string | string[] | undefined): string | undefined {
  return Array.isArray(value) ? value[0] : value;
}

// Lo que hay en un mapa con esa clave de la dirección (?aviso=…). Solo claves propias: «constructor» no es un aviso.
export function own<T>(map: Record<string, T>, key: string | undefined): T | undefined {
  return key !== undefined && Object.hasOwn(map, key) ? map[key] : undefined;
}

const accountStatus = z.enum(["active", "suspended", "deactivated"]);
export type AccountStatus = z.infer<typeof accountStatus>;

const roleChip = z.object({
  assignment_id: z.string(),
  role_code: z.string(),
  role_name: z.string(),
  scope_type: z.enum(["group", "brand", "restaurant"]),
  scope_name: z.string().nullable(),
  // Hasta cuándo vale (ADR-0084): null es para siempre.
  valid_until: z.string().nullable().optional(),
});
export type RoleChip = z.infer<typeof roleChip>;

const userRow = z.object({
  id: z.string(),
  first_name: z.string().nullable(),
  last_name: z.string().nullable(),
  email: z.string(),
  status: accountStatus,
  locked: z.boolean(),
  roles: z.array(roleChip),
  sort_key: z.string(),
  job_title: z.string().nullable(),
  area_name: z.string().nullable(),
  last_seen_at: z.string().nullable(),
});
export type UserRow = z.infer<typeof userRow>;

export type UsersFilter = {
  search?: string;
  brandId?: string;
  restaurantId?: string;
  status?: string;
  roleCode?: string;
  areaId?: string;
  afterKey?: string;
  afterId?: string;
};

export async function getUsers(filter: UsersFilter, limit = 25): Promise<UserRow[]> {
  const supabase = await createClient();
  const { data, error } = await supabase.schema("core").rpc("users_dashboard", {
    p_search: filter.search || undefined,
    p_brand_id: filter.brandId || undefined,
    p_restaurant_id: filter.restaurantId || undefined,
    p_status: filter.status || undefined,
    p_role_code: filter.roleCode || undefined,
    p_area_id: filter.areaId || undefined,
    p_after_key: filter.afterKey || undefined,
    p_after_id: filter.afterId || undefined,
    p_limit: limit,
  });
  if (error) failed("las personas");
  const parsed = z.array(userRow).safeParse(data);
  return parsed.success ? parsed.data : failed("las personas");
}

export async function getUser(userId: string): Promise<UserRow | null> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("core")
    .rpc("users_dashboard", { p_user_id: userId, p_limit: 1 });
  if (error) failed("la persona");
  const parsed = z.array(userRow).safeParse(data);
  return parsed.success ? (parsed.data[0] ?? null) : failed("la persona");
}

// Tablero de control de usuarios (sección 9 del documento de Soy).
const historyRow = z.object({
  sequence_number: z.number(),
  occurred_at: z.string(),
  actor_name: z.string(),
  actor_role_code: z.string().nullable(),
  action: z.string(),
  module: z.string().nullable(),
  table_schema: z.string(),
  table_name: z.string(),
  record_id: z.string(),
  changed_fields: z.array(z.string()).nullable(),
  old_values: z.record(z.string(), z.unknown()).nullable(),
  new_values: z.record(z.string(), z.unknown()).nullable(),
  reason: z.string().nullable(),
  source: z.string().nullable(),
  place_name: z.string().nullable(),
});
export type HistoryRow = z.infer<typeof historyRow>;

const controlPanel = z.object({
  as_of: z.string(),
  from: z.string(),
  to: z.string(),
  can_view_security: z.boolean(),
  active: z.number(),
  suspended: z.number(),
  deactivated: z.number(),
  locked: z.number(),
  pending_approvals: z.number(),
  // El mismo estado hace 7 días, según la auditoría (regla de tableros 2).
  prev_as_of: z.string(),
  active_prev: z.number(),
  suspended_prev: z.number(),
  deactivated_prev: z.number(),
  pending_prev: z.number(),
  rejected_7d: z.number().nullable(),
  rejected_prev_7d: z.number().nullable(),
  logins_by_day: z
    .array(z.object({ day: z.string(), succeeded: z.number(), failed: z.number() }))
    .nullable(),
  by_role: z.array(z.object({ role_code: z.string(), role_name: z.string(), people: z.number() })),
  by_restaurant: z.array(
    z.object({
      restaurant_id: z.string(),
      restaurant_name: z.string(),
      brand_name: z.string(),
      people: z.number(),
    }),
  ),
  group_wide_people: z.number(),
  critical_changes: z.array(historyRow),
});
export type ControlPanel = z.infer<typeof controlPanel>;

export type PanelFilter = {
  from?: string;
  to?: string;
  brandId?: string;
  restaurantId?: string;
  module?: string;
};

export async function getControlPanel(filter: PanelFilter): Promise<ControlPanel> {
  const supabase = await createClient();
  const { data, error } = await supabase.schema("core").rpc("users_control_panel", {
    p_from: filter.from || undefined,
    p_to: filter.to || undefined,
    p_brand_id: filter.brandId || undefined,
    p_restaurant_id: filter.restaurantId || undefined,
    p_module: filter.module || undefined,
  });
  if (error) failed("el tablero");
  const parsed = controlPanel.safeParse(data);
  return parsed.success ? parsed.data : failed("el tablero");
}

// Ficha de una persona.
const userDetail = z.object({
  id: z.string(),
  username: z.string().nullable(),
  job_title: z.string().nullable(),
  area_id: z.string().nullable(),
  area_name: z.string().nullable(),
  // El primer y el último acceso, quién la invitó y los motivos: solo para quien la administra.
  can_view_admin_details: z.boolean(),
  // Si dar de baja, reactivar o suspender a esta persona va con aprobación de Dirección (ADR-0017):
  // lo decide la base para esta sesión; vacío = el camino de siempre.
  governance: z.object({
    deactivate: z.string().nullable(),
    reactivate: z.string().nullable(),
    suspend: z.string().nullable(),
  }),
  activated_at: z.string().nullable(),
  last_seen_at: z.string().nullable(),
  invited_by_name: z.string().nullable(),
  status: accountStatus,
  suspended_at: z.string().nullable(),
  suspension_reason: z.string().nullable(),
  suspended_by_name: z.string().nullable(),
  deactivated_at: z.string().nullable(),
  deactivation_reason: z.string().nullable(),
  deactivated_by_name: z.string().nullable(),
  workplaces: z.array(
    z.object({
      group_name: z.string(),
      brand_name: z.string().nullable(),
      restaurant_name: z.string().nullable(),
      starts_at: z.string(),
      ends_at: z.string().nullable(),
    }),
  ),
  can_view_activity: z.boolean(),
  recent_activity: z.array(
    z.object({
      occurred_at: z.string(),
      action: z.string(),
      table_name: z.string(),
      reason: z.string().nullable(),
      place_name: z.string().nullable(),
    }),
  ),
  can_view_security: z.boolean(),
  rejected_attempts: z
    .array(
      z.object({
        occurred_at: z.string(),
        event_type: z.string(),
        operation: z.string().nullable(),
        reason: z.string().nullable(),
      }),
    )
    .nullable(),
});
export type UserDetail = z.infer<typeof userDetail>;

// Lo que la sesión puede hacer en la ficha de una persona, el sello para guardar y los indicadores (ADR-0062). Nulo en
// un indicador = esta sesión no lo ve.
const userSheetState = z.object({
  stamp: z.string(),
  is_me: z.boolean(),
  can_edit_profile: z.boolean(),
  // Puesto y área: no dan permisos, piden menos que el nombre.
  can_edit_job: z.boolean(),
  areas: z.array(z.object({ id: z.string(), label: z.string() })),
  can_assign: z.boolean(),
  revocable: z.array(z.string()),
  can_close_sessions: z.boolean(),
  can_unlock: z.boolean(),
  can_suspend: z.boolean(),
  can_deactivate: z.boolean(),
  can_reactivate: z.boolean(),
  mfa: z.boolean().nullable(),
  sessions: z.number().nullable(),
  changes_30d: z.number().nullable(),
  rejected_7d: z.number().nullable(),
});
export type UserSheetState = z.infer<typeof userSheetState>;

export async function getUserSheetState(userId: string): Promise<UserSheetState | null> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("core")
    .rpc("user_sheet_state", { p_user_id: userId });
  if (error) failed("la ficha");
  if (data === null) return null;
  const parsed = userSheetState.safeParse(data);
  return parsed.success ? parsed.data : failed("la ficha");
}

export async function getUserDetail(userId: string): Promise<UserDetail | null> {
  const supabase = await createClient();
  const { data, error } = await supabase.schema("core").rpc("user_detail", { p_user_id: userId });
  if (error) failed("la ficha");
  if (data === null) return null;
  const parsed = userDetail.safeParse(data);
  return parsed.success ? parsed.data : failed("la ficha");
}

// Bandeja de aprobaciones, con el antes y el después.
const jsonObject = z.record(z.string(), z.unknown());
const inboxRow = z.object({
  id: z.string(),
  workflow_code: z.string(),
  workflow_name: z.string(),
  status: z.enum(["pending", "approved", "rejected", "cancelled"]),
  requested_at: z.string(),
  requested_by_name: z.string().nullable(),
  summary: z.string().nullable(),
  reason: z.string(),
  place_name: z.string().nullable(),
  can_decide: z.boolean(),
  resolved_at: z.string().nullable(),
  resolved_by_name: z.string().nullable(),
  resolution_comment: z.string().nullable(),
  entity_table: z.string().nullable(),
  previous_values: jsonObject.nullable(),
  proposed_changes: jsonObject.nullable(),
});
export type InboxRow = z.infer<typeof inboxRow>;

export async function getInbox(pending: boolean, limit = 50): Promise<InboxRow[]> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("workflow")
    .rpc("inbox", { p_pending: pending, p_limit: limit });
  if (error) failed("las solicitudes");
  const parsed = z.array(inboxRow).safeParse(data);
  return parsed.success ? parsed.data : failed("las solicitudes");
}

// Avisos sin leer de la sesión (la RLS deja ver solo los propios). Si la lectura falla, null: la campana
// muestra «—» con el motivo, nunca un 0 que parezca «sin avisos» (Métricas confiables, design.md).
export async function getUnreadCount(): Promise<number | null> {
  const supabase = await createClient();
  const { count, error } = await supabase
    .schema("core")
    .from("notifications")
    .select("id", { count: "exact", head: true })
    .is("read_at", null)
    .is("deleted_at", null);
  if (error) return null;
  return count ?? 0;
}

// Avisos sin leer de cambios de recetas (una preparación que cambió y que usan platos de la persona,
// ADR-0026) y de compras (Fase 3: cuentas de proveedor, artículos sin mapear, listas vencidas y novedades de una OC).
// Los de solicitudes ya se ven en la bandeja.
export type NoticeRow = {
  id: string;
  kind: NoticeKind;
  title: string;
  body: string | null;
  link: string | null;
  createdAt: string;
};

const NOTICE_KINDS = [
  "recipe_changed",
  "recipe_cost_changed",
  "yield_deviation",
  "supplier_account_changed",
  "unmapped_article",
  "price_list_expired",
  "order_news",
  "account_changed",
  "ingredient_created",
  "kitchen_alert",
] as const;
export type NoticeKind = (typeof NOTICE_KINDS)[number];

// Los de la propia cuenta (otra persona le cambió el nombre o le cerró las sesiones; ADR-0062): los ve cualquiera en
// Mi cuenta, también quien no tiene la bandeja de aprobaciones.
export async function getAccountNotices(): Promise<NoticeRow[]> {
  return getRecipeNotices(20, ["account_changed"]);
}

export async function getRecipeNotices(
  limit = 20,
  kinds: readonly NoticeKind[] = NOTICE_KINDS,
): Promise<NoticeRow[]> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("core")
    .from("notifications")
    .select("id, kind, title, body, link, created_at")
    .in("kind", [...kinds])
    .is("read_at", null)
    .is("deleted_at", null)
    .order("created_at", { ascending: false })
    .limit(limit);
  if (error) failed("los avisos");
  return data.map((n) => ({
    id: n.id,
    kind: NOTICE_KINDS.find((k) => k === n.kind) ?? "recipe_changed",
    title: n.title,
    body: n.body,
    link: noticeLink(n.kind, n.link),
    createdAt: n.created_at,
  }));
}

// Historial con filtros (sección 9).
export type HistoryFilter = {
  before?: number;
  recordId?: string;
  from?: string;
  to?: string;
  actorId?: string;
  brandId?: string;
  restaurantId?: string;
  module?: string;
};

export const HISTORY_PAGE = 50;

// limit: cuántos cambios traer (el Historial pide uno de más para saber si hay más antiguos).
export async function getHistory(
  filter: HistoryFilter,
  limit: number = HISTORY_PAGE,
): Promise<HistoryRow[]> {
  const supabase = await createClient();
  const { data, error } = await supabase.schema("core").rpc("audit_history", {
    p_limit: limit,
    p_before: filter.before,
    p_record_id: filter.recordId,
    p_from: filter.from,
    p_to: filter.to,
    p_actor_id: filter.actorId,
    p_brand_id: filter.brandId,
    p_restaurant_id: filter.restaurantId,
    p_module: filter.module,
  });
  if (error) failed("el historial");
  const parsed = z.array(historyRow).safeParse(data);
  return parsed.success ? parsed.data : failed("el historial");
}

// Matriz de roles y permisos.
const matrix = z.object({
  can_manage: z.boolean(),
  roles: z.array(
    z.object({
      id: z.string(),
      code: z.string(),
      name: z.string(),
      level: z.number().nullable(),
      requires_mfa: z.boolean(),
      is_mine: z.boolean(),
    }),
  ),
  modules: z.array(z.object({ code: z.string(), name: z.string(), sort_order: z.number() })),
  permissions: z.array(
    z.object({
      code: z.string(),
      module: z.string(),
      action: z.string(),
      name: z.string(),
      description: z.string(),
      is_sensitive: z.boolean(),
      sort_order: z.number(),
    }),
  ),
  grants: z.array(z.object({ role_code: z.string(), permission_code: z.string() })),
  pending: z.array(
    z.object({
      request_id: z.string(),
      role_code: z.string(),
      permission_code: z.string(),
      grant: z.boolean(),
      requested_by_name: z.string().nullable(),
      requested_at: z.string(),
      reason: z.string(),
    }),
  ),
});
export type PermissionMatrix = z.infer<typeof matrix>;

export async function getPermissionMatrix(groupId: string): Promise<PermissionMatrix | null> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("core")
    .rpc("permission_matrix", { p_group_id: groupId });
  if (error) failed("la matriz de permisos");
  if (data === null) return null;
  const parsed = matrix.safeParse(data);
  return parsed.success ? parsed.data : failed("la matriz de permisos");
}

// Mi cuenta.
const myAccount = z.object({
  first_name: z.string().nullable(),
  last_name: z.string().nullable(),
  email: z.string(),
  username: z.string().nullable(),
  job_title: z.string().nullable(),
  activated_at: z.string().nullable(),
  last_seen_at: z.string().nullable(),
  mfa_factors: z.array(
    z.object({
      id: z.string(),
      friendly_name: z.string().nullable(),
      factor_type: z.string(),
      status: z.string(),
      created_at: z.string(),
    }),
  ),
  sessions: z.array(
    z.object({
      id: z.string(),
      created_at: z.string(),
      last_used_at: z.string().nullable(),
      user_agent: z.string().nullable(),
      aal: z.string().nullable(),
      is_current: z.boolean(),
    }),
  ),
});
export type MyAccount = z.infer<typeof myAccount>;

export async function getMyAccount(): Promise<MyAccount | null> {
  const supabase = await createClient();
  const { data, error } = await supabase.schema("core").rpc("my_account");
  if (error) failed("tu cuenta");
  if (data === null) return null;
  const parsed = myAccount.safeParse(data);
  return parsed.success ? parsed.data : failed("tu cuenta");
}

// Si la persona usa PIN de cocina y si ya eligió uno (ADR-0101).
const kitchenPin = z.object({ allowed: z.boolean(), has_pin: z.boolean() });

export async function getMyKitchenPin(): Promise<{ allowed: boolean; hasPin: boolean }> {
  const supabase = await createClient();
  const { data, error } = await supabase.schema("production").rpc("my_pin");
  if (error) failed("tu PIN de cocina");
  const parsed = kitchenPin.safeParse(data);
  if (!parsed.success) return failed("tu PIN de cocina");
  return { allowed: parsed.data.allowed, hasPin: parsed.data.has_pin };
}

// Mis marcas y locales, y el local elegido en el selector.
const scopeRow = z.object({
  brand_id: z.string(),
  brand_name: z.string(),
  brand_code: z.string(),
  restaurant_id: z.string(),
  restaurant_name: z.string(),
  restaurant_code: z.string().nullable(),
});
export type ScopeRow = z.infer<typeof scopeRow>;

// Guardado por persona, 60 s (ADR-0090); lo renueva updateTag("places").
export async function getMyScopes(): Promise<ScopeRow[]> {
  "use cache: private";
  cacheTag("places");
  cacheLife({ stale: 60 });
  const supabase = await createPrivateCacheClient();
  const { data, error } = await supabase.schema("core").rpc("my_scopes");
  if (error) return [];
  const parsed = z.array(scopeRow).safeParse(data);
  return parsed.success ? parsed.data : [];
}

// Guardado por persona, 60 s (ADR-0090); lo renueva updateTag("active-place") al cambiar el local.
export async function getActiveRestaurantId(userId: string | undefined): Promise<string | null> {
  "use cache: private";
  cacheTag("active-place");
  cacheLife({ stale: 60 });
  if (!userId) return null;
  const supabase = await createPrivateCacheClient();
  // Por función: la columna ya no se lee por la API, y cada uno ve solo el suyo (ADR-0015).
  const { data } = await supabase.schema("core").rpc("my_active_restaurant");
  return typeof data === "string" ? data : null;
}

// Catálogo de roles y lugares visibles (para formularios y filtros).
export async function getRoles(): Promise<
  { code: string; name: string; level: number | null; requires_mfa: boolean }[]
> {
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("core")
    .from("roles")
    .select("code, name, level, requires_mfa")
    .is("deleted_at", null)
    .order("level");
  if (error) failed("los roles");
  return data ?? [];
}

export type Place = { value: string; label: string };

// Lugares en los que se puede asignar un rol, codificados como "scope:grupo:marca:local".
// Guardado por persona, 60 s (ADR-0090); lo renueva updateTag("places").
export async function getPlaces(): Promise<Place[]> {
  "use cache: private";
  cacheTag("places");
  cacheLife({ stale: 60 });
  const supabase = await createPrivateCacheClient();
  const [groups, brands, restaurants] = await Promise.all([
    supabase.schema("org").from("groups").select("id, name").is("deleted_at", null).order("name"),
    supabase
      .schema("org")
      .from("brands")
      .select("id, name, group_id")
      .is("deleted_at", null)
      .order("name"),
    supabase
      .schema("org")
      .from("restaurants")
      .select("id, name, group_id, brand_id")
      .is("deleted_at", null)
      // Un local cerrado solo se ve en el Panel (ADR-0099).
      .eq("status", "active")
      .order("name"),
  ]);
  if (groups.error || brands.error || restaurants.error) failed("los lugares");
  const places: Place[] = [];
  for (const g of groups.data ?? [])
    places.push({ value: `group:${g.id}::`, label: `Todo el grupo · ${g.name}` });
  for (const b of brands.data ?? [])
    places.push({ value: `brand:${b.group_id}:${b.id}:`, label: `Marca · ${b.name}` });
  for (const r of restaurants.data ?? []) {
    places.push({
      value: `restaurant:${r.group_id}:${r.brand_id}:${r.id}`,
      label: `Local · ${r.name}`,
    });
  }
  return places;
}

export async function getBrandsAndRestaurants(): Promise<{
  groups: { id: string; name: string }[];
  brands: { id: string; name: string }[];
  restaurants: { id: string; name: string; brand_id: string }[];
}> {
  const supabase = await createClient();
  const [groups, brands, restaurants] = await Promise.all([
    supabase.schema("org").from("groups").select("id, name").is("deleted_at", null).order("name"),
    supabase.schema("org").from("brands").select("id, name").is("deleted_at", null).order("name"),
    supabase
      .schema("org")
      .from("restaurants")
      .select("id, name, brand_id")
      .is("deleted_at", null)
      // Un local cerrado solo se ve en el Panel (ADR-0099).
      .eq("status", "active")
      .order("name"),
  ]);
  if (groups.error || brands.error || restaurants.error) failed("las marcas y los locales");
  return {
    groups: groups.data ?? [],
    brands: brands.data ?? [],
    restaurants: restaurants.data ?? [],
  };
}

export async function getAreas(): Promise<{ id: string; label: string }[]> {
  const supabase = await createClient();
  const [areas, restaurants] = await Promise.all([
    supabase
      .schema("org")
      .from("areas")
      .select("id, name, restaurant_id")
      .is("deleted_at", null)
      // Las áreas quitadas desde la ficha del local quedan inactivas: no se ofrecen (ADR-0061).
      .eq("is_active", true)
      .order("name"),
    supabase
      .schema("org")
      .from("restaurants")
      .select("id, name")
      .is("deleted_at", null)
      .eq("status", "active"),
  ]);
  if (areas.error || restaurants.error) failed("las áreas");
  const names = new Map((restaurants.data ?? []).map((r) => [r.id, r.name]));
  // Las áreas de un local cerrado no se ofrecen.
  return (areas.data ?? [])
    .filter((a) => names.has(a.restaurant_id))
    .map((a) => ({
      id: a.id,
      label: `${a.name} · ${names.get(a.restaurant_id) ?? ""}`,
    }));
}

const placeSchema = z
  .string()
  .regex(/^(group|brand|restaurant):[0-9a-f-]{36}:([0-9a-f-]{36})?:([0-9a-f-]{36})?$/)
  .transform((value) => {
    const [scope, group, brand, restaurant] = value.split(":") as [string, string, string, string];
    return {
      scope: scope as "group" | "brand" | "restaurant",
      groupId: group,
      brandId: brand || null,
      restaurantId: restaurant || null,
    };
  });

export function parsePlace(value: FormDataEntryValue | null) {
  return placeSchema.safeParse(value);
}

export const ACTION_LABELS: Record<string, string> = {
  insert: "Alta",
  update: "Cambio",
  soft_delete: "Borrado",
  restore: "Restauración",
  delete: "Borrado físico",
  approve: "Aprobación",
  reject: "Rechazo",
  publish: "Publicación",
};

export const TABLE_LABELS: Record<string, string> = {
  "org.groups": "Grupo",
  "org.brands": "Marca",
  "org.restaurants": "Local",
  "org.areas": "Área",
  "core.user_profiles": "Persona",
  "core.user_memberships": "Lugar de trabajo",
  "core.user_role_assignments": "Rol de una persona",
  "core.roles": "Rol",
  "core.permissions": "Permiso",
  "core.role_permissions": "Permiso de un rol",
  "core.notifications": "Aviso",
  "core.test_documents": "Documento de ensayo",
  "workflow.approval_requests": "Solicitud de aprobación",
  "workflow.approval_decisions": "Decisión de aprobación",
  "workflow.approval_comments": "Comentario de aprobación",
  "workflow.approval_workflows": "Tipo de aprobación",
  "production.restaurant_stations": "Partida de un local",
  "production.restaurant_shifts": "Turno de cocina",
  "production.safety_settings": "Temperatura de control",
  "production.devices": "Tablet de cocina",
  "production.user_pins": "PIN de cocina",
  "production.batches": "Lote de cocina",
  "production.cooling_logs": "Lectura de enfriado",
  "production.labels": "Etiqueta de lote",
  "production.push_subscriptions": "Avisos al celular",
  "production.push_queue": "Aviso al celular por mandar",
  "production.checklist_templates": "Plantilla de checklist",
  "production.checklist_template_items": "Punto de checklist",
  "production.restaurant_checklist_items": "Punto de checklist de un local",
  "production.checklist_runs": "Checklist de cocina",
  "production.checklist_answers": "Respuesta de checklist",
  "production.temperature_readings": "Lectura de temperatura",
  "production.alerts": "Alerta de cocina",
  "production.alert_events": "Historia de alerta de cocina",
  "catalog.units": "Unidad de medida",
  "catalog.unit_conversions": "Conversión de unidades",
  "catalog.ingredient_categories": "Categoría de materias primas",
  "catalog.ingredient_media": "Foto de una materia prima",
  "catalog.ingredients": "Materia prima",
  "catalog.ingredient_aliases": "Otro nombre de una materia prima",
  "catalog.ingredient_unit_conversions": "Conversión de una materia prima",
  "catalog.suppliers": "Proveedor",
  "catalog.purchase_products": "Producto de compra",
  "catalog.allergens": "Alérgeno",
  "catalog.ingredient_allergens": "Alérgeno de una materia prima",
  "catalog.yield_processes": "Proceso de rendimiento",
  "catalog.kitchen_sectors": "Sector de la cocina",
  "catalog.kitchen_stations": "Partida de la cocina",
  "catalog.kitchen_equipment": "Equipo de la cocina",
  "catalog.practical_measures": "Medida práctica",
  "catalog.ingredient_yield_profiles": "Rendimiento estándar",
  "catalog.ingredient_yield_tests": "Ensayo de rendimiento",
  "purchasing.supplier_terms": "Operativa de un proveedor",
  "purchasing.supplier_payment_terms": "Condición de pago de un proveedor",
  "purchasing.supplier_payment_accounts": "Cuenta de pago de un proveedor",
  "purchasing.payment_orders": "Orden de pago",
  "purchasing.supplier_categories": "Rubro de un proveedor",
  "purchasing.supplier_customer_numbers": "Número de cliente en un proveedor",
  // Todas las tablas con auditoría tienen nombre (lo vigila tests/unit/table-labels.test.ts).
  "ai.integration_permissions": "Permiso de una integración",
  "catalog.code_series": "Numeración de códigos",
  "core.permission_modules": "Módulo de permisos",
  "core.service_accounts": "Cuenta técnica",
  "costing.cost_scenario_overrides": "Cambio de un escenario de costos",
  "costing.cost_scenarios": "Escenario de costos",
  "costing.price_records": "Precio",
  "costing.price_settings": "Configuración de precios",
  "imports.import_errors": "Error de una importación",
  "imports.import_jobs": "Importación",
  "imports.import_prices": "Precio importado",
  "imports.import_staging_rows": "Fila importada",
  "inventory.stock_movements": "Movimiento de stock",
  "menu.alert_deliveries": "Envío de una alarma de la carta",
  "menu.alert_events": "Historia de una alarma de la carta",
  "menu.alerts": "Alarma de la carta",
  "menu.channel_terms": "Condiciones de un canal en un local",
  "menu.engineering_settings": "Metodología de la matriz",
  "menu.invoice_drift_notices": "Aviso de una factura que subió costos de la carta",
  "menu.menu_item_components": "Parte de un combo",
  "menu.menu_item_tags": "Etiqueta de un plato de carta",
  "menu.menu_items": "Plato de carta",
  "menu.menu_version_items": "Plato de una versión de carta",
  "menu.menu_versions": "Versión de una carta",
  "menu.menus": "Carta",
  "menu.monthly_report_deliveries": "Informe mensual de la matriz enviado",
  "menu.pricing_policies": "Política de precios",
  "menu.sale_price_costs": "Costo al fijar un precio de carta",
  "menu.sale_prices": "Precio de carta",
  "menu.sales_channels": "Canal de venta",
  "menu.service_periods": "Horario de carta",
  "menu.weekly_report_deliveries": "Informe semanal de la carta enviado",
  "sales.pos_channel_map": "Equivalencia de canal del POS",
  "sales.pos_mappings": "Mapeo de un producto de TapTapChef a un plato",
  "sales.pos_stores": "ID de tienda del POS",
  "sales.sync_settings": "Sincronización de ventas",
  "org.legal_entities": "Razón social",
  "org.legal_entity_accounts": "Caja o cuenta de una razón social",
  "org.mail_accounts": "Correo de salida",
  "org.legal_entity_activities": "Actividad de una razón social",
  "org.legal_entity_documents": "Constancia de una razón social",
  "org.restaurant_legal_entities": "Razón social de un local",
  "org.restaurant_month_targets": "Datos del mes de un local",
  "purchasing.article_aliases": "Artículo de un proveedor",
  "purchasing.attachments": "Archivo de compras",
  "purchasing.credit_debit_notes": "Nota de crédito o débito",
  "purchasing.invoice_checks": "Control de una factura",
  "purchasing.invoice_lines": "Línea de una factura",
  "purchasing.invoice_orders": "Orden de una factura",
  "purchasing.invoice_taxes": "Impuesto de una factura",
  "purchasing.invoices": "Factura",
  "purchasing.outbound_messages": "Mensaje a un proveedor",
  "purchasing.payment_allocations": "Aplicación de un pago",
  "purchasing.payments": "Pago",
  "purchasing.price_list_items": "Artículo de una lista de precios",
  "purchasing.price_lists": "Lista de precios",
  "purchasing.purchase_order_events": "Novedad de una orden de compra",
  "purchasing.purchase_order_lines": "Línea de una orden de compra",
  "purchasing.purchase_orders": "Orden de compra",
  "purchasing.receipt_lines": "Línea de una recepción",
  "purchasing.receipts": "Recepción",
  "purchasing.unmapped_articles": "Artículo sin mapear",
  "recipes.component_base_quantities": "Cantidad de una receta",
  "recipes.recipe_assignments": "Receta de un local",
  "recipes.recipe_categories": "Categoría de recetas",
  "recipes.recipe_components": "Ingrediente de una receta",
  "recipes.recipe_media": "Foto de una receta",
  "recipes.recipe_step_dependencies": "Orden de los pasos de una receta",
  "recipes.recipe_steps": "Paso de una receta",
  "recipes.recipe_versions": "Versión de una receta",
  "recipes.recipes": "Receta",
};

// Módulos del historial (audit.module_for), con su nombre en español.
export const MODULE_LABELS: Record<string, string> = {
  org: "Estructura",
  production: "Cocina",
  users: "Personas",
  roles: "Roles y permisos",
  approvals: "Aprobaciones",
  notifications: "Avisos",
  test_documents: "Documentos de ensayo",
  catalog: "Materias primas",
  purchasing: "Compras",
};

// Campos que se muestran en el historial y en el "antes y después", con su nombre en español.
// Los que no están acá (ids, datos técnicos) no se muestran: el historial completo queda en la base.
export const FIELD_LABELS: Record<string, string> = {
  name: "Nombre",
  recipe: "Receta",
  lines: "Componentes",
  steps: "Pasos",
  line_changes: "Cambios en los componentes",
  shelf_life_hours: "Vida útil (horas)",
  food_safety_category: "Tipo de alimento",
  status: "Estado",
  first_name: "Nombre",
  last_name: "Apellido",
  email: "Correo",
  code: "Código",
  address: "Dirección",
  locality: "Barrio o localidad",
  legal_name: "Razón social",
  tax_id: "CUIT",
  phone: "Teléfono",
  opened_on: "Fecha de apertura",
  time_zone: "Zona horaria",
  scope_type: "Alcance",
  valid_from: "Desde",
  valid_until: "Hasta",
  starts_at: "Desde",
  ends_at: "Hasta",
  deactivated_at: "Desactivada el",
  deactivation_reason: "Motivo de la baja",
  suspended_at: "Suspendida el",
  suspension_reason: "Motivo de la suspensión",
  job_title: "Puesto",
  username: "Usuario",
  locked_until: "Bloqueada hasta",
  decision: "Decisión",
  comment: "Comentario",
  reason: "Motivo",
  resolved_at: "Resuelta el",
  resolution_comment: "Comentario de la resolución",
  deleted_at: "Borrado el",
  description: "Descripción",
  title: "Título",
  content: "Contenido",
  version_number: "Versión",
  cost: "Costo",
  role_code: "Rol",
  roles: "Roles",
  permission_code: "Permiso",
  grant: "Lo tiene",
  new_name: "Nombre nuevo",
  deleted: "Quitado",
  // Catálogo y rendimientos (Fase 2).
  alias: "Otro nombre",
  brand_name: "Marca comercial",
  units_per_package: "Unidades por envase",
  content_per_unit: "Contenido por unidad",
  is_active: "Activo",
  is_internal: "Proveedor interno",
  notes: "Observaciones",
  kind: "Tipo",
  factor: "Valor",
  source: "Fuente",
  measured_on: "Medido el",
  measured_by: "Medido por",
  ingredient: "Materia prima",
  process: "Proceso",
  cut: "Corte",
  cleaning_yield: "Rendimiento de limpieza",
  cooking_factor: "Factor de cocción",
  declared_no_loss: "Declarado sin merma",
  requires_thawing: "Se compra congelada",
  method: "Método",
  tested_on: "Fecha del ensayo",
  samples: "Muestras",
  gross_weight: "Peso bruto (g)",
  clean_weight: "Peso limpio (g)",
  before_cooking_weight: "Antes de cocinar (g)",
  after_cooking_weight: "Después de cocinar (g)",
  responsible: "Responsable",
  // Proveedores (ADR-0050).
  trade_name: "Nombre de fantasía",
  vat_condition: "Condición frente al IVA",
  city: "Localidad",
  whatsapp: "WhatsApp",
  sales_contact: "Contacto de ventas",
  admin_contact: "Contacto de pagos",
  order_days: "Días de pedido",
  delivery_days: "Días de entrega",
  receiving_from: "Recibe desde",
  receiving_to: "Recibe hasta",
  po_channel: "Canal de la orden de compra",
  po_channel_target: "Dato del canal",
  billing_modes: "Cómo factura",
  price_list_frequency: "Frecuencia de la lista de precios",
  requires_po_approval: "Requiere aprobación de la OC",
  payment_terms: "Condición de pago",
  payment_days: "Días de pago",
  minimum_order_amount: "Pedido mínimo",
  cbu: "CBU",
  bank: "Banco",
  holder_name: "Titular",
  holder_tax_id: "CUIT del titular",
  electronic_code: "Código de pago electrónico",
  category_id: "Rubro",
  customer_number: "Número de cliente",
};

const VALUE_LABELS: Record<string, string> = {
  active: "Activa",
  inactive: "Cerrada",
  suspended: "Suspendida",
  deactivated: "Desactivada",
  pending: "Pendiente",
  approved: "Aprobada",
  rejected: "Rechazada",
  cancelled: "Retirada",
  group: "Todo el grupo",
  brand: "Marca",
  restaurant: "Local",
  draft: "Borrador",
  in_review: "En revisión",
  published: "Publicada",
  archived: "Archivada",
  superseded: "Reemplazado",
  density: "Densidad (g por ml)",
  unit_weight: "Peso por unidad (g)",
  contains: "Contiene",
  may_contain: "Puede contener",
  free_verified: "No contiene (verificado)",
  measured: "Medido en ensayo",
  estimated: "Estimado",
  supplier: "Informado por el proveedor",
  verified: "Verificado por un responsable",
  excel_import: "Importado de Excel",
  calculated: "Calculado por el sistema",
  manual: "Carga manual",
};

// Un valor del historial en lenguaje simple: fechas formateadas, estados traducidos, sin JSON.
// Campos que se leen mejor con su propio formato (rendimientos: "78,5 %", "se expande ×2,5").
const FIELD_FORMATS: Record<string, (value: number) => string> = {
  cleaning_yield: formatCleaning,
  cooking_factor: describeCooking,
};

// Un valor de un campo con nombre: con su formato propio si lo tiene; si no, como formatValue.
export function formatField(
  field: string,
  value: unknown,
  roleNames?: Record<string, string>,
): string {
  const format = FIELD_FORMATS[field];
  const number = typeof value === "string" && value.trim() !== "" ? Number(value) : value;
  if (format && typeof number === "number" && Number.isFinite(number)) return format(number);
  if (field === "food_safety_category" && typeof value === "string")
    return foodCategoryLabel(value);
  if (field === "line_changes" && value && typeof value === "object" && !Array.isArray(value))
    return lineChanges(value as Record<string, unknown>);
  return formatValue(value, roleNames);
}

function lineChanges(value: Record<string, unknown>): string {
  const n = (k: string) => Number(value[k] ?? 0);
  const parts = [
    n("added") ? `${n("added")} ${n("added") === 1 ? "se agrega" : "se agregan"}` : null,
    n("removed") ? `${n("removed")} ${n("removed") === 1 ? "se quita" : "se quitan"}` : null,
    n("changed")
      ? `${n("changed")} ${n("changed") === 1 ? "cambia de cantidad" : "cambian de cantidad"}`
      : null,
  ].filter(Boolean);
  return parts.length ? parts.join(", ") : "Sin cambios en los componentes";
}

export function formatValue(value: unknown, roleNames?: Record<string, string>): string {
  if (value === null || value === undefined || value === "") return "—";
  if (typeof value === "boolean") return value ? "Sí" : "No";
  if (typeof value === "number") return String(value);
  if (typeof value === "string") {
    if (roleNames?.[value]) return roleNames[value];
    if (VALUE_LABELS[value]) return VALUE_LABELS[value];
    if (/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}/.test(value)) return formatDateTime(value);
    return value;
  }
  if (Array.isArray(value) && value.every((v) => typeof v === "string"))
    return value.length === 0 ? "Ninguno" : value.map((v) => formatValue(v, roleNames)).join(", ");
  return "(dato técnico)";
}

export const SCOPE_LABELS = { group: "Grupo", brand: "Marca", restaurant: "Local" } as const;

// "Marca Demo Pastas", "Local Demo Pastas Centro". El grupo va solo con su nombre, que ya dice
// "Grupo" (si no, se leía "Grupo Grupo LF").
export function scopeLabel(type: keyof typeof SCOPE_LABELS, name: string | null) {
  return type === "group" ? (name ?? "") : `${SCOPE_LABELS[type]} ${name ?? ""}`;
}

export const STATUS_LABELS: Record<AccountStatus, string> = {
  active: "Activa",
  suspended: "Suspendida",
  deactivated: "Desactivada",
};

export function personName(row: {
  first_name: string | null;
  last_name: string | null;
  email: string;
}): string {
  return [row.first_name, row.last_name].filter(Boolean).join(" ") || row.email;
}

export function formatDateTime(value: string): string {
  return new Intl.DateTimeFormat("es-AR", {
    dateStyle: "short",
    timeStyle: "short",
    timeZone: "America/Argentina/Buenos_Aires",
  }).format(new Date(value));
}

export function formatDate(value: string): string {
  return new Intl.DateTimeFormat("es-AR", {
    dateStyle: "short",
    timeZone: "America/Argentina/Buenos_Aires",
  }).format(new Date(value.length === 10 ? `${value}T12:00:00-03:00` : value));
}

export function formatMoney(value: number, currency: string): string {
  return new Intl.NumberFormat("es-AR", { style: "currency", currency }).format(value);
}

// Comentarios de los pedidos de aprobación (S6 de Soy, ADR-0085): solo los de los pedidos que la sesión ve (RLS).
export type ApprovalComment = { requestId: string; author: string; body: string; at: string };

export async function getApprovalComments(requestIds: string[]): Promise<ApprovalComment[]> {
  if (requestIds.length === 0) return [];
  const supabase = await createClient();
  const { data, error } = await supabase
    .schema("workflow")
    .from("approval_comments")
    .select("request_id, author_id, body, created_at")
    .in("request_id", requestIds)
    .order("created_at");
  if (error || !data) return [];
  const authors = [...new Set(data.map((c) => c.author_id))];
  const names = new Map<string, string>();
  await Promise.all(
    authors.map(async (id) => {
      const res = await supabase.schema("core").rpc("display_name", { p_user_id: id });
      names.set(id, typeof res.data === "string" ? res.data : "Alguien");
    }),
  );
  return data.map((c) => ({
    requestId: c.request_id,
    author: names.get(c.author_id) ?? "Alguien",
    body: c.body,
    at: c.created_at,
  }));
}
