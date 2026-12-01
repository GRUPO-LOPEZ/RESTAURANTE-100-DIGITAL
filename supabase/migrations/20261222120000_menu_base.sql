-- Fase 4, Prompt 1 (ADR-0073, ADR-0074): base del módulo «Precios y Carta» y el motor de márgenes.
--   Platos de carta (una receta de tipo plato + lo comercial), canales y sus condiciones, políticas, precios de carta
--   con aprobación de Dirección General (nunca quien propuso), la foto del costo al fijar el precio por local, los
--   datos del local por mes y el motor: una sola capa de funciones que leen las pantallas, las alarmas y la matriz.
--   Sin pantallas en este PR. Las decisiones P1 a P12 del plan (docs/fases/fase-4-plan.md) están aplicadas.

-- ---------------------------------------------------------------------------
-- 1. Esquema
-- ---------------------------------------------------------------------------
create schema if not exists menu;
comment on schema menu is
  'Precios y Carta (Fase 4, ADR-0073): platos de carta, canales, políticas, precios de carta con aprobación y el motor de márgenes. Lee el costo del Recetario; nunca lo recalcula.';
grant usage on schema menu to authenticated;

-- ---------------------------------------------------------------------------
-- 2. Permisos (solo los que se usan desde este PR; los demás llegan en su prompt)
-- ---------------------------------------------------------------------------
do $$
begin
  perform core.set_change_context('Permisos de Precios y Carta (Fase 4, ADR-0074)', 'maintenance');
  insert into core.permission_modules (code, name, sort_order) values ('menu', 'Precios y Carta', 180);
  insert into core.permissions (code, module, action, name, sort_order, description, is_sensitive) values
    ('menu.view', 'menu', 'view', 'Ver la carta', 10,
     'Ver los platos de carta, su nombre de fantasía, su descripción y su precio de carta.', false),
    ('menu.view_margins', 'menu', 'view_margins', 'Ver márgenes de la carta', 20,
     'Ver el costo, la contribución, el food cost, la deriva y los precios sugeridos de cada plato. Pide además ver costos de recetas en el local.', true),
    ('menu.manage_items', 'menu', 'manage_items', 'Administrar platos de carta', 30,
     'Dar de alta platos de carta, cambiar su nombre de fantasía, su descripción, su estado y sus etiquetas.', false),
    ('menu.propose_prices', 'menu', 'propose_prices', 'Proponer precios de carta', 40,
     'Proponer precios de carta para aprobar. Con un alcance de local, solo la excepción de ese local.', false),
    ('menu.approve_prices', 'menu', 'approve_prices', 'Aprobar precios de carta', 50,
     'Aprobar o rechazar los precios de carta propuestos. Nunca los propios.', true),
    ('menu.manage_policies', 'menu', 'manage_policies', 'Configurar precios y carta', 60,
     'Cargar canales, comisiones, IIBB, políticas por rubro, redondeo y los datos del local por mes.', true);
  insert into core.role_permissions (role_id, permission_id)
  select r.id, p.id
    from (values
      ('general_management', 'menu.view'), ('general_management', 'menu.view_margins'),
      ('general_management', 'menu.manage_items'), ('general_management', 'menu.approve_prices'),
      ('general_management', 'menu.manage_policies'),
      ('brand_director', 'menu.view'), ('brand_director', 'menu.view_margins'),
      ('brand_director', 'menu.manage_items'), ('brand_director', 'menu.propose_prices'),
      ('restaurant_manager', 'menu.view'), ('restaurant_manager', 'menu.view_margins'),
      ('restaurant_manager', 'menu.propose_prices'),
      ('executive_chef', 'menu.view'), ('executive_chef', 'menu.view_margins'),
      ('controller', 'menu.view'), ('controller', 'menu.view_margins'), ('controller', 'menu.manage_items'),
      ('controller', 'menu.propose_prices'), ('controller', 'menu.manage_policies'),
      ('purchasing', 'menu.view'),
      ('auditor', 'menu.view'), ('auditor', 'menu.view_margins'),
      -- Regla G2: quien administra personas tiene los permisos de los roles que administra. El superadmin administra
      -- al Gerente, a Compras y al Auditor.
      ('superadmin', 'menu.view'), ('superadmin', 'menu.view_margins'), ('superadmin', 'menu.propose_prices')
    ) as v (role_code, permission_code)
    join core.roles r on r.code = v.role_code and r.deleted_at is null
    join core.permissions p on p.code = v.permission_code and p.deleted_at is null;
end
$$;

-- ---------------------------------------------------------------------------
-- 3. Tipos
-- ---------------------------------------------------------------------------
create type menu.menu_item_status as enum ('active', 'seasonal', 'trial', 'retired');
comment on type menu.menu_item_status is
  'Estado comercial de un plato de carta: active (activo), seasonal (estacional), trial (en prueba: tiene período de gracia) y retired (dado de baja; no se borra).';
create type menu.menu_tag as enum ('flagship', 'traffic_builder', 'margin_maker', 'complement', 'starter', 'seasonal',
                                   'experimental', 'retire_candidate');
comment on type menu.menu_tag is
  'Función estratégica de un plato: flagship (emblema: nunca se sugiere su baja), traffic_builder (tractor), margin_maker (contribución), complement (complementario), starter (entrada), seasonal (estacional), experimental y retire_candidate (candidato a retiro).';
create type menu.component_kind as enum ('base', 'variant', 'side', 'modifier');
comment on type menu.component_kind is
  'Parte de un combo o menú ejecutivo: base, variant (variante elegible), side (guarnición) y modifier (modificador).';
create type menu.policy_level as enum ('group', 'brand', 'restaurant', 'category', 'item');
comment on type menu.policy_level is
  'Nivel de una política de precios. Gana el más específico que tenga el dato: item (plato) > category (rubro) > restaurant (local) > brand (marca) > group (grupo).';

-- ---------------------------------------------------------------------------
-- 4. Tablas
-- ---------------------------------------------------------------------------
-- Canales de venta del grupo. Salón es la base: un plato sin precio propio en un canal usa el de salón (P12).
create table menu.sales_channels (
  id          uuid primary key default gen_random_uuid(),
  group_id    uuid not null references org.groups (id) on delete restrict,
  code        text not null check (code ~ '^[A-Z][A-Z0-9_]{1,19}$'),
  name        text not null check (length(btrim(name)) between 1 and 60),
  is_base     boolean not null default false,
  sort_order  integer not null default 100,
  created_at  timestamptz not null default now(),
  created_by  uuid references core.actors (id) on delete restrict,
  updated_at  timestamptz not null default now(),
  updated_by  uuid references core.actors (id) on delete restrict,
  deleted_at  timestamptz,
  deleted_by  uuid references core.actors (id) on delete restrict,
  constraint sales_channels_id_group_key unique (id, group_id)
);
create unique index sales_channels_code_key on menu.sales_channels (group_id, code) where deleted_at is null;
create unique index sales_channels_base_key on menu.sales_channels (group_id) where is_base and deleted_at is null;
comment on table menu.sales_channels is
  'Canales de venta del grupo (salón, take away, delivery propio, PedidosYa, Rappi). Salón es la base: un plato sin precio propio en un canal usa el de salón con los costos de ese canal (P12).';
comment on column menu.sales_channels.group_id is 'Grupo.';
comment on column menu.sales_channels.code is 'Código del canal (SALON, PEDIDOSYA…). No cambia.';
comment on column menu.sales_channels.name is 'Nombre visible del canal.';
comment on column menu.sales_channels.is_base is 'Si es el canal base (salón): uno solo por grupo.';
comment on column menu.sales_channels.sort_order is 'Orden en pantalla.';

-- Condiciones de un canal en un local: IIBB, comisiones y packaging, con vigencia. Solo de inserción.
create table menu.channel_terms (
  id                uuid primary key default gen_random_uuid(),
  group_id          uuid not null references org.groups (id) on delete restrict,
  restaurant_id     uuid not null,
  channel_id        uuid not null,
  iibb_rate         numeric(9,6) not null check (iibb_rate >= 0 and iibb_rate < 1),
  payment_fee_rate  numeric(9,6) not null check (payment_fee_rate >= 0 and payment_fee_rate < 1),
  channel_fee_rate  numeric(9,6) not null check (channel_fee_rate >= 0 and channel_fee_rate < 1),
  packaging_amount  numeric(18,4) not null check (packaging_amount >= 0),
  valid_from        date not null,
  entry_number      bigint generated always as identity,
  created_at        timestamptz not null default now(),
  created_by        uuid references core.actors (id) on delete restrict,
  constraint channel_terms_rates_check check (iibb_rate + payment_fee_rate + channel_fee_rate < 1),
  constraint channel_terms_restaurant_fkey foreign key (restaurant_id, group_id)
    references org.restaurants (id, group_id) on delete restrict,
  constraint channel_terms_channel_fkey foreign key (channel_id, group_id)
    references menu.sales_channels (id, group_id) on delete restrict
);
create index channel_terms_lookup_idx on menu.channel_terms (restaurant_id, channel_id, valid_from desc, entry_number desc);
create index channel_terms_channel_idx on menu.channel_terms (channel_id, group_id);
create index channel_terms_group_idx on menu.channel_terms (group_id);
comment on table menu.channel_terms is
  'Condiciones de un canal en un local, con vigencia: IIBB, comisión del medio de pago, comisión del canal y packaging por unidad. Solo de inserción: un cambio es una fila nueva. Sin condiciones, el motor no inventa costos variables (mejora 6).';
comment on column menu.channel_terms.id is 'Identificador.';
comment on column menu.channel_terms.group_id is 'Grupo.';
comment on column menu.channel_terms.restaurant_id is 'Local.';
comment on column menu.channel_terms.channel_id is 'Canal.';
comment on column menu.channel_terms.iibb_rate is 'Alícuota de Ingresos Brutos, como fracción del precio neto (0,03 = 3 %).';
comment on column menu.channel_terms.payment_fee_rate is 'Comisión del medio de pago, como fracción del precio neto.';
comment on column menu.channel_terms.channel_fee_rate is 'Comisión del canal (por ejemplo, la de PedidosYa), como fracción del precio neto.';
comment on column menu.channel_terms.packaging_amount is 'Packaging por unidad vendida en ese canal, en pesos.';
comment on column menu.channel_terms.valid_from is 'Desde cuándo valen estas condiciones.';
comment on column menu.channel_terms.entry_number is 'Orden de carga: entre dos con la misma vigencia, vale la última.';
comment on column menu.channel_terms.created_at is 'Cuándo se cargó (lo pone la base).';
comment on column menu.channel_terms.created_by is 'Quién la cargó (lo pone la base).';

-- Platos de carta: la receta de tipo plato más lo comercial.
create table menu.menu_items (
  id                uuid primary key default gen_random_uuid(),
  group_id          uuid not null references org.groups (id) on delete restrict,
  brand_id          uuid not null,
  recipe_id         uuid not null,
  code              text not null check (code ~ '^[A-Z0-9][A-Z0-9-]{1,29}$'),
  display_name      text not null check (length(btrim(display_name)) between 1 and 120),
  menu_description  text check (menu_description is null or length(menu_description) <= 600),
  status            menu.menu_item_status not null default 'trial',
  listed_on         date not null,
  portion_factor    numeric(9,6) not null default 1 check (portion_factor > 0 and portion_factor <= 20),
  created_at        timestamptz not null default now(),
  created_by        uuid references core.actors (id) on delete restrict,
  updated_at        timestamptz not null default now(),
  updated_by        uuid references core.actors (id) on delete restrict,
  deleted_at        timestamptz,
  deleted_by        uuid references core.actors (id) on delete restrict,
  constraint menu_items_id_group_key unique (id, group_id),
  constraint menu_items_brand_fkey foreign key (brand_id, group_id) references org.brands (id, group_id) on delete restrict,
  constraint menu_items_recipe_fkey foreign key (recipe_id, group_id)
    references recipes.recipes (id, group_id) on delete restrict
);
create unique index menu_items_code_key on menu.menu_items (group_id, code) where deleted_at is null;
create unique index menu_items_name_key on menu.menu_items (brand_id, lower(display_name)) where deleted_at is null;
create index menu_items_brand_idx on menu.menu_items (brand_id, group_id) where deleted_at is null;
create index menu_items_recipe_idx on menu.menu_items (recipe_id, group_id);
create index menu_items_group_idx on menu.menu_items (group_id);
comment on table menu.menu_items is
  'Platos de carta: una receta de tipo plato del Recetario más lo comercial (nombre de fantasía, descripción, estado). Los alérgenos, el sin TACC y la foto salen de la versión publicada de la receta: no se cargan acá. Pertenece a una marca (P11); una marca puede tener dos platos sobre la misma receta, con su factor de porción.';
comment on column menu.menu_items.group_id is 'Grupo.';
comment on column menu.menu_items.brand_id is 'Marca a la que pertenece el plato.';
comment on column menu.menu_items.recipe_id is 'Receta de tipo plato. Su rubro de menú es el del plato.';
comment on column menu.menu_items.code is 'Código automático y correlativo (CAR-PAS-001). No cambia.';
comment on column menu.menu_items.display_name is 'Nombre de fantasía: el de la carta y TapTapChef (el nombre de la receta es el técnico, de cocina).';
comment on column menu.menu_items.menu_description is 'Descripción de carta, la que lee el cliente.';
comment on column menu.menu_items.status is 'Estado comercial.';
comment on column menu.menu_items.listed_on is 'Fecha de alta en la carta: desde ahí corre el período de gracia.';
comment on column menu.menu_items.portion_factor is 'Porción respecto de la receta (1 = una porción; 0,5 = media).';

create table menu.menu_item_tags (
  id            uuid primary key default gen_random_uuid(),
  group_id      uuid not null references org.groups (id) on delete restrict,
  menu_item_id  uuid not null,
  tag           menu.menu_tag not null,
  reason        text check (reason is null or length(reason) <= 300),
  valid_from    date not null,
  valid_to      date,
  created_at    timestamptz not null default now(),
  created_by    uuid references core.actors (id) on delete restrict,
  updated_at    timestamptz not null default now(),
  updated_by    uuid references core.actors (id) on delete restrict,
  deleted_at    timestamptz,
  deleted_by    uuid references core.actors (id) on delete restrict,
  constraint menu_item_tags_dates_check check (valid_to is null or valid_to >= valid_from),
  constraint menu_item_tags_item_fkey foreign key (menu_item_id, group_id)
    references menu.menu_items (id, group_id) on delete restrict
);
create unique index menu_item_tags_open_key on menu.menu_item_tags (menu_item_id, tag)
  where valid_to is null and deleted_at is null;
create index menu_item_tags_group_idx on menu.menu_item_tags (group_id);
comment on table menu.menu_item_tags is
  'Función estratégica de cada plato (emblema, tractor…), con motivo y vigencia. Una etiqueta abierta por plato y tipo; quitarla la cierra (valid_to), no la borra.';
comment on column menu.menu_item_tags.group_id is 'Grupo.';
comment on column menu.menu_item_tags.menu_item_id is 'Plato.';
comment on column menu.menu_item_tags.tag is 'Etiqueta.';
comment on column menu.menu_item_tags.reason is 'Por qué tiene esa función.';
comment on column menu.menu_item_tags.valid_from is 'Desde cuándo.';
comment on column menu.menu_item_tags.valid_to is 'Hasta cuándo (excluido). Vacío si sigue vigente.';

create table menu.menu_item_components (
  id              uuid primary key default gen_random_uuid(),
  group_id        uuid not null references org.groups (id) on delete restrict,
  menu_item_id    uuid not null,
  recipe_id       uuid not null,
  portion_factor  numeric(9,6) not null default 1 check (portion_factor > 0 and portion_factor <= 20),
  kind            menu.component_kind not null default 'base',
  choice_share    numeric(9,6) not null default 1 check (choice_share > 0 and choice_share <= 1),
  created_at      timestamptz not null default now(),
  created_by      uuid references core.actors (id) on delete restrict,
  updated_at      timestamptz not null default now(),
  updated_by      uuid references core.actors (id) on delete restrict,
  deleted_at      timestamptz,
  deleted_by      uuid references core.actors (id) on delete restrict,
  constraint menu_item_components_item_fkey foreign key (menu_item_id, group_id)
    references menu.menu_items (id, group_id) on delete restrict,
  constraint menu_item_components_recipe_fkey foreign key (recipe_id, group_id)
    references recipes.recipes (id, group_id) on delete restrict
);
create index menu_item_components_item_idx on menu.menu_item_components (menu_item_id, group_id) where deleted_at is null;
create index menu_item_components_recipe_idx on menu.menu_item_components (recipe_id, group_id);
create index menu_item_components_group_idx on menu.menu_item_components (group_id);
comment on table menu.menu_item_components is
  'Partes de un combo o menú ejecutivo. Si un plato tiene partes, su costo es la suma de cada receta por su factor y por la parte de clientes que la elige; si no, es el de su receta.';
comment on column menu.menu_item_components.group_id is 'Grupo.';
comment on column menu.menu_item_components.menu_item_id is 'Plato (combo o menú).';
comment on column menu.menu_item_components.recipe_id is 'Receta de la parte.';
comment on column menu.menu_item_components.portion_factor is 'Porciones de esa receta.';
comment on column menu.menu_item_components.kind is 'Tipo de parte.';
comment on column menu.menu_item_components.choice_share is 'Parte de los clientes que la elige (1 = siempre; 0,4 = el 40 %).';

-- Políticas de precio por nivel: una fila vigente por nivel y canal; se edita y la auditoría guarda la historia.
create table menu.pricing_policies (
  id                     uuid primary key default gen_random_uuid(),
  group_id               uuid not null references org.groups (id) on delete restrict,
  level                  menu.policy_level not null,
  brand_id               uuid,
  restaurant_id          uuid,
  category_id            uuid,
  menu_item_id           uuid,
  channel_id             uuid,
  target_food_cost_rate  numeric(9,6) check (target_food_cost_rate > 0 and target_food_cost_rate < 1),
  max_food_cost_rate     numeric(9,6) check (max_food_cost_rate > 0 and max_food_cost_rate < 1),
  min_margin_amount      numeric(18,4) check (min_margin_amount >= 0),
  max_drift_rate         numeric(9,6) check (max_drift_rate > 0 and max_drift_rate < 5),
  grace_days             integer check (grace_days between 0 and 365),
  min_list_value         numeric(18,4) check (min_list_value > 0),
  max_list_value         numeric(18,4) check (max_list_value > 0),
  rounding               text check (rounding in ('00', '50')),
  created_at             timestamptz not null default now(),
  created_by             uuid references core.actors (id) on delete restrict,
  updated_at             timestamptz not null default now(),
  updated_by             uuid references core.actors (id) on delete restrict,
  deleted_at             timestamptz,
  deleted_by             uuid references core.actors (id) on delete restrict,
  constraint pricing_policies_level_check check (
    (level = 'group' and brand_id is null and restaurant_id is null and category_id is null and menu_item_id is null)
    or (level = 'brand' and brand_id is not null and restaurant_id is null and category_id is null and menu_item_id is null)
    or (level = 'restaurant' and restaurant_id is not null and category_id is null and menu_item_id is null)
    or (level = 'category' and category_id is not null and restaurant_id is null and menu_item_id is null)
    or (level = 'item' and menu_item_id is not null and restaurant_id is null and category_id is null)),
  constraint pricing_policies_food_cost_check check (
    target_food_cost_rate is null or max_food_cost_rate is null or max_food_cost_rate >= target_food_cost_rate),
  constraint pricing_policies_range_check check (
    min_list_value is null or max_list_value is null or max_list_value >= min_list_value),
  constraint pricing_policies_brand_fkey foreign key (brand_id, group_id) references org.brands (id, group_id) on delete restrict,
  constraint pricing_policies_restaurant_fkey foreign key (restaurant_id, group_id)
    references org.restaurants (id, group_id) on delete restrict,
  constraint pricing_policies_category_fkey foreign key (category_id, group_id)
    references recipes.recipe_categories (id, group_id) on delete restrict,
  constraint pricing_policies_item_fkey foreign key (menu_item_id, group_id)
    references menu.menu_items (id, group_id) on delete restrict,
  constraint pricing_policies_channel_fkey foreign key (channel_id, group_id)
    references menu.sales_channels (id, group_id) on delete restrict
);
create unique index pricing_policies_target_key on menu.pricing_policies (
  group_id, level, coalesce(brand_id, '00000000-0000-0000-0000-000000000000'::uuid),
  coalesce(restaurant_id, '00000000-0000-0000-0000-000000000000'::uuid),
  coalesce(category_id, '00000000-0000-0000-0000-000000000000'::uuid),
  coalesce(menu_item_id, '00000000-0000-0000-0000-000000000000'::uuid),
  coalesce(channel_id, '00000000-0000-0000-0000-000000000000'::uuid)) where deleted_at is null;
create index pricing_policies_group_idx on menu.pricing_policies (group_id) where deleted_at is null;
create index pricing_policies_brand_idx on menu.pricing_policies (brand_id, group_id);
create index pricing_policies_restaurant_idx on menu.pricing_policies (restaurant_id, group_id);
create index pricing_policies_category_idx on menu.pricing_policies (category_id, group_id);
create index pricing_policies_item_idx on menu.pricing_policies (menu_item_id, group_id);
create index pricing_policies_channel_idx on menu.pricing_policies (channel_id, group_id);
comment on table menu.pricing_policies is
  'Políticas de precio por nivel (grupo, marca, local, rubro o plato) y, si hace falta, por canal. Se resuelven campo por campo: cada dato sale del nivel más específico que lo tenga. Sin política no hay alarmas ni sugeridos: el sistema no inventa valores (mejora 6). Las carga Soy en Configuración.';
comment on column menu.pricing_policies.group_id is 'Grupo.';
comment on column menu.pricing_policies.level is 'Nivel de la política.';
comment on column menu.pricing_policies.brand_id is 'Marca (nivel marca, o un rubro solo de esa marca).';
comment on column menu.pricing_policies.restaurant_id is 'Local (nivel local).';
comment on column menu.pricing_policies.category_id is 'Rubro de menú (nivel rubro).';
comment on column menu.pricing_policies.menu_item_id is 'Plato (nivel plato).';
comment on column menu.pricing_policies.channel_id is 'Canal, si la política es solo para un canal. Vacío: todos.';
comment on column menu.pricing_policies.target_food_cost_rate is 'Food cost objetivo, como fracción (0,28 = 28 %).';
comment on column menu.pricing_policies.max_food_cost_rate is 'Food cost máximo: más arriba, alarma.';
comment on column menu.pricing_policies.min_margin_amount is 'Contribución neta mínima por plato, en pesos.';
comment on column menu.pricing_policies.max_drift_rate is 'Deriva de costo máxima desde que se fijó el precio (0,10 = 10 %).';
comment on column menu.pricing_policies.grace_days is 'Días de gracia de un plato nuevo antes de entrar en la matriz.';
comment on column menu.pricing_policies.min_list_value is 'Precio de carta mínimo (con IVA).';
comment on column menu.pricing_policies.max_list_value is 'Precio de carta máximo (con IVA).';
comment on column menu.pricing_policies.rounding is 'Redondeo del precio sugerido: 00 (a $ 100) o 50 (a $ 50), siempre hacia arriba.';

-- Precios de carta: solo de inserción; entran al aprobarse y valen desde su fecha.
create table menu.sale_prices (
  id             uuid primary key default gen_random_uuid(),
  group_id       uuid not null references org.groups (id) on delete restrict,
  menu_item_id   uuid not null,
  brand_id       uuid not null,
  restaurant_id  uuid,
  channel_id     uuid not null,
  list_value     numeric(18,4) not null check (list_value > 0),
  vat_rate       numeric(6,4) not null check (vat_rate in (0.21, 0.105)),
  valid_from     date not null,
  request_id     uuid references workflow.approval_requests (id) on delete restrict,
  batch_id       uuid,
  entry_number   bigint generated always as identity,
  created_at     timestamptz not null default now(),
  created_by     uuid references core.actors (id) on delete restrict,
  constraint sale_prices_id_group_key unique (id, group_id),
  constraint sale_prices_item_fkey foreign key (menu_item_id, group_id)
    references menu.menu_items (id, group_id) on delete restrict,
  constraint sale_prices_brand_fkey foreign key (brand_id, group_id) references org.brands (id, group_id) on delete restrict,
  constraint sale_prices_restaurant_fkey foreign key (restaurant_id, group_id)
    references org.restaurants (id, group_id) on delete restrict,
  constraint sale_prices_channel_fkey foreign key (channel_id, group_id)
    references menu.sales_channels (id, group_id) on delete restrict
);
create index sale_prices_lookup_idx on menu.sale_prices (menu_item_id, channel_id, valid_from desc, entry_number desc);
create index sale_prices_restaurant_idx on menu.sale_prices (restaurant_id, group_id);
create index sale_prices_brand_idx on menu.sale_prices (brand_id, group_id);
create index sale_prices_channel_idx on menu.sale_prices (channel_id, group_id);
create index sale_prices_request_idx on menu.sale_prices (request_id);
create index sale_prices_group_idx on menu.sale_prices (group_id);
comment on table menu.sale_prices is
  'Precios de carta, con IVA, por plato y canal: de la marca o una excepción de un local. Solo de inserción (caso 13): entran al aprobarse (Dirección General, nunca quien propuso) y valen desde su fecha (caso 11). Se llama list_value y no …_price para que quien no ve costos (Compras) lo vea en el historial (P1).';
comment on column menu.sale_prices.id is 'Identificador.';
comment on column menu.sale_prices.group_id is 'Grupo.';
comment on column menu.sale_prices.menu_item_id is 'Plato.';
comment on column menu.sale_prices.brand_id is 'Marca del plato.';
comment on column menu.sale_prices.restaurant_id is 'Local, si es una excepción de ese local. Vacío: precio de la marca.';
comment on column menu.sale_prices.channel_id is 'Canal.';
comment on column menu.sale_prices.list_value is 'Precio de carta con IVA, el que paga el cliente.';
comment on column menu.sale_prices.vat_rate is 'Alícuota de IVA del plato: 0,21 o 0,105.';
comment on column menu.sale_prices.valid_from is 'Desde cuándo vale.';
comment on column menu.sale_prices.request_id is 'Solicitud de aprobación que lo aplicó.';
comment on column menu.sale_prices.batch_id is 'Lote de precios propuestos juntos (repreciación en planilla).';
comment on column menu.sale_prices.entry_number is 'Orden de carga: entre dos con la misma vigencia, vale el último.';
comment on column menu.sale_prices.created_at is 'Cuándo se aplicó (lo pone la base).';
comment on column menu.sale_prices.created_by is 'Quién lo aprobó (lo pone la base).';

-- El costo al fijar el precio, por local: un precio de marca vale en varios locales con costos distintos.
create table menu.sale_price_costs (
  id                  uuid primary key default gen_random_uuid(),
  group_id            uuid not null references org.groups (id) on delete restrict,
  sale_price_id       uuid not null,
  restaurant_id       uuid not null,
  cost_snapshot_id    uuid references costing.recipe_cost_snapshots (id) on delete restrict,
  cost_at_set_amount  numeric(18,4) check (cost_at_set_amount >= 0),
  reliability         costing.cost_reliability,
  created_at          timestamptz not null default now(),
  created_by          uuid references core.actors (id) on delete restrict,
  constraint sale_price_costs_price_fkey foreign key (sale_price_id, group_id)
    references menu.sale_prices (id, group_id) on delete restrict,
  constraint sale_price_costs_restaurant_fkey foreign key (restaurant_id, group_id)
    references org.restaurants (id, group_id) on delete restrict
);
create unique index sale_price_costs_key on menu.sale_price_costs (sale_price_id, restaurant_id);
create index sale_price_costs_restaurant_idx on menu.sale_price_costs (restaurant_id, group_id);
create index sale_price_costs_snapshot_idx on menu.sale_price_costs (cost_snapshot_id);
create index sale_price_costs_group_idx on menu.sale_price_costs (group_id);
comment on table menu.sale_price_costs is
  'El costo del plato en cada local en el momento en que se aprobó un precio: la base de la deriva (DERIVA_COSTO). Solo de inserción. Un precio de marca deja una fila por cada local donde se vende.';
comment on column menu.sale_price_costs.id is 'Identificador.';
comment on column menu.sale_price_costs.group_id is 'Grupo.';
comment on column menu.sale_price_costs.sale_price_id is 'Precio de carta.';
comment on column menu.sale_price_costs.restaurant_id is 'Local.';
comment on column menu.sale_price_costs.cost_snapshot_id is 'La foto del costo de la receta en ese local en ese momento. Vacía si no había costo calculado.';
comment on column menu.sale_price_costs.cost_at_set_amount is 'Costo del plato por porción al fijar el precio. Vacío si el costo no era confiable (incompleto).';
comment on column menu.sale_price_costs.reliability is 'Confiabilidad de ese costo.';
comment on column menu.sale_price_costs.created_at is 'Cuándo (lo pone la base).';
comment on column menu.sale_price_costs.created_by is 'Quién (lo pone la base).';

-- Datos del local por mes, para la contribución objetivo por cubierto (P6).
create table org.restaurant_month_targets (
  id                    uuid primary key default gen_random_uuid(),
  group_id              uuid not null references org.groups (id) on delete restrict,
  restaurant_id         uuid not null,
  month                 date not null check (extract(day from month) = 1),
  fixed_costs_amount    numeric(18,4) not null check (fixed_costs_amount >= 0),
  expected_covers       integer not null check (expected_covers > 0),
  target_profit_amount  numeric(18,4) not null check (target_profit_amount >= 0),
  created_at            timestamptz not null default now(),
  created_by            uuid references core.actors (id) on delete restrict,
  updated_at            timestamptz not null default now(),
  updated_by            uuid references core.actors (id) on delete restrict,
  deleted_at            timestamptz,
  deleted_by            uuid references core.actors (id) on delete restrict,
  constraint restaurant_month_targets_restaurant_fkey foreign key (restaurant_id, group_id)
    references org.restaurants (id, group_id) on delete restrict
);
create unique index restaurant_month_targets_key on org.restaurant_month_targets (restaurant_id, month)
  where deleted_at is null;
create index restaurant_month_targets_group_idx on org.restaurant_month_targets (group_id);
comment on table org.restaurant_month_targets is
  'Datos de gestión del local por mes: costos fijos, cubiertos esperados y utilidad objetivo. Con ellos sale la contribución objetivo por cubierto = (costos fijos + utilidad) / cubiertos (Fase 4). Los cargan el Controller y quien administra el local (P6).';
comment on column org.restaurant_month_targets.group_id is 'Grupo.';
comment on column org.restaurant_month_targets.restaurant_id is 'Local.';
comment on column org.restaurant_month_targets.month is 'Mes (primer día).';
comment on column org.restaurant_month_targets.fixed_costs_amount is 'Costos fijos del mes (alquiler, sueldos fijos), en pesos.';
comment on column org.restaurant_month_targets.expected_covers is 'Cubiertos esperados en el mes.';
comment on column org.restaurant_month_targets.target_profit_amount is 'Utilidad objetivo del mes, en pesos.';

-- Solo de inserción: completa quién y cuándo, y rechaza cualquier cambio.
create function menu.insert_only()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    new.created_at := now();
    new.created_by := core.current_actor_id();
    return new;
  end if;
  raise exception 'Este registro no se cambia ni se borra: una corrección es un registro nuevo.' using errcode = '42501';
end
$$;
comment on function menu.insert_only() is
  'Interna: las tablas solo de inserción de la carta (precios, costos al fijar, condiciones de canal) completan quién y cuándo, y rechazan update y delete (caso 13).';
revoke execute on function menu.insert_only() from public;

-- Control, auditoría, RLS y comentarios comunes.
do $$
declare
  t text;
begin
  foreach t in array array['sales_channels', 'menu_items', 'menu_item_tags', 'menu_item_components',
                           'pricing_policies'] loop
    execute format('alter table menu.%I enable row level security', t);
    execute format('revoke all on menu.%I from public, anon, authenticated, service_role', t);
    execute format('grant select on menu.%I to authenticated', t);
    execute format(
      'create trigger set_control_columns before insert or update on menu.%I
         for each row execute function core.set_control_columns()', t);
    execute format(
      'create trigger log_change after insert or update or delete on menu.%I
         for each row execute function audit.log_change()', t);
    execute format(
      'create trigger reject_truncate before truncate on menu.%I
         for each statement execute function core.reject_truncate()', t);
    execute format('comment on column menu.%I.id is %L', t, 'Identificador.');
    execute format('comment on column menu.%I.created_at is %L', t, 'Cuándo se creó (lo pone la base).');
    execute format('comment on column menu.%I.created_by is %L', t, 'Quién lo creó (lo pone la base).');
    execute format('comment on column menu.%I.updated_at is %L', t, 'Cuándo se cambió por última vez (lo pone la base).');
    execute format('comment on column menu.%I.updated_by is %L', t, 'Quién lo cambió por última vez (lo pone la base).');
    execute format('comment on column menu.%I.deleted_at is %L', t, 'Cuándo se borró (borrado lógico). Vacío si está vigente.');
    execute format('comment on column menu.%I.deleted_by is %L', t, 'Quién lo borró (lo pone la base).');
  end loop;
  foreach t in array array['channel_terms', 'sale_prices', 'sale_price_costs'] loop
    execute format('alter table menu.%I enable row level security', t);
    execute format('revoke all on menu.%I from public, anon, authenticated, service_role', t);
    execute format('grant select on menu.%I to authenticated', t);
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

alter table org.restaurant_month_targets enable row level security;
revoke all on org.restaurant_month_targets from public, anon, authenticated, service_role;
grant select on org.restaurant_month_targets to authenticated;
create trigger set_control_columns before insert or update on org.restaurant_month_targets
  for each row execute function core.set_control_columns();
create trigger log_change after insert or update or delete on org.restaurant_month_targets
  for each row execute function audit.log_change();
create trigger reject_truncate before truncate on org.restaurant_month_targets
  for each statement execute function core.reject_truncate();
comment on column org.restaurant_month_targets.id is 'Identificador.';
comment on column org.restaurant_month_targets.created_at is 'Cuándo se creó (lo pone la base).';
comment on column org.restaurant_month_targets.created_by is 'Quién lo creó (lo pone la base).';
comment on column org.restaurant_month_targets.updated_at is 'Cuándo se cambió por última vez (lo pone la base).';
comment on column org.restaurant_month_targets.updated_by is 'Quién lo cambió por última vez (lo pone la base).';
comment on column org.restaurant_month_targets.deleted_at is 'Cuándo se borró (borrado lógico). Vacío si está vigente.';
comment on column org.restaurant_month_targets.deleted_by is 'Quién lo borró (lo pone la base).';

-- Marcas que la sesión ve con un permiso: las de su alcance de grupo o marca, y las de sus locales.
create function menu.visible_brand_ids(p_permission text)
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select core.visible_brand_ids(p_permission)
  union
  select r.brand_id from org.restaurants r where r.id in (select core.permitted_restaurant_ids(p_permission))
$$;
comment on function menu.visible_brand_ids(text) is
  'Solo para lectura: marcas que la sesión ve con un permiso, contando las de los locales de su alcance (un Gerente ve la carta de la marca de su local).';
revoke execute on function menu.visible_brand_ids(text) from public;
grant execute on function menu.visible_brand_ids(text) to authenticated;

create policy sales_channels_select on menu.sales_channels for select to authenticated
  using (deleted_at is null and group_id in (select core.visible_group_ids('menu.view')));
create policy channel_terms_select on menu.channel_terms for select to authenticated
  using (restaurant_id in (select core.permitted_restaurant_ids('menu.view')));
create policy menu_items_select on menu.menu_items for select to authenticated
  using (deleted_at is null and brand_id in (select menu.visible_brand_ids('menu.view')));
create policy menu_item_tags_select on menu.menu_item_tags for select to authenticated
  using (deleted_at is null and menu_item_id in (select id from menu.menu_items));
create policy menu_item_components_select on menu.menu_item_components for select to authenticated
  using (deleted_at is null and menu_item_id in (select id from menu.menu_items));
-- Las políticas dicen cuánto tiene que dejar un plato: solo quien ve márgenes.
create policy pricing_policies_select on menu.pricing_policies for select to authenticated
  using (deleted_at is null and group_id in (select core.visible_group_ids('menu.view_margins')));
-- El precio de carta lo ve quien ve la carta (también Compras); la excepción de un local, quien ve ese local.
create policy sale_prices_select on menu.sale_prices for select to authenticated
  using ((restaurant_id is null and brand_id in (select menu.visible_brand_ids('menu.view')))
         or restaurant_id in (select core.permitted_restaurant_ids('menu.view')));
-- El costo al fijar el precio: con márgenes y costos de recetas en el local.
create policy sale_price_costs_select on menu.sale_price_costs for select to authenticated
  using (restaurant_id in (select core.permitted_restaurant_ids('menu.view_margins'))
         and restaurant_id in (select core.permitted_restaurant_ids('recipes.view_costs')));
create policy restaurant_month_targets_select on org.restaurant_month_targets for select to authenticated
  using (deleted_at is null
         and (restaurant_id in (select core.permitted_restaurant_ids('menu.view_margins'))
              or restaurant_id in (select core.permitted_restaurant_ids('org.manage'))));

-- Validación de un plato: la receta es de tipo plato, vigente y está al alcance de la marca.
create function menu.check_menu_item()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_recipe recipes.recipes;
  v_brand  org.brands;
begin
  if tg_op = 'UPDATE' and (new.recipe_id is distinct from old.recipe_id or new.brand_id is distinct from old.brand_id
                           or new.code is distinct from old.code) then
    raise exception 'La receta, la marca y el código de un plato de carta no cambian: se da de alta otro.'
      using errcode = '23514';
  end if;
  select * into v_recipe from recipes.recipes where id = new.recipe_id;
  if v_recipe.id is null or v_recipe.deleted_at is not null or v_recipe.recipe_type <> 'dish' then
    raise exception 'Un plato de carta va sobre una receta de tipo plato vigente.' using errcode = '23514';
  end if;
  select * into v_brand from org.brands where id = new.brand_id;
  if v_recipe.scope_type <> 'group' and v_recipe.brand_id is distinct from new.brand_id then
    raise exception 'La receta no es de la marca % ni de todo el grupo.', v_brand.name using errcode = '23514';
  end if;
  return new;
end
$$;
comment on function menu.check_menu_item() is
  'Interna: un plato de carta va sobre una receta de tipo plato vigente, del grupo o de su marca; la receta, la marca y el código no cambian.';
revoke execute on function menu.check_menu_item() from public;
create trigger check_menu_item before insert or update on menu.menu_items
  for each row execute function menu.check_menu_item();

-- Validación de un precio: el local es de la marca del plato.
create function menu.check_sale_price()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not exists (select 1 from menu.menu_items i where i.id = new.menu_item_id and i.brand_id = new.brand_id) then
    raise exception 'La marca del precio no es la del plato.' using errcode = '23514';
  end if;
  if new.restaurant_id is not null
     and not exists (select 1 from org.restaurants r where r.id = new.restaurant_id and r.brand_id = new.brand_id) then
    raise exception 'El local no es de la marca del plato.' using errcode = '23514';
  end if;
  return new;
end
$$;
comment on function menu.check_sale_price() is 'Interna: el precio es de la marca del plato y, si es de un local, el local es de esa marca.';
revoke execute on function menu.check_sale_price() from public;
create trigger check_sale_price before insert on menu.sale_prices
  for each row execute function menu.check_sale_price();

-- Todo grupo tiene su canal base (Salón): se crea con el grupo.
create function menu.on_group_created()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into menu.sales_channels (group_id, code, name, is_base, sort_order)
  values (new.id, 'SALON', 'Salón', true, 10);
  return null;
end
$$;
comment on function menu.on_group_created() is 'Interna: al crear un grupo se crea su canal base de la carta (Salón).';
revoke execute on function menu.on_group_created() from public;
create trigger create_base_channel after insert on org.groups
  for each row execute function menu.on_group_created();

-- El canal base (Salón) en cada grupo que existe. Los demás canales y sus condiciones los carga Soy.
do $$
begin
  perform core.set_change_context('Canal base de la carta (Fase 4, ADR-0074)', 'maintenance');
  insert into menu.sales_channels (group_id, code, name, is_base, sort_order)
  select g.id, 'SALON', 'Salón', true, 10 from org.groups g where g.deleted_at is null;
end
$$;

-- ---------------------------------------------------------------------------
-- 5. El motor: cuentas puras (las mismas que lib/menu-math.ts)
-- ---------------------------------------------------------------------------
-- Sin «set search_path»: son immutable, invoker, no leen tablas y solo usan operadores de pg_catalog (que se busca
-- siempre primero) y menu.round_list_value con su esquema. Así Postgres las incorpora a la consulta que las llama
-- (inlining): con search_path fijo, 80 platos tardaban 38 ms solo en los sugeridos; sin él, menos de 1 ms.
-- Precio neto, costos variables, MC1, MC2, food cost y markup (sección 8 del documento de Soy; plan, punto 7).
create function menu.margin_math(
  p_list_value     numeric,
  p_vat_rate       numeric,
  p_vat_condition  org.vat_condition,
  p_cost           numeric,
  p_iibb_rate      numeric,
  p_payment_rate   numeric,
  p_channel_rate   numeric,
  p_packaging      numeric
)
returns table (net_value numeric, variable_costs numeric, gross_margin numeric, net_margin numeric,
               food_cost_rate numeric, markup numeric)
language sql
immutable
as $$
  with n as (
    select case when p_list_value is null or p_vat_condition is null then null
                when p_vat_condition = 'registered' then p_list_value / (1 + p_vat_rate)
                else p_list_value end as net),
  v as (
    select n.net,
           case when n.net is null or p_iibb_rate is null or p_payment_rate is null or p_channel_rate is null
                     or p_packaging is null then null
                else n.net * (p_iibb_rate + p_payment_rate + p_channel_rate) + p_packaging end as var
      from n)
  select round(v.net, 4),
         round(v.var, 4),
         round(v.net - p_cost, 4),
         round(v.net - v.var - p_cost, 4),
         case when v.net > 0 and p_cost is not null then round(p_cost / v.net, 6) end,
         case when p_cost > 0 and v.net is not null then round(v.net / p_cost, 4) end
    from v
$$;
comment on function menu.margin_math(numeric, numeric, org.vat_condition, numeric, numeric, numeric, numeric, numeric) is
  'Motor (puro): del precio de carta con IVA, la alícuota del plato, la condición de IVA del local, el costo por porción (sin IVA en un responsable inscripto, con IVA en monotributo o exento, como lo da el Recetario) y las condiciones del canal, devuelve el precio neto, los costos variables, MC1, MC2 (la que decide), el food cost y el markup. Sin dato no hay número: nunca 0.';
revoke execute on function menu.margin_math(numeric, numeric, org.vat_condition, numeric, numeric, numeric, numeric, numeric)
  from public;

-- Redondeo del precio de carta: siempre hacia arriba, para no perder margen (regla 7.5).
create function menu.round_list_value(p_value numeric, p_rounding text)
returns numeric
language sql
immutable
as $$
  select case when p_value is null then null
              when p_rounding = '00' then ceil(p_value / 100) * 100
              when p_rounding = '50' then ceil(p_value / 50) * 50
              else ceil(p_value) end
$$;
comment on function menu.round_list_value(numeric, text) is
  'Motor (puro): redondea un precio de carta hacia arriba, a $ 100 (00), a $ 50 (50) o al peso.';
revoke execute on function menu.round_list_value(numeric, text) from public;

-- Precios sugeridos (regla 7.6 y 7.7): por food cost objetivo, por contribución mínima, para recuperar el margen
-- y el recomendado (el mayor, acotado por el mínimo y el máximo de la política, con el conflicto a la vista).
create function menu.suggested_list_values(
  p_cost            numeric,
  p_vat_rate        numeric,
  p_vat_condition   org.vat_condition,
  p_target_fc       numeric,
  p_min_margin      numeric,
  p_variable_rate   numeric,
  p_packaging       numeric,
  p_cost_at_set     numeric,
  p_net_at_set      numeric,
  p_rounding        text,
  p_min_list_value  numeric,
  p_max_list_value  numeric
)
returns table (by_food_cost numeric, by_margin numeric, to_recover numeric, recommended numeric, conflict text)
language sql
immutable
as $$
  with g as (
    select case when p_vat_condition is null then null
                when p_vat_condition = 'registered' then 1 + p_vat_rate else 1 end as gross),
  s as (
    select menu.round_list_value(case when p_cost > 0 and p_target_fc > 0 then p_cost / p_target_fc * g.gross end,
                                 p_rounding) as by_fc,
           menu.round_list_value(case when p_cost is not null and p_min_margin is not null
                                           and p_variable_rate is not null and p_packaging is not null
                                           and p_variable_rate < 1
                                      then (p_cost + p_min_margin + p_packaging) / (1 - p_variable_rate) * g.gross end,
                                 p_rounding) as by_cm,
           menu.round_list_value(case when p_cost > 0 and p_cost_at_set > 0 and p_net_at_set > 0
                                           and p_cost > p_cost_at_set
                                      then p_cost * p_net_at_set / p_cost_at_set * g.gross end,
                                 p_rounding) as rec
      from g),
  m as (
    select s.*, nullif(greatest(coalesce(s.by_fc, 0), coalesce(s.by_cm, 0), coalesce(s.rec, 0)), 0) as best from s)
  select m.by_fc, m.by_cm, m.rec,
         case when m.best is null then null
              when p_max_list_value is not null and m.best > p_max_list_value then p_max_list_value
              when p_min_list_value is not null and m.best < p_min_list_value then p_min_list_value
              else m.best end,
         case when m.best is not null and p_max_list_value is not null and m.best > p_max_list_value
              then 'La política pide más que el precio máximo: se sugiere el máximo.' end
    from m
$$;
comment on function menu.suggested_list_values(numeric, numeric, org.vat_condition, numeric, numeric, numeric, numeric,
                                                numeric, numeric, text, numeric, numeric) is
  'Motor (puro): precios de carta sugeridos, con IVA y redondeados hacia arriba: por food cost objetivo, por contribución mínima (neto = (costo + mínimo + packaging) / (1 − tasas del canal)), para recuperar el food cost que tenía al fijar el precio, y el recomendado (el mayor, acotado por el mínimo y el máximo; si choca con el máximo, se marca el conflicto y no se elige solo).';
revoke execute on function menu.suggested_list_values(numeric, numeric, org.vat_condition, numeric, numeric, numeric,
                                                      numeric, numeric, numeric, text, numeric, numeric) from public;

-- Food cost ponderado (caso 6): Σ(costo × cantidad) / Σ(neto × cantidad); nunca el promedio de los porcentajes.
create function menu.weighted_food_cost(p_rows jsonb)
returns numeric
language sql
immutable
as $$
  select case when sum((r ->> 'net_value')::numeric * (r ->> 'quantity')::numeric) > 0
              then round(sum((r ->> 'cost_value')::numeric * (r ->> 'quantity')::numeric)
                         / sum((r ->> 'net_value')::numeric * (r ->> 'quantity')::numeric), 6) end
    from jsonb_array_elements(coalesce(p_rows, '[]'::jsonb)) r
$$;
comment on function menu.weighted_food_cost(jsonb) is
  'Motor (puro): food cost ponderado de varias filas {cost_value, net_value, quantity}: costo vendido sobre venta neta. Sin ventas, vacío.';
revoke execute on function menu.weighted_food_cost(jsonb) from public;

-- ---------------------------------------------------------------------------
-- 6. El motor: resolución (internas)
-- ---------------------------------------------------------------------------
-- Invoker y sin «set search_path», con todos los nombres calificados: están cerradas a public y solo las llaman las
-- funciones security definer del módulo, así que corren con sus permisos. Se llaman varias veces por plato; con
-- definer y search_path fijo, 80 platos tardaban casi 300 ms.
-- La receta que vale para un plato en un local: la variante de ese local si existe; si no, la del plato.
create function menu.effective_recipe(p_recipe_id uuid, p_restaurant_id uuid)
returns uuid
language sql
stable
as $$
  select coalesce((select v.id from recipes.recipes v
                    where v.variant_of_recipe_id = p_recipe_id and v.restaurant_id = p_restaurant_id
                      and v.deleted_at is null
                    order by v.created_at desc limit 1), p_recipe_id)
$$;
comment on function menu.effective_recipe(uuid, uuid) is
  'Interna: la receta que vale en un local: su variante de ese local, si existe; si no, la misma.';
revoke execute on function menu.effective_recipe(uuid, uuid) from public;

-- Si la receta (o su variante) está asignada hoy al local: si no, el plato no está en la carta de ese local.
create function menu.sold_in(p_recipe_id uuid, p_restaurant_id uuid)
returns boolean
language sql
stable
as $$
  select exists (select 1 from recipes.recipe_assignments a
                  where a.recipe_id = menu.effective_recipe(p_recipe_id, p_restaurant_id)
                    and a.restaurant_id = p_restaurant_id and a.deleted_at is null
                    and a.valid_from <= recipes.today() and (a.valid_to is null or a.valid_to > recipes.today()))
$$;
comment on function menu.sold_in(uuid, uuid) is
  'Interna: si la receta de un plato (o su variante local) está asignada hoy al local.';
revoke execute on function menu.sold_in(uuid, uuid) from public;

-- Costo de un plato en un local, por porción: el de su receta por su factor, o la suma de sus partes.
create function menu.item_cost(p_menu_item_id uuid, p_restaurant_id uuid)
returns table (cost_value numeric, reliability costing.cost_reliability, missing text, effective_recipe_id uuid,
               snapshot_id uuid)
language plpgsql
stable
as $$
declare
  v_item     menu.menu_items;
  v_recipe   uuid;
  v_rc       costing.recipe_cost_current;
  v_total    numeric := 0;
  v_rel      costing.cost_reliability := 'verified';
  v_c        record;
begin
  select * into v_item from menu.menu_items where id = p_menu_item_id;
  if exists (select 1 from menu.menu_item_components c where c.menu_item_id = p_menu_item_id and c.deleted_at is null) then
    for v_c in select c.recipe_id, c.portion_factor, c.choice_share from menu.menu_item_components c
                where c.menu_item_id = p_menu_item_id and c.deleted_at is null loop
      v_recipe := menu.effective_recipe(v_c.recipe_id, p_restaurant_id);
      select * into v_rc from costing.recipe_cost_current
       where recipe_id = v_recipe and restaurant_id = p_restaurant_id and deleted_at is null;
      if v_rc.id is null or v_rc.cost_per_portion is null or v_rc.reliability = 'incomplete' then
        return query select null::numeric, 'incomplete'::costing.cost_reliability, 'Costo incompleto de una parte del plato',
                            null::uuid, null::uuid;
        return;
      end if;
      v_total := v_total + v_rc.cost_per_portion * v_c.portion_factor * v_c.choice_share;
      v_rel := greatest(v_rel, v_rc.reliability);
    end loop;
    return query select round(v_total * v_item.portion_factor, 4), v_rel, null::text, null::uuid, null::uuid;
    return;
  end if;
  v_recipe := menu.effective_recipe(v_item.recipe_id, p_restaurant_id);
  select * into v_rc from costing.recipe_cost_current
   where recipe_id = v_recipe and restaurant_id = p_restaurant_id and deleted_at is null;
  if v_rc.id is null then
    return query select null::numeric, null::costing.cost_reliability,
                        'Sin costo: la receta no está publicada o asignada al local', v_recipe, null::uuid;
  elsif v_rc.cost_per_portion is null or v_rc.reliability = 'incomplete' then
    return query select null::numeric, 'incomplete'::costing.cost_reliability, 'Costo incompleto en el Recetario',
                        v_recipe,
                        (select s.id from costing.recipe_cost_snapshots s
                          where s.recipe_id = v_recipe and s.restaurant_id = p_restaurant_id
                          order by s.entry_number desc limit 1);
  else
    return query select round(v_rc.cost_per_portion * v_item.portion_factor, 4), v_rc.reliability, null::text, v_recipe,
                        (select s.id from costing.recipe_cost_snapshots s
                          where s.recipe_id = v_recipe and s.restaurant_id = p_restaurant_id
                          order by s.entry_number desc limit 1);
  end if;
end
$$;
comment on function menu.item_cost(uuid, uuid) is
  'Interna: costo por porción de un plato en un local, leído del Recetario (nunca recalculado): el de su receta (o su variante local) por su factor, o la suma de sus partes. Sin costo confiable devuelve vacío con el motivo (caso 9).';
revoke execute on function menu.item_cost(uuid, uuid) from public;

-- Canal base del grupo.
create function menu.base_channel(p_group_id uuid)
returns uuid
language sql
stable
as $$
  select id from menu.sales_channels where group_id = p_group_id and is_base and deleted_at is null
$$;
comment on function menu.base_channel(uuid) is 'Interna: el canal base (Salón) del grupo.';
revoke execute on function menu.base_channel(uuid) from public;

-- Precio de carta que vale para un plato en un local y canal a una fecha (regla 7.2, 7.3 y 7.4): primero el del
-- canal (del local, después de la marca); si no tiene, el de salón (del local, después de la marca).
create function menu.resolve_sale_price(p_menu_item_id uuid, p_restaurant_id uuid, p_channel_id uuid, p_as_of date,
                                        p_base_channel_id uuid default null)
returns table (sale_price_id uuid, list_value numeric, vat_rate numeric, valid_from date, price_level text,
               channel_fallback boolean)
language sql
stable
as $$
  select p.id, p.list_value, p.vat_rate, p.valid_from,
         case when p.restaurant_id is null then 'brand' else 'restaurant' end,
         p.channel_id <> p_channel_id
    from menu.sale_prices p
   where p.menu_item_id = p_menu_item_id and p.valid_from <= p_as_of
     and (p.restaurant_id = p_restaurant_id or p.restaurant_id is null)
     and p.channel_id in (p_channel_id,
                          coalesce(p_base_channel_id,
                                   (select sc.id from menu.sales_channels sc join menu.menu_items mi on mi.group_id = sc.group_id
                                     where mi.id = p_menu_item_id and sc.is_base and sc.deleted_at is null)))
   order by (p.channel_id = p_channel_id) desc, (p.restaurant_id is not null) desc, p.valid_from desc,
            p.entry_number desc
   limit 1
$$;
comment on function menu.resolve_sale_price(uuid, uuid, uuid, date, uuid) is
  'Interna: el precio de carta vigente de un plato en un local y canal a una fecha: el del canal antes que el de salón, el del local antes que el de la marca, y dentro de eso el de vigencia más reciente con valid_from <= fecha (un precio con fecha futura no vale antes, caso 11).';
revoke execute on function menu.resolve_sale_price(uuid, uuid, uuid, date, uuid) from public;

-- Condiciones vigentes de un canal en un local.
create function menu.resolve_terms(p_restaurant_id uuid, p_channel_id uuid, p_as_of date)
returns menu.channel_terms
language sql
stable
as $$
  select * from menu.channel_terms
   where restaurant_id = p_restaurant_id and channel_id = p_channel_id and valid_from <= p_as_of
   order by valid_from desc, entry_number desc limit 1
$$;
comment on function menu.resolve_terms(uuid, uuid, date) is
  'Interna: las condiciones vigentes (IIBB, comisiones y packaging) de un canal en un local a una fecha.';
revoke execute on function menu.resolve_terms(uuid, uuid, date) from public;

-- Política que vale para un plato en un local y canal: cada dato del nivel más específico que lo tenga.
create function menu.resolve_policy(p_menu_item_id uuid, p_restaurant_id uuid, p_channel_id uuid)
returns table (target_food_cost_rate numeric, max_food_cost_rate numeric, min_margin_amount numeric,
               max_drift_rate numeric, grace_days integer, min_list_value numeric, max_list_value numeric,
               rounding text)
language sql
stable
as $$
  with i as (
    select mi.id, mi.group_id, mi.brand_id, rc.category_id, c.parent_id
      from menu.menu_items mi
      join recipes.recipes rc on rc.id = mi.recipe_id
      left join recipes.recipe_categories c on c.id = rc.category_id
     where mi.id = p_menu_item_id),
  p as (
    select pp.*,
           (case pp.level when 'item' then 1
                          when 'category' then case when pp.brand_id is not null then 2 else 3 end
                          when 'restaurant' then 4 when 'brand' then 5 else 6 end) * 2
           - (pp.channel_id is not null)::int as rank
      from menu.pricing_policies pp, i
     where pp.group_id = i.group_id and pp.deleted_at is null
       and (pp.channel_id is null or pp.channel_id = p_channel_id)
       and (pp.level = 'group'
            or (pp.level = 'brand' and pp.brand_id = i.brand_id)
            or (pp.level = 'restaurant' and pp.restaurant_id = p_restaurant_id)
            or (pp.level = 'category' and pp.category_id in (i.category_id, i.parent_id)
                and (pp.brand_id is null or pp.brand_id = i.brand_id))
            or (pp.level = 'item' and pp.menu_item_id = i.id)))
  select (array_agg(target_food_cost_rate order by rank) filter (where target_food_cost_rate is not null))[1],
         (array_agg(max_food_cost_rate order by rank) filter (where max_food_cost_rate is not null))[1],
         (array_agg(min_margin_amount order by rank) filter (where min_margin_amount is not null))[1],
         (array_agg(max_drift_rate order by rank) filter (where max_drift_rate is not null))[1],
         (array_agg(grace_days order by rank) filter (where grace_days is not null))[1],
         (array_agg(min_list_value order by rank) filter (where min_list_value is not null))[1],
         (array_agg(max_list_value order by rank) filter (where max_list_value is not null))[1],
         (array_agg(rounding order by rank) filter (where rounding is not null))[1]
    from p
$$;
comment on function menu.resolve_policy(uuid, uuid, uuid) is
  'Interna: la política que vale para un plato en un local y canal. Cada dato sale del nivel más específico que lo tenga: plato > rubro de la marca > rubro > local > marca > grupo, y dentro de cada nivel el del canal antes que el general.';
revoke execute on function menu.resolve_policy(uuid, uuid, uuid) from public;

-- La condición de IVA del local.
create function menu.restaurant_vat(p_restaurant_id uuid)
returns org.vat_condition
language sql
stable
as $$
  select e.vat_condition from org.restaurants r join org.legal_entities e on e.id = r.legal_entity_id
   where r.id = p_restaurant_id
$$;
comment on function menu.restaurant_vat(uuid) is 'Interna: la condición de IVA de la razón social del local (vacía si no tiene).';
revoke execute on function menu.restaurant_vat(uuid) from public;

-- Todo lo que se sabe de un plato en un local y canal: el corazón del motor. Lo usan item_margins, la ficha, las
-- alarmas (Prompt 3) y la matriz (Prompt 6).
-- Quien lee muchos platos de un mismo local (item_margins) pasa el contexto del local ya calculado: la condición de
-- IVA, las condiciones del canal y el canal base (p_context_known). Si no, se calcula acá.
create function menu.item_economics(p_menu_item_id uuid, p_restaurant_id uuid, p_channel_id uuid, p_as_of date,
                                    p_context_known boolean default false, p_vat org.vat_condition default null,
                                    p_terms menu.channel_terms default null, p_base_channel_id uuid default null)
returns table (
  list_value numeric, vat_rate numeric, price_level text, price_valid_from date, channel_fallback boolean,
  sale_price_id uuid, net_value numeric, cost_value numeric, reliability costing.cost_reliability,
  variable_costs numeric, gross_margin numeric, net_margin numeric, food_cost_rate numeric, markup numeric,
  cost_at_set numeric, drift_rate numeric, target_food_cost_rate numeric, max_food_cost_rate numeric,
  min_margin_amount numeric, max_drift_rate numeric, has_policy boolean, suggested_by_food_cost numeric,
  suggested_by_margin numeric, suggested_to_recover numeric, suggested_list_value numeric, suggestion_conflict text,
  missing text[])
language plpgsql
stable
as $$
declare
  v_price  record;
  v_cost   record;
  v_terms  menu.channel_terms;
  v_pol    record;
  v_vat    org.vat_condition;
  v_math   record;
  v_sug    record;
  v_at_set numeric;
  v_net_at_set numeric;
  v_missing text[] := '{}';
  v_var_rate numeric;
begin
  if p_context_known then
    v_vat := p_vat;
    v_terms := p_terms;
  else
    v_vat := menu.restaurant_vat(p_restaurant_id);
    v_terms := menu.resolve_terms(p_restaurant_id, p_channel_id, p_as_of);
  end if;
  select * into v_price from menu.resolve_sale_price(p_menu_item_id, p_restaurant_id, p_channel_id, p_as_of,
                                                     p_base_channel_id);
  select * into v_cost from menu.item_cost(p_menu_item_id, p_restaurant_id);
  select * into v_pol from menu.resolve_policy(p_menu_item_id, p_restaurant_id, p_channel_id);
  if v_price.sale_price_id is null then v_missing := array_append(v_missing, 'Sin precio'); end if;
  if v_cost.missing is not null then v_missing := array_append(v_missing, v_cost.missing); end if;
  if v_vat is null then v_missing := array_append(v_missing, 'El local no tiene razón social'); end if;
  if v_terms.id is null then v_missing := array_append(v_missing, 'Faltan IIBB y comisiones del canal'); end if;
  -- Sin food cost ni contribución cargados para el rubro, no hay política (la deriva o el redondeo del grupo no
  -- alcanzan): no hay alarmas de food cost ni de contribución (mejora 6).
  if v_pol.target_food_cost_rate is null and v_pol.max_food_cost_rate is null and v_pol.min_margin_amount is null then
    v_missing := array_append(v_missing, 'Sin política: cargala en Configuración');
  end if;
  select * into v_math from menu.margin_math(v_price.list_value, v_price.vat_rate, v_vat, v_cost.cost_value,
                                             v_terms.iibb_rate, v_terms.payment_fee_rate, v_terms.channel_fee_rate,
                                             v_terms.packaging_amount);
  if v_price.sale_price_id is not null then
    select c.cost_at_set_amount into v_at_set from menu.sale_price_costs c
     where c.sale_price_id = v_price.sale_price_id and c.restaurant_id = p_restaurant_id;
    v_net_at_set := v_math.net_value;
  end if;
  v_var_rate := v_terms.iibb_rate + v_terms.payment_fee_rate + v_terms.channel_fee_rate;
  select * into v_sug from menu.suggested_list_values(
    v_cost.cost_value, coalesce(v_price.vat_rate, 0.21), v_vat, v_pol.target_food_cost_rate, v_pol.min_margin_amount,
    v_var_rate, v_terms.packaging_amount, v_at_set, v_net_at_set, v_pol.rounding, v_pol.min_list_value,
    v_pol.max_list_value);
  return query select
    v_price.list_value, v_price.vat_rate, v_price.price_level, v_price.valid_from, v_price.channel_fallback,
    v_price.sale_price_id, v_math.net_value, v_cost.cost_value, v_cost.reliability, v_math.variable_costs,
    v_math.gross_margin, v_math.net_margin, v_math.food_cost_rate, v_math.markup, v_at_set,
    case when v_at_set > 0 and v_cost.cost_value is not null then round((v_cost.cost_value - v_at_set) / v_at_set, 6) end,
    v_pol.target_food_cost_rate, v_pol.max_food_cost_rate, v_pol.min_margin_amount, v_pol.max_drift_rate,
    not ('Sin política: cargala en Configuración' = any (v_missing)),
    v_sug.by_food_cost, v_sug.by_margin, v_sug.to_recover, v_sug.recommended, v_sug.conflict, v_missing;
end
$$;
comment on function menu.item_economics(uuid, uuid, uuid, date, boolean, org.vat_condition, menu.channel_terms, uuid) is
  'Interna (el corazón del motor): precio vigente, neto, costo, confiabilidad, costos variables, MC1, MC2, food cost, markup, deriva desde que se fijó el precio, política resuelta, precios sugeridos y la lista de lo que falta para cada dato vacío. Sin dato, vacío con motivo, nunca 0.';
revoke execute on function menu.item_economics(uuid, uuid, uuid, date, boolean, org.vat_condition, menu.channel_terms, uuid)
  from public;

-- ---------------------------------------------------------------------------
-- 7. El motor: lectura para las pantallas
-- ---------------------------------------------------------------------------
-- Si la sesión ve márgenes en un local: menu.view_margins y costos de recetas.
create function menu.can_see_margins(p_restaurant_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select core.has_permission('menu.view_margins', p_restaurant_id)
         and core.has_permission('recipes.view_costs', p_restaurant_id)
$$;
comment on function menu.can_see_margins(uuid) is
  'Si la sesión ve costos y márgenes de la carta en ese local: pide menu.view_margins y recipes.view_costs.';
revoke execute on function menu.can_see_margins(uuid) from public;
grant execute on function menu.can_see_margins(uuid) to authenticated;

-- Los platos de un local con su precio y, a quien ve márgenes, todo lo económico (pestaña Platos, Prompt 2).
create function menu.item_margins(p_restaurant_id uuid, p_channel_id uuid default null, p_category_id uuid default null,
                                  p_search text default null)
returns table (
  menu_item_id uuid, code text, display_name text, status menu.menu_item_status, category_id uuid,
  category_name text, recipe_id uuid, recipe_name text, list_value numeric, vat_rate numeric, price_level text,
  price_valid_from date, channel_fallback boolean, next_list_value numeric, next_valid_from date, net_value numeric,
  cost_value numeric, reliability costing.cost_reliability, variable_costs numeric, gross_margin numeric,
  net_margin numeric, food_cost_rate numeric, markup numeric, drift_rate numeric, target_food_cost_rate numeric,
  max_food_cost_rate numeric, min_margin_amount numeric, max_drift_rate numeric, has_policy boolean,
  suggested_by_food_cost numeric, suggested_by_margin numeric, suggested_to_recover numeric,
  suggested_list_value numeric, suggestion_conflict text, missing text[], pending_request boolean)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_r       org.restaurants;
  v_channel uuid;
  v_base    uuid;
  v_margins boolean;
  v_today   date := recipes.today();
  v_vat     org.vat_condition;
  v_terms   menu.channel_terms;
begin
  select * into v_r from org.restaurants where id = p_restaurant_id and deleted_at is null;
  if v_r.id is null or not core.has_permission('menu.view', p_restaurant_id) then
    return;
  end if;
  v_base := menu.base_channel(v_r.group_id);
  v_channel := coalesce(p_channel_id, v_base);
  v_margins := menu.can_see_margins(p_restaurant_id);
  -- El contexto del local, una sola vez para todos los platos.
  v_vat := menu.restaurant_vat(p_restaurant_id);
  v_terms := menu.resolve_terms(p_restaurant_id, v_channel, v_today);
  return query
  select i.id, i.code, i.display_name, i.status, c.id, c.name, rc.id, rc.name,
         e.list_value, e.vat_rate, e.price_level, e.price_valid_from, e.channel_fallback,
         nx.list_value, nx.valid_from,
         e.net_value,
         case when v_margins then e.cost_value end, case when v_margins then e.reliability end,
         case when v_margins then e.variable_costs end, case when v_margins then e.gross_margin end,
         case when v_margins then e.net_margin end, case when v_margins then e.food_cost_rate end,
         case when v_margins then e.markup end, case when v_margins then e.drift_rate end,
         case when v_margins then e.target_food_cost_rate end, case when v_margins then e.max_food_cost_rate end,
         case when v_margins then e.min_margin_amount end, case when v_margins then e.max_drift_rate end,
         case when v_margins then e.has_policy end,
         case when v_margins then e.suggested_by_food_cost end, case when v_margins then e.suggested_by_margin end,
         case when v_margins then e.suggested_to_recover end, case when v_margins then e.suggested_list_value end,
         case when v_margins then e.suggestion_conflict end,
         case when v_margins then e.missing
              else array(select m from unnest(e.missing) m where m = 'Sin precio') end,
         exists (select 1 from workflow.approval_requests q join workflow.approval_workflows w on w.id = q.workflow_id
                  where w.code = 'menu.approve_price' and q.status = 'pending' and q.deleted_at is null
                    and q.proposed_changes ->> 'menu_item_id' = i.id::text
                    and (q.restaurant_id is null or q.restaurant_id = p_restaurant_id))
    from menu.menu_items i
    join recipes.recipes rc on rc.id = i.recipe_id
    left join recipes.recipe_categories c on c.id = rc.category_id
    cross join lateral menu.item_economics(i.id, p_restaurant_id, v_channel, v_today, true, v_vat, v_terms, v_base) e
    left join lateral (
      select p.list_value, p.valid_from from menu.sale_prices p
       where p.menu_item_id = i.id and p.valid_from > v_today
         and (p.restaurant_id = p_restaurant_id or p.restaurant_id is null)
         and p.channel_id in (v_channel, v_base)
       order by p.valid_from, (p.restaurant_id is not null) desc, p.entry_number desc limit 1) nx on true
   where i.brand_id = v_r.brand_id and i.deleted_at is null and i.status <> 'retired'
     and menu.sold_in(i.recipe_id, p_restaurant_id)
     and (p_category_id is null or rc.category_id = p_category_id or c.parent_id = p_category_id)
     and (p_search is null or i.display_name ilike '%' || p_search || '%' or i.code ilike '%' || p_search || '%')
   order by c.name, i.display_name;
end
$$;
comment on function menu.item_margins(uuid, uuid, uuid, text) is
  'Para la pestaña Platos: los platos de carta que se venden en un local (receta asignada), con su precio vigente y el próximo, y, a quien ve márgenes (menu.view_margins y recipes.view_costs), costo, MC1, MC2, food cost, deriva, política y precios sugeridos. Quien solo ve la carta (Compras) recibe el precio y nada de costos. Sin menu.view en el local, nada.';
revoke execute on function menu.item_margins(uuid, uuid, uuid, text) from public;
grant execute on function menu.item_margins(uuid, uuid, uuid, text) to authenticated;

-- Un plato en cada canal del local (ficha del plato, Prompt 2).
create function menu.item_channel_margins(p_menu_item_id uuid, p_restaurant_id uuid)
returns table (
  channel_id uuid, channel_name text, is_base boolean, list_value numeric, channel_fallback boolean,
  net_value numeric, variable_costs numeric, gross_margin numeric, net_margin numeric, food_cost_rate numeric,
  suggested_list_value numeric, suggestion_conflict text, missing text[])
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_item    menu.menu_items;
  v_margins boolean;
begin
  select * into v_item from menu.menu_items where id = p_menu_item_id and deleted_at is null;
  if v_item.id is null or not core.has_permission('menu.view', p_restaurant_id)
     or not exists (select 1 from org.restaurants r where r.id = p_restaurant_id and r.brand_id = v_item.brand_id) then
    return;
  end if;
  v_margins := menu.can_see_margins(p_restaurant_id);
  return query
  select ch.id, ch.name, ch.is_base, e.list_value, e.channel_fallback, e.net_value,
         case when v_margins then e.variable_costs end, case when v_margins then e.gross_margin end,
         case when v_margins then e.net_margin end, case when v_margins then e.food_cost_rate end,
         case when v_margins then e.suggested_list_value end, case when v_margins then e.suggestion_conflict end,
         case when v_margins then e.missing
              else array(select m from unnest(e.missing) m where m = 'Sin precio') end
    from menu.sales_channels ch
    cross join lateral menu.item_economics(v_item.id, p_restaurant_id, ch.id, recipes.today()) e
   where ch.group_id = v_item.group_id and ch.deleted_at is null
     and (ch.is_base or exists (select 1 from menu.channel_terms t
                                 where t.restaurant_id = p_restaurant_id and t.channel_id = ch.id))
   order by ch.sort_order, ch.name;
end
$$;
comment on function menu.item_channel_margins(uuid, uuid) is
  'Para la ficha del plato: el plato en cada canal del local (salón y los que tienen condiciones cargadas), con precio, neto y, a quien ve márgenes, costos variables, MC1, MC2, food cost y el precio sugerido del canal.';
revoke execute on function menu.item_channel_margins(uuid, uuid) from public;
grant execute on function menu.item_channel_margins(uuid, uuid) to authenticated;

-- La historia de precios de un plato en un local (ficha del plato, Prompt 2).
create function menu.item_price_history(p_menu_item_id uuid, p_restaurant_id uuid)
returns table (sale_price_id uuid, channel_name text, price_level text, list_value numeric, vat_rate numeric,
               valid_from date, approved_at timestamptz, approved_by_name text, proposed_by_name text, reason text,
               cost_at_set numeric)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_item    menu.menu_items;
  v_margins boolean;
begin
  select * into v_item from menu.menu_items where id = p_menu_item_id and deleted_at is null;
  if v_item.id is null or not core.has_permission('menu.view', p_restaurant_id)
     or not exists (select 1 from org.restaurants r where r.id = p_restaurant_id and r.brand_id = v_item.brand_id) then
    return;
  end if;
  v_margins := menu.can_see_margins(p_restaurant_id);
  return query
  select p.id, ch.name, case when p.restaurant_id is null then 'brand' else 'restaurant' end, p.list_value, p.vat_rate,
         p.valid_from, p.created_at, core.display_name(q.resolved_by), core.display_name(q.requested_by), q.reason,
         case when v_margins then c.cost_at_set_amount end
    from menu.sale_prices p
    join menu.sales_channels ch on ch.id = p.channel_id
    left join workflow.approval_requests q on q.id = p.request_id
    left join menu.sale_price_costs c on c.sale_price_id = p.id and c.restaurant_id = p_restaurant_id
   where p.menu_item_id = v_item.id and (p.restaurant_id is null or p.restaurant_id = p_restaurant_id)
   order by p.valid_from desc, p.entry_number desc;
end
$$;
comment on function menu.item_price_history(uuid, uuid) is
  'Para la ficha del plato: los precios de carta que valieron en el local (de la marca y sus excepciones), con quién lo propuso, quién lo aprobó, el motivo y, a quien ve márgenes, el costo al fijarlo.';
revoke execute on function menu.item_price_history(uuid, uuid) from public;
grant execute on function menu.item_price_history(uuid, uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 8. Escritura: platos, etiquetas, partes, canales, condiciones, políticas y datos del local
-- ---------------------------------------------------------------------------
-- Alta de un plato de carta: código automático CAR-<rubro>-NNN, en prueba desde hoy.
create function menu.create_menu_item(p_brand_id uuid, p_recipe_id uuid, p_display_name text,
                                      p_menu_description text default null, p_portion_factor numeric default 1)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_brand  org.brands;
  v_recipe recipes.recipes;
  v_cat    text;
  v_code   text;
  v_id     uuid;
begin
  select * into v_brand from org.brands where id = p_brand_id and deleted_at is null;
  if v_brand.id is null or not core.has_permission_in_brand('menu.manage_items', p_brand_id) then
    return core.deny('menu.create_menu_item', 'No tenés permiso para dar de alta platos de carta en esta marca.', null,
                     jsonb_build_object('brand_id', p_brand_id), v_brand.group_id, p_brand_id);
  end if;
  if p_display_name is null or length(btrim(p_display_name)) = 0 then
    raise exception 'Falta el nombre de fantasía.' using errcode = '22023';
  end if;
  select * into v_recipe from recipes.recipes where id = p_recipe_id and group_id = v_brand.group_id;
  select coalesce(pc.code, c.code) into v_cat
    from recipes.recipe_categories c left join recipes.recipe_categories pc on pc.id = c.parent_id
   where c.id = v_recipe.category_id;
  perform core.set_change_context(format('Alta del plato de carta «%s»', btrim(p_display_name)), 'manual');
  v_code := catalog.next_code(v_brand.group_id,
                              'CAR-' || coalesce(nullif(split_part(v_cat, '-', 2), ''), 'GEN') || '-', 3);
  insert into menu.menu_items (group_id, brand_id, recipe_id, code, display_name, menu_description, status, listed_on,
                               portion_factor)
  values (v_brand.group_id, p_brand_id, p_recipe_id, v_code, btrim(p_display_name),
          nullif(btrim(p_menu_description), ''), 'trial', recipes.today(), coalesce(p_portion_factor, 1))
  returning id into v_id;
  return jsonb_build_object('result', 'applied', 'id', v_id, 'code', v_code);
end
$$;
comment on function menu.create_menu_item(uuid, uuid, text, text, numeric) is
  'Alta de un plato de carta sobre una receta de tipo plato (del grupo o de la marca): código automático CAR-<rubro>-NNN, estado «en prueba» desde hoy (corre el período de gracia). Pide menu.manage_items en toda la marca.';
revoke execute on function menu.create_menu_item(uuid, uuid, text, text, numeric) from public;
grant execute on function menu.create_menu_item(uuid, uuid, text, text, numeric) to authenticated;

-- Cambios de un plato: nombre de fantasía, descripción, estado y factor de porción.
create function menu.save_menu_item(p_id uuid, p_changes jsonb, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_item menu.menu_items;
begin
  select * into v_item from menu.menu_items where id = p_id and deleted_at is null;
  if v_item.id is null or not core.has_permission_in_brand('menu.manage_items', v_item.brand_id) then
    return core.deny('menu.save_menu_item', 'No tenés permiso para cambiar este plato.', null,
                     jsonb_build_object('menu_item_id', p_id), v_item.group_id, v_item.brand_id);
  end if;
  if p_reason is null or length(btrim(p_reason)) < 3 then
    raise exception 'Escribí el motivo del cambio.' using errcode = '22023';
  end if;
  if p_changes ? 'display_name' and length(btrim(coalesce(p_changes ->> 'display_name', ''))) = 0 then
    raise exception 'Falta el nombre de fantasía.' using errcode = '22023';
  end if;
  perform core.set_change_context(p_reason, 'manual');
  update menu.menu_items
     set display_name = case when p_changes ? 'display_name' then btrim(p_changes ->> 'display_name') else display_name end,
         menu_description = case when p_changes ? 'menu_description'
                                 then nullif(btrim(p_changes ->> 'menu_description'), '') else menu_description end,
         status = case when p_changes ? 'status' then (p_changes ->> 'status')::menu.menu_item_status else status end,
         portion_factor = case when p_changes ? 'portion_factor' then (p_changes ->> 'portion_factor')::numeric
                               else portion_factor end
   where id = p_id;
  return jsonb_build_object('result', 'applied', 'id', p_id);
end
$$;
comment on function menu.save_menu_item(uuid, jsonb, text) is
  'Cambia el nombre de fantasía, la descripción, el estado o el factor de porción de un plato de carta, con motivo. Pide menu.manage_items en toda la marca.';
revoke execute on function menu.save_menu_item(uuid, jsonb, text) from public;
grant execute on function menu.save_menu_item(uuid, jsonb, text) to authenticated;

-- Pone o quita una etiqueta (quitarla la cierra con la fecha de hoy).
create function menu.set_menu_item_tag(p_id uuid, p_tag menu.menu_tag, p_on boolean, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_item menu.menu_items;
begin
  select * into v_item from menu.menu_items where id = p_id and deleted_at is null;
  if v_item.id is null or not core.has_permission_in_brand('menu.manage_items', v_item.brand_id) then
    return core.deny('menu.set_menu_item_tag', 'No tenés permiso para cambiar este plato.', null,
                     jsonb_build_object('menu_item_id', p_id), v_item.group_id, v_item.brand_id);
  end if;
  if p_reason is null or length(btrim(p_reason)) < 3 then
    raise exception 'Escribí el motivo.' using errcode = '22023';
  end if;
  perform core.set_change_context(p_reason, 'manual');
  if p_on then
    insert into menu.menu_item_tags (group_id, menu_item_id, tag, reason, valid_from)
    select v_item.group_id, p_id, p_tag, left(btrim(p_reason), 300), recipes.today()
     where not exists (select 1 from menu.menu_item_tags t where t.menu_item_id = p_id and t.tag = p_tag
                         and t.valid_to is null and t.deleted_at is null);
  else
    update menu.menu_item_tags set valid_to = greatest(recipes.today(), valid_from)
     where menu_item_id = p_id and tag = p_tag and valid_to is null and deleted_at is null;
  end if;
  return jsonb_build_object('result', 'applied');
end
$$;
comment on function menu.set_menu_item_tag(uuid, menu.menu_tag, boolean, text) is
  'Pone o quita una etiqueta estratégica a un plato, con motivo. Quitarla la cierra con la fecha de hoy (queda la historia). Pide menu.manage_items en toda la marca.';
revoke execute on function menu.set_menu_item_tag(uuid, menu.menu_tag, boolean, text) from public;
grant execute on function menu.set_menu_item_tag(uuid, menu.menu_tag, boolean, text) to authenticated;

-- Reemplaza las partes de un combo o menú: las anteriores se dan de baja (borrado lógico).
create function menu.set_menu_item_components(p_id uuid, p_components jsonb, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_item menu.menu_items;
begin
  select * into v_item from menu.menu_items where id = p_id and deleted_at is null;
  if v_item.id is null or not core.has_permission_in_brand('menu.manage_items', v_item.brand_id) then
    return core.deny('menu.set_menu_item_components', 'No tenés permiso para cambiar este plato.', null,
                     jsonb_build_object('menu_item_id', p_id), v_item.group_id, v_item.brand_id);
  end if;
  if p_reason is null or length(btrim(p_reason)) < 3 then
    raise exception 'Escribí el motivo.' using errcode = '22023';
  end if;
  if jsonb_typeof(coalesce(p_components, '[]'::jsonb)) <> 'array' then
    raise exception 'Las partes van en una lista.' using errcode = '22023';
  end if;
  if exists (select 1 from jsonb_array_elements(coalesce(p_components, '[]'::jsonb)) c
              left join recipes.recipes r on r.id = (c ->> 'recipe_id')::uuid and r.group_id = v_item.group_id
                                         and r.deleted_at is null
             where r.id is null) then
    raise exception 'Alguna parte no es una receta vigente del grupo.' using errcode = '23514';
  end if;
  perform core.set_change_context(p_reason, 'manual');
  update menu.menu_item_components set deleted_at = now() where menu_item_id = p_id and deleted_at is null;
  insert into menu.menu_item_components (group_id, menu_item_id, recipe_id, portion_factor, kind, choice_share)
  select v_item.group_id, p_id, (c ->> 'recipe_id')::uuid, coalesce((c ->> 'portion_factor')::numeric, 1),
         coalesce((c ->> 'kind')::menu.component_kind, 'base'), coalesce((c ->> 'choice_share')::numeric, 1)
    from jsonb_array_elements(coalesce(p_components, '[]'::jsonb)) c;
  return jsonb_build_object('result', 'applied');
end
$$;
comment on function menu.set_menu_item_components(uuid, jsonb, text) is
  'Reemplaza las partes de un combo o menú ejecutivo [{recipe_id, portion_factor, kind, choice_share}], con motivo; las anteriores quedan dadas de baja. Pide menu.manage_items en toda la marca.';
revoke execute on function menu.set_menu_item_components(uuid, jsonb, text) from public;
grant execute on function menu.set_menu_item_components(uuid, jsonb, text) to authenticated;

-- Alta de un canal de venta del grupo.
create function menu.create_channel(p_group_id uuid, p_code text, p_name text, p_sort_order integer default 100)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid;
begin
  if not core.has_permission_in_group('menu.manage_policies', p_group_id) then
    return core.deny('menu.create_channel', 'No tenés permiso para cargar canales.', null,
                     jsonb_build_object('code', p_code), p_group_id);
  end if;
  perform core.set_change_context(format('Alta del canal «%s»', btrim(p_name)), 'manual');
  insert into menu.sales_channels (group_id, code, name, sort_order)
  values (p_group_id, upper(btrim(p_code)), btrim(p_name), coalesce(p_sort_order, 100))
  returning id into v_id;
  return jsonb_build_object('result', 'applied', 'id', v_id);
end
$$;
comment on function menu.create_channel(uuid, text, text, integer) is
  'Alta de un canal de venta del grupo (take away, PedidosYa…). Pide menu.manage_policies en todo el grupo.';
revoke execute on function menu.create_channel(uuid, text, text, integer) from public;
grant execute on function menu.create_channel(uuid, text, text, integer) to authenticated;

-- Condiciones de un canal en un local: una fila nueva por cada cambio.
create function menu.set_channel_terms(p_restaurant_id uuid, p_channel_id uuid, p_iibb_rate numeric,
                                       p_payment_fee_rate numeric, p_channel_fee_rate numeric,
                                       p_packaging_amount numeric, p_valid_from date, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_r  org.restaurants;
  v_id uuid;
begin
  select * into v_r from org.restaurants where id = p_restaurant_id and deleted_at is null;
  if v_r.id is null or not core.has_permission('menu.manage_policies', p_restaurant_id) then
    return core.deny('menu.set_channel_terms', 'No tenés permiso para cargar las condiciones de este local.', null,
                     jsonb_build_object('restaurant_id', p_restaurant_id), v_r.group_id, v_r.brand_id, p_restaurant_id);
  end if;
  if p_reason is null or length(btrim(p_reason)) < 3 then
    raise exception 'Escribí el motivo.' using errcode = '22023';
  end if;
  if p_valid_from is null then
    raise exception 'Falta desde cuándo valen.' using errcode = '22023';
  end if;
  perform core.set_change_context(p_reason, 'manual');
  insert into menu.channel_terms (group_id, restaurant_id, channel_id, iibb_rate, payment_fee_rate, channel_fee_rate,
                                  packaging_amount, valid_from)
  values (v_r.group_id, p_restaurant_id, p_channel_id, p_iibb_rate, p_payment_fee_rate, p_channel_fee_rate,
          p_packaging_amount, p_valid_from)
  returning id into v_id;
  return jsonb_build_object('result', 'applied', 'id', v_id);
end
$$;
comment on function menu.set_channel_terms(uuid, uuid, numeric, numeric, numeric, numeric, date, text) is
  'Carga las condiciones de un canal en un local (IIBB, comisiones y packaging) desde una fecha, con motivo. Una fila nueva por cambio (solo de inserción). Pide menu.manage_policies en el local.';
revoke execute on function menu.set_channel_terms(uuid, uuid, numeric, numeric, numeric, numeric, date, text) from public;
grant execute on function menu.set_channel_terms(uuid, uuid, numeric, numeric, numeric, numeric, date, text) to authenticated;

-- Política de un nivel: crea o cambia la fila de ese nivel y canal.
create function menu.save_policy(p_policy jsonb, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_group  uuid := (p_policy ->> 'group_id')::uuid;
  v_level  menu.policy_level := (p_policy ->> 'level')::menu.policy_level;
  v_brand  uuid := (p_policy ->> 'brand_id')::uuid;
  v_rest   uuid := (p_policy ->> 'restaurant_id')::uuid;
  v_cat    uuid := (p_policy ->> 'category_id')::uuid;
  v_item   uuid := (p_policy ->> 'menu_item_id')::uuid;
  v_chan   uuid := (p_policy ->> 'channel_id')::uuid;
  v_id     uuid;
begin
  if v_group is null or not core.has_permission_in_group('menu.manage_policies', v_group) then
    return core.deny('menu.save_policy', 'No tenés permiso para cargar políticas de precios.', null, p_policy, v_group);
  end if;
  if p_reason is null or length(btrim(p_reason)) < 3 then
    raise exception 'Escribí el motivo.' using errcode = '22023';
  end if;
  perform core.set_change_context(p_reason, 'manual');
  select id into v_id from menu.pricing_policies
   where group_id = v_group and level = v_level and deleted_at is null
     and brand_id is not distinct from v_brand and restaurant_id is not distinct from v_rest
     and category_id is not distinct from v_cat and menu_item_id is not distinct from v_item
     and channel_id is not distinct from v_chan
   for update;
  if v_id is null then
    insert into menu.pricing_policies (group_id, level, brand_id, restaurant_id, category_id, menu_item_id, channel_id)
    values (v_group, v_level, v_brand, v_rest, v_cat, v_item, v_chan)
    returning id into v_id;
  end if;
  update menu.pricing_policies
     set target_food_cost_rate = (p_policy ->> 'target_food_cost_rate')::numeric,
         max_food_cost_rate = (p_policy ->> 'max_food_cost_rate')::numeric,
         min_margin_amount = (p_policy ->> 'min_margin_amount')::numeric,
         max_drift_rate = (p_policy ->> 'max_drift_rate')::numeric,
         grace_days = (p_policy ->> 'grace_days')::integer,
         min_list_value = (p_policy ->> 'min_list_value')::numeric,
         max_list_value = (p_policy ->> 'max_list_value')::numeric,
         rounding = nullif(p_policy ->> 'rounding', '')
   where id = v_id;
  return jsonb_build_object('result', 'applied', 'id', v_id);
end
$$;
comment on function menu.save_policy(jsonb, text) is
  'Crea o cambia la política de un nivel (grupo, marca, local, rubro o plato) y canal, con motivo. Un dato vacío no se aplica en ese nivel: vale el del nivel siguiente. Pide menu.manage_policies en todo el grupo.';
revoke execute on function menu.save_policy(jsonb, text) from public;
grant execute on function menu.save_policy(jsonb, text) to authenticated;

-- Datos del local por mes (P6): el Controller o quien administra el local.
create function org.set_month_targets(p_restaurant_id uuid, p_month date, p_fixed_costs_amount numeric,
                                      p_expected_covers integer, p_target_profit_amount numeric, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_r     org.restaurants;
  v_month date := date_trunc('month', p_month)::date;
  v_id    uuid;
begin
  select * into v_r from org.restaurants where id = p_restaurant_id and deleted_at is null;
  if v_r.id is null or not (core.has_permission('org.manage', p_restaurant_id)
                            or core.has_permission('menu.manage_policies', p_restaurant_id)) then
    return core.deny('org.set_month_targets', 'No tenés permiso para cargar los datos de este local.', null,
                     jsonb_build_object('restaurant_id', p_restaurant_id), v_r.group_id, v_r.brand_id, p_restaurant_id);
  end if;
  if p_reason is null or length(btrim(p_reason)) < 3 then
    raise exception 'Escribí el motivo.' using errcode = '22023';
  end if;
  perform core.set_change_context(p_reason, 'manual');
  select id into v_id from org.restaurant_month_targets
   where restaurant_id = p_restaurant_id and month = v_month and deleted_at is null for update;
  if v_id is null then
    insert into org.restaurant_month_targets (group_id, restaurant_id, month, fixed_costs_amount, expected_covers,
                                              target_profit_amount)
    values (v_r.group_id, p_restaurant_id, v_month, p_fixed_costs_amount, p_expected_covers, p_target_profit_amount)
    returning id into v_id;
  else
    update org.restaurant_month_targets
       set fixed_costs_amount = p_fixed_costs_amount, expected_covers = p_expected_covers,
           target_profit_amount = p_target_profit_amount
     where id = v_id;
  end if;
  return jsonb_build_object('result', 'applied', 'id', v_id);
end
$$;
comment on function org.set_month_targets(uuid, date, numeric, integer, numeric, text) is
  'Carga o corrige los datos de gestión de un local para un mes (costos fijos, cubiertos esperados y utilidad objetivo), con motivo. Pide org.manage o menu.manage_policies en el local (P6).';
revoke execute on function org.set_month_targets(uuid, date, numeric, integer, numeric, text) from public;
grant execute on function org.set_month_targets(uuid, date, numeric, integer, numeric, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 9. Precios de carta con aprobación (P2, P7 y P8)
-- ---------------------------------------------------------------------------
-- Las funciones que aplican aprobaciones también pueden ser de menu.
create or replace function workflow.check_apply_function()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not exists (
       select 1 from pg_catalog.pg_proc p join pg_catalog.pg_namespace n on n.oid = p.pronamespace
        where p.oid = new.apply_function::oid
          and n.nspname in ('core', 'org', 'catalog', 'recipes', 'costing', 'purchasing', 'menu')
          and p.proname like 'apply\_%'
          and p.pronargs = 1 and p.proargtypes[0] = 'uuid'::regtype and p.prorettype = 'void'::regtype) then
    raise exception 'La función que aplica una aprobación tiene que ser una de las funciones apply_* de core, org, catalog, recipes, costing, purchasing o menu.'
      using errcode = '42501';
  end if;
  if not exists (select 1 from core.permissions p where p.code = new.required_permission and p.deleted_at is null) then
    raise exception 'El permiso para aprobar % no existe.', new.required_permission using errcode = '23514';
  end if;
  if exists (select 1 from unnest(coalesce(new.approver_role_codes, '{}')) c
              where not exists (select 1 from core.roles r where r.code = c and r.deleted_at is null)) then
    raise exception 'Algún rol exigido para aprobar no existe.' using errcode = '23514';
  end if;
  if tg_op = 'UPDATE' and cardinality(coalesce(old.approver_role_codes, '{}')) > cardinality(coalesce(new.approver_role_codes, '{}')) then
    raise exception 'Los roles exigidos para aprobar no se quitan con una edición: hace falta una migración documentada.'
      using errcode = '42501';
  end if;
  if tg_op = 'INSERT' and new.allow_self_approval then
    raise exception 'Un tipo de aprobación nuevo no permite aprobarse lo propio: hace falta una migración documentada que cambie esta regla.'
      using errcode = '42501';
  end if;
  if tg_op = 'UPDATE' and ((new.allow_self_approval and not old.allow_self_approval) or new.min_approvers < old.min_approvers) then
    raise exception 'Permitir la autoaprobación o pedir menos aprobaciones no se hace con una edición: hace falta una migración documentada.'
      using errcode = '42501';
  end if;
  return new;
end
$$;

-- Al aprobarse: el precio entra (con su fecha) y se guarda la foto del costo en cada local donde vale.
create function menu.apply_price(p_request_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_req   workflow.approval_requests;
  v_item  menu.menu_items;
  v_rest  uuid := (null)::uuid;
  v_price uuid;
  v_r     record;
  v_cost  record;
begin
  v_req := workflow.approved_request(p_request_id);
  select * into v_item from menu.menu_items
   where id = (v_req.proposed_changes ->> 'menu_item_id')::uuid and deleted_at is null;
  if v_item.id is null then
    perform workflow.cannot_apply('El plato ya no existe.');
  end if;
  v_rest := (v_req.proposed_changes ->> 'restaurant_id')::uuid;
  insert into menu.sale_prices (group_id, menu_item_id, brand_id, restaurant_id, channel_id, list_value, vat_rate,
                                valid_from, request_id, batch_id)
  values (v_item.group_id, v_item.id, v_item.brand_id, v_rest, (v_req.proposed_changes ->> 'channel_id')::uuid,
          (v_req.proposed_changes ->> 'list_value')::numeric, (v_req.proposed_changes ->> 'vat_rate')::numeric,
          (v_req.proposed_changes ->> 'valid_from')::date, v_req.id, (v_req.proposed_changes ->> 'batch_id')::uuid)
  returning id into v_price;
  for v_r in select r.id from org.restaurants r
              where r.brand_id = v_item.brand_id and r.deleted_at is null
                and (v_rest is null or r.id = v_rest)
                and menu.sold_in(v_item.recipe_id, r.id) loop
    select * into v_cost from menu.item_cost(v_item.id, v_r.id);
    insert into menu.sale_price_costs (group_id, sale_price_id, restaurant_id, cost_snapshot_id, cost_at_set_amount,
                                       reliability)
    values (v_item.group_id, v_price, v_r.id, v_cost.snapshot_id, v_cost.cost_value, v_cost.reliability);
  end loop;
end
$$;
comment on function menu.apply_price(uuid) is
  'Interna (aprobación menu.approve_price): Dirección General aprobó el precio; entra con su fecha y se guarda la foto del costo del plato en cada local donde vale (la base de la deriva).';
revoke execute on function menu.apply_price(uuid) from public;

do $$
begin
  perform core.set_change_context('Aprobación de precios de carta (Fase 4, ADR-0074)', 'maintenance');
  insert into workflow.approval_workflows (code, name, description, required_permission, approver_role_codes,
                                           min_approvers, apply_function, entity_table)
  values ('menu.approve_price', 'Precio de carta',
          'Un precio de carta propuesto por el Director de Marca, el Controller o el Gerente (solo la excepción de su local). Lo aprueba Dirección General y nunca quien lo propuso (decisión 4 de Soy, P8). Al aprobarse entra con su fecha.',
          'menu.approve_prices', array['general_management'], 1, 'menu.apply_price(uuid)'::regprocedure,
          'menu.menu_items');
end
$$;

-- Propone precios de carta (repreciación en planilla, mejora 1): una solicitud por plato, unidas por un lote.
-- p_items: [{menu_item_id, restaurant_id (vacío: precio de la marca), channel_id (vacío: salón), list_value,
--            vat_rate (0,21 por defecto), valid_from (hoy por defecto)}].
create function menu.propose_prices(p_items jsonb, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor   uuid := core.current_actor_id();
  v_batch   uuid := gen_random_uuid();
  v_e       jsonb;
  v_item    menu.menu_items;
  v_rest    uuid;
  v_chan    uuid;
  v_value   numeric;
  v_vat     numeric;
  v_from    date;
  v_current record;
  v_ids     uuid[] := '{}';
  v_id      uuid;
begin
  if v_actor is null then
    raise exception 'Hace falta una sesión.' using errcode = '42501';
  end if;
  if p_reason is null or length(btrim(p_reason)) < 3 then
    raise exception 'Escribí el motivo de los precios.' using errcode = '22023';
  end if;
  if jsonb_typeof(coalesce(p_items, 'null'::jsonb)) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'No hay precios para proponer.' using errcode = '22023';
  end if;
  if jsonb_array_length(p_items) > 200 then
    raise exception 'Hasta 200 precios por lote.' using errcode = '22023';
  end if;
  for v_e in select * from jsonb_array_elements(p_items) loop
    select * into v_item from menu.menu_items where id = (v_e ->> 'menu_item_id')::uuid and deleted_at is null;
    v_rest := (v_e ->> 'restaurant_id')::uuid;
    -- El precio de la marca se propone en toda la marca; la excepción, en ese local (el Gerente solo la de su local).
    if v_item.id is null
       or (v_rest is null and not core.has_permission_in_brand('menu.propose_prices', v_item.brand_id))
       or (v_rest is not null and not core.has_permission('menu.propose_prices', v_rest)) then
      return core.deny('menu.propose_prices',
                       case when v_rest is null then 'No tenés permiso para proponer el precio de la marca: solo la excepción de tu local.'
                            else 'No tenés permiso para proponer precios en este local.' end,
                       null, v_e, v_item.group_id, v_item.brand_id, v_rest);
    end if;
    if v_rest is not null and not exists (select 1 from org.restaurants r where r.id = v_rest and r.brand_id = v_item.brand_id
                                                                         and r.deleted_at is null) then
      raise exception 'El local no es de la marca del plato «%».', v_item.display_name using errcode = '23514';
    end if;
    if v_rest is not null and not menu.sold_in(v_item.recipe_id, v_rest) then
      raise exception '«%» no se vende en ese local (su receta no está asignada).', v_item.display_name
        using errcode = '23514';
    end if;
    if v_item.status = 'retired' then
      raise exception '«%» está dado de baja.', v_item.display_name using errcode = '23514';
    end if;
    v_chan := coalesce((v_e ->> 'channel_id')::uuid, menu.base_channel(v_item.group_id));
    if not exists (select 1 from menu.sales_channels c where c.id = v_chan and c.group_id = v_item.group_id
                                                         and c.deleted_at is null) then
      raise exception 'El canal no es del grupo.' using errcode = '23514';
    end if;
    v_value := (v_e ->> 'list_value')::numeric;
    if v_value is null or v_value <= 0 then
      raise exception 'El precio de «%» tiene que ser mayor que cero.', v_item.display_name using errcode = '22023';
    end if;
    v_vat := coalesce((v_e ->> 'vat_rate')::numeric, 0.21);
    if v_vat not in (0.21, 0.105) then
      raise exception 'La alícuota de IVA es 21 %% o 10,5 %%.' using errcode = '22023';
    end if;
    v_from := coalesce((v_e ->> 'valid_from')::date, recipes.today());
    if v_from < recipes.today() then
      raise exception 'Un precio no vale para atrás: la fecha es de hoy en adelante.' using errcode = '22023';
    end if;
    -- Una sola solicitud pendiente por plato, alcance y canal.
    if exists (select 1 from workflow.approval_requests q join workflow.approval_workflows w on w.id = q.workflow_id
                where w.code = 'menu.approve_price' and q.status = 'pending' and q.deleted_at is null
                  and q.proposed_changes ->> 'menu_item_id' = v_item.id::text
                  and (q.proposed_changes ->> 'restaurant_id') is not distinct from v_rest::text
                  and q.proposed_changes ->> 'channel_id' = v_chan::text) then
      raise exception 'Ya hay un precio pendiente de aprobar para «%».', v_item.display_name using errcode = '23505';
    end if;
    select * into v_current from menu.resolve_sale_price(v_item.id, coalesce(v_rest,
      (select r.id from org.restaurants r where r.brand_id = v_item.brand_id and r.deleted_at is null
        order by r.created_at limit 1)), v_chan, recipes.today());
    v_id := workflow.request_approval(
      'menu.approve_price', v_item.group_id, v_item.brand_id, v_rest, null, v_item.id,
      jsonb_build_object('menu_item_id', v_item.id, 'display_name', v_item.display_name, 'restaurant_id', v_rest,
                         'channel_id', v_chan, 'list_value', v_value, 'vat_rate', v_vat, 'valid_from', v_from,
                         'batch_id', v_batch, 'excluded_approvers', jsonb_build_array(v_actor)),
      jsonb_build_object('list_value', v_current.list_value, 'valid_from', v_current.valid_from),
      btrim(p_reason));
    v_ids := v_ids || v_id;
  end loop;
  -- Un solo aviso por lote: los de las demás solicitudes del lote quedan leídos.
  if cardinality(v_ids) > 1 then
    update core.notifications set read_at = now()
     where request_id = any (v_ids[2:]) and kind = 'approval_requested' and read_at is null;
    update core.notifications
       set title = left(format('Solicitud para decidir: %s precios de carta', cardinality(v_ids)), 200)
     where request_id = v_ids[1] and kind = 'approval_requested';
  end if;
  return jsonb_build_object('result', 'applied', 'batch_id', v_batch, 'request_ids', to_jsonb(v_ids));
end
$$;
comment on function menu.propose_prices(jsonb, text) is
  'Propone precios de carta para que los apruebe Dirección General (nunca quien propone): una solicitud por plato, unidas por un lote, con un solo aviso. El precio de la marca pide menu.propose_prices en toda la marca; la excepción de un local, en ese local (el Gerente solo propone la de su local). No hay dos pendientes para el mismo plato, alcance y canal.';
revoke execute on function menu.propose_prices(jsonb, text) from public;
grant execute on function menu.propose_prices(jsonb, text) to authenticated;

-- «Aprobar todo» o «Rechazar todo» un lote, en una sola transacción. La decisión de a una es workflow.decide_approval.
create function menu.decide_price_batch(p_batch_id uuid, p_decision text, p_comment text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id      uuid;
  v_count   integer := 0;
  v_skipped integer := 0;
begin
  if p_decision not in ('approved', 'rejected') then
    raise exception 'La decisión tiene que ser approved o rejected.' using errcode = '22023';
  end if;
  for v_id in select q.id from workflow.approval_requests q join workflow.approval_workflows w on w.id = q.workflow_id
               where w.code = 'menu.approve_price' and q.status = 'pending' and q.deleted_at is null
                 and q.proposed_changes ->> 'batch_id' = p_batch_id::text
               order by q.created_at, q.id loop
    if workflow.decision_blocker(v_id) is null then
      perform workflow.decide_approval(v_id, p_decision, p_comment);
      v_count := v_count + 1;
    else
      v_skipped := v_skipped + 1;
    end if;
  end loop;
  if v_count = 0 then
    raise exception 'No hay precios de este lote que puedas decidir.' using errcode = '42501';
  end if;
  return jsonb_build_object('result', 'applied', 'decided', v_count, 'skipped', v_skipped);
end
$$;
comment on function menu.decide_price_batch(uuid, text, text) is
  'Aprueba o rechaza todos los precios pendientes de un lote que la sesión puede decidir, en una sola transacción (si uno falla, no se aplica ninguno). Cada uno pasa por workflow.decide_approval: nunca quien propuso.';
revoke execute on function menu.decide_price_batch(uuid, text, text) from public;
grant execute on function menu.decide_price_batch(uuid, text, text) to authenticated;
