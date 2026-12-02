-- Fase 4, Prompt 3 (ADR-0076): alarmas de la carta sin ventas, aviso de la factura que deja platos sobre la deriva
-- máxima e informe semanal por mail. Decisiones de Joaco del 2026-12-02:
--   1. Sin ventas no hay $ por mes: cada alarma dice la plata por plato y el $ por mes queda vacío («Sin ventas todavía»).
--   2. Se controla todas las noches y cuando cambia algo (costo, precio, política, condiciones); la campana avisa en el
--      momento las rojas nuevas y sale un mail por persona a las 8:00, con tope de 5 rojas y sin repetir una alarma
--      hasta que su valor cambie más de 2 puntos o pasen 7 días.
--   3. Dirección = Dirección General + el Director de Marca; Chef = Chef Ejecutivo; Gerencia = el Gerente del local.
--   4. PRECIO_INCONSISTENTE usa la diferencia máxima entre canales de la política (sin ese dato, no hay alarma).
-- Las alarmas no cambian datos de nadie: solo avisan. La reevaluación va por una cola propia (menu.alert_queue), así
-- una falla del módulo nunca frena el recálculo de costos ni la aprobación de un precio.

-- ---------------------------------------------------------------------------
-- 1. Permiso
-- ---------------------------------------------------------------------------
do $$
begin
  perform core.set_change_context('Permiso de alarmas de Precios y Carta (Fase 4, ADR-0076)', 'maintenance');
  insert into core.permissions (code, module, action, name, sort_order, description, is_sensitive) values
    ('menu.manage_alerts', 'menu', 'manage_alerts', 'Gestionar alarmas de la carta', 70,
     'Reconocer, asignar, posponer con motivo y cerrar las alarmas de la carta del local.', false);
  insert into core.role_permissions (role_id, permission_id)
  select r.id, p.id
    from (values ('general_management'), ('brand_director'), ('restaurant_manager'), ('executive_chef'),
                 ('controller'),
                 -- Regla G2: el superadmin administra al Gerente, que tiene este permiso.
                 ('superadmin')) as v (role_code)
    join core.roles r on r.code = v.role_code and r.deleted_at is null
    join core.permissions p on p.code = 'menu.manage_alerts' and p.deleted_at is null;
end
$$;

-- ---------------------------------------------------------------------------
-- 2. La diferencia máxima entre canales, en la política
-- ---------------------------------------------------------------------------
alter table menu.pricing_policies
  add column max_channel_spread_rate numeric(9,6) check (max_channel_spread_rate > 0 and max_channel_spread_rate < 5);
comment on column menu.pricing_policies.max_channel_spread_rate is
  'Diferencia máxima del precio de un canal contra el de salón, como fracción (0,15 = 15 %). Más, alarma «Precio inconsistente». Vacío: no se controla.';

drop function menu.resolve_policy(uuid, uuid, uuid);
drop function menu.resolve_policy_scope(uuid, uuid, uuid, uuid, uuid, uuid);
create function menu.resolve_policy_scope(p_group_id uuid, p_brand_id uuid, p_category_id uuid,
                                          p_restaurant_id uuid, p_channel_id uuid, p_menu_item_id uuid)
returns table (target_food_cost_rate numeric, max_food_cost_rate numeric, min_margin_amount numeric,
               max_drift_rate numeric, grace_days integer, min_list_value numeric, max_list_value numeric,
               rounding text, max_channel_spread_rate numeric)
language sql
stable
as $$
  with c as (
    select p_category_id as category_id,
           (select rc.parent_id from recipes.recipe_categories rc where rc.id = p_category_id) as parent_id),
  p as (
    select pp.*,
           (case pp.level when 'item' then 1
                          when 'category' then case when pp.brand_id is not null then 2 else 4 end
                                               + (pp.category_id = c.parent_id and pp.category_id <> c.category_id)::int
                          when 'restaurant' then 6 when 'brand' then 7 else 8 end) * 2
           - (pp.channel_id is not null)::int as rank
      from menu.pricing_policies pp, c
     where pp.group_id = p_group_id and pp.deleted_at is null
       and (pp.channel_id is null or pp.channel_id = p_channel_id)
       and (pp.level = 'group'
            or (pp.level = 'brand' and pp.brand_id = p_brand_id)
            or (pp.level = 'restaurant' and pp.restaurant_id = p_restaurant_id)
            or (pp.level = 'category' and pp.category_id in (c.category_id, c.parent_id)
                and (pp.brand_id is null or pp.brand_id = p_brand_id))
            or (pp.level = 'item' and pp.menu_item_id = p_menu_item_id)))
  select (array_agg(target_food_cost_rate order by rank) filter (where target_food_cost_rate is not null))[1],
         (array_agg(max_food_cost_rate order by rank) filter (where max_food_cost_rate is not null))[1],
         (array_agg(min_margin_amount order by rank) filter (where min_margin_amount is not null))[1],
         (array_agg(max_drift_rate order by rank) filter (where max_drift_rate is not null))[1],
         (array_agg(grace_days order by rank) filter (where grace_days is not null))[1],
         (array_agg(min_list_value order by rank) filter (where min_list_value is not null))[1],
         (array_agg(max_list_value order by rank) filter (where max_list_value is not null))[1],
         (array_agg(rounding order by rank) filter (where rounding is not null))[1],
         (array_agg(max_channel_spread_rate order by rank) filter (where max_channel_spread_rate is not null))[1]
    from p
$$;
comment on function menu.resolve_policy_scope(uuid, uuid, uuid, uuid, uuid, uuid) is
  'Interna: la política que vale en un alcance (grupo, marca, rubro, local, canal y plato, que puede faltar). Cada dato sale del nivel más específico que lo tenga, como resolve_policy.';
revoke execute on function menu.resolve_policy_scope(uuid, uuid, uuid, uuid, uuid, uuid) from public;

create function menu.resolve_policy(p_menu_item_id uuid, p_restaurant_id uuid, p_channel_id uuid)
returns table (target_food_cost_rate numeric, max_food_cost_rate numeric, min_margin_amount numeric,
               max_drift_rate numeric, grace_days integer, min_list_value numeric, max_list_value numeric,
               rounding text, max_channel_spread_rate numeric)
language sql
stable
as $$
  select r.* from menu.menu_items mi
    join recipes.recipes rc on rc.id = mi.recipe_id
   cross join lateral menu.resolve_policy_scope(mi.group_id, mi.brand_id, rc.category_id, p_restaurant_id,
                                                 p_channel_id, mi.id) r
   where mi.id = p_menu_item_id
$$;
comment on function menu.resolve_policy(uuid, uuid, uuid) is
  'Interna: la política que vale para un plato en un local y canal. Cada dato sale del nivel más específico que lo tenga: plato > subrubro de la marca > rubro de la marca > subrubro > rubro > local > marca > grupo, y dentro de cada nivel el del canal antes que el general.';
revoke execute on function menu.resolve_policy(uuid, uuid, uuid) from public;

-- La política de un nivel también guarda la diferencia máxima entre canales.
create or replace function menu.upsert_policy(p_group_id uuid, p_level menu.policy_level, p_category_id uuid, p_fields jsonb)
returns void
language plpgsql
as $$
declare
  v_id uuid;
begin
  select id into v_id from menu.pricing_policies
   where group_id = p_group_id and level = p_level and category_id is not distinct from p_category_id
     and brand_id is null and restaurant_id is null and menu_item_id is null and channel_id is null
     and deleted_at is null
   for update;
  if v_id is null then
    insert into menu.pricing_policies (group_id, level, category_id) values (p_group_id, p_level, p_category_id)
    returning id into v_id;
  end if;
  update menu.pricing_policies
     set target_food_cost_rate = case when p_fields ? 'target_food_cost_rate'
                                      then (p_fields ->> 'target_food_cost_rate')::numeric else target_food_cost_rate end,
         max_food_cost_rate = case when p_fields ? 'max_food_cost_rate'
                                   then (p_fields ->> 'max_food_cost_rate')::numeric else max_food_cost_rate end,
         min_margin_amount = case when p_fields ? 'min_margin_amount'
                                  then (p_fields ->> 'min_margin_amount')::numeric else min_margin_amount end,
         max_drift_rate = case when p_fields ? 'max_drift_rate'
                               then (p_fields ->> 'max_drift_rate')::numeric else max_drift_rate end,
         max_channel_spread_rate = case when p_fields ? 'max_channel_spread_rate'
                                        then (p_fields ->> 'max_channel_spread_rate')::numeric
                                        else max_channel_spread_rate end,
         grace_days = case when p_fields ? 'grace_days' then (p_fields ->> 'grace_days')::integer else grace_days end,
         rounding = case when p_fields ? 'rounding' then nullif(p_fields ->> 'rounding', '') else rounding end
   where id = v_id;
end
$$;

-- Configuración muestra la diferencia máxima entre canales de cada rubro.
create or replace function menu.settings(p_group_id uuid, p_restaurant_id uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_local boolean;
begin
  -- Como la RLS de las políticas: márgenes y costos.
  if p_group_id is null or not (p_group_id in (select core.visible_group_ids('menu.view_margins')))
     or not (p_group_id in (select core.visible_group_ids('recipes.view_costs'))) then
    return null;
  end if;
  v_local := p_restaurant_id is not null
             and exists (select 1 from org.restaurants r where r.id = p_restaurant_id and r.group_id = p_group_id)
             and menu.can_see_margins(p_restaurant_id);
  return jsonb_build_object(
    'group_id', p_group_id,
    'can_edit', core.has_permission_in_group('menu.manage_policies', p_group_id),
    'can_edit_local', p_restaurant_id is not null and core.has_permission('menu.manage_policies', p_restaurant_id),
    'group_policy', (select jsonb_build_object('rounding', pp.rounding, 'grace_days', pp.grace_days,
                                               'max_drift_rate', pp.max_drift_rate)
                       from menu.pricing_policies pp
                      where pp.group_id = p_group_id and pp.level = 'group' and pp.channel_id is null
                        and pp.deleted_at is null),
    'categories', coalesce((select jsonb_agg(jsonb_build_object(
        'id', c.id, 'code', c.code, 'name', c.name,
        'target_food_cost_rate', pp.target_food_cost_rate, 'max_food_cost_rate', pp.max_food_cost_rate,
        'min_margin_amount', pp.min_margin_amount, 'max_drift_rate', pp.max_drift_rate,
        'max_channel_spread_rate', pp.max_channel_spread_rate) order by c.code)
        from recipes.recipe_categories c
        left join menu.pricing_policies pp on pp.category_id = c.id and pp.level = 'category' and pp.brand_id is null
                                          and pp.channel_id is null and pp.deleted_at is null
       where c.group_id = p_group_id and c.kind = 'menu' and c.parent_id is null and c.deleted_at is null
         and c.is_active), '[]'::jsonb),
    'channels', case when v_local then coalesce((select jsonb_agg(jsonb_build_object(
        'id', ch.id, 'code', ch.code, 'name', ch.name, 'is_base', ch.is_base,
        'in_use', coalesce(t.in_use, ch.is_base), 'has_terms', t.id is not null,
        'iibb_rate', t.iibb_rate, 'payment_fee_rate', t.payment_fee_rate, 'channel_fee_rate', t.channel_fee_rate,
        'packaging_amount', t.packaging_amount, 'valid_from', t.valid_from) order by ch.sort_order, ch.name)
        from menu.sales_channels ch
        left join lateral (select * from menu.resolve_terms(p_restaurant_id, ch.id, recipes.today())) t on true
       where ch.group_id = p_group_id and ch.deleted_at is null), '[]'::jsonb) end,
    'brands', coalesce((select jsonb_agg(jsonb_build_object(
        'id', b.id, 'name', b.name,
        'can_edit', core.has_permission_in_brand('menu.manage_items', b.id),
        'items', coalesce((select jsonb_agg(jsonb_build_object(
            'id', i.id, 'name', i.display_name,
            'flagship', exists (select 1 from menu.menu_item_tags t where t.menu_item_id = i.id and t.tag = 'flagship'
                                  and t.valid_to is null and t.deleted_at is null)) order by i.display_name)
            from menu.menu_items i where i.brand_id = b.id and i.deleted_at is null and i.status <> 'retired'),
          '[]'::jsonb)) order by b.name)
        from org.brands b
       where b.group_id = p_group_id and b.deleted_at is null
         and b.id in (select menu.visible_brand_ids('menu.view_margins'))), '[]'::jsonb));
end
$$;

-- ---------------------------------------------------------------------------
-- 3. Tipos
-- ---------------------------------------------------------------------------
create type menu.alert_kind as enum (
  'mapping_missing', 'no_recipe', 'no_price', 'cost_drift', 'food_cost_high', 'margin_below_floor',
  'channel_unprofitable', 'price_inconsistent', 'discount_leak', 'popularity_drop', 'puzzle_low_exposure',
  'quadrant_change', 'cover_margin_low', 'theoretical_vs_actual', 'stale_data', 'pos_name_changed');
comment on type menu.alert_kind is
  'Tipo de alarma de la carta (sección 10 del documento de Soy): mapping_missing (MAPEO_FALTANTE), no_recipe (SIN_RECETA: sin costo confiable), no_price (SIN_PRECIO), cost_drift (DERIVA_COSTO), food_cost_high (FOOD_COST_ALTO), margin_below_floor (CM_BAJO_PISO), channel_unprofitable (CANAL_NO_RENTABLE), price_inconsistent (PRECIO_INCONSISTENTE), discount_leak (FUGA_DESCUENTO), popularity_drop (CAIDA_POPULARIDAD), puzzle_low_exposure (ENIGMA_BAJA_EXPOSICION), quadrant_change (CAMBIO_CUADRANTE), cover_margin_low (CM_CUBIERTO_BAJO), theoretical_vs_actual (TEORICO_VS_REAL), stale_data (DATO_VENCIDO) y pos_name_changed (cambió el nombre en TapTapChef). La etapa 4.1 usa las 7 que no necesitan ventas.';
create type menu.alert_status as enum ('open', 'seen', 'assigned', 'snoozed', 'resolved');
comment on type menu.alert_status is
  'Estado de una alarma: open (abierta), seen (reconocida), assigned (asignada a alguien), snoozed (pospuesta hasta una fecha, con motivo) y resolved (resuelta: sola, porque ya cumple, o a mano, con motivo).';
create type menu.alert_severity as enum ('red', 'yellow', 'info');
comment on type menu.alert_severity is
  'Severidad de una alarma. En pantalla: red «Crítico», yellow «Atención», info «Información».';

-- ---------------------------------------------------------------------------
-- 4. Tablas
-- ---------------------------------------------------------------------------
-- Las alarmas: una sola abierta por plato, local, tipo y canal. El estado cambia; la historia va en alert_events.
-- Los valores llevan «margin» o «amount» en el nombre: core.hide_costs los oculta en la historia a quien no ve costos.
create table menu.alerts (
  id                      uuid primary key default gen_random_uuid(),
  group_id                uuid not null references org.groups (id) on delete restrict,
  brand_id                uuid not null,
  restaurant_id           uuid not null,
  menu_item_id            uuid not null,
  channel_id              uuid,
  kind                    menu.alert_kind not null,
  severity                menu.alert_severity not null,
  status                  menu.alert_status not null default 'open',
  value_unit              text check (value_unit in ('rate', 'amount')),
  observed_margin_value   numeric(18,6),
  threshold_margin_value  numeric(18,6),
  per_unit_amount         numeric(18,4) check (per_unit_amount >= 0),
  monthly_impact_amount   numeric(18,4) check (monthly_impact_amount >= 0),
  priority                numeric(18,4) not null default 0,
  cost_reliability        costing.cost_reliability,
  summary                 text not null check (length(btrim(summary)) between 1 and 300),
  suggested_action        text check (suggested_action is null or length(suggested_action) <= 300),
  suggested_list_value    numeric(18,4) check (suggested_list_value > 0),
  assignee_id             uuid references core.user_profiles (id) on delete restrict,
  snoozed_until           timestamptz,
  status_reason           text check (status_reason is null or length(status_reason) <= 300),
  opened_at               timestamptz not null default now(),
  resolved_at             timestamptz,
  resolution              text check (resolution in ('auto', 'manual')),
  created_at              timestamptz not null default now(),
  created_by              uuid references core.actors (id) on delete restrict,
  updated_at              timestamptz not null default now(),
  updated_by              uuid references core.actors (id) on delete restrict,
  deleted_at              timestamptz,
  deleted_by              uuid references core.actors (id) on delete restrict,
  constraint alerts_id_group_key unique (id, group_id),
  constraint alerts_resolved_check check ((status = 'resolved') = (resolved_at is not null and resolution is not null)),
  constraint alerts_snoozed_check check ((status = 'snoozed') = (snoozed_until is not null)),
  constraint alerts_assigned_check check (status <> 'assigned' or assignee_id is not null),
  constraint alerts_brand_fkey foreign key (brand_id, group_id) references org.brands (id, group_id) on delete restrict,
  constraint alerts_restaurant_fkey foreign key (restaurant_id, group_id)
    references org.restaurants (id, group_id) on delete restrict,
  constraint alerts_item_fkey foreign key (menu_item_id, group_id)
    references menu.menu_items (id, group_id) on delete restrict,
  constraint alerts_channel_fkey foreign key (channel_id, group_id)
    references menu.sales_channels (id, group_id) on delete restrict
);
create unique index alerts_open_key on menu.alerts (
  restaurant_id, menu_item_id, kind, coalesce(channel_id, '00000000-0000-0000-0000-000000000000'::uuid))
  where status <> 'resolved' and deleted_at is null;
create index alerts_restaurant_idx on menu.alerts (restaurant_id, status, priority desc) where deleted_at is null;
create index alerts_item_idx on menu.alerts (menu_item_id, group_id);
create index alerts_brand_idx on menu.alerts (brand_id, group_id);
create index alerts_channel_idx on menu.alerts (channel_id, group_id);
create index alerts_group_idx on menu.alerts (group_id);
create index alerts_assignee_idx on menu.alerts (assignee_id) where assignee_id is not null;
create index alerts_restaurant_group_idx on menu.alerts (restaurant_id, group_id);
comment on table menu.alerts is
  'Alarmas de la carta (Fase 4, ADR-0076): qué pasó, valor contra objetivo, plata por plato, quién actúa y acción sugerida. Una sola abierta por plato, local, tipo y canal. Las abre, actualiza y resuelve el control (menu.evaluate_alerts); la gente las reconoce, asigna, pospone o cierra con motivo. Solo avisan: nunca cambian un precio.';
comment on column menu.alerts.group_id is 'Grupo.';
comment on column menu.alerts.brand_id is 'Marca del plato.';
comment on column menu.alerts.restaurant_id is 'Local.';
comment on column menu.alerts.menu_item_id is 'Plato de carta.';
comment on column menu.alerts.channel_id is 'Canal, en las alarmas de un canal (canal no rentable, precio inconsistente). Vacío: salón.';
comment on column menu.alerts.kind is 'Tipo de alarma.';
comment on column menu.alerts.severity is 'Severidad: roja, amarilla o informativa.';
comment on column menu.alerts.status is 'Estado.';
comment on column menu.alerts.value_unit is 'Unidad del valor y del objetivo: rate (fracción, se lee en %) o amount (pesos).';
comment on column menu.alerts.observed_margin_value is 'El valor que disparó la alarma (food cost, deriva, contribución o diferencia entre canales).';
comment on column menu.alerts.threshold_margin_value is 'El objetivo de la política contra el que se compara.';
comment on column menu.alerts.per_unit_amount is 'Plata que se pierde por plato vendido, en pesos. Vacío si no se puede calcular.';
comment on column menu.alerts.monthly_impact_amount is 'Plata por mes: necesita ventas. Vacío hasta la etapa 4.2 («Sin ventas todavía»).';
comment on column menu.alerts.priority is 'Orden de la bandeja: severidad (roja 2, amarilla 1, informativa 0) × 1.000.000 más la plata por plato. Con ventas pasa a ser el $ por mes.';
comment on column menu.alerts.cost_reliability is 'Confiabilidad del costo cuando se evaluó: con «desactualizado», la alarma se lee en Atención.';
comment on column menu.alerts.summary is 'Qué pasó, en una frase, con el valor contra el objetivo.';
comment on column menu.alerts.suggested_action is 'Acción sugerida (con el precio sugerido cuando lo hay).';
comment on column menu.alerts.suggested_list_value is 'Precio de carta sugerido, con IVA, si la acción es un precio.';
comment on column menu.alerts.assignee_id is 'A quién se le asignó.';
comment on column menu.alerts.snoozed_until is 'Hasta cuándo está pospuesta.';
comment on column menu.alerts.status_reason is 'El motivo del último cambio de estado hecho por una persona.';
comment on column menu.alerts.opened_at is 'Cuándo se abrió.';
comment on column menu.alerts.resolved_at is 'Cuándo se resolvió.';
comment on column menu.alerts.resolution is 'Cómo se resolvió: auto (el plato ya cumple) o manual (alguien la cerró; si sigue fallando, vuelve a los 7 días).';

-- La historia de cada alarma: solo de inserción.
create table menu.alert_events (
  id                     uuid primary key default gen_random_uuid(),
  group_id               uuid not null references org.groups (id) on delete restrict,
  alert_id               uuid not null,
  status                 menu.alert_status not null,
  severity               menu.alert_severity not null,
  observed_margin_value  numeric(18,6),
  reason                 text not null check (length(btrim(reason)) between 1 and 300),
  entry_number           bigint generated always as identity,
  created_at             timestamptz not null default now(),
  created_by             uuid references core.actors (id) on delete restrict,
  constraint alert_events_alert_fkey foreign key (alert_id, group_id) references menu.alerts (id, group_id)
    on delete restrict
);
create index alert_events_alert_idx on menu.alert_events (alert_id, group_id, entry_number desc);
create index alert_events_group_idx on menu.alert_events (group_id);
comment on table menu.alert_events is
  'Historia de cada alarma: cada cambio de estado o de valor, con su motivo. Solo de inserción.';
comment on column menu.alert_events.id is 'Identificador.';
comment on column menu.alert_events.group_id is 'Grupo.';
comment on column menu.alert_events.alert_id is 'Alarma.';
comment on column menu.alert_events.status is 'Estado después del cambio.';
comment on column menu.alert_events.severity is 'Severidad después del cambio.';
comment on column menu.alert_events.observed_margin_value is 'Valor después del cambio.';
comment on column menu.alert_events.reason is 'Qué pasó o por qué la cambió la persona.';
comment on column menu.alert_events.entry_number is 'Orden de carga.';
comment on column menu.alert_events.created_at is 'Cuándo (lo pone la base).';
comment on column menu.alert_events.created_by is 'Quién (lo pone la base; vacío si fue el control automático).';

-- A quién se le mandó cada alarma (para no repetirla): solo de inserción.
create table menu.alert_deliveries (
  id                     uuid primary key default gen_random_uuid(),
  group_id               uuid not null references org.groups (id) on delete restrict,
  alert_id               uuid not null,
  user_id                uuid not null references core.user_profiles (id) on delete restrict,
  digest_id              uuid not null,
  observed_margin_value  numeric(18,6),
  created_at             timestamptz not null default now(),
  created_by             uuid references core.actors (id) on delete restrict,
  constraint alert_deliveries_alert_fkey foreign key (alert_id, group_id) references menu.alerts (id, group_id)
    on delete restrict
);
create index alert_deliveries_lookup_idx on menu.alert_deliveries (alert_id, user_id, created_at desc);
create index alert_deliveries_alert_idx on menu.alert_deliveries (alert_id, group_id);
create index alert_deliveries_user_idx on menu.alert_deliveries (user_id);
create index alert_deliveries_group_idx on menu.alert_deliveries (group_id);
comment on table menu.alert_deliveries is
  'Cada alarma que salió en el mail de una persona, con el valor de ese momento: no se repite hasta que el valor cambie más de 2 puntos o pasen 7 días. Solo de inserción.';
comment on column menu.alert_deliveries.id is 'Identificador.';
comment on column menu.alert_deliveries.group_id is 'Grupo.';
comment on column menu.alert_deliveries.alert_id is 'Alarma.';
comment on column menu.alert_deliveries.user_id is 'A quién se le mandó.';
comment on column menu.alert_deliveries.digest_id is 'El mail en que salió (purchasing.outbound_messages.source_id).';
comment on column menu.alert_deliveries.observed_margin_value is 'El valor de la alarma cuando se mandó.';
comment on column menu.alert_deliveries.created_at is 'Cuándo (lo pone la base).';
comment on column menu.alert_deliveries.created_by is 'Quién (lo pone la base).';

-- El aviso de una factura conforme que dejó platos sobre la deriva máxima: uno solo por factura (mejora 2).
create table menu.invoice_drift_notices (
  id             uuid primary key default gen_random_uuid(),
  group_id       uuid not null references org.groups (id) on delete restrict,
  invoice_id     uuid not null references purchasing.invoices (id) on delete restrict,
  title          text not null check (length(btrim(title)) between 1 and 200),
  restaurant_id  uuid not null references org.restaurants (id) on delete restrict,
  item_ids       uuid[] not null check (cardinality(item_ids) > 0),
  detail         jsonb not null default '[]'::jsonb,
  created_at     timestamptz not null default now(),
  created_by     uuid references core.actors (id) on delete restrict,
  constraint invoice_drift_notices_invoice_key unique (invoice_id)
);
create index invoice_drift_notices_group_idx on menu.invoice_drift_notices (group_id, created_at desc);
create index invoice_drift_notices_restaurant_idx on menu.invoice_drift_notices (restaurant_id, created_at desc);
comment on table menu.invoice_drift_notices is
  'El aviso a Dirección cuando una factura conforme deja platos sobre la deriva máxima (mejora 2): uno solo por factura, del local de la factura (su precio vale solo ahí), con los platos y el precio sugerido de cada uno. Solo de inserción. Lo muestra también el Inicio de Precios y Carta.';
comment on column menu.invoice_drift_notices.id is 'Identificador.';
comment on column menu.invoice_drift_notices.group_id is 'Grupo.';
comment on column menu.invoice_drift_notices.invoice_id is 'La factura.';
comment on column menu.invoice_drift_notices.title is 'El texto del aviso.';
comment on column menu.invoice_drift_notices.restaurant_id is 'El local de la factura: el aviso habla solo de sus platos, y lo lee quien ve márgenes y costos ahí.';
comment on column menu.invoice_drift_notices.item_ids is 'Los platos del local que quedaron sobre la deriva máxima (lista para filtrar Platos; el detalle está en detail).';
comment on column menu.invoice_drift_notices.detail is 'Por plato y local: nombre, deriva, máximo y precio sugerido.';
comment on column menu.invoice_drift_notices.created_at is 'Cuándo (lo pone la base).';
comment on column menu.invoice_drift_notices.created_by is 'Quién (lo pone la base).';

-- El informe semanal que salió a cada persona: uno por persona y semana.
create table menu.weekly_report_deliveries (
  id          uuid primary key default gen_random_uuid(),
  group_id    uuid not null references org.groups (id) on delete restrict,
  user_id     uuid not null references core.user_profiles (id) on delete restrict,
  week_start  date not null check (extract(isodow from week_start) = 1),
  created_at  timestamptz not null default now(),
  created_by  uuid references core.actors (id) on delete restrict,
  constraint weekly_report_deliveries_key unique (user_id, week_start)
);
create index weekly_report_deliveries_group_idx on menu.weekly_report_deliveries (group_id);
comment on table menu.weekly_report_deliveries is
  'El informe semanal de la carta que salió a cada persona (C1 del documento de Soy, sin IA): uno por persona y semana. Solo de inserción.';
comment on column menu.weekly_report_deliveries.id is 'Identificador.';
comment on column menu.weekly_report_deliveries.group_id is 'Grupo.';
comment on column menu.weekly_report_deliveries.user_id is 'A quién.';
comment on column menu.weekly_report_deliveries.week_start is 'El lunes de la semana informada.';
comment on column menu.weekly_report_deliveries.created_at is 'Cuándo salió (lo pone la base).';
comment on column menu.weekly_report_deliveries.created_by is 'Quién (lo pone la base).';

-- La cola de reevaluación: los cambios de costo, precio, política o condiciones anotan qué mirar; una tarea de cada
-- minuto lo evalúa. Así, si el módulo falla, no frena a quien hizo el cambio.
create table menu.alert_queue (
  id              uuid primary key default gen_random_uuid(),
  entry_number    bigint generated always as identity,
  group_id        uuid not null references org.groups (id) on delete restrict,
  restaurant_ids  uuid[],
  recipe_ids      uuid[],
  menu_item_ids   uuid[],
  invoice_id      uuid references purchasing.invoices (id) on delete restrict,
  reason          text not null check (reason in ('cost', 'price', 'policy', 'terms', 'item')),
  attempts        integer not null default 0 check (attempts >= 0),
  processed_at    timestamptz,
  error           text check (error is null or length(error) <= 500),
  created_at      timestamptz not null default now(),
  created_by      uuid references core.actors (id) on delete restrict,
  updated_at      timestamptz not null default now(),
  updated_by      uuid references core.actors (id) on delete restrict,
  deleted_at      timestamptz,
  deleted_by      uuid references core.actors (id) on delete restrict
);
create index alert_queue_pending_idx on menu.alert_queue (entry_number) where processed_at is null;
create index alert_queue_group_idx on menu.alert_queue (group_id);
create index alert_queue_invoice_idx on menu.alert_queue (invoice_id) where invoice_id is not null;
comment on table menu.alert_queue is
  'Interna: qué reevaluar en las alarmas de la carta (un costo, un precio, una política o las condiciones de un canal que cambiaron). La procesa una tarea cada minuto. Vacíos: todos los locales, recetas o platos.';
comment on column menu.alert_queue.id is 'Identificador.';
comment on column menu.alert_queue.entry_number is 'Orden de llegada.';
comment on column menu.alert_queue.group_id is 'Grupo.';
comment on column menu.alert_queue.restaurant_ids is 'Locales por mirar. Vacío: todos los del grupo.';
comment on column menu.alert_queue.recipe_ids is 'Recetas cuyo costo cambió: se miran los platos que las usan.';
comment on column menu.alert_queue.menu_item_ids is 'Platos por mirar.';
comment on column menu.alert_queue.invoice_id is 'La factura conforme que cambió el costo, para el aviso a Dirección.';
comment on column menu.alert_queue.reason is 'Qué cambió: cost, price, policy, terms o item.';
comment on column menu.alert_queue.attempts is 'Intentos fallidos. Con 3, deja de intentarse.';
comment on column menu.alert_queue.processed_at is 'Cuándo se procesó. Vacío: pendiente.';
comment on column menu.alert_queue.error is 'El último error, si falló.';
comment on column menu.alert_queue.created_at is 'Cuándo se anotó (lo pone la base).';
comment on column menu.alert_queue.created_by is 'Quién hizo el cambio (lo pone la base).';
comment on column menu.alert_queue.updated_at is 'Cuándo cambió por última vez (lo pone la base).';
comment on column menu.alert_queue.updated_by is 'Quién la cambió por última vez (lo pone la base).';
comment on column menu.alert_queue.deleted_at is 'Baja lógica. No se usa.';
comment on column menu.alert_queue.deleted_by is 'Quién la dio de baja (lo pone la base).';

-- Control, auditoría y RLS.
alter table menu.alerts enable row level security;
revoke all on menu.alerts from public, anon, authenticated, service_role;
grant select on menu.alerts to authenticated;
create trigger set_control_columns before insert or update on menu.alerts
  for each row execute function core.set_control_columns();
create trigger log_change after insert or update or delete on menu.alerts
  for each row execute function audit.log_change();
create trigger reject_truncate before truncate on menu.alerts
  for each statement execute function core.reject_truncate();
comment on column menu.alerts.id is 'Identificador.';
comment on column menu.alerts.created_at is 'Cuándo se creó (lo pone la base).';
comment on column menu.alerts.created_by is 'Quién lo creó (lo pone la base).';
comment on column menu.alerts.updated_at is 'Cuándo se cambió por última vez (lo pone la base).';
comment on column menu.alerts.updated_by is 'Quién lo cambió por última vez (lo pone la base).';
comment on column menu.alerts.deleted_at is 'Cuándo se borró (borrado lógico). Vacío si está vigente.';
comment on column menu.alerts.deleted_by is 'Quién lo borró (lo pone la base).';

do $$
declare
  t text;
begin
  foreach t in array array['alert_events', 'alert_deliveries', 'invoice_drift_notices', 'weekly_report_deliveries'] loop
    execute format('alter table menu.%I enable row level security', t);
    execute format('revoke all on menu.%I from public, anon, authenticated, service_role', t);
    execute format(
      'create trigger insert_only before insert or update or delete on menu.%I
         for each row execute function menu.insert_only()', t);
    execute format(
      'create trigger log_change after insert on menu.%I for each row execute function audit.log_change()', t);
    execute format(
      'create trigger reject_truncate before truncate on menu.%I
         for each statement execute function core.reject_truncate()', t);
  end loop;
end
$$;
grant select on menu.alert_events, menu.invoice_drift_notices to authenticated;

alter table menu.alert_queue enable row level security;
revoke all on menu.alert_queue from public, anon, authenticated, service_role;
create trigger set_control_columns before insert or update on menu.alert_queue
  for each row execute function core.set_control_columns();
create trigger reject_truncate before truncate on menu.alert_queue
  for each statement execute function core.reject_truncate();

-- Las alarmas hablan de márgenes: las ve quien ve márgenes y costos en el local (como sale_price_costs).
create policy alerts_select on menu.alerts for select to authenticated
  using (deleted_at is null
         and restaurant_id in (select core.permitted_restaurant_ids('menu.view_margins'))
         and restaurant_id in (select core.permitted_restaurant_ids('recipes.view_costs')));
create policy alert_events_select on menu.alert_events for select to authenticated
  using (alert_id in (select a.id from menu.alerts a));
-- El aviso de la factura: quien ve márgenes en alguno de sus locales.
create policy invoice_drift_notices_select on menu.invoice_drift_notices for select to authenticated
  using (restaurant_id in (select core.permitted_restaurant_ids('menu.view_margins'))
         and restaurant_id in (select core.permitted_restaurant_ids('recipes.view_costs')));

-- ---------------------------------------------------------------------------
-- 5. Textos y destinatarios
-- ---------------------------------------------------------------------------
-- Pesos sin decimales («$ 12.100») y porcentajes con un decimal («16,7 %»), como la pantalla.
create function menu.money_text(p_value numeric)
returns text
language sql
immutable
set search_path = ''
as $$
  select case when p_value is null then '—'
              else case when p_value < 0 then '-' else '' end || '$ '
                   || translate(to_char(abs(round(p_value)), 'FM999,999,999,999,990'), ',', '.') end
$$;
comment on function menu.money_text(numeric) is 'Interna: un importe como en la pantalla de la carta, sin centavos: «$ 12.100».';
revoke execute on function menu.money_text(numeric) from public;

create function menu.rate_text(p_value numeric)
returns text
language sql
immutable
set search_path = ''
as $$
  select case when p_value is null then '—'
              else translate(to_char(round(p_value * 100, 1), 'FM999,999,990.0'), ',.', '.,') || ' %' end
$$;
comment on function menu.rate_text(numeric) is 'Interna: una fracción como porcentaje con un decimal: 0,1667 → «16,7 %».';
revoke execute on function menu.rate_text(numeric) from public;

create function menu.alert_kind_label(p_kind menu.alert_kind)
returns text
language sql
immutable
set search_path = ''
as $$
  select case p_kind
           when 'mapping_missing' then 'Falta mapear en TapTapChef'
           when 'no_recipe' then 'Sin costo confiable'
           when 'no_price' then 'Sin precio'
           when 'cost_drift' then 'Perdió margen'
           when 'food_cost_high' then 'Food cost alto'
           when 'margin_below_floor' then 'Contribución bajo el mínimo'
           when 'channel_unprofitable' then 'Canal no rentable'
           when 'price_inconsistent' then 'Precio inconsistente entre canales'
           when 'discount_leak' then 'Fuga por descuentos'
           when 'popularity_drop' then 'Cae la popularidad'
           when 'puzzle_low_exposure' then 'Rinde y se vende poco'
           when 'quadrant_change' then 'Cambió de cuadrante'
           when 'cover_margin_low' then 'Contribución por cubierto baja'
           when 'theoretical_vs_actual' then 'Teórico contra real'
           when 'stale_data' then 'Datos vencidos'
           else 'Cambió el nombre en TapTapChef' end
$$;
comment on function menu.alert_kind_label(menu.alert_kind) is 'Interna: el nombre de un tipo de alarma, como en la pantalla.';
revoke execute on function menu.alert_kind_label(menu.alert_kind) from public;

-- Quién actúa en cada tipo (decisión 3 de Joaco): los roles que reciben la alarma.
create function menu.alert_audience(p_kind menu.alert_kind)
returns text[]
language sql
immutable
set search_path = ''
as $$
  select case
           when p_kind in ('no_recipe', 'no_price') then array['executive_chef', 'restaurant_manager']
           when p_kind = 'food_cost_high' then array['executive_chef']
           when p_kind in ('price_inconsistent', 'mapping_missing', 'discount_leak', 'popularity_drop')
             then array['restaurant_manager']
           else array['general_management', 'brand_director'] end
$$;
comment on function menu.alert_audience(menu.alert_kind) is
  'Interna: los roles que actúan en cada tipo de alarma (decisión 3 de Joaco, 2026-12-02): Dirección = Dirección General y el Director de Marca; Chef = Chef Ejecutivo; Gerencia = el Gerente del local. El Controller las ve en la pestaña, sin mail.';
revoke execute on function menu.alert_audience(menu.alert_kind) from public;

-- Las personas con alguno de esos roles en el local que, además, ven márgenes y costos ahí.
create function menu.alert_recipients(p_restaurant_id uuid, p_roles text[])
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select distinct a.user_id
    from org.restaurants r
    join core.user_role_assignments a on a.group_id = r.group_id and a.deleted_at is null
                                     and a.valid_from <= now() and (a.valid_until is null or a.valid_until > now())
                                     and (a.scope_type = 'group'
                                          or (a.scope_type = 'brand' and a.brand_id = r.brand_id)
                                          or (a.scope_type = 'restaurant' and a.restaurant_id = r.id))
    join core.roles ro on ro.id = a.role_id and ro.deleted_at is null and ro.code = any (p_roles)
   where r.id = p_restaurant_id
     and core.user_has_permission_for_scope(a.user_id, 'menu.view_margins', 'restaurant', r.group_id, r.brand_id, r.id)
     and core.user_has_permission_for_scope(a.user_id, 'recipes.view_costs', 'restaurant', r.group_id, r.brand_id, r.id)
$$;
comment on function menu.alert_recipients(uuid, text[]) is
  'Interna: quiénes tienen alguno de esos roles con alcance sobre el local y, además, ven márgenes y costos ahí (cuenta activa). Para los avisos y los mails de la carta.';
revoke execute on function menu.alert_recipients(uuid, text[]) from public;

-- Los platos que usan alguna de esas recetas: la propia, una variante local o una parte de un combo.
create function menu.items_for_recipes(p_recipe_ids uuid[])
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select i.id from menu.menu_items i
   where i.deleted_at is null
     and (i.recipe_id = any (p_recipe_ids)
          or i.recipe_id in (select v.variant_of_recipe_id from recipes.recipes v
                              where v.id = any (p_recipe_ids) and v.variant_of_recipe_id is not null)
          or exists (select 1 from menu.menu_item_components c
                      where c.menu_item_id = i.id and c.deleted_at is null
                        and (c.recipe_id = any (p_recipe_ids)
                             or c.recipe_id in (select v.variant_of_recipe_id from recipes.recipes v
                                                 where v.id = any (p_recipe_ids)))))
$$;
comment on function menu.items_for_recipes(uuid[]) is
  'Interna: los platos de carta que usan alguna de esas recetas (la propia, su variante local o una parte de un combo).';
revoke execute on function menu.items_for_recipes(uuid[]) from public;

-- ---------------------------------------------------------------------------
-- 6. El control: reglas de cada alarma
-- ---------------------------------------------------------------------------
-- Si el valor cambió lo suficiente para volver a mandarla: más de 2 puntos en un porcentaje, o más de un 2 % del
-- objetivo en pesos.
create function menu.alert_value_moved(p_unit text, p_before numeric, p_now numeric, p_threshold numeric)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select case when p_before is null or p_now is null then p_before is distinct from p_now
              when p_unit = 'rate' then abs(p_now - p_before) > 0.02
              when p_unit = 'amount' then abs(p_now - p_before) > 0.02 * greatest(abs(coalesce(p_threshold, 0)), 1)
              else false end
$$;
comment on function menu.alert_value_moved(text, numeric, numeric, numeric) is
  'Interna: si el valor de una alarma cambió más de 2 puntos (porcentajes) o más de un 2 % del objetivo (pesos) desde la última vez.';
revoke execute on function menu.alert_value_moved(text, numeric, numeric, numeric) from public;

-- Las alarmas que hoy disparan para un plato en un local (sin guardar nada). Usa el motor de siempre.
create function menu.alert_findings(p_menu_item_id uuid, p_restaurant_id uuid, p_as_of date default null)
returns table (kind menu.alert_kind, channel_id uuid, severity menu.alert_severity, value_unit text,
               observed numeric, threshold numeric, per_unit numeric, reliability costing.cost_reliability,
               summary text, suggested_action text, suggested_list_value numeric)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_today   date := coalesce(p_as_of, recipes.today());
  v_item    menu.menu_items;
  v_r       org.restaurants;
  v_base    uuid;
  e         record;
  c         record;
  ch        record;
  v_pol     record;
  v_grace   boolean;
  v_base_ok boolean;
  v_fails   boolean;
  v_spread  numeric;
begin
  select * into v_item from menu.menu_items where id = p_menu_item_id;
  select * into v_r from org.restaurants where id = p_restaurant_id;
  v_base := menu.base_channel(v_item.group_id);
  select * into e from menu.item_economics(p_menu_item_id, p_restaurant_id, v_base, v_today);
  select * into v_pol from menu.resolve_policy(p_menu_item_id, p_restaurant_id, v_base);
  -- Un plato en prueba dentro de su gracia no dispara alarmas de margen (sí las de costo y precio).
  v_grace := v_item.status = 'trial' and v_item.listed_on + coalesce(v_pol.grace_days, 35) > v_today;

  -- SIN_RECETA: sin costo confiable no hay margen.
  if e.cost_value is null or e.reliability = 'incomplete' then
    return query select 'no_recipe'::menu.alert_kind, null::uuid, 'red'::menu.alert_severity, null::text,
      null::numeric, null::numeric, null::numeric, e.reliability,
      left(coalesce((select m from unnest(e.missing) m where m like 'Sin costo%' or m like 'Costo incompleto%' limit 1),
                    'Sin costo confiable') || ': sin costo no hay margen.', 300),
      'Publicá la receta en el Recetario o completá los precios de sus materias primas.', null::numeric;
  end if;
  -- SIN_PRECIO.
  if e.sale_price_id is null then
    return query select 'no_price'::menu.alert_kind, null::uuid, 'red'::menu.alert_severity, null::text,
      null::numeric, null::numeric, null::numeric, e.reliability,
      'No tiene precio de carta vigente en salón.',
      case when e.suggested_list_value is not null
           then format('Proponé un precio en Platos: sugerido %s.', menu.money_text(e.suggested_list_value))
           else 'Proponé un precio en Platos.' end,
      e.suggested_list_value;
  end if;
  if v_grace or e.cost_value is null or e.reliability = 'incomplete' or e.sale_price_id is null then
    return;
  end if;

  -- DERIVA_COSTO: roja si pasa 1,5 veces la máxima (caso 7.7).
  if e.drift_rate is not null and e.max_drift_rate is not null and e.drift_rate > e.max_drift_rate then
    return query select 'cost_drift'::menu.alert_kind, null::uuid,
      (case when e.drift_rate > 1.5 * e.max_drift_rate then 'red' else 'yellow' end)::menu.alert_severity, 'rate',
      e.drift_rate, e.max_drift_rate, greatest(e.cost_value - e.cost_at_set, 0), e.reliability,
      format('El costo subió %s desde que se fijó el precio (máximo %s): %s menos por plato.',
             menu.rate_text(e.drift_rate), menu.rate_text(e.max_drift_rate),
             menu.money_text(greatest(e.cost_value - e.cost_at_set, 0))),
      case when coalesce(e.suggested_to_recover, e.suggested_list_value) is not null
           then format('Subí el precio a %s para recuperar el margen que tenía.',
                       menu.money_text(coalesce(e.suggested_to_recover, e.suggested_list_value)))
           else 'Revisá el precio o la receta.' end,
      coalesce(e.suggested_to_recover, e.suggested_list_value);
  end if;
  -- FOOD_COST_ALTO: amarilla; roja si pasa el máximo por 5 puntos.
  if e.food_cost_rate is not null and e.max_food_cost_rate is not null and e.food_cost_rate > e.max_food_cost_rate then
    return query select 'food_cost_high'::menu.alert_kind, null::uuid,
      (case when e.food_cost_rate >= e.max_food_cost_rate + 0.05 then 'red' else 'yellow' end)::menu.alert_severity,
      'rate', e.food_cost_rate, e.max_food_cost_rate,
      round(greatest(e.cost_value - e.max_food_cost_rate * e.net_value, 0), 4), e.reliability,
      format('Food cost %s (máximo %s).', menu.rate_text(e.food_cost_rate), menu.rate_text(e.max_food_cost_rate)),
      case when e.suggested_list_value is not null
           then format('Revisá la receta (gramajes, mermas) o subí el precio a %s.',
                       menu.money_text(e.suggested_list_value))
           else 'Revisá la receta (gramajes, mermas) o el precio.' end,
      e.suggested_list_value;
  end if;
  -- CM_BAJO_PISO: la contribución de salón por debajo de la mínima.
  if e.net_margin is not null and e.min_margin_amount is not null and e.net_margin < e.min_margin_amount then
    return query select 'margin_below_floor'::menu.alert_kind, null::uuid, 'red'::menu.alert_severity, 'amount',
      e.net_margin, e.min_margin_amount, round(e.min_margin_amount - e.net_margin, 4), e.reliability,
      format('Deja %s por plato, debajo de la contribución mínima de %s.', menu.money_text(e.net_margin),
             menu.money_text(e.min_margin_amount)),
      case when e.suggested_list_value is not null
           then format('Subí el precio a %s.', menu.money_text(e.suggested_list_value))
           else 'Revisá el precio o la receta.' end,
      e.suggested_list_value;
  end if;

  -- Los otros canales que usa el local.
  v_base_ok := coalesce((e.min_margin_amount is not null or e.max_food_cost_rate is not null)
                        and (e.min_margin_amount is null or e.net_margin >= e.min_margin_amount)
                        and (e.max_food_cost_rate is null or e.food_cost_rate <= e.max_food_cost_rate), false);
  for ch in
    select s.id, s.name from menu.sales_channels s
     where s.group_id = v_item.group_id and s.deleted_at is null and not s.is_base
       and (select t.in_use from menu.resolve_terms(p_restaurant_id, s.id, v_today) t)
     order by s.sort_order, s.name
  loop
    -- Si no cumple en salón y no tiene precio propio en el canal, ninguna de las dos alarmas de canal puede dispararse:
    -- no se calcula (es la mitad del tiempo del control).
    continue when not v_base_ok
              and coalesce((select s.channel_fallback
                              from menu.resolve_sale_price(p_menu_item_id, p_restaurant_id, ch.id, v_today, v_base) s),
                           true);
    select * into c from menu.item_economics(p_menu_item_id, p_restaurant_id, ch.id, v_today);
    -- CANAL_NO_RENTABLE: cumple en salón y no en el canal.
    v_fails := (c.min_margin_amount is not null and c.net_margin is not null and c.net_margin < c.min_margin_amount)
               or (c.max_food_cost_rate is not null and c.food_cost_rate is not null
                   and c.food_cost_rate > c.max_food_cost_rate);
    if v_base_ok and v_fails then
      return query select 'channel_unprofitable'::menu.alert_kind, ch.id, 'yellow'::menu.alert_severity,
        case when c.min_margin_amount is not null and c.net_margin < c.min_margin_amount then 'amount' else 'rate' end,
        case when c.min_margin_amount is not null and c.net_margin < c.min_margin_amount then c.net_margin
             else c.food_cost_rate end,
        case when c.min_margin_amount is not null and c.net_margin < c.min_margin_amount then c.min_margin_amount
             else c.max_food_cost_rate end,
        round(greatest(case when c.min_margin_amount is not null then c.min_margin_amount - c.net_margin
                            else c.cost_value - c.max_food_cost_rate * c.net_value end, 0), 4),
        c.reliability,
        case when c.min_margin_amount is not null and c.net_margin < c.min_margin_amount
             then format('En %s deja %s por plato (mínimo %s); en salón cumple.', ch.name,
                         menu.money_text(c.net_margin), menu.money_text(c.min_margin_amount))
             else format('En %s el food cost es %s (máximo %s); en salón cumple.', ch.name,
                         menu.rate_text(c.food_cost_rate), menu.rate_text(c.max_food_cost_rate)) end,
        case when c.suggested_list_value is not null
             then format('Cargá un precio propio de %s: sugerido %s.', ch.name, menu.money_text(c.suggested_list_value))
             else format('Revisá el precio y las comisiones de %s.', ch.name) end,
        c.suggested_list_value;
    end if;
    -- PRECIO_INCONSISTENTE: el precio propio del canal se aleja del de salón más que la política.
    if not coalesce(c.channel_fallback, true) and c.list_value is not null and e.list_value > 0 then
      select p.max_channel_spread_rate into v_spread from menu.resolve_policy(p_menu_item_id, p_restaurant_id, ch.id) p;
      if v_spread is not null and abs(c.list_value / e.list_value - 1) > v_spread then
        return query select 'price_inconsistent'::menu.alert_kind, ch.id, 'yellow'::menu.alert_severity, 'rate',
          round(abs(c.list_value / e.list_value - 1), 6), v_spread, null::numeric, c.reliability,
          format('En %s cuesta %s, un %s %s que en salón (%s; máximo %s).', ch.name, menu.money_text(c.list_value),
                 menu.rate_text(abs(c.list_value / e.list_value - 1)),
                 case when c.list_value > e.list_value then 'más' else 'menos' end,
                 menu.money_text(e.list_value), menu.rate_text(v_spread)),
          format('Acercá el precio de %s al de salón o cambiá la política.', ch.name), null::numeric;
      end if;
    end if;
  end loop;
end
$$;
comment on function menu.alert_findings(uuid, uuid, date) is
  'Interna: las alarmas que hoy disparan para un plato en un local, con el motor de siempre (menu.item_economics): sin costo confiable, sin precio, deriva (roja si pasa 1,5 veces la máxima), food cost alto (roja si pasa el máximo por 5 puntos), contribución bajo el mínimo, canal no rentable (cumple en salón y no en el canal) y precio inconsistente entre canales. Sin política, sin alarma de margen. Un plato en prueba dentro de su gracia no dispara las de margen.';
revoke execute on function menu.alert_findings(uuid, uuid, date) from public;

-- La campana, en el momento: una roja nueva le llega a quien actúa (hasta 5 por persona y por control).
create function menu.notify_new_red(p_alert_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  a  menu.alerts;
  u  uuid;
begin
  select * into a from menu.alerts where id = p_alert_id;
  for u in select menu.alert_recipients(a.restaurant_id, menu.alert_audience(a.kind)) loop
    if (select count(*) from core.notifications n
         where n.recipient_user_id = u and n.kind = 'menu_alert' and n.created_at = now()) < 5 then
      insert into core.notifications (recipient_user_id, group_id, kind, title, body, link)
      select u, a.group_id, 'menu_alert',
             left(format('%s: %s', menu.alert_kind_label(a.kind), i.display_name), 200),
             left(format('%s. %s', r.name, a.summary), 500),
             format('/precios-y-carta/alarmas?local=%s', a.restaurant_id)
        from menu.menu_items i, org.restaurants r
       where i.id = a.menu_item_id and r.id = a.restaurant_id;
    end if;
  end loop;
end
$$;
comment on function menu.notify_new_red(uuid) is
  'Interna: avisa en la campana una alarma roja nueva a quien actúa, hasta 5 por persona en cada control (el resto queda en la bandeja y en el mail de las 8:00).';
revoke execute on function menu.notify_new_red(uuid) from public;

-- El control: abre, actualiza o resuelve las alarmas de los platos de esos locales. Vacíos: todos.
create function menu.evaluate_alerts(p_group_id uuid, p_restaurant_ids uuid[] default null,
                                     p_menu_item_ids uuid[] default null)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_today  date := recipes.today();
  p        record;
  f        record;
  a        menu.alerts;
  v_keys   text[];
  v_seen   text[] := '{}';
  v_new    uuid;
  v_count  integer := 0;
begin
  -- Un control por grupo a la vez (la cola de cada minuto y el de la noche): si no, dos ven el mismo plato sin alarma y
  -- el segundo choca con alerts_open_key.
  perform pg_advisory_xact_lock(hashtext('menu.evaluate_alerts:' || p_group_id::text));
  perform core.set_change_context('Control de alarmas de la carta', 'maintenance');
  for p in
    select i.id as item_id, i.brand_id, r.id as restaurant_id
      from org.restaurants r
      join menu.menu_items i on i.brand_id = r.brand_id and i.deleted_at is null and i.status <> 'retired'
     where r.group_id = p_group_id and r.deleted_at is null
       and (p_restaurant_ids is null or r.id = any (p_restaurant_ids))
       and (p_menu_item_ids is null or i.id = any (p_menu_item_ids))
       and menu.sold_in(i.recipe_id, r.id)
  loop
    v_keys := '{}';
    v_seen := array_append(v_seen, p.item_id::text || ':' || p.restaurant_id::text);
    for f in select * from menu.alert_findings(p.item_id, p.restaurant_id, v_today) loop
      v_keys := array_append(v_keys, f.kind::text || ':' || coalesce(f.channel_id::text, ''));
      select * into a from menu.alerts x
       where x.restaurant_id = p.restaurant_id and x.menu_item_id = p.item_id and x.kind = f.kind
         and x.channel_id is not distinct from f.channel_id and x.status <> 'resolved' and x.deleted_at is null;
      if a.id is null then
        -- Cerrada a mano hace menos de 7 días: no se vuelve a abrir todavía.
        continue when exists (select 1 from menu.alerts x
                               where x.restaurant_id = p.restaurant_id and x.menu_item_id = p.item_id
                                 and x.kind = f.kind and x.channel_id is not distinct from f.channel_id
                                 and x.status = 'resolved' and x.resolution = 'manual'
                                 and x.resolved_at > now() - interval '7 days' and x.deleted_at is null);
        insert into menu.alerts (group_id, brand_id, restaurant_id, menu_item_id, channel_id, kind, severity,
                                 value_unit, observed_margin_value, threshold_margin_value, per_unit_amount, priority,
                                 cost_reliability, summary, suggested_action, suggested_list_value)
        values (p_group_id, p.brand_id, p.restaurant_id, p.item_id, f.channel_id, f.kind, f.severity, f.value_unit,
                f.observed, f.threshold, f.per_unit,
                (case f.severity when 'red' then 2 when 'yellow' then 1 else 0 end) * 1000000
                + least(coalesce(f.per_unit, 0), 999999),
                f.reliability, left(f.summary, 300), left(f.suggested_action, 300), f.suggested_list_value)
        returning id into v_new;
        insert into menu.alert_events (group_id, alert_id, status, severity, observed_margin_value, reason)
        values (p_group_id, v_new, 'open', f.severity, f.observed, 'Se abrió: ' || left(f.summary, 280));
        if f.severity = 'red' then
          perform menu.notify_new_red(v_new);
        end if;
        v_count := v_count + 1;
      else
        -- Pospuesta y venció el plazo: vuelve a abrirse.
        if a.status = 'snoozed' and a.snoozed_until <= now() then
          update menu.alerts set status = 'open', snoozed_until = null where id = a.id;
          insert into menu.alert_events (group_id, alert_id, status, severity, observed_margin_value, reason)
          values (p_group_id, a.id, 'open', f.severity, f.observed, 'Venció el plazo de la posposición.');
          v_count := v_count + 1;
        end if;
        if a.severity is distinct from f.severity or a.observed_margin_value is distinct from f.observed
           or a.threshold_margin_value is distinct from f.threshold or a.summary is distinct from left(f.summary, 300)
           or a.suggested_list_value is distinct from f.suggested_list_value
           or a.cost_reliability is distinct from f.reliability then
          update menu.alerts
             set severity = f.severity, value_unit = f.value_unit, observed_margin_value = f.observed,
                 threshold_margin_value = f.threshold, per_unit_amount = f.per_unit,
                 priority = (case f.severity when 'red' then 2 when 'yellow' then 1 else 0 end) * 1000000
                            + least(coalesce(f.per_unit, 0), 999999),
                 cost_reliability = f.reliability, summary = left(f.summary, 300), suggested_action = left(f.suggested_action, 300),
                 suggested_list_value = f.suggested_list_value
           where id = a.id;
          if a.severity is distinct from f.severity or a.observed_margin_value is distinct from f.observed then
            insert into menu.alert_events (group_id, alert_id, status, severity, observed_margin_value, reason)
            values (p_group_id, a.id, (select status from menu.alerts where id = a.id), f.severity, f.observed,
                    'Cambió el valor: ' || left(f.summary, 270));
          end if;
          if f.severity = 'red' and a.severity <> 'red' then
            perform menu.notify_new_red(a.id);
          end if;
          v_count := v_count + 1;
        end if;
      end if;
    end loop;
    -- Lo que ya no dispara, se resuelve solo.
    for a in
      select * from menu.alerts x
       where x.restaurant_id = p.restaurant_id and x.menu_item_id = p.item_id and x.status <> 'resolved'
         and x.deleted_at is null and not (x.kind::text || ':' || coalesce(x.channel_id::text, '') = any (v_keys))
    loop
      update menu.alerts set status = 'resolved', resolved_at = now(), resolution = 'auto', snoozed_until = null
       where id = a.id;
      insert into menu.alert_events (group_id, alert_id, status, severity, observed_margin_value, reason)
      values (p_group_id, a.id, 'resolved', a.severity, null, 'Se resolvió sola: el plato ya cumple.');
      v_count := v_count + 1;
    end loop;
  end loop;
  -- Platos que ya no se venden en el local (o se dieron de baja): los que tienen alarmas abiertas y no entraron en la
  -- vuelta de arriba. Sus alarmas se resuelven.
  for a in
    select x.* from menu.alerts x
     where x.group_id = p_group_id and x.status <> 'resolved' and x.deleted_at is null
       and (p_restaurant_ids is null or x.restaurant_id = any (p_restaurant_ids))
       and (p_menu_item_ids is null or x.menu_item_id = any (p_menu_item_ids))
       and not (x.menu_item_id::text || ':' || x.restaurant_id::text = any (v_seen))
  loop
    update menu.alerts set status = 'resolved', resolved_at = now(), resolution = 'auto', snoozed_until = null
     where id = a.id;
    insert into menu.alert_events (group_id, alert_id, status, severity, observed_margin_value, reason)
    values (p_group_id, a.id, 'resolved', a.severity, null, 'Se resolvió sola: el plato ya no está en la carta del local.');
    v_count := v_count + 1;
  end loop;
  return v_count;
end
$$;
comment on function menu.evaluate_alerts(uuid, uuid[], uuid[]) is
  'Interna (el control): para los platos que se venden en esos locales (vacíos: todos los del grupo), abre las alarmas que disparan, actualiza las abiertas, vuelve a abrir las pospuestas que vencieron y resuelve solas las que ya no disparan. Una cerrada a mano no se vuelve a abrir antes de 7 días. Las rojas nuevas avisan en la campana. Devuelve cuántas cambió.';
revoke execute on function menu.evaluate_alerts(uuid, uuid[], uuid[]) from public;

-- ---------------------------------------------------------------------------
-- 7. El aviso de la factura (mejora 2)
-- ---------------------------------------------------------------------------
-- Con los costos ya recalculados: los platos que usan lo que trajo la factura y quedaron sobre la deriva máxima. Un
-- solo aviso a Dirección por factura, con el precio sugerido de cada plato.
create function menu.notify_invoice_drift(p_invoice_id uuid, p_recipe_ids uuid[], p_restaurant_ids uuid[])
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_inv     purchasing.invoices;
  v_label   text;
  v_detail  jsonb;
  v_items   uuid[];
  v_places  uuid[];
  v_title   text;
  v_product text;
  v_rise    numeric;
  v_link    text;
  v_body    text;
  v_notice  uuid;
  u         record;
begin
  select * into v_inv from purchasing.invoices where id = p_invoice_id;
  if v_inv.id is null or exists (select 1 from menu.invoice_drift_notices n where n.invoice_id = p_invoice_id) then
    return false;
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
           'menu_item_id', i.id, 'restaurant_id', r.id, 'name', i.display_name, 'restaurant', r.name,
           'drift_rate', e.drift_rate, 'max_drift_rate', e.max_drift_rate,
           'list_value', e.list_value, 'suggested_list_value', coalesce(e.suggested_to_recover, e.suggested_list_value))
           order by e.drift_rate desc, i.display_name), '[]'::jsonb),
         array_agg(distinct i.id), array_agg(distinct r.id)
    into v_detail, v_items, v_places
    from org.restaurants r
    join menu.menu_items i on i.brand_id = r.brand_id and i.deleted_at is null and i.status <> 'retired'
   cross join lateral menu.item_economics(i.id, r.id, menu.base_channel(r.group_id), recipes.today()) e
   -- Solo el local de la factura: el precio que trajo vale ahí (costing.check_invoice_price).
   where r.id = v_inv.restaurant_id and r.deleted_at is null
     and (p_restaurant_ids is null or r.id = any (p_restaurant_ids))
     and i.id in (select menu.items_for_recipes(p_recipe_ids))
     and menu.sold_in(i.recipe_id, r.id)
     and e.drift_rate is not null and e.max_drift_rate is not null and e.drift_rate > e.max_drift_rate
     -- Solo los que pasaron con esta factura: los que ya tenían la alarma de deriva abierta ya se avisaron.
     and not exists (select 1 from menu.alerts a
                      where a.menu_item_id = i.id and a.restaurant_id = r.id and a.kind = 'cost_drift'
                        and a.status <> 'resolved' and a.deleted_at is null);
  if v_detail is null or jsonb_array_length(v_detail) = 0 then
    return false;
  end if;

  -- El producto que más subió en esa factura, contra el precio que se usaba antes en ese local (el del local, si no
  -- el de la marca, si no el del grupo).
  select lower(ing.name), round(x.unit_now / x.unit_before - 1, 6) into v_product, v_rise
    from (select p.purchase_product_id, p.net_package_price / nullif(p.base_quantity, 0) as unit_now,
                 (select b.net_package_price / nullif(b.base_quantity, 0) from costing.price_records b
                   where b.purchase_product_id = p.purchase_product_id and b.deleted_at is null
                     and b.entry_number < p.entry_number
                     and (b.scope_type = 'group'
                          or (b.scope_type = 'brand'
                              and b.brand_id = coalesce(p.brand_id, (select r.brand_id from org.restaurants r
                                                                      where r.id = p.restaurant_id)))
                          or (b.scope_type = 'restaurant' and b.restaurant_id = p.restaurant_id))
                   order by case b.scope_type when 'restaurant' then 0 when 'brand' then 1 else 2 end,
                            b.valid_from desc, b.entry_number desc limit 1) as unit_before
            from costing.price_records p
            join purchasing.invoice_lines l on l.id = p.invoice_line_id
           where l.invoice_id = p_invoice_id and p.deleted_at is null) x
    join catalog.purchase_products pp on pp.id = x.purchase_product_id
    join catalog.ingredients ing on ing.id = pp.ingredient_id
   where x.unit_before > 0 and x.unit_now > x.unit_before
   order by x.unit_now / x.unit_before desc limit 1;

  v_label := purchasing.invoice_label(v_inv.invoice_class, v_inv.point_of_sale, v_inv.number);
  v_title := left(format('%s de %s: %s %s sobre la deriva máxima', v_label,
                         (select coalesce(s.trade_name, s.name) from catalog.suppliers s where s.id = v_inv.supplier_id),
                         jsonb_array_length(v_detail),
                         case when jsonb_array_length(v_detail) = 1 then 'plato quedó' else 'platos quedaron' end), 200);
  v_body := left(case when v_product is not null
                      then format('Subió %s un %s. ', v_product, menu.rate_text(v_rise)) else '' end
                 || (select string_agg(format('%s (%s): deriva %s, sugerido %s', d ->> 'name', d ->> 'restaurant',
                                              menu.rate_text((d ->> 'drift_rate')::numeric),
                                              menu.money_text((d ->> 'suggested_list_value')::numeric)), '; ')
                       from jsonb_array_elements(v_detail) d), 500);

  insert into menu.invoice_drift_notices (group_id, invoice_id, restaurant_id, title, item_ids, detail)
  values (v_inv.group_id, p_invoice_id, v_inv.restaurant_id, v_title, v_items, v_detail)
  returning id into v_notice;
  -- Dirección de los locales afectados: un aviso y un mail por persona. El enlace lleva el aviso (no la lista de
  -- platos): Platos lo lee y se filtra en los platos de ese local.
  for u in
    select distinct x.user_id, p.email, pl.id as restaurant_id
      from unnest(v_places) pl(id)
     cross join lateral menu.alert_recipients(pl.id, array['general_management', 'brand_director']) x(user_id)
      join core.user_profiles p on p.id = x.user_id and p.status = 'active' and p.deleted_at is null
  loop
    continue when exists (select 1 from core.notifications n
                           where n.recipient_user_id = u.user_id and n.kind = 'menu_invoice_drift'
                             and n.link like '%factura=' || v_notice::text);
    v_link := format('/precios-y-carta/platos?local=%s&factura=%s', u.restaurant_id, v_notice);
    insert into core.notifications (recipient_user_id, group_id, kind, title, body, link)
    values (u.user_id, v_inv.group_id, 'menu_invoice_drift', v_title, v_body, v_link);
    insert into purchasing.outbound_messages (group_id, channel, target, subject, body, source_table, source_id)
    values (v_inv.group_id, 'email', u.email, left(v_title, 200),
            v_title || E'.\n\n' || v_body || E'\n\nLos platos y el precio sugerido están en Precios y Carta → Platos.',
            'menu_invoice_drift_notices', v_notice);
  end loop;
  return true;
end
$$;
comment on function menu.notify_invoice_drift(uuid, uuid[], uuid[]) is
  'Interna (mejora 2): después de recalcular los costos de una factura conforme, busca los platos que usan lo que trajo y pasaron la deriva máxima con ella (los que ya tenían abierta la alarma de deriva ya se avisaron), y manda un solo aviso por factura a Dirección (campana y mail), con la deriva y el precio sugerido de cada plato y el enlace a Platos filtrada en esos platos. Sin platos sobre la deriva, no avisa.';
revoke execute on function menu.notify_invoice_drift(uuid, uuid[], uuid[]) from public;

-- ---------------------------------------------------------------------------
-- 8. La cola: qué reevaluar
-- ---------------------------------------------------------------------------
create function menu.enqueue_alert_check(p_group_id uuid, p_reason text, p_restaurant_ids uuid[] default null,
                                         p_recipe_ids uuid[] default null, p_menu_item_ids uuid[] default null,
                                         p_invoice_id uuid default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into menu.alert_queue (group_id, reason, restaurant_ids, recipe_ids, menu_item_ids, invoice_id)
  values (p_group_id, p_reason, p_restaurant_ids, p_recipe_ids, p_menu_item_ids, p_invoice_id);
exception when others then
  -- Nunca frena a quien hizo el cambio: el control de la noche lo vuelve a mirar.
  raise warning 'No se pudo anotar el control de alarmas: %', sqlerrm;
end
$$;
comment on function menu.enqueue_alert_check(uuid, text, uuid[], uuid[], uuid[], uuid) is
  'Interna: anota qué reevaluar en las alarmas. Si falla, no frena el cambio (lo vuelve a mirar el control de la noche).';
revoke execute on function menu.enqueue_alert_check(uuid, text, uuid[], uuid[], uuid[], uuid) from public;

-- Un recálculo de costos terminado: sus recetas y locales, y la factura si el precio vino de una.
create function menu.on_cost_processed()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform menu.enqueue_alert_check(
    new.group_id, 'cost', new.restaurant_ids, new.recipe_ids, null,
    (select l.invoice_id from costing.price_records p join purchasing.invoice_lines l on l.id = p.invoice_line_id
      where p.id = new.price_record_id));
  return null;
end
$$;
comment on function menu.on_cost_processed() is
  'Interna: cuando la cola de costos termina un pedido, anota el control de alarmas de sus recetas y locales (y la factura, si el precio vino de una).';
revoke execute on function menu.on_cost_processed() from public;
create trigger enqueue_alert_check after update of processed_at on costing.cost_recalc_queue
  for each row when (old.processed_at is null and new.processed_at is not null and new.error is null)
  execute function menu.on_cost_processed();

-- Un precio aprobado (o cargado): los locales donde vale.
create function menu.on_sale_price()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform menu.enqueue_alert_check(new.group_id, 'price',
                                   case when new.restaurant_id is not null then array[new.restaurant_id] end,
                                   null, array[new.menu_item_id]);
  return null;
end
$$;
comment on function menu.on_sale_price() is 'Interna: un precio de carta nuevo anota el control de alarmas de ese plato.';
revoke execute on function menu.on_sale_price() from public;
create trigger enqueue_alert_check after insert on menu.sale_prices
  for each row execute function menu.on_sale_price();

-- Una política, las condiciones de un canal o un plato que cambian.
create function menu.on_alert_inputs()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_table_name = 'pricing_policies' then
    perform menu.enqueue_alert_check(new.group_id, 'policy',
                                     case when new.restaurant_id is not null then array[new.restaurant_id] end, null,
                                     case when new.menu_item_id is not null then array[new.menu_item_id] end);
  elsif tg_table_name = 'channel_terms' then
    perform menu.enqueue_alert_check(new.group_id, 'terms', array[new.restaurant_id]);
  elsif tg_table_name = 'menu_items' then
    perform menu.enqueue_alert_check(new.group_id, 'item', null, null, array[new.id]);
  end if;
  return null;
end
$$;
comment on function menu.on_alert_inputs() is
  'Interna: una política, las condiciones de un canal o el estado de un plato que cambian anotan el control de alarmas.';
revoke execute on function menu.on_alert_inputs() from public;
create trigger enqueue_alert_check after insert or update on menu.pricing_policies
  for each row execute function menu.on_alert_inputs();
create trigger enqueue_alert_check after insert on menu.channel_terms
  for each row execute function menu.on_alert_inputs();
create trigger enqueue_alert_check after update of status, deleted_at on menu.menu_items
  for each row when (old.status is distinct from new.status or old.deleted_at is distinct from new.deleted_at)
  execute function menu.on_alert_inputs();

-- Cada minuto: junta lo pendiente por grupo, lo evalúa una sola vez y manda los avisos de factura.
create function menu.process_alert_queue(p_limit integer default 500)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  g       record;
  q       record;
  v_items uuid[];
  v_done  integer := 0;
begin
  if not pg_try_advisory_xact_lock(hashtext('menu.process_alert_queue')) then
    return 0;
  end if;
  for g in
    with pending as (
      select x.* from menu.alert_queue x
       where x.processed_at is null and x.attempts < 3
       order by x.entry_number limit p_limit)
    select p.group_id, array_agg(p.id) as ids,
           case when not bool_or(p.restaurant_ids is null)
                then (select array_agg(distinct y) from pending o cross join lateral unnest(o.restaurant_ids) y
                       where o.group_id = p.group_id) end as restaurant_ids,
           bool_or(p.recipe_ids is null and p.menu_item_ids is null) as all_items,
           (select array_agg(distinct y) from pending o cross join lateral unnest(o.recipe_ids) y
             where o.group_id = p.group_id) as recipe_ids,
           (select array_agg(distinct y) from pending o cross join lateral unnest(o.menu_item_ids) y
             where o.group_id = p.group_id) as menu_item_ids
      from pending p
     group by p.group_id
  loop
    begin
      -- Primero el aviso de cada factura (contra las alarmas de antes: los platos que pasaron la deriva con ella) y
      -- después el control.
      for q in select x.invoice_id, array_agg(distinct y) as recipe_ids,
                      case when not bool_or(x.restaurant_ids is null)
                           then (select array_agg(distinct z) from menu.alert_queue o
                                  cross join lateral unnest(o.restaurant_ids) z
                                  where o.id = any (g.ids) and o.invoice_id = x.invoice_id) end as restaurant_ids
                 from menu.alert_queue x cross join lateral unnest(x.recipe_ids) y
                where x.id = any (g.ids) and x.invoice_id is not null
                group by x.invoice_id loop
        perform menu.notify_invoice_drift(q.invoice_id, q.recipe_ids, q.restaurant_ids);
      end loop;
      if g.all_items then
        perform menu.evaluate_alerts(g.group_id, g.restaurant_ids, null);
      else
        v_items := array(select menu.items_for_recipes(coalesce(g.recipe_ids, '{}'))
                         union select unnest(coalesce(g.menu_item_ids, '{}')));
        if cardinality(v_items) > 0 then
          perform menu.evaluate_alerts(g.group_id, g.restaurant_ids, v_items);
        end if;
      end if;
      update menu.alert_queue set processed_at = now(), error = null where id = any (g.ids);
      v_done := v_done + cardinality(g.ids);
    exception when others then
      update menu.alert_queue set attempts = attempts + 1, error = left(sqlerrm, 500) where id = any (g.ids);
    end;
  end loop;
  return v_done;
end
$$;
comment on function menu.process_alert_queue(integer) is
  'Trabajo de cada minuto: junta lo pendiente de la cola por grupo, evalúa las alarmas una sola vez (los platos que usan las recetas que cambiaron, o todos) y manda el aviso de cada factura. Si falla, suma un intento y guarda el error.';
revoke execute on function menu.process_alert_queue(integer) from public;

-- Cada noche, después del recálculo diario de costos: todos los platos de todos los grupos.
create function menu.evaluate_all_alerts()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  g       uuid;
  v_count integer := 0;
begin
  for g in select id from org.groups where deleted_at is null loop
    begin
      v_count := v_count + menu.evaluate_alerts(g);
    exception when others then
      raise warning 'Control de alarmas del grupo %: %', g, sqlerrm;
    end;
  end loop;
  return v_count;
end
$$;
comment on function menu.evaluate_all_alerts() is
  'Trabajo de cada noche: el control de alarmas de todos los platos de todos los grupos (las pospuestas que vencieron, los cambios de asignación de recetas y las políticas de otros días).';
revoke execute on function menu.evaluate_all_alerts() from public;

-- ---------------------------------------------------------------------------
-- 9. Los mails: alarmas a las 8:00 e informe semanal
-- ---------------------------------------------------------------------------
alter table purchasing.outbound_messages drop constraint outbound_messages_source_table_check;
alter table purchasing.outbound_messages add constraint outbound_messages_source_table_check
  check (source_table in ('purchase_orders', 'payments', 'payment_orders', 'price_lists', 'menu_alert_digests',
                          'menu_weekly_reports', 'menu_invoice_drift_notices'));
comment on column purchasing.outbound_messages.source_table is
  'Tabla del registro que lo originó: purchase_orders, payments, payment_orders, price_lists (el pedido de la lista nueva), menu_alert_digests (el mail de alarmas de la carta), menu_weekly_reports (el informe semanal) o menu_invoice_drift_notices (el aviso de la factura).';
comment on table purchasing.outbound_messages is
  'Mensajes que el sistema manda desde la cuenta de la empresa: el pedido de la lista nueva a los proveedores (ADR-0072) y los mails de la carta a las personas del grupo (alarmas, informe semanal y aviso de factura, ADR-0076). Las órdenes de compra y de pago quedan en cola (decisión de Joaco). Nunca se mandan desde el usuario de quien pidió.';

-- Lo que el despacho manda: los pedidos de lista y los mails de la carta.
create function purchasing.dispatchable(p_source_table text, p_channel purchasing.channel)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p_channel = 'email'
         and p_source_table in ('price_lists', 'menu_alert_digests', 'menu_weekly_reports', 'menu_invoice_drift_notices')
$$;
comment on function purchasing.dispatchable(text, purchasing.channel) is
  'Interna: si el despacho manda ese tipo de mensaje (los pedidos de lista y los mails de la carta, por correo).';
revoke execute on function purchasing.dispatchable(text, purchasing.channel) from public;

drop index purchasing.outbound_messages_ready_idx;
create index outbound_messages_ready_idx on purchasing.outbound_messages (next_attempt_at)
  where status = 'queued' and deleted_at is null and channel = 'email'
    and source_table in ('price_lists', 'menu_alert_digests', 'menu_weekly_reports', 'menu_invoice_drift_notices');

create or replace function purchasing.trigger_dispatch()
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_url    text;
  v_secret text;
begin
  if not exists (select 1 from purchasing.outbound_messages m
                  where m.status = 'queued' and m.deleted_at is null and m.next_attempt_at <= now()
                    and m.channel = 'email'
                    and m.source_table in ('price_lists', 'menu_alert_digests', 'menu_weekly_reports',
                                           'menu_invoice_drift_notices')) then
    return false;
  end if;
  select decrypted_secret into v_url from vault.decrypted_secrets where name = 'dispatch_url';
  select decrypted_secret into v_secret from vault.decrypted_secrets where name = 'dispatch_secret';
  if v_url is null or v_secret is null then
    return false;
  end if;
  perform net.http_post(url := v_url, body := '{}'::jsonb,
                        headers := jsonb_build_object('content-type', 'application/json',
                                                      'x-dispatch-secret', v_secret),
                        timeout_milliseconds := 30000);
  return true;
end
$$;
comment on function purchasing.trigger_dispatch() is
  'Trabajo cada 10 minutos: si hay mails para mandar (pedidos de lista o mails de la carta) y el ambiente tiene en Vault dispatch_url y dispatch_secret, llama a la función de envío (dispatch-messages). Si no, no hace nada.';

create or replace function purchasing.next_messages_to_send(p_limit integer default 20)
returns table (id uuid, target text, subject text, body text)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id    uuid;
  v_limit integer;
  v_taken integer;
begin
  -- Un cambio con la clave de servidor declara su motivo y su origen (la función de envío).
  perform core.set_change_context('Envío del pedido de lista', 'edge_function');

  -- a) Lo que ya no corresponde se cancela. Pedido de lista: la lista se reemplazó o se anuló, o el proveedor se dio
  --    de baja, se desactivó o ya no tiene correo. Mail de la carta: la cuenta ya no está activa.
  update purchasing.outbound_messages m
     set status = 'cancelled'
    from purchasing.price_lists l
    join catalog.suppliers s on s.id = l.supplier_id
   where m.source_table = 'price_lists' and m.channel = 'email' and m.status = 'queued' and m.deleted_at is null
     and l.id = m.source_id
     and (l.status <> 'accepted' or l.deleted_at is not null or s.deleted_at is not null or not s.is_active
          or purchasing.price_list_request_email(s.id) is null);
  perform core.set_change_context('Envío de mails de la carta', 'edge_function');
  update purchasing.outbound_messages m
     set status = 'cancelled'
   where m.source_table in ('menu_alert_digests', 'menu_weekly_reports', 'menu_invoice_drift_notices')
     and m.channel = 'email' and m.status = 'queued' and m.deleted_at is null
     -- Son resúmenes del día o de la semana: con más de 48 horas no sirven, y la persona pudo dejar de ver ese local
     -- (por ejemplo, si los mails esperaron en la cola a que se configure el Gmail). Lo de hoy está en la pantalla.
     and (m.created_at < now() - interval '48 hours'
          or not exists (select 1 from core.user_profiles p
                          where lower(p.email) = lower(m.target) and p.status = 'active' and p.deleted_at is null));

  -- b) Si el proveedor cambió el correo, el pedido va al actual.
  perform core.set_change_context('Envío del pedido de lista', 'edge_function');
  update purchasing.outbound_messages m
     set target = purchasing.price_list_request_email(l.supplier_id)
    from purchasing.price_lists l
   where m.source_table = 'price_lists' and m.channel = 'email' and m.status = 'queued' and m.deleted_at is null
     and l.id = m.source_id
     and m.target is distinct from purchasing.price_list_request_email(l.supplier_id);

  -- c) Trabado al quinto intento (la función se cortó antes de marcarlo y venció la reserva): «falló» y, si es un
  --    pedido de lista, aviso a Compras.
  for v_id in
    update purchasing.outbound_messages m
       set status = 'failed', last_error = coalesce(m.last_error, 'El envío se cortó sin respuesta')
     where purchasing.dispatchable(m.source_table, m.channel) and m.status = 'queued' and m.deleted_at is null
       and m.attempts >= 5 and m.next_attempt_at <= now()
    returning m.id
  loop
    if (select o.source_table from purchasing.outbound_messages o where o.id = v_id) = 'price_lists' then
      perform purchasing.notify_request_failed(v_id);
    end if;
  end loop;

  -- d) Toma hasta p_limit y los reserva 10 minutos, sumando el intento: dos corridas no mandan lo mismo. Primero los
  --    pedidos de lista y después los mails de la carta, cada uno con su motivo en la auditoría.
  v_limit := least(greatest(coalesce(p_limit, 20), 1), 50);
  perform core.set_change_context('Envío del pedido de lista', 'edge_function');
  return query
  with picked as (
    select m.id from purchasing.outbound_messages m
     where m.status = 'queued' and m.deleted_at is null and m.next_attempt_at <= now()
       and m.source_table = 'price_lists' and m.channel = 'email' and m.attempts < 5
     order by m.next_attempt_at, m.created_at
     limit v_limit
     for update skip locked)
  update purchasing.outbound_messages m
     set attempts = m.attempts + 1, next_attempt_at = now() + interval '10 minutes'
    from picked
   where m.id = picked.id
  returning m.id, m.target, m.subject, m.body;
  get diagnostics v_taken = row_count;
  if v_taken >= v_limit then
    return;
  end if;
  perform core.set_change_context('Envío de mails de la carta', 'edge_function');
  return query
  with picked as (
    select m.id from purchasing.outbound_messages m
     where m.status = 'queued' and m.deleted_at is null and m.next_attempt_at <= now()
       and m.channel = 'email'
       and m.source_table in ('menu_alert_digests', 'menu_weekly_reports', 'menu_invoice_drift_notices')
       and m.attempts < 5
     order by m.next_attempt_at, m.created_at
     limit v_limit - v_taken
     for update skip locked)
  update purchasing.outbound_messages m
     set attempts = m.attempts + 1, next_attempt_at = now() + interval '10 minutes'
    from picked
   where m.id = picked.id
  returning m.id, m.target, m.subject, m.body;
end
$$;
comment on function purchasing.next_messages_to_send(integer) is
  'Para la función de envío (clave de servicio): cancela lo que ya no corresponde (pedidos de lista de una lista reemplazada o de un proveedor sin correo; mails de la carta a una cuenta que ya no está activa), lleva los pedidos al correo actual del proveedor, pasa a «falló» lo trabado al quinto intento y toma hasta p_limit mails listos (pedidos de lista y mails de la carta), sumando el intento y reservándolos 10 minutos. Las órdenes de compra y de pago no salen (decisión de Joaco).';

create or replace function purchasing.mark_message(p_id uuid, p_sent boolean, p_error text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_m purchasing.outbound_messages;
begin
  select * into v_m from purchasing.outbound_messages where id = p_id and deleted_at is null for update;
  -- Solo lo que el despacho manda y reservó (las órdenes de compra no salen).
  if v_m.id is null or v_m.status <> 'queued' or not purchasing.dispatchable(v_m.source_table, v_m.channel)
     or v_m.attempts = 0 then
    return jsonb_build_object('result', 'ignored');
  end if;
  perform core.set_change_context(case when v_m.source_table = 'price_lists' then 'Envío del pedido de lista'
                                       else 'Envío de mails de la carta' end, 'edge_function');
  if coalesce(p_sent, false) then
    update purchasing.outbound_messages
       set status = 'sent', sent_at = now(), last_error = null
     where id = v_m.id;
    return jsonb_build_object('result', 'applied', 'status', 'sent');
  end if;
  if v_m.attempts >= 5 then
    update purchasing.outbound_messages
       set status = 'failed', last_error = left(nullif(btrim(p_error), ''), 300)
     where id = v_m.id;
    if v_m.source_table = 'price_lists' then
      perform purchasing.notify_request_failed(v_m.id);
    end if;
    return jsonb_build_object('result', 'applied', 'status', 'failed');
  end if;
  update purchasing.outbound_messages
     set last_error = left(nullif(btrim(p_error), ''), 300),
         next_attempt_at = now() + case v_m.attempts when 1 then interval '15 minutes' when 2 then interval '1 hour'
                                                     when 3 then interval '6 hours' else interval '24 hours' end
   where id = v_m.id;
  return jsonb_build_object('result', 'applied', 'status', 'queued');
end
$$;
comment on function purchasing.mark_message(uuid, boolean, text) is
  'Para la función de envío (clave de servicio): marca un mail reservado (pedido de lista o mail de la carta) como enviado, o guarda el error (corto, sin datos de la cuenta) y programa el próximo intento; al quinto queda «falló» y, si es un pedido de lista, avisa a Compras. Lo demás lo ignora.';

-- El mail de alarmas de las 8:00: por persona, lo nuevo o lo que cambió (más de 2 puntos) o lleva 7 días sin
-- mandarse; hasta 5 rojas y 5 amarillas, y el resto queda en la bandeja.
create function menu.deliver_alerts()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  u        record;
  v_digest uuid;
  v_reds   jsonb;
  v_yellow jsonb;
  v_more   integer;
  v_body   text;
  v_count  integer := 0;
begin
  perform core.set_change_context('Mail diario de alarmas de la carta', 'maintenance');
  for u in
    with due as (
      select a.*, x.user_id
        from menu.alerts a
       cross join lateral menu.alert_recipients(a.restaurant_id, menu.alert_audience(a.kind)) x(user_id)
       where a.deleted_at is null and a.status in ('open', 'seen', 'assigned')
         and not exists (select 1 from menu.alert_deliveries d
                          where d.alert_id = a.id and d.user_id = x.user_id
                            and d.created_at > now() - interval '7 days'
                            and not menu.alert_value_moved(a.value_unit, d.observed_margin_value,
                                                           a.observed_margin_value, a.threshold_margin_value)
                            and d.created_at = (select max(d2.created_at) from menu.alert_deliveries d2
                                                 where d2.alert_id = a.id and d2.user_id = x.user_id)))
    select d.user_id, d.group_id, p.email,
           array_agg(d.id order by d.priority desc) filter (where d.severity = 'red') as reds,
           array_agg(d.id order by d.priority desc) filter (where d.severity <> 'red') as others
      from due d
      join core.user_profiles p on p.id = d.user_id and p.status = 'active' and p.deleted_at is null
     group by d.user_id, d.group_id, p.email
  loop
    -- Si falla el mail de una persona, los demás salen igual.
    begin
    v_digest := gen_random_uuid();
    select coalesce(jsonb_agg(x.id), '[]'::jsonb) into v_reds from unnest(u.reds[1:5]) x(id);
    select coalesce(jsonb_agg(x.id), '[]'::jsonb) into v_yellow from unnest(u.others[1:5]) x(id);
    v_more := greatest(coalesce(cardinality(u.reds), 0) - 5, 0) + greatest(coalesce(cardinality(u.others), 0) - 5, 0);
    v_body := (select string_agg(format('• %s — %s (%s). %s %s', menu.alert_kind_label(a.kind), i.display_name,
                                        r.name, a.summary, coalesce(a.suggested_action, '')),
                                 E'\n' order by a.priority desc)
                 from menu.alerts a join menu.menu_items i on i.id = a.menu_item_id
                 join org.restaurants r on r.id = a.restaurant_id
                where a.id in (select (j #>> '{}')::uuid from jsonb_array_elements(v_reds) j));
    v_body := concat_ws(E'\n\n',
      case when v_body is not null then 'Críticas:' || E'\n' || v_body end,
      (select 'Para mirar:' || E'\n'
              || string_agg(format('• %s — %s (%s). %s', menu.alert_kind_label(a.kind), i.display_name, r.name,
                                   a.summary), E'\n' order by a.priority desc)
         from menu.alerts a join menu.menu_items i on i.id = a.menu_item_id
         join org.restaurants r on r.id = a.restaurant_id
        where a.id in (select (j #>> '{}')::uuid from jsonb_array_elements(v_yellow) j)),
      case when v_more > 0 then format('Y %s más en la bandeja de Alarmas.', v_more) end,
      'Sin ventas todavía: la plata es por plato vendido. Todas están en Precios y Carta → Alarmas.');
    insert into purchasing.outbound_messages (group_id, channel, target, subject, body, source_table, source_id)
    values (u.group_id, 'email', u.email,
            left(format('Alarmas de la carta: %s %s', coalesce(cardinality(u.reds), 0),
                        case when coalesce(cardinality(u.reds), 0) = 1 then 'crítica' else 'críticas' end), 200),
            left(v_body, 8000), 'menu_alert_digests', v_digest);
    insert into menu.alert_deliveries (group_id, alert_id, user_id, digest_id, observed_margin_value)
    select a.group_id, a.id, u.user_id, v_digest, a.observed_margin_value
      from menu.alerts a
     where a.id in (select (j #>> '{}')::uuid from jsonb_array_elements(v_reds || v_yellow) j);
    v_count := v_count + 1;
    exception when others then
      raise warning 'Mail de alarmas de la carta de %: %', u.user_id, sqlerrm;
    end;
  end loop;
  return v_count;
end
$$;
comment on function menu.deliver_alerts() is
  'Trabajo de las 8:00 (Argentina): un mail por persona con las alarmas nuevas, las que cambiaron más de 2 puntos o las que llevan 7 días sin mandarse: hasta 5 críticas y 5 para mirar, ordenadas por prioridad; el resto queda en la bandeja. Sin nada para mandar, no sale mail.';
revoke execute on function menu.deliver_alerts() from public;

-- El informe semanal de una persona (C1, plantilla fija, sin IA): una sección por cada local que ve con márgenes.
create function menu.weekly_report_text(p_user_id uuid, p_week_start date)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r        record;
  v_rows   record;
  v_alerts text;
  v_off    text;
  v_acts   text;
  v_open   integer;
  v_out    text := '';
begin
  for r in
    select x.id, x.name, x.group_id, b.name as brand
      from org.restaurants x join org.brands b on b.id = x.brand_id
     where x.deleted_at is null
       and p_user_id in (select menu.alert_recipients(x.id, array['general_management', 'brand_director',
                                                                     'restaurant_manager']))
     order by b.name, x.name
  loop
    select count(*) as total,
           count(*) filter (where e.cost_value is null or e.reliability = 'incomplete') as no_cost,
           count(*) filter (where e.sale_price_id is null) as no_price,
           count(*) filter (where e.max_food_cost_rate is not null or e.min_margin_amount is not null) as with_policy,
           count(*) filter (where (e.max_food_cost_rate is not null and e.food_cost_rate > e.max_food_cost_rate)
                               or (e.min_margin_amount is not null and e.net_margin < e.min_margin_amount)) as off_policy,
           sum(e.cost_value) filter (where e.cost_value is not null and e.net_value > 0
                                       and e.reliability <> 'incomplete')
           / nullif(sum(e.net_value) filter (where e.cost_value is not null and e.net_value > 0
                                               and e.reliability <> 'incomplete'), 0) as food_cost
      into v_rows
      from menu.menu_items i
     cross join lateral menu.item_economics(i.id, r.id, menu.base_channel(r.group_id), recipes.today()) e
     where i.brand_id = (select brand_id from org.restaurants where id = r.id) and i.deleted_at is null
       and i.status <> 'retired' and menu.sold_in(i.recipe_id, r.id);
    select string_agg(format('• %s — %s: %s', menu.alert_kind_label(a.kind), i.display_name, a.summary), E'\n'
                      order by a.priority desc)
      into v_alerts
      from (select * from menu.alerts where restaurant_id = r.id and status <> 'resolved' and deleted_at is null
             order by priority desc limit 5) a
      join menu.menu_items i on i.id = a.menu_item_id;
    select string_agg(i.display_name, ', ' order by i.display_name) into v_off
      from menu.menu_items i
     where i.id in (select a.menu_item_id from menu.alerts a
                     where a.restaurant_id = r.id and a.status <> 'resolved' and a.deleted_at is null
                       and a.kind in ('food_cost_high', 'margin_below_floor'));
    -- Las 3 acciones: la más urgente de cada uno de los 3 platos más urgentes.
    select string_agg(format('%s. %s (%s)', n, x.suggested_action, x.display_name), E'\n' order by n)
      into v_acts
      from (select row_number() over (order by y.priority desc, y.display_name) as n, y.suggested_action, y.display_name
              from (select distinct on (a.menu_item_id) a.priority, a.suggested_action, i.display_name
                      from menu.alerts a join menu.menu_items i on i.id = a.menu_item_id
                     where a.restaurant_id = r.id and a.status <> 'resolved' and a.deleted_at is null
                       and a.suggested_action is not null
                     order by a.menu_item_id, a.priority desc) y
             order by y.priority desc, y.display_name limit 3) x;
    select count(*) into v_open from menu.alerts a
     where a.restaurant_id = r.id and a.status <> 'resolved' and a.deleted_at is null;
    v_out := v_out || format(
      E'%s (%s)\nCobertura: %s platos en la carta; %s sin costo confiable; %s sin precio. Ventas: sin ventas todavía (llegan con TapTapChef).\nFood cost teórico (sin ventas, cada plato pesa igual): %s.\nFuera de política: %s.\n\nAlarmas abiertas (%s)%s\n%s\n\nPlatos fuera de política: %s\n\nLas 3 acciones de la semana:\n%s\n\n',
      r.name, r.brand, v_rows.total, v_rows.no_cost, v_rows.no_price,
      coalesce(menu.rate_text(v_rows.food_cost), 'sin datos'),
      case when v_rows.with_policy = 0 then 'sin política cargada'
           else format('%s de %s platos con política', v_rows.off_policy, v_rows.with_policy) end,
      v_open, case when v_open > 5 then ', las 5 más urgentes:' else ':' end,
      coalesce(v_alerts, 'Ninguna.'), coalesce(v_off, 'ninguno'), coalesce(v_acts, 'Nada pendiente.'));
  end loop;
  if v_out = '' then
    return null;
  end if;
  return format(E'Informe semanal de la carta. Semana del %s al %s. Datos al %s.\n\n',
                to_char(p_week_start, 'DD/MM'), to_char(p_week_start + 6, 'DD/MM/YYYY'),
                to_char(now() at time zone 'America/Argentina/Buenos_Aires', 'DD/MM/YYYY HH24:MI'))
         || v_out || 'Las alarmas están en Precios y Carta → Alarmas.';
end
$$;
comment on function menu.weekly_report_text(uuid, date) is
  'Interna: el informe semanal de una persona (C1 del documento de Soy, plantilla fija, sin IA): por cada local que ve con márgenes como Dirección, Director de Marca o Gerente, la cobertura de datos, el food cost teórico, los platos fuera de política, las alarmas abiertas por prioridad y las 3 acciones de la semana. Lleva la fecha de los datos. Sin locales, vacío.';
revoke execute on function menu.weekly_report_text(uuid, date) from public;

-- Los lunes a las 8:00: el informe de la semana cerrada a cada persona, una sola vez por semana.
create function menu.send_weekly_reports(p_week_start date default null)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_week  date := coalesce(p_week_start, date_trunc('week', recipes.today())::date - 7);
  u       record;
  v_body  text;
  v_id    uuid;
  v_count integer := 0;
begin
  if extract(isodow from v_week) <> 1 then
    raise exception 'La semana del informe empieza un lunes.' using errcode = '23514';
  end if;
  perform core.set_change_context('Informe semanal de la carta', 'maintenance');
  -- Una vez por persona (el informe junta todos sus locales); si falla el de una, los demás salen igual.
  for u in
    select distinct on (x.user_id) x.user_id, r.group_id, p.email
      from org.restaurants r
     cross join lateral menu.alert_recipients(r.id, array['general_management', 'brand_director',
                                                           'restaurant_manager']) x(user_id)
      join core.user_profiles p on p.id = x.user_id and p.status = 'active' and p.deleted_at is null
     where r.deleted_at is null
       and not exists (select 1 from menu.weekly_report_deliveries d where d.user_id = x.user_id and d.week_start = v_week)
     order by x.user_id, r.group_id
  loop
    begin
    v_body := menu.weekly_report_text(u.user_id, v_week);
    continue when v_body is null;
    insert into menu.weekly_report_deliveries (group_id, user_id, week_start) values (u.group_id, u.user_id, v_week)
    returning id into v_id;
    insert into purchasing.outbound_messages (group_id, channel, target, subject, body, source_table, source_id)
    values (u.group_id, 'email', u.email,
            format('Informe semanal de la carta: semana del %s', to_char(v_week, 'DD/MM')), left(v_body, 8000),
            'menu_weekly_reports', v_id);
    insert into core.notifications (recipient_user_id, group_id, kind, title, body, link)
    values (u.user_id, u.group_id, 'menu_weekly_report',
            format('Salió el informe semanal de la carta (semana del %s)', to_char(v_week, 'DD/MM')),
            'Te llegó por mail. Lo de hoy, en el Inicio de Precios y Carta.', '/precios-y-carta');
    v_count := v_count + 1;
    exception when others then
      raise warning 'Informe semanal de la carta de %: %', u.user_id, sqlerrm;
    end;
  end loop;
  return v_count;
end
$$;
comment on function menu.send_weekly_reports(date) is
  'Trabajo de los lunes a las 8:00 (Argentina): el informe semanal de la carta (semana cerrada, de lunes a domingo) a cada persona de Dirección, Director de Marca o Gerente que ve márgenes, por mail y con un aviso. Una sola vez por persona y semana.';
revoke execute on function menu.send_weekly_reports(date) from public;

-- ---------------------------------------------------------------------------
-- 10. Lo que usan las pantallas
-- ---------------------------------------------------------------------------
-- La bandeja: las alarmas de un local (o de todos los locales que la sesión ve con márgenes).
create function menu.alerts_list(p_restaurant_id uuid default null, p_include_resolved boolean default false)
returns table (id uuid, restaurant_id uuid, restaurant_name text, menu_item_id uuid, item_name text, channel_id uuid,
               channel_name text, kind menu.alert_kind, kind_label text, severity menu.alert_severity,
               status menu.alert_status, value_unit text, observed_margin_value numeric, threshold_margin_value numeric,
               per_unit_amount numeric, monthly_impact_amount numeric, priority numeric,
               cost_reliability costing.cost_reliability, summary text, suggested_action text,
               suggested_list_value numeric, audience text, assignee_id uuid, assignee_name text,
               snoozed_until timestamptz, status_reason text, opened_at timestamptz, resolved_at timestamptz,
               can_manage boolean)
language sql
stable
security definer
set search_path = ''
as $$
  -- Los permisos se calculan una vez por local, no por fila (como la política de RLS de menu.alerts).
  with seen as (
    select x.id from core.permitted_restaurant_ids('menu.view_margins') x(id)
     where x.id in (select core.permitted_restaurant_ids('recipes.view_costs'))
       and (p_restaurant_id is null or x.id = p_restaurant_id)),
  managed as (select core.permitted_restaurant_ids('menu.manage_alerts') as id)
  select a.id, a.restaurant_id, r.name, a.menu_item_id, i.display_name, a.channel_id, ch.name, a.kind,
         menu.alert_kind_label(a.kind), a.severity, a.status, a.value_unit, a.observed_margin_value,
         a.threshold_margin_value, a.per_unit_amount, a.monthly_impact_amount, a.priority, a.cost_reliability,
         a.summary, a.suggested_action, a.suggested_list_value,
         case menu.alert_audience(a.kind)::text
           when '{executive_chef,restaurant_manager}' then 'Chef y Gerente'
           when '{executive_chef}' then 'Chef'
           when '{restaurant_manager}' then 'Gerente'
           else 'Dirección' end,
         a.assignee_id, nullif(btrim(concat_ws(' ', u.first_name, u.last_name)), ''), a.snoozed_until, a.status_reason,
         a.opened_at, a.resolved_at, a.restaurant_id in (select m.id from managed m)
    from menu.alerts a
    join seen s on s.id = a.restaurant_id
    join org.restaurants r on r.id = a.restaurant_id
    join menu.menu_items i on i.id = a.menu_item_id
    left join menu.sales_channels ch on ch.id = a.channel_id
    left join core.user_profiles u on u.id = a.assignee_id
   where a.deleted_at is null
     and (p_include_resolved or a.status <> 'resolved' or a.resolved_at > now() - interval '30 days')
   order by (a.status = 'resolved'), a.priority desc, a.opened_at
   limit 500
$$;
comment on function menu.alerts_list(uuid, boolean) is
  'Para la pestaña Alarmas y el Inicio: las alarmas de un local (vacío: todos los que la sesión ve con márgenes y costos), priorizadas, con el plato, el canal, quién actúa, a quién se asignó y si la sesión puede gestionarlas. Las resueltas, solo las de los últimos 30 días.';
revoke execute on function menu.alerts_list(uuid, boolean) from public;
grant execute on function menu.alerts_list(uuid, boolean) to authenticated;

-- A quién se le puede asignar una alarma: quienes gestionan alarmas en ese local.
create function menu.alert_assignees(p_restaurant_id uuid)
returns table (user_id uuid, name text)
language sql
stable
security definer
set search_path = ''
as $$
  select p.id, coalesce(nullif(btrim(concat_ws(' ', p.first_name, p.last_name)), ''), p.email)
    from org.restaurants r
    join core.user_memberships m on m.group_id = r.group_id and m.deleted_at is null
                                and m.starts_at <= now() and (m.ends_at is null or m.ends_at > now())
    join core.user_profiles p on p.id = m.user_id and p.status = 'active' and p.deleted_at is null
   where r.id = p_restaurant_id and core.has_permission('menu.manage_alerts', p_restaurant_id)
     and core.user_has_permission_for_scope(p.id, 'menu.manage_alerts', 'restaurant', r.group_id, r.brand_id, r.id)
     and core.user_has_permission_for_scope(p.id, 'menu.view_margins', 'restaurant', r.group_id, r.brand_id, r.id)
     and core.user_has_permission_for_scope(p.id, 'recipes.view_costs', 'restaurant', r.group_id, r.brand_id, r.id)
   order by 2
$$;
comment on function menu.alert_assignees(uuid) is
  'Para asignar una alarma: las personas que gestionan alarmas en ese local y la ven (márgenes y costos ahí). Vacío si la sesión no las gestiona ahí.';
revoke execute on function menu.alert_assignees(uuid) from public;
grant execute on function menu.alert_assignees(uuid) to authenticated;

-- Reconocer, asignar, posponer o cerrar una alarma: con permiso en el local y motivo.
create function menu.set_alert_status(p_alert_id uuid, p_status menu.alert_status, p_reason text,
                                      p_snoozed_until timestamptz default null, p_assignee_id uuid default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  a     menu.alerts;
  r     org.restaurants;
  v_me  uuid := core.current_actor_id();
begin
  select * into a from menu.alerts where id = p_alert_id and deleted_at is null for update;
  if a.id is null then
    raise exception 'La alarma no existe.' using errcode = 'P0002';
  end if;
  if not core.has_permission('menu.manage_alerts', a.restaurant_id) or not menu.can_see_margins(a.restaurant_id) then
    return core.deny('menu.set_alert_status', 'No tenés permiso para gestionar las alarmas de este local.', null,
                     jsonb_build_object('alert_id', a.id), a.group_id, a.brand_id, a.restaurant_id);
  end if;
  if p_reason is null or length(btrim(p_reason)) < 3 then
    raise exception 'Escribí el motivo.' using errcode = '22023';
  end if;
  if a.status = 'resolved' then
    raise exception 'La alarma ya está resuelta.' using errcode = '22023';
  end if;
  if p_status = 'open' then
    raise exception 'Una alarma se abre sola: se puede reconocer, asignar, posponer o cerrar.' using errcode = '22023';
  end if;
  if p_status = 'snoozed' and (p_snoozed_until is null or p_snoozed_until <= now()
                               or p_snoozed_until > now() + interval '90 days') then
    raise exception 'Elegí hasta cuándo posponerla (hasta 90 días).' using errcode = '22023';
  end if;
  if p_status = 'assigned' then
    select * into r from org.restaurants where id = a.restaurant_id;
    -- Quien la recibe tiene que poder gestionarla y verla (márgenes y costos en el local).
    if p_assignee_id is null
       or not core.user_has_permission_for_scope(p_assignee_id, 'menu.manage_alerts', 'restaurant', r.group_id,
                                                 r.brand_id, r.id)
       or not core.user_has_permission_for_scope(p_assignee_id, 'menu.view_margins', 'restaurant', r.group_id,
                                                 r.brand_id, r.id)
       or not core.user_has_permission_for_scope(p_assignee_id, 'recipes.view_costs', 'restaurant', r.group_id,
                                                 r.brand_id, r.id) then
      raise exception 'Elegí a alguien que gestione las alarmas de este local.' using errcode = '22023';
    end if;
  end if;
  perform core.set_change_context(btrim(p_reason), 'manual');
  update menu.alerts
     set status = p_status,
         assignee_id = case when p_status = 'assigned' then p_assignee_id else assignee_id end,
         snoozed_until = case when p_status = 'snoozed' then p_snoozed_until end,
         resolved_at = case when p_status = 'resolved' then now() end,
         resolution = case when p_status = 'resolved' then 'manual' end,
         status_reason = left(btrim(p_reason), 300)
   where id = a.id;
  insert into menu.alert_events (group_id, alert_id, status, severity, observed_margin_value, reason)
  values (a.group_id, a.id, p_status, a.severity, a.observed_margin_value, left(btrim(p_reason), 300));
  -- Decisión de Joaco (2026-12-02): si la pospone o la cierra alguien que no es de quien actúa en ese tipo (por
  -- ejemplo, el Gerente una de Dirección), a quienes actúan les llega a la campana, con el motivo: no frena a nadie y
  -- nadie se entera tarde.
  if p_status in ('snoozed', 'resolved')
     and not exists (select 1 from menu.alert_recipients(a.restaurant_id, menu.alert_audience(a.kind)) x(id)
                      where x.id = v_me) then
    insert into core.notifications (recipient_user_id, group_id, kind, title, body, link)
    select x.id, a.group_id, 'menu_alert',
           left(format('%s %s: %s', coalesce(nullif(btrim(concat_ws(' ', p.first_name, p.last_name)), ''), 'Alguien'),
                       case p_status when 'snoozed' then 'pospuso' else 'cerró' end,
                       menu.alert_kind_label(a.kind) || ' de ' || i.display_name), 200),
           left(format('%s. %s Motivo: %s', rs.name,
                       case when p_status = 'snoozed'
                            then format('Hasta el %s.', to_char(p_snoozed_until at time zone 'America/Argentina/Buenos_Aires', 'DD/MM/YYYY'))
                            else 'Vuelve a abrirse a los 7 días si sigue fallando.' end,
                       btrim(p_reason)), 500),
           format('/precios-y-carta/alarmas?local=%s&alarma=%s&estado=%s', a.restaurant_id, a.id,
                  case p_status when 'snoozed' then 'pospuestas' else 'resueltas' end)
      from menu.alert_recipients(a.restaurant_id, menu.alert_audience(a.kind)) x(id)
      join menu.menu_items i on i.id = a.menu_item_id
      join org.restaurants rs on rs.id = a.restaurant_id
      left join core.user_profiles p on p.id = v_me;
  end if;
  return jsonb_build_object('result', 'applied', 'status', p_status);
end
$$;
comment on function menu.set_alert_status(uuid, menu.alert_status, text, timestamptz, uuid) is
  'Reconocer, asignar (a quien gestiona alarmas en el local), posponer (hasta 90 días) o cerrar una alarma, con motivo y auditoría. Pide menu.manage_alerts y ver márgenes en el local. Una cerrada a mano que sigue fallando vuelve a abrirse a los 7 días. Si la pospone o la cierra alguien que no es de quien actúa en ese tipo, les avisa a ellos en la campana, con el motivo.';
revoke execute on function menu.set_alert_status(uuid, menu.alert_status, text, timestamptz, uuid) from public;
grant execute on function menu.set_alert_status(uuid, menu.alert_status, text, timestamptz, uuid) to authenticated;

-- El Inicio: el aviso de factura más reciente (7 días) y lo pendiente de aprobar en el local.
create function menu.home_panel(p_restaurant_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_r org.restaurants;
begin
  select * into v_r from org.restaurants where id = p_restaurant_id and deleted_at is null;
  if v_r.id is null or not core.has_permission('menu.view', p_restaurant_id) then
    return null;
  end if;
  return jsonb_build_object(
    'can_see_margins', menu.can_see_margins(p_restaurant_id),
    'can_manage_alerts', core.has_permission('menu.manage_alerts', p_restaurant_id),
    'invoice_notice', case when menu.can_see_margins(p_restaurant_id) then
      (select jsonb_build_object('id', n.id, 'title', n.title, 'created_at', n.created_at,
                                 'item_ids', (select coalesce(jsonb_agg(d -> 'menu_item_id'), '[]'::jsonb)
                                                from jsonb_array_elements(n.detail) d
                                               where d ->> 'restaurant_id' = p_restaurant_id::text))
         from menu.invoice_drift_notices n
        where n.restaurant_id = p_restaurant_id and n.created_at > now() - interval '7 days'
        order by n.created_at desc limit 1) end,
    'pending', (select coalesce(jsonb_agg(jsonb_build_object('batch_id', x.batch_id, 'count', x.n,
                                                             'created_at', x.created_at, 'reason', x.reason)
                                          order by x.created_at desc), '[]'::jsonb)
                  from (select coalesce(q.proposed_changes ->> 'batch_id', q.id::text) as batch_id, count(*) as n,
                               min(q.created_at) as created_at, min(q.reason) as reason
                          from workflow.approval_requests q
                          join workflow.approval_workflows w on w.id = q.workflow_id
                          join menu.menu_items i on i.id = (q.proposed_changes ->> 'menu_item_id')::uuid
                         where w.code = 'menu.approve_price' and q.status = 'pending' and q.deleted_at is null
                           and i.brand_id = v_r.brand_id
                           and (q.restaurant_id is null or q.restaurant_id = p_restaurant_id)
                         group by 1) x));
end
$$;
comment on function menu.home_panel(uuid) is
  'Para el Inicio de Precios y Carta: si la sesión ve márgenes y gestiona alarmas en el local, el aviso de factura más reciente (últimos 7 días, a quien ve márgenes) y los precios del local pendientes de aprobar, por lote.';
revoke execute on function menu.home_panel(uuid) from public;
grant execute on function menu.home_panel(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 11. Tareas programadas (hora UTC: la Argentina es UTC−3)
-- ---------------------------------------------------------------------------
select cron.schedule('grupo-lf-carta-cola-alarmas', '* * * * *', 'select menu.process_alert_queue()');
select cron.schedule('grupo-lf-carta-alarmas', '45 9 * * *', 'select menu.evaluate_all_alerts()');
select cron.schedule('grupo-lf-carta-mail-alarmas', '0 11 * * *', 'select menu.deliver_alerts()');
select cron.schedule('grupo-lf-carta-informe-semanal', '0 11 * * 1', 'select menu.send_weekly_reports()');
