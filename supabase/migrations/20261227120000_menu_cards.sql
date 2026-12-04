-- Fase 4, Prompt 7 (ADR-0078): cartas versionadas y carta para imprimir.
--   Una carta es de una marca (o la excepción de un local), para un canal y un horario. Cada versión pasa por borrador,
--   en revisión y publicada (y después archivada). Quien arma la carta (menu.manage_items en la marca) la manda a
--   revisión; Dirección General (menu.publish_menus) la aprueba desde /aprobaciones y queda publicada en el mismo acto,
--   nunca la propia (decisión 1 de Joaco, 2026-12-04). Al publicarse, la versión congela el precio, el nombre, la
--   descripción y los alérgenos de cada plato (decisión 2): una versión publicada no se toca; corregir es una versión
--   nueva. El horario sale de una lista del catálogo (decisión 3). El impacto económico se calcula sin mix de ventas
--   hasta la parte 5B (decisión 4).

-- ---------------------------------------------------------------------------
-- 1. Permiso
-- ---------------------------------------------------------------------------
do $$
begin
  perform core.set_change_context('Permiso de cartas (Fase 4, ADR-0078)', 'maintenance');
  insert into core.permissions (code, module, action, name, sort_order, description, is_sensitive) values
    ('menu.publish_menus', 'menu', 'publish_menus', 'Publicar cartas', 55,
     'Aprobar y publicar las cartas que arma otra persona. Una carta publicada no se cambia: se arma una versión nueva.',
     true);
  insert into core.role_permissions (role_id, permission_id)
  select r.id, p.id from core.roles r join core.permissions p on p.code = 'menu.publish_menus' and p.deleted_at is null
   where r.code = 'general_management' and r.deleted_at is null;
end
$$;

-- ---------------------------------------------------------------------------
-- 2. Tablas
-- ---------------------------------------------------------------------------
-- Horarios de carta: lista del catálogo del grupo (decisión 3).
create table menu.service_periods (
  id          uuid primary key default gen_random_uuid(),
  group_id    uuid not null references org.groups (id) on delete restrict,
  name        text not null,
  is_active   boolean not null default true,
  sort_order  integer not null default 100,
  created_at  timestamptz not null default now(),
  created_by  uuid references core.actors (id) on delete restrict,
  updated_at  timestamptz not null default now(),
  updated_by  uuid references core.actors (id) on delete restrict,
  deleted_at  timestamptz,
  deleted_by  uuid references core.actors (id) on delete restrict,
  constraint service_periods_name_check check (length(btrim(name)) between 1 and 60 and name !~ '[<>]'),
  constraint service_periods_id_group_key unique (id, group_id)
);
create unique index service_periods_name_key on menu.service_periods (group_id, catalog.list_key(name))
  where deleted_at is null;
create index service_periods_group_idx on menu.service_periods (group_id);
comment on table menu.service_periods is
  'Horarios de carta del grupo (Todo el día, Mediodía, Noche, Menú ejecutivo): una lista del catálogo, sin horas exactas (decisión 3 de Joaco, ADR-0078). La edita quien configura la carta (menu.manage_policies). Dar de baja no borra.';
comment on column menu.service_periods.group_id is 'Grupo.';
comment on column menu.service_periods.name is 'Nombre del horario.';
comment on column menu.service_periods.is_active is 'Si se puede elegir en una carta nueva.';
comment on column menu.service_periods.sort_order is 'Orden en pantalla.';

-- La carta: de una marca o la excepción de un local, para un canal y un horario.
create table menu.menus (
  id                 uuid primary key default gen_random_uuid(),
  group_id           uuid not null references org.groups (id) on delete restrict,
  brand_id           uuid not null,
  restaurant_id      uuid,
  channel_id         uuid not null,
  service_period_id  uuid not null,
  code               text not null check (code ~ '^[A-Z0-9][A-Z0-9-]{1,29}$'),
  name               text not null check (length(btrim(name)) between 1 and 120 and name !~ '[<>]'),
  created_at         timestamptz not null default now(),
  created_by         uuid references core.actors (id) on delete restrict,
  updated_at         timestamptz not null default now(),
  updated_by         uuid references core.actors (id) on delete restrict,
  deleted_at         timestamptz,
  deleted_by         uuid references core.actors (id) on delete restrict,
  constraint menus_id_group_key unique (id, group_id),
  constraint menus_brand_fkey foreign key (brand_id, group_id) references org.brands (id, group_id) on delete restrict,
  constraint menus_restaurant_fkey foreign key (restaurant_id, group_id)
    references org.restaurants (id, group_id) on delete restrict,
  constraint menus_channel_fkey foreign key (channel_id, group_id)
    references menu.sales_channels (id, group_id) on delete restrict,
  constraint menus_period_fkey foreign key (service_period_id, group_id)
    references menu.service_periods (id, group_id) on delete restrict
);
-- Un código no se reutiliza nunca, ni el de una carta dada de baja (criterio 10).
create unique index menus_code_key on menu.menus (group_id, code);
create unique index menus_scope_key on menu.menus (
  brand_id, coalesce(restaurant_id, '00000000-0000-0000-0000-000000000000'::uuid), channel_id, service_period_id)
  where deleted_at is null;
create index menus_brand_idx on menu.menus (brand_id, group_id) where deleted_at is null;
create index menus_restaurant_idx on menu.menus (restaurant_id, group_id);
create index menus_channel_idx on menu.menus (channel_id, group_id);
create index menus_period_idx on menu.menus (service_period_id, group_id);
create index menus_group_idx on menu.menus (group_id);
comment on table menu.menus is
  'Cartas: una por marca (o por local, como excepción), canal y horario. Lo que se ofreció y cuándo está en sus versiones (menu.menu_versions). En un local, para el mismo canal y horario, manda la carta del local sobre la de la marca.';
comment on column menu.menus.group_id is 'Grupo.';
comment on column menu.menus.brand_id is 'Marca de la carta.';
comment on column menu.menus.restaurant_id is 'Local, si es la carta propia de ese local (excepción). Vacío: carta de la marca.';
comment on column menu.menus.channel_id is 'Canal de venta.';
comment on column menu.menus.service_period_id is 'Horario (de la lista del catálogo).';
comment on column menu.menus.code is 'Código automático y correlativo (CARTA-PAS-001). No cambia.';
comment on column menu.menus.name is 'Nombre de la carta.';

-- Las versiones de una carta.
create table menu.menu_versions (
  id              uuid primary key default gen_random_uuid(),
  group_id        uuid not null references org.groups (id) on delete restrict,
  menu_id         uuid not null,
  version_number  integer not null check (version_number > 0),
  status          core.version_status not null default 'draft',
  reason          text check (reason is null or length(reason) <= 500),
  request_id      uuid references workflow.approval_requests (id) on delete restrict,
  submitted_by    uuid references core.actors (id) on delete restrict,
  submitted_at    timestamptz,
  published_by    uuid references core.actors (id) on delete restrict,
  published_at    timestamptz,
  archived_at     timestamptz,
  created_at      timestamptz not null default now(),
  created_by      uuid references core.actors (id) on delete restrict,
  updated_at      timestamptz not null default now(),
  updated_by      uuid references core.actors (id) on delete restrict,
  deleted_at      timestamptz,
  deleted_by      uuid references core.actors (id) on delete restrict,
  constraint menu_versions_id_group_key unique (id, group_id),
  constraint menu_versions_number_key unique (menu_id, version_number),
  constraint menu_versions_menu_fkey foreign key (menu_id, group_id) references menu.menus (id, group_id) on delete restrict,
  constraint menu_versions_status_check check (status <> 'approved'),
  constraint menu_versions_published_check check (
    status not in ('published', 'archived') or (published_at is not null and published_by is not null))
);
create unique index menu_versions_open_key on menu.menu_versions (menu_id)
  where status in ('draft', 'in_review') and deleted_at is null;
create unique index menu_versions_published_key on menu.menu_versions (menu_id)
  where status = 'published' and deleted_at is null;
create index menu_versions_request_idx on menu.menu_versions (request_id);
create index menu_versions_group_idx on menu.menu_versions (group_id);
comment on table menu.menu_versions is
  'Versiones de una carta: borrador, en revisión, publicada y archivada (la aprobación y la publicación son un solo acto: decisión 1 de Joaco, ADR-0078). Una sola abierta (borrador o en revisión) y una sola publicada por carta. Una versión publicada no se cambia: solo pasa a archivada cuando se publica otra.';
comment on column menu.menu_versions.group_id is 'Grupo.';
comment on column menu.menu_versions.menu_id is 'Carta.';
comment on column menu.menu_versions.version_number is 'Número de versión, correlativo dentro de la carta.';
comment on column menu.menu_versions.status is 'Estado: draft (borrador), in_review (en revisión), published (publicada) o archived (archivada). approved no se usa: se aprueba y publica en el mismo acto.';
comment on column menu.menu_versions.reason is 'Por qué se armó esta versión.';
comment on column menu.menu_versions.request_id is 'Solicitud de aprobación con la que se mandó a revisión.';
comment on column menu.menu_versions.submitted_by is 'Quién la mandó a revisión.';
comment on column menu.menu_versions.submitted_at is 'Cuándo se mandó a revisión.';
comment on column menu.menu_versions.published_by is 'Quién la aprobó y publicó (Dirección General).';
comment on column menu.menu_versions.published_at is 'Cuándo se publicó.';
comment on column menu.menu_versions.archived_at is 'Cuándo dejó de valer (se publicó otra).';

-- Los platos de cada versión. Al publicarse se congela lo que se imprime (decisión 2).
create table menu.menu_version_items (
  id                    uuid primary key default gen_random_uuid(),
  group_id              uuid not null references org.groups (id) on delete restrict,
  menu_version_id       uuid not null,
  menu_item_id          uuid not null,
  section               text not null check (length(btrim(section)) between 1 and 60 and section !~ '[<>]'),
  sort_order            integer not null default 100 check (sort_order between 0 and 100000),
  description_override  text check (description_override is null
                                    or (length(description_override) <= 600 and description_override !~ '[<>]')),
  display_name         text,
  menu_description      text,
  list_value            numeric(18,4) check (list_value > 0),
  vat_rate              numeric(6,4) check (vat_rate in (0.21, 0.105)),
  sale_price_id         uuid,
  allergens             jsonb check (allergens is null or jsonb_typeof(allergens) = 'array'),
  gluten_free           boolean,
  created_at            timestamptz not null default now(),
  created_by            uuid references core.actors (id) on delete restrict,
  updated_at            timestamptz not null default now(),
  updated_by            uuid references core.actors (id) on delete restrict,
  deleted_at            timestamptz,
  deleted_by            uuid references core.actors (id) on delete restrict,
  constraint menu_version_items_version_fkey foreign key (menu_version_id, group_id)
    references menu.menu_versions (id, group_id) on delete restrict,
  constraint menu_version_items_item_fkey foreign key (menu_item_id, group_id)
    references menu.menu_items (id, group_id) on delete restrict,
  constraint menu_version_items_price_fkey foreign key (sale_price_id, group_id)
    references menu.sale_prices (id, group_id) on delete restrict
);
create unique index menu_version_items_key on menu.menu_version_items (menu_version_id, menu_item_id)
  where deleted_at is null;
create index menu_version_items_version_idx on menu.menu_version_items (menu_version_id, group_id) where deleted_at is null;
create index menu_version_items_item_idx on menu.menu_version_items (menu_item_id, group_id);
create index menu_version_items_price_idx on menu.menu_version_items (sale_price_id, group_id);
create index menu_version_items_group_idx on menu.menu_version_items (group_id);
comment on table menu.menu_version_items is
  'Platos de una versión de carta, con su sección y su orden. Mientras la versión está abierta, el nombre, la descripción, el precio y los alérgenos se leen vigentes; al publicarse quedan congelados acá (decisión 2 de Joaco, ADR-0078) y la carta impresa no cambia sola.';
comment on column menu.menu_version_items.group_id is 'Grupo.';
comment on column menu.menu_version_items.menu_version_id is 'Versión de la carta.';
comment on column menu.menu_version_items.menu_item_id is 'Plato.';
comment on column menu.menu_version_items.section is 'Sección de la carta (por defecto, el rubro de la receta).';
comment on column menu.menu_version_items.sort_order is 'Orden dentro de la carta.';
comment on column menu.menu_version_items.description_override is 'Descripción solo para esta carta. Vacía: la del plato.';
comment on column menu.menu_version_items.display_name is 'Nombre de fantasía al publicar (congelado).';
comment on column menu.menu_version_items.menu_description is 'Descripción al publicar (congelada).';
comment on column menu.menu_version_items.list_value is 'Precio de carta con IVA al publicar (congelado).';
comment on column menu.menu_version_items.vat_rate is 'Alícuota de IVA del precio congelado.';
comment on column menu.menu_version_items.sale_price_id is 'El precio de carta que se congeló.';
comment on column menu.menu_version_items.allergens is 'Alérgenos que contiene o puede contener, al publicar (congelados). Vacío si no se pudieron verificar.';
comment on column menu.menu_version_items.gluten_free is 'Sin TACC verificado al publicar. Vacío si el grupo no marcó el gluten o no se pudo verificar.';

-- Control, auditoría, RLS y comentarios comunes.
do $$
declare
  t text;
begin
  foreach t in array array['service_periods', 'menus', 'menu_versions', 'menu_version_items'] loop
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
end
$$;

create policy service_periods_select on menu.service_periods for select to authenticated
  using (deleted_at is null and group_id in (select core.visible_group_ids('menu.view')));
-- La carta de la marca la ve quien ve la carta en la marca o en alguno de sus locales; la de un local, quien ve ese local.
create policy menus_select on menu.menus for select to authenticated
  using (deleted_at is null
         and ((restaurant_id is null and brand_id in (select menu.visible_brand_ids('menu.view')))
              or restaurant_id in (select core.permitted_restaurant_ids('menu.view'))));
create policy menu_versions_select on menu.menu_versions for select to authenticated
  using (deleted_at is null and menu_id in (select id from menu.menus));
create policy menu_version_items_select on menu.menu_version_items for select to authenticated
  using (deleted_at is null and menu_version_id in (select id from menu.menu_versions));

-- ---------------------------------------------------------------------------
-- 3. Reglas que la base hace cumplir
-- ---------------------------------------------------------------------------
-- La carta: el local es de la marca; la marca, el local, el canal, el horario y el código no cambian.
create function menu.check_menu()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' and (new.brand_id is distinct from old.brand_id or new.restaurant_id is distinct from old.restaurant_id
                           or new.channel_id is distinct from old.channel_id
                           or new.service_period_id is distinct from old.service_period_id
                           or new.code is distinct from old.code) then
    raise exception 'La marca, el local, el canal, el horario y el código de una carta no cambian: se arma otra carta.'
      using errcode = '23514';
  end if;
  if new.restaurant_id is not null
     and not exists (select 1 from org.restaurants r where r.id = new.restaurant_id and r.brand_id = new.brand_id) then
    raise exception 'El local no es de la marca de la carta.' using errcode = '23514';
  end if;
  return new;
end
$$;
comment on function menu.check_menu() is
  'Interna: el local de una carta es de su marca; la marca, el local, el canal, el horario y el código no cambian.';
revoke execute on function menu.check_menu() from public;
create trigger check_menu before insert or update on menu.menus for each row execute function menu.check_menu();

-- Una versión publicada no se toca: solo pasa a archivada. Una archivada, nada. Una versión no se borra.
create function menu.check_menu_version()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'DELETE' then
    raise exception 'Una versión de carta no se borra.' using errcode = '42501';
  end if;
  if new.menu_id is distinct from old.menu_id or new.version_number is distinct from old.version_number
     or new.group_id is distinct from old.group_id or new.deleted_at is distinct from old.deleted_at then
    raise exception 'La carta, el número y la vigencia de una versión no cambian.' using errcode = '42501';
  end if;
  if old.status = 'archived' then
    raise exception 'Una versión archivada no se cambia.' using errcode = '42501';
  end if;
  if old.status = 'published'
     and (new.status <> 'archived' or new.reason is distinct from old.reason
          or new.request_id is distinct from old.request_id or new.submitted_by is distinct from old.submitted_by
          or new.submitted_at is distinct from old.submitted_at or new.published_by is distinct from old.published_by
          or new.published_at is distinct from old.published_at or new.archived_at is null) then
    raise exception 'Una versión publicada no se cambia: se arma una versión nueva.' using errcode = '42501';
  end if;
  return new;
end
$$;
comment on function menu.check_menu_version() is
  'Interna: una versión de carta publicada no se cambia (solo pasa a archivada, con su fecha); una archivada, nada; ninguna se borra.';
revoke execute on function menu.check_menu_version() from public;
create trigger check_menu_version before update or delete on menu.menu_versions
  for each row execute function menu.check_menu_version();

-- Los platos de una versión publicada o archivada no se tocan.
create function menu.check_menu_version_item()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_status core.version_status;
begin
  select status into v_status from menu.menu_versions
   where id = case when tg_op = 'DELETE' then old.menu_version_id else new.menu_version_id end;
  if tg_op = 'DELETE' then
    raise exception 'Un plato de una versión de carta no se borra: se quita (borrado lógico) en el borrador.'
      using errcode = '42501';
  end if;
  if tg_op = 'UPDATE' and (new.menu_version_id is distinct from old.menu_version_id
                           or new.menu_item_id is distinct from old.menu_item_id) then
    raise exception 'La versión y el plato de un renglón de carta no cambian.' using errcode = '42501';
  end if;
  if v_status not in ('draft', 'in_review') then
    raise exception 'Los platos de una versión publicada no se cambian: se arma una versión nueva.' using errcode = '42501';
  end if;
  -- En revisión solo se escribe el congelado (al aprobarla): ni altas, ni bajas, ni sección, orden o descripción.
  if v_status = 'in_review' and (tg_op = 'INSERT'
                                 or new.section is distinct from old.section
                                 or new.sort_order is distinct from old.sort_order
                                 or new.description_override is distinct from old.description_override
                                 or new.deleted_at is distinct from old.deleted_at) then
    raise exception 'Una carta en revisión no se cambia: si hay que corregirla, que la rechacen o retirala.'
      using errcode = '42501';
  end if;
  return new;
end
$$;
comment on function menu.check_menu_version_item() is
  'Interna: los platos de una versión de carta solo cambian mientras está abierta (borrador; en revisión, solo el congelado al publicar); nunca se borran.';
revoke execute on function menu.check_menu_version_item() from public;
create trigger check_menu_version_item before insert or update or delete on menu.menu_version_items
  for each row execute function menu.check_menu_version_item();

-- ---------------------------------------------------------------------------
-- 4. Horarios: nacen con el grupo
-- ---------------------------------------------------------------------------
create function menu.create_service_periods()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into menu.service_periods (group_id, name, sort_order)
  values (new.id, 'Todo el día', 10), (new.id, 'Mediodía', 20), (new.id, 'Noche', 30), (new.id, 'Menú ejecutivo', 40);
  return null;
end
$$;
comment on function menu.create_service_periods() is
  'Interna: al crear un grupo se crean sus horarios de carta (Todo el día, Mediodía, Noche y Menú ejecutivo).';
revoke execute on function menu.create_service_periods() from public;
create trigger create_service_periods after insert on org.groups
  for each row execute function menu.create_service_periods();

do $$
begin
  perform core.set_change_context('Horarios de carta (Fase 4, ADR-0078)', 'maintenance');
  insert into menu.service_periods (group_id, name, sort_order)
  select g.id, v.name, v.sort_order
    from org.groups g
   cross join (values ('Todo el día', 10), ('Mediodía', 20), ('Noche', 30), ('Menú ejecutivo', 40)) v (name, sort_order)
   where g.deleted_at is null;
end
$$;

-- ---------------------------------------------------------------------------
-- 5. Lo que muestra un plato en una carta (vigente o congelado)
-- ---------------------------------------------------------------------------
-- El precio de carta de la marca (sin excepciones de local): el del canal y, si no tiene, el de salón.
create function menu.brand_list_price(p_menu_item_id uuid, p_channel_id uuid, p_as_of date)
returns table (sale_price_id uuid, list_value numeric, vat_rate numeric, channel_fallback boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select p.id, p.list_value, p.vat_rate, p.channel_id <> p_channel_id
    from menu.sale_prices p join menu.menu_items i on i.id = p.menu_item_id
   where p.menu_item_id = p_menu_item_id and p.restaurant_id is null and p.valid_from <= p_as_of
     and not p.follows_brand and p.list_value is not null
     and p.channel_id in (p_channel_id, menu.base_channel(i.group_id))
   order by (p.channel_id = p_channel_id) desc, p.valid_from desc, p.entry_number desc
   limit 1
$$;
comment on function menu.brand_list_price(uuid, uuid, date) is
  'Interna: el precio de carta de la marca para un plato y canal a una fecha (si el canal no tiene, el de salón). Para las cartas de la marca, que no tienen un local.';
revoke execute on function menu.brand_list_price(uuid, uuid, date) from public;

-- El precio que lleva un plato en una carta: el de la marca en una carta de la marca; el del local (con su excepción)
-- en la carta de un local.
create function menu.menu_list_price(p_menu_item_id uuid, p_menu_id uuid)
returns table (sale_price_id uuid, list_value numeric, vat_rate numeric, channel_fallback boolean)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_m menu.menus;
begin
  select * into v_m from menu.menus where id = p_menu_id;
  if v_m.restaurant_id is null then
    return query select * from menu.brand_list_price(p_menu_item_id, v_m.channel_id, recipes.today());
  else
    return query select p.sale_price_id, p.list_value, p.vat_rate, p.channel_fallback
                   from menu.resolve_sale_price(p_menu_item_id, v_m.restaurant_id, v_m.channel_id, recipes.today()) p
                  where p.list_value is not null;
  end if;
end
$$;
comment on function menu.menu_list_price(uuid, uuid) is
  'Interna: el precio de carta vigente de un plato en una carta (de la marca o del local, con su canal).';
revoke execute on function menu.menu_list_price(uuid, uuid) from public;

-- Los alérgenos (contiene o puede contener) y el sin TACC de varias versiones de receta, en una sola consulta: la misma
-- regla que recipes.version_allergens, con sus preparaciones hasta 10 niveles (una preparación sin vigente o un árbol
-- cortado dejan todo sin verificar). No mira permisos: quien la llama filtra lo que la sesión puede ver.
create function menu.versions_allergens(p_version_ids uuid[])
returns table (recipe_version_id uuid, allergens jsonb, gluten_free boolean)
language sql
stable
security definer
set search_path = ''
as $$
  with recursive tree (root, version_id, depth) as (
    select r, r, 0 from unnest(p_version_ids) r
    union
    select t.root, sv.id, t.depth + 1
      from tree t
      join recipes.recipe_components c
        on c.recipe_version_id = t.version_id and c.deleted_at is null and c.sub_recipe_id is not null
      join recipes.recipe_versions sv on sv.recipe_id = c.sub_recipe_id and sv.status = 'published'
     where t.depth < 10
  ), flags as (
    select t.root,
           bool_or(exists (select 1 from recipes.recipe_components c
                            where c.recipe_version_id = t.version_id and c.deleted_at is null
                              and c.sub_recipe_id is not null
                              and (t.depth >= 10
                                   or not exists (select 1 from recipes.recipe_versions sv
                                                   where sv.recipe_id = c.sub_recipe_id and sv.status = 'published'))))
             as missing
      from tree t group by t.root
  ), ings as (
    select distinct t.root, c.ingredient_id
      from tree t
      join recipes.recipe_components c
        on c.recipe_version_id = t.version_id and c.deleted_at is null and c.ingredient_id is not null
  ), st as (
    select f.root, a.name, a.is_gluten,
           case when bool_or(ia.status = 'contains') then 'contains'
                when bool_or(ia.status = 'may_contain') then 'may_contain'
                when f.missing then 'not_verified'
                when count(i.ingredient_id) > 0
                     and count(i.ingredient_id) = count(*) filter (where ia.status = 'free_verified') then 'free_verified'
                else 'not_verified' end as status
      from flags f
      join recipes.recipe_versions v on v.id = f.root
      join catalog.allergens a on a.group_id = v.group_id and a.deleted_at is null
      left join ings i on i.root = f.root
      left join catalog.ingredient_allergens ia
        on ia.ingredient_id = i.ingredient_id and ia.allergen_id = a.id and ia.deleted_at is null
     group by f.root, f.missing, a.id, a.name, a.is_gluten
  )
  select root,
         coalesce(jsonb_agg(name order by name) filter (where status in ('contains', 'may_contain')), '[]'::jsonb),
         -- Sin TACC: solo si el grupo marcó cuál es el gluten y la receta lo tiene verificado como libre.
         case when bool_or(is_gluten) then bool_or(is_gluten and status = 'free_verified') end
    from st group by root
$$;
comment on function menu.versions_allergens(uuid[]) is
  'Interna: los alérgenos (contiene o puede contener) y el sin TACC de varias versiones de receta a la vez, con la regla de recipes.version_allergens. No mira permisos: quien la llama oculta lo que la sesión no puede ver.';
revoke execute on function menu.versions_allergens(uuid[]) from public;

-- Los platos de una versión, cada uno con lo que muestra: lo congelado si está publicada o archivada; lo vigente si
-- está abierta (los alérgenos, de la versión publicada de la receta o de la variante del local; un combo o menú suma
-- los de todas sus partes y es sin TACC solo si todas lo son; si falta una receta publicada o la sesión no puede
-- verla, null: «sin verificar», nunca una lista vacía). Sin p_with_allergens, no los calcula (la comparación entre
-- versiones y el impacto no los usan). p_for_freeze (solo al publicar) no filtra por lo que ve quien aprueba: lo
-- congelado sale de la regla, no de la sesión.
create function menu.version_lines(p_version_id uuid, p_with_allergens boolean default true,
                                   p_for_freeze boolean default false)
returns table (menu_item_id uuid, code text, section text, sort_order integer, display_name text, description text,
               list_value numeric, vat_rate numeric, sale_price_id uuid, channel_fallback boolean, allergens jsonb,
               gluten_free boolean, item_status menu.menu_item_status, listed_on date, recipe_id uuid)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_v       menu.menu_versions;
  v_m       menu.menus;
  v_visible uuid[];
begin
  select * into v_v from menu.menu_versions where id = p_version_id;
  select * into v_m from menu.menus where id = v_v.menu_id;
  if v_v.status in ('published', 'archived') then
    return query
    select l.menu_item_id, i.code, l.section, l.sort_order, l.display_name, l.menu_description, l.list_value, l.vat_rate,
           l.sale_price_id, false, l.allergens, l.gluten_free, i.status, i.listed_on, i.recipe_id
      from menu.menu_version_items l join menu.menu_items i on i.id = l.menu_item_id
     where l.menu_version_id = p_version_id and l.deleted_at is null
     order by l.sort_order, l.display_name;
    return;
  end if;
  -- Lo que la sesión puede ver del Recetario, una sola vez (es lo caro).
  if p_with_allergens and not p_for_freeze then
    v_visible := array(select recipes.visible_version_ids());
  end if;
  return query
  with base as (
    select l.menu_item_id, i.code, l.section, l.sort_order, i.display_name,
           coalesce(l.description_override, i.menu_description) as description, i.status, i.listed_on, i.recipe_id
      from menu.menu_version_items l
      join menu.menu_items i on i.id = l.menu_item_id
     where l.menu_version_id = p_version_id and l.deleted_at is null
  ), parts as (
    -- Las recetas de cada plato: las de sus partes si es un combo o menú; si no, la suya.
    select b.menu_item_id,
           (select rv.id from recipes.recipe_versions rv
             where rv.recipe_id = case when v_m.restaurant_id is null then pr.recipe_id
                                       else menu.effective_recipe(pr.recipe_id, v_m.restaurant_id) end
               and rv.status = 'published' and rv.deleted_at is null) as rv_id
      from base b
      cross join lateral (
        select c.recipe_id from menu.menu_item_components c
         where c.menu_item_id = b.menu_item_id and c.deleted_at is null
        union all
        select b.recipe_id
         where not exists (select 1 from menu.menu_item_components c
                            where c.menu_item_id = b.menu_item_id and c.deleted_at is null)) pr
     where p_with_allergens
  ), al as (
    select * from menu.versions_allergens(array(select distinct pt.rv_id from parts pt
                                                 where p_for_freeze or pt.rv_id = any (v_visible)))
     where p_with_allergens
  ), item_al as (
    select pt.menu_item_id,
           bool_and(a.recipe_version_id is not null
                    and (p_for_freeze or pt.rv_id = any (v_visible))) as known,
           bool_or(a.gluten_free is null) as gluten_unknown,
           bool_and(a.gluten_free) as gluten_all,
           array_agg(a.allergens) as lists
      from parts pt left join al a on a.recipe_version_id = pt.rv_id
     group by pt.menu_item_id
  )
  select b.menu_item_id, b.code, b.section, b.sort_order, b.display_name, b.description, p.list_value, p.vat_rate,
         p.sale_price_id, coalesce(p.channel_fallback, false),
         case when ia.known then (select coalesce(jsonb_agg(distinct x.v order by x.v), '[]'::jsonb)
                                    from unnest(ia.lists) j, jsonb_array_elements_text(j) x (v)) end,
         case when ia.known and not ia.gluten_unknown then ia.gluten_all end,
         b.status, b.listed_on, b.recipe_id
    from base b
    left join lateral menu.menu_list_price(b.menu_item_id, v_m.id) p on true
    left join item_al ia on ia.menu_item_id = b.menu_item_id
   order by b.sort_order, b.display_name;
end
$$;
comment on function menu.version_lines(uuid, boolean, boolean) is
  'Interna: los platos de una versión de carta con lo que muestran. Publicada o archivada: lo congelado. Abierta: el nombre, la descripción, el precio y los alérgenos vigentes (un combo suma los de sus partes; sin verificar si falta una receta publicada o la sesión no la ve). p_for_freeze, solo al publicar: sin filtrar por la sesión.';
revoke execute on function menu.version_lines(uuid, boolean, boolean) from public;

-- ---------------------------------------------------------------------------
-- 6. Armar la carta
-- ---------------------------------------------------------------------------
-- La sección de un plato: el rubro de su receta (el de arriba, si es un subrubro).
create function menu.item_section(p_menu_item_id uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select left(coalesce(pc.name, c.name, 'Otros'), 60)
    from menu.menu_items i
    join recipes.recipes r on r.id = i.recipe_id
    left join recipes.recipe_categories c on c.id = r.category_id
    left join recipes.recipe_categories pc on pc.id = c.parent_id
   where i.id = p_menu_item_id
$$;
comment on function menu.item_section(uuid) is 'Interna: la sección de carta por defecto de un plato (el rubro de su receta).';
revoke execute on function menu.item_section(uuid) from public;

-- Si el plato se puede poner en una carta: es de la marca, no está dado de baja y se vende en el local (o, en una
-- carta de la marca, en alguno de sus locales).
create function menu.item_fits_menu(p_menu_item_id uuid, p_menu_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from menu.menu_items i join menu.menus m on m.id = p_menu_id and m.brand_id = i.brand_id
     where i.id = p_menu_item_id and i.deleted_at is null and i.status <> 'retired'
       and ((m.restaurant_id is not null and menu.sold_in(i.recipe_id, m.restaurant_id))
            or (m.restaurant_id is null
                and exists (select 1 from org.restaurants r where r.brand_id = m.brand_id and r.deleted_at is null
                                                              and menu.sold_in(i.recipe_id, r.id)))))
$$;
comment on function menu.item_fits_menu(uuid, uuid) is
  'Interna: si un plato puede ir en una carta: de la marca, no dado de baja y que se vende en el local de la carta (o en algún local de la marca).';
revoke execute on function menu.item_fits_menu(uuid, uuid) from public;

-- Alta de una carta (el modal): la carta y su borrador 1 con los platos de la marca que se venden ahí.
create function menu.create_menu(p_brand_id uuid, p_restaurant_id uuid, p_channel_id uuid, p_service_period_id uuid,
                                 p_name text, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_brand   org.brands;
  v_menu    uuid;
  v_version uuid;
  v_code    text;
  v_prefix  text;
begin
  select * into v_brand from org.brands where id = p_brand_id and deleted_at is null;
  if v_brand.id is null or not core.has_permission_in_brand('menu.manage_items', p_brand_id) then
    return core.deny('menu.create_menu', 'No tenés permiso para armar cartas de esta marca.', null,
                     jsonb_build_object('brand_id', p_brand_id), v_brand.group_id, p_brand_id, p_restaurant_id);
  end if;
  if p_reason is null or length(btrim(p_reason)) < 3 or length(p_reason) > 500 then
    raise exception 'Escribí el motivo (de 3 a 500 letras).' using errcode = '22023';
  end if;
  if p_name is null or length(btrim(p_name)) = 0 then
    raise exception 'Falta el nombre de la carta.' using errcode = '22023';
  end if;
  if p_restaurant_id is not null and not exists (select 1 from org.restaurants r where r.id = p_restaurant_id
                                                   and r.brand_id = p_brand_id and r.deleted_at is null) then
    raise exception 'El local no es de la marca.' using errcode = '22023';
  end if;
  if not exists (select 1 from menu.sales_channels c where c.id = p_channel_id and c.group_id = v_brand.group_id
                                                       and c.deleted_at is null) then
    raise exception 'El canal no es del grupo.' using errcode = '22023';
  end if;
  if not exists (select 1 from menu.service_periods s where s.id = p_service_period_id and s.group_id = v_brand.group_id
                                                        and s.is_active and s.deleted_at is null) then
    raise exception 'El horario no es del grupo o está dado de baja.' using errcode = '22023';
  end if;
  if exists (select 1 from menu.menus m where m.brand_id = p_brand_id and m.restaurant_id is not distinct from p_restaurant_id
                                          and m.channel_id = p_channel_id and m.service_period_id = p_service_period_id
                                          and m.deleted_at is null) then
    raise exception 'Ya hay una carta para ese canal y horario: armá una versión nueva de esa.' using errcode = '23505';
  end if;
  perform core.set_change_context(btrim(p_reason), 'manual');
  v_prefix := 'CARTA-' || coalesce(nullif(left(regexp_replace(upper(v_brand.code), '[^A-Z0-9]', '', 'g'), 3), ''), 'GEN') || '-';
  v_code := catalog.next_code(v_brand.group_id, v_prefix, 3);
  insert into menu.menus (group_id, brand_id, restaurant_id, channel_id, service_period_id, code, name)
  values (v_brand.group_id, p_brand_id, p_restaurant_id, p_channel_id, p_service_period_id, v_code, btrim(p_name))
  returning id into v_menu;
  insert into menu.menu_versions (group_id, menu_id, version_number, status, reason)
  values (v_brand.group_id, v_menu, 1, 'draft', btrim(p_reason))
  returning id into v_version;
  insert into menu.menu_version_items (group_id, menu_version_id, menu_item_id, section, sort_order)
  select v_brand.group_id, v_version, x.id, x.section, (row_number() over (order by x.section, x.display_name) * 10)::integer
    from (select i.id, i.display_name, menu.item_section(i.id) as section
            from menu.menu_items i
           where i.brand_id = p_brand_id and i.deleted_at is null and i.status <> 'retired'
             and menu.item_fits_menu(i.id, v_menu)) x;
  return jsonb_build_object('result', 'applied', 'id', v_menu, 'version_id', v_version, 'code', v_code);
end
$$;
comment on function menu.create_menu(uuid, uuid, uuid, uuid, text, text) is
  'Alta de una carta (de la marca o de un local), con código automático CARTA-<marca>-NNN, y su borrador 1 con los platos de la marca que se venden ahí, ordenados por rubro. Pide menu.manage_items en la marca.';
revoke execute on function menu.create_menu(uuid, uuid, uuid, uuid, text, text) from public;
grant execute on function menu.create_menu(uuid, uuid, uuid, uuid, text, text) to authenticated;

-- Versión nueva: copia la publicada en un borrador.
create function menu.new_menu_version(p_menu_id uuid, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_m       menu.menus;
  v_pub     menu.menu_versions;
  v_version uuid;
  v_number  integer;
  v_left    jsonb;
begin
  select * into v_m from menu.menus where id = p_menu_id and deleted_at is null for update;
  if v_m.id is null or not core.has_permission_in_brand('menu.manage_items', v_m.brand_id) then
    return core.deny('menu.new_menu_version', 'No tenés permiso para armar cartas de esta marca.', null,
                     jsonb_build_object('menu_id', p_menu_id), v_m.group_id, v_m.brand_id, v_m.restaurant_id);
  end if;
  if p_reason is null or length(btrim(p_reason)) < 3 or length(p_reason) > 500 then
    raise exception 'Escribí el motivo (de 3 a 500 letras).' using errcode = '22023';
  end if;
  if exists (select 1 from menu.menu_versions v where v.menu_id = p_menu_id and v.status in ('draft', 'in_review')
                                                  and v.deleted_at is null) then
    raise exception 'La carta ya tiene una versión abierta (borrador o en revisión).' using errcode = '23505';
  end if;
  select * into v_pub from menu.menu_versions where menu_id = p_menu_id and status = 'published' and deleted_at is null;
  if v_pub.id is null then
    raise exception 'La carta no tiene una versión publicada para copiar.' using errcode = '23514';
  end if;
  perform core.set_change_context(btrim(p_reason), 'manual');
  select coalesce(max(version_number), 0) + 1 into v_number from menu.menu_versions where menu_id = p_menu_id;
  insert into menu.menu_versions (group_id, menu_id, version_number, status, reason)
  values (v_m.group_id, p_menu_id, v_number, 'draft', btrim(p_reason))
  returning id into v_version;
  insert into menu.menu_version_items (group_id, menu_version_id, menu_item_id, section, sort_order, description_override)
  select l.group_id, v_version, l.menu_item_id, l.section, l.sort_order, l.description_override
    from menu.menu_version_items l join menu.menu_items i on i.id = l.menu_item_id
   where l.menu_version_id = v_pub.id and l.deleted_at is null and menu.item_fits_menu(l.menu_item_id, p_menu_id);
  -- Los que ya no pueden ir (dados de baja o que el local dejó de vender), para avisarlos.
  select coalesce(jsonb_agg(l.display_name order by l.display_name), '[]'::jsonb) into v_left
    from menu.menu_version_items l
   where l.menu_version_id = v_pub.id and l.deleted_at is null and not menu.item_fits_menu(l.menu_item_id, p_menu_id);
  return jsonb_build_object('result', 'applied', 'version_id', v_version, 'version_number', v_number, 'left_out', v_left);
end
$$;
comment on function menu.new_menu_version(uuid, text) is
  'Arma una versión nueva de una carta: un borrador con los platos de la publicada que todavía pueden ir (sin los dados de baja ni los que el local dejó de vender; devuelve sus nombres en left_out). Una sola versión abierta por carta. Pide menu.manage_items en la marca.';
revoke execute on function menu.new_menu_version(uuid, text) from public;
grant execute on function menu.new_menu_version(uuid, text) to authenticated;

-- Guardado en lote del borrador: nombre de la carta, altas y bajas de platos, sección, orden y descripción.
-- p_changes: {name, add: [menu_item_id], remove: [menu_item_id],
--             items: [{menu_item_id, section, sort_order, description (vacía: la del plato)}]}.
create function menu.save_menu_draft(p_version_id uuid, p_changes jsonb, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_v       menu.menu_versions;
  v_m       menu.menus;
  v_id      uuid;
  v_e       jsonb;
  v_n       integer := 0;
  v_rows    integer;
  v_name    text;
  v_section text;
  v_order   integer;
  v_desc    text;
  v_next    integer;
begin
  select * into v_v from menu.menu_versions where id = p_version_id and deleted_at is null for update;
  select * into v_m from menu.menus where id = v_v.menu_id and deleted_at is null;
  if v_v.id is null or v_m.id is null or not core.has_permission_in_brand('menu.manage_items', v_m.brand_id) then
    return core.deny('menu.save_menu_draft', 'No tenés permiso para armar cartas de esta marca.', null,
                     jsonb_build_object('version_id', p_version_id), v_m.group_id, v_m.brand_id, v_m.restaurant_id);
  end if;
  if p_reason is null or length(btrim(p_reason)) < 3 or length(p_reason) > 500 then
    raise exception 'Escribí el motivo del cambio (de 3 a 500 letras).' using errcode = '22023';
  end if;
  if v_v.status <> 'draft' then
    raise exception 'Solo se cambia un borrador: esta versión está %.',
      case v_v.status when 'in_review' then 'en revisión' when 'published' then 'publicada' else 'archivada' end
      using errcode = '23514';
  end if;
  if jsonb_typeof(coalesce(p_changes, 'null'::jsonb)) <> 'object'
     or jsonb_typeof(coalesce(p_changes -> 'add', '[]'::jsonb)) <> 'array'
     or jsonb_typeof(coalesce(p_changes -> 'remove', '[]'::jsonb)) <> 'array'
     or jsonb_typeof(coalesce(p_changes -> 'items', '[]'::jsonb)) <> 'array' then
    raise exception 'Los cambios no tienen la forma esperada.' using errcode = '22023';
  end if;
  if jsonb_array_length(coalesce(p_changes -> 'add', '[]'::jsonb)) + jsonb_array_length(coalesce(p_changes -> 'remove', '[]'::jsonb))
     + jsonb_array_length(coalesce(p_changes -> 'items', '[]'::jsonb)) > 600 then
    raise exception 'Demasiados cambios en un lote.' using errcode = '22023';
  end if;
  perform core.set_change_context(btrim(p_reason), 'manual');

  if p_changes ? 'name' then
    v_name := btrim(p_changes ->> 'name');
    if v_name is null or length(v_name) = 0 or length(v_name) > 120 or v_name ~ '[<>]' then
      raise exception 'El nombre de la carta va de 1 a 120 letras.' using errcode = '22023';
    end if;
    if v_name <> v_m.name then
      update menu.menus set name = v_name where id = v_m.id;
      v_n := v_n + 1;
    end if;
  end if;

  for v_e in select * from jsonb_array_elements(coalesce(p_changes -> 'remove', '[]'::jsonb)) loop
    v_id := (v_e #>> '{}')::uuid;
    update menu.menu_version_items set deleted_at = now(), deleted_by = core.current_actor_id()
     where menu_version_id = v_v.id and menu_item_id = v_id and deleted_at is null;
    get diagnostics v_rows = row_count;
    if v_rows = 0 then
      raise exception 'Uno de los platos que se quita no está en la carta.' using errcode = '22023';
    end if;
    v_n := v_n + 1;
  end loop;

  select coalesce(max(sort_order), 0) into v_next from menu.menu_version_items
   where menu_version_id = v_v.id and deleted_at is null;
  for v_e in select * from jsonb_array_elements(coalesce(p_changes -> 'add', '[]'::jsonb)) loop
    v_id := (v_e #>> '{}')::uuid;
    if not menu.item_fits_menu(v_id, v_m.id) then
      raise exception 'Uno de los platos no es de la marca, está dado de baja o no se vende en ese local.'
        using errcode = '23514';
    end if;
    if exists (select 1 from menu.menu_version_items where menu_version_id = v_v.id and menu_item_id = v_id
                                                       and deleted_at is null) then
      raise exception 'Uno de los platos ya está en la carta.' using errcode = '23505';
    end if;
    v_next := least(v_next + 10, 100000);
    insert into menu.menu_version_items (group_id, menu_version_id, menu_item_id, section, sort_order)
    values (v_v.group_id, v_v.id, v_id, menu.item_section(v_id), v_next);
    v_n := v_n + 1;
  end loop;

  for v_e in select * from jsonb_array_elements(coalesce(p_changes -> 'items', '[]'::jsonb)) loop
    if jsonb_typeof(v_e) <> 'object' then
      raise exception 'Los cambios no tienen la forma esperada.' using errcode = '22023';
    end if;
    v_id := (v_e ->> 'menu_item_id')::uuid;
    v_section := nullif(btrim(v_e ->> 'section'), '');
    v_order := (v_e ->> 'sort_order')::integer;
    v_desc := nullif(btrim(v_e ->> 'description'), '');
    if (v_e ? 'section' and (v_section is null or length(v_section) > 60 or v_section ~ '[<>]'))
       or (v_e ? 'sort_order' and (v_order is null or v_order not between 0 and 100000))
       or (v_desc is not null and (length(v_desc) > 600 or v_desc ~ '[<>]')) then
      raise exception 'La sección (hasta 60 letras), el orden o la descripción (hasta 600) no son válidos.'
        using errcode = '22023';
    end if;
    -- Una sección que ya existe en la marca se escribe igual («postres » es «Postres»): no se duplica en la carta.
    if v_section is not null then
      v_section := coalesce((select x.section from menu.menu_version_items x
                               join menu.menu_versions xv on xv.id = x.menu_version_id
                               join menu.menus xm on xm.id = xv.menu_id
                              where xm.brand_id = v_m.brand_id and x.deleted_at is null
                                and catalog.list_key(x.section) = catalog.list_key(v_section)
                              order by (x.menu_version_id = v_v.id) desc, x.created_at
                              limit 1), v_section);
    end if;
    update menu.menu_version_items
       set section = case when v_e ? 'section' then v_section else section end,
           sort_order = case when v_e ? 'sort_order' then v_order else sort_order end,
           description_override = case when v_e ? 'description' then v_desc else description_override end
     where menu_version_id = v_v.id and menu_item_id = v_id and deleted_at is null;
    get diagnostics v_rows = row_count;
    if v_rows = 0 then
      raise exception 'Uno de los platos que se cambia no está en la carta.' using errcode = '22023';
    end if;
    v_n := v_n + 1;
  end loop;
  return jsonb_build_object('result', 'applied', 'changes', v_n);
end
$$;
comment on function menu.save_menu_draft(uuid, jsonb, text) is
  'Guarda en lote el borrador de una carta: nombre, altas y bajas de platos (con motivo), sección, orden y descripción propia. Solo en borrador; un dato inválido rechaza el lote entero. Pide menu.manage_items en la marca.';
revoke execute on function menu.save_menu_draft(uuid, jsonb, text) from public;
grant execute on function menu.save_menu_draft(uuid, jsonb, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 7. Mandar a aprobar y publicar
-- ---------------------------------------------------------------------------
-- Qué cambia una versión contra la publicada: altas, bajas y precios o nombres distintos.
create function menu.version_diff(p_version_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_v   menu.menu_versions;
  v_pub uuid;
begin
  select * into v_v from menu.menu_versions where id = p_version_id;
  select id into v_pub from menu.menu_versions
   where menu_id = v_v.menu_id and deleted_at is null and id <> v_v.id
     and (case when v_v.status in ('published', 'archived') then status in ('published', 'archived')
                                                                and version_number < v_v.version_number
               else status = 'published' end)
   order by version_number desc limit 1;
  return (
    with a as (select * from menu.version_lines(p_version_id, false)),
         b as (select * from menu.version_lines(v_pub, false) where v_pub is not null)
    select jsonb_build_object(
      'against_version', (select version_number from menu.menu_versions where id = v_pub),
      'added', coalesce((select jsonb_agg(jsonb_build_object('menu_item_id', a.menu_item_id, 'display_name', a.display_name,
                                                             'list_value', a.list_value) order by a.display_name)
                           from a where v_pub is not null and not exists (select 1 from b where b.menu_item_id = a.menu_item_id)),
                        '[]'::jsonb),
      'removed', coalesce((select jsonb_agg(jsonb_build_object('menu_item_id', b.menu_item_id, 'display_name', b.display_name,
                                                               'list_value', b.list_value) order by b.display_name)
                             from b where not exists (select 1 from a where a.menu_item_id = b.menu_item_id)), '[]'::jsonb),
      'changed', coalesce((select jsonb_agg(jsonb_build_object(
                                   'menu_item_id', a.menu_item_id, 'display_name', a.display_name,
                                   'before_name', b.display_name, 'before_value', b.list_value, 'after_value', a.list_value,
                                   'description_changed', a.description is distinct from b.description)
                                 order by a.display_name)
                             from a join b on b.menu_item_id = a.menu_item_id
                            where a.list_value is distinct from b.list_value or a.display_name is distinct from b.display_name
                               or a.description is distinct from b.description), '[]'::jsonb)));
end
$$;
comment on function menu.version_diff(uuid) is
  'Interna: qué cambia una versión de carta contra la publicada (o, si ya está publicada, contra la anterior): platos que entran, que salen y los que cambian de precio, nombre o descripción.';
revoke execute on function menu.version_diff(uuid) from public;

create function menu.submit_menu_version(p_version_id uuid, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor    uuid := core.current_actor_id();
  v_v        menu.menu_versions;
  v_m        menu.menus;
  v_missing  text;
  v_diff     jsonb;
  v_pub      integer;
  v_req      uuid;
  v_editors  jsonb;
begin
  select * into v_v from menu.menu_versions where id = p_version_id and deleted_at is null for update;
  select * into v_m from menu.menus where id = v_v.menu_id and deleted_at is null;
  if v_v.id is null or v_m.id is null or not core.has_permission_in_brand('menu.manage_items', v_m.brand_id) then
    return core.deny('menu.submit_menu_version', 'No tenés permiso para mandar a aprobar cartas de esta marca.', null,
                     jsonb_build_object('version_id', p_version_id), v_m.group_id, v_m.brand_id, v_m.restaurant_id);
  end if;
  if p_reason is null or length(btrim(p_reason)) < 3 or length(p_reason) > 500 then
    raise exception 'Escribí el motivo (de 3 a 500 letras).' using errcode = '22023';
  end if;
  if v_v.status <> 'draft' then
    raise exception 'Solo se manda a aprobar un borrador.' using errcode = '23514';
  end if;
  if not exists (select 1 from menu.menu_version_items where menu_version_id = v_v.id and deleted_at is null) then
    raise exception 'La carta no tiene platos.' using errcode = '23514';
  end if;
  select string_agg(format('«%s»', i.display_name), ', ' order by i.display_name) into v_missing
    from menu.menu_version_items l join menu.menu_items i on i.id = l.menu_item_id
   where l.menu_version_id = v_v.id and l.deleted_at is null and not menu.item_fits_menu(l.menu_item_id, v_m.id);
  if v_missing is not null then
    raise exception 'Ya no pueden ir en esta carta (dados de baja o que el local dejó de vender): %. Sacalos de la carta.',
      v_missing using errcode = '23514';
  end if;
  select string_agg(format('«%s»', l.display_name), ', ' order by l.display_name) into v_missing
    from (select * from menu.version_lines(v_v.id, false) where list_value is null limit 3) l;
  if v_missing is not null then
    raise exception 'Sin precio en ese canal: %. Proponé el precio o sacalos de la carta.', v_missing using errcode = '23514';
  end if;
  perform core.set_change_context(btrim(p_reason), 'manual');
  v_diff := menu.version_diff(v_v.id);
  -- No la aprueba quien la mandó ni quien armó o cambió el borrador (la separación entre quien hace y quien aprueba).
  select coalesce(jsonb_agg(distinct u), '[]'::jsonb) into v_editors
    from (select v_actor as u
          union select v_v.created_by union select v_v.updated_by
          union select l.created_by from menu.menu_version_items l where l.menu_version_id = v_v.id
          union select l.updated_by from menu.menu_version_items l where l.menu_version_id = v_v.id
          union select l.deleted_by from menu.menu_version_items l where l.menu_version_id = v_v.id) x
   where u is not null;
  select version_number into v_pub from menu.menu_versions where menu_id = v_m.id and status = 'published' and deleted_at is null;
  v_req := workflow.request_approval(
    'menu.publish_menu', v_m.group_id, v_m.brand_id, v_m.restaurant_id, null, v_v.id,
    jsonb_build_object('menu_id', v_m.id, 'version_id', v_v.id, 'code', v_m.code, 'menu_name', v_m.name,
                       'version_number', v_v.version_number,
                       'items', (select count(*) from menu.menu_version_items where menu_version_id = v_v.id and deleted_at is null),
                       'added', jsonb_array_length(v_diff -> 'added'), 'removed', jsonb_array_length(v_diff -> 'removed'),
                       'changed', jsonb_array_length(v_diff -> 'changed'),
                       'excluded_approvers', v_editors),
    jsonb_build_object('version_number', v_pub),
    btrim(p_reason));
  update menu.menu_versions set status = 'in_review', request_id = v_req, submitted_by = v_actor, submitted_at = now()
   where id = v_v.id;
  return jsonb_build_object('result', 'applied', 'request_id', v_req);
end
$$;
comment on function menu.submit_menu_version(uuid, text) is
  'Manda a aprobar el borrador de una carta: tiene platos y todos tienen precio en su canal. Crea la solicitud para Dirección General (menu.publish_menu) y la versión queda en revisión. Pide menu.manage_items en la marca.';
revoke execute on function menu.submit_menu_version(uuid, text) from public;
grant execute on function menu.submit_menu_version(uuid, text) to authenticated;

-- Aprobada por Dirección General: congela y publica, archiva la anterior y avisa a los locales.
create function menu.apply_menu_version(p_request_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_req     workflow.approval_requests;
  v_v       menu.menu_versions;
  v_m       menu.menus;
  v_missing text;
  v_users   uuid[];
begin
  v_req := workflow.approved_request(p_request_id);
  select * into v_v from menu.menu_versions
   where id = (v_req.proposed_changes ->> 'version_id')::uuid and deleted_at is null for update;
  if v_v.id is null or v_v.status <> 'in_review' or v_v.request_id is distinct from v_req.id then
    perform workflow.cannot_apply('La versión de la carta ya no está esperando esta aprobación.');
  end if;
  select * into v_m from menu.menus where id = v_v.menu_id and deleted_at is null;
  if v_m.id is null then
    perform workflow.cannot_apply('La carta ya no existe.');
  end if;
  -- Se vuelve a validar: un plato se pudo dar de baja o quedarse sin precio mientras esperaba.
  select string_agg(format('«%s»', i.display_name), ', ' order by i.display_name) into v_missing
    from menu.menu_version_items l join menu.menu_items i on i.id = l.menu_item_id
   where l.menu_version_id = v_v.id and l.deleted_at is null and not menu.item_fits_menu(l.menu_item_id, v_m.id);
  if v_missing is not null then
    perform workflow.cannot_apply(format('%s se dieron de baja o se dejaron de vender mientras esperaba', v_missing));
  end if;
  select string_agg(format('«%s»', l.display_name), ', ' order by l.display_name) into v_missing
    from (select * from menu.version_lines(v_v.id, false) where list_value is null limit 3) l;
  if v_missing is not null then
    perform workflow.cannot_apply(format('%s ya no tiene precio en ese canal', v_missing));
  end if;
  -- Se congela lo que se imprime (decisión 2).
  update menu.menu_version_items l
     set display_name = x.display_name, menu_description = x.description, list_value = x.list_value,
         vat_rate = x.vat_rate, sale_price_id = x.sale_price_id, allergens = x.allergens, gluten_free = x.gluten_free
    from menu.version_lines(v_v.id, true, true) x
   where l.menu_version_id = v_v.id and l.menu_item_id = x.menu_item_id and l.deleted_at is null;
  update menu.menu_versions set status = 'archived', archived_at = now()
   where menu_id = v_m.id and status = 'published' and deleted_at is null;
  update menu.menu_versions set status = 'published', published_by = core.current_actor_id(), published_at = now()
   where id = v_v.id;
  -- Aviso a los gerentes de los locales donde vale la carta: el local de la excepción o, en una de la marca, los
  -- locales sin carta propia para ese canal y horario. Basta con que vean la carta (el aviso no lleva costos).
  select array_agg(distinct a.user_id) into v_users
    from org.restaurants r
    join core.user_role_assignments a on a.group_id = r.group_id and a.deleted_at is null
                                     and a.valid_from <= now() and (a.valid_until is null or a.valid_until > now())
                                     and (a.scope_type = 'group'
                                          or (a.scope_type = 'brand' and a.brand_id = r.brand_id)
                                          or (a.scope_type = 'restaurant' and a.restaurant_id = r.id))
    join core.roles ro on ro.id = a.role_id and ro.deleted_at is null and ro.code = 'restaurant_manager'
   where r.brand_id = v_m.brand_id and r.deleted_at is null
     and (r.id = v_m.restaurant_id
          or (v_m.restaurant_id is null
              and not exists (select 1 from menu.menus x
                               where x.brand_id = v_m.brand_id and x.restaurant_id = r.id and x.channel_id = v_m.channel_id
                                 and x.service_period_id = v_m.service_period_id and x.deleted_at is null
                                 and exists (select 1 from menu.menu_versions xv where xv.menu_id = x.id
                                                                                   and xv.status = 'published'))))
     and core.user_has_permission_for_scope(a.user_id, 'menu.view', 'restaurant', r.group_id, r.brand_id, r.id);
  insert into core.notifications (recipient_user_id, group_id, kind, title, body, link)
  select u, v_m.group_id, 'menu_published',
         left(format('Se publicó la carta «%s» (versión %s)', v_m.name, v_v.version_number), 200),
         left(format('Ya vale la versión %s de la carta %s. La carta para imprimir está en Precios y Carta → Cartas.',
                     v_v.version_number, v_m.code), 500),
         format('/precios-y-carta/cartas/%s', v_m.id)
    from unnest(v_users) u;
end
$$;
comment on function menu.apply_menu_version(uuid) is
  'Interna (aprobación menu.publish_menu): Dirección General aprobó la carta. Vuelve a validar (ningún plato dado de baja ni sin precio), congela precio, nombre, descripción y alérgenos de cada plato, archiva la versión publicada anterior, publica esta y avisa a los gerentes de los locales donde vale.';
revoke execute on function menu.apply_menu_version(uuid) from public;

do $$
begin
  perform core.set_change_context('Aprobación de cartas (Fase 4, ADR-0078)', 'maintenance');
  insert into workflow.approval_workflows (code, name, description, required_permission, approver_role_codes,
                                           min_approvers, apply_function, entity_table)
  values ('menu.publish_menu', 'Carta',
          'Una versión de carta armada por el Director de Marca, el Controller o Dirección. La aprueba Dirección General, nunca quien la mandó, y queda publicada en el mismo acto (decisión 1 de Joaco, ADR-0078).',
          'menu.publish_menus', array['general_management'], 1, 'menu.apply_menu_version(uuid)'::regprocedure,
          'menu.menu_versions');
end
$$;

-- Si Dirección la rechaza, o quien la mandó la retira, la versión vuelve a borrador.
create function menu.on_menu_request_resolved()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if old.status <> 'pending' or new.status not in ('rejected', 'cancelled') then
    return new;
  end if;
  update menu.menu_versions set status = 'draft', request_id = null, submitted_by = null, submitted_at = null
   where request_id = new.id and status = 'in_review';
  return new;
end
$$;
comment on function menu.on_menu_request_resolved() is
  'Interna: si se rechaza o se retira la aprobación de una carta, la versión vuelve a borrador para corregirla.';
revoke execute on function menu.on_menu_request_resolved() from public;
create trigger menu_version_request_resolved after update of status on workflow.approval_requests
  for each row execute function menu.on_menu_request_resolved();

-- ---------------------------------------------------------------------------
-- 8. Horarios desde Configuración
-- ---------------------------------------------------------------------------
-- p_changes: [{id (vacío: alta), name, is_active}].
create function menu.save_service_periods(p_group_id uuid, p_changes jsonb, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_e    jsonb;
  v_n    integer := 0;
  v_name text;
  v_rows integer;
begin
  if not exists (select 1 from org.groups g where g.id = p_group_id and g.deleted_at is null)
     or not core.has_permission_in_group('menu.manage_policies', p_group_id) then
    return core.deny('menu.save_service_periods', 'No tenés permiso para cambiar los horarios de carta.', null,
                     jsonb_build_object('group_id', p_group_id), p_group_id);
  end if;
  if p_reason is null or length(btrim(p_reason)) < 3 or length(p_reason) > 500 then
    raise exception 'Escribí el motivo del cambio (de 3 a 500 letras).' using errcode = '22023';
  end if;
  if jsonb_typeof(coalesce(p_changes, 'null'::jsonb)) <> 'array' or jsonb_array_length(p_changes) > 50 then
    raise exception 'Los cambios no tienen la forma esperada.' using errcode = '22023';
  end if;
  perform core.set_change_context(btrim(p_reason), 'manual');
  for v_e in select * from jsonb_array_elements(p_changes) loop
    v_name := btrim(v_e ->> 'name');
    if v_e ? 'name' and (v_name is null or length(v_name) not between 1 and 60 or v_name ~ '[<>]') then
      raise exception 'El nombre del horario va de 1 a 60 letras.' using errcode = '22023';
    end if;
    if v_e ? 'is_active' and jsonb_typeof(v_e -> 'is_active') <> 'boolean' then
      raise exception 'Los cambios no tienen la forma esperada.' using errcode = '22023';
    end if;
    begin
      if nullif(v_e ->> 'id', '') is null then
        if v_name is null then
          raise exception 'Falta el nombre del horario.' using errcode = '22023';
        end if;
        insert into menu.service_periods (group_id, name, sort_order)
        values (p_group_id, v_name,
                (select coalesce(max(sort_order), 0) + 10 from menu.service_periods where group_id = p_group_id));
      else
        update menu.service_periods
           set name = coalesce(v_name, name),
               is_active = coalesce((v_e ->> 'is_active')::boolean, is_active)
         where id = (v_e ->> 'id')::uuid and group_id = p_group_id and deleted_at is null;
        get diagnostics v_rows = row_count;
        if v_rows = 0 then
          raise exception 'Ese horario no es del grupo.' using errcode = '22023';
        end if;
      end if;
    exception when unique_violation then
      raise exception 'Ya hay un horario «%».', v_name using errcode = '23505';
    end;
    v_n := v_n + 1;
  end loop;
  return jsonb_build_object('result', 'applied', 'changes', v_n);
end
$$;
comment on function menu.save_service_periods(uuid, jsonb, text) is
  'Altas, nombres y bajas (is_active) de los horarios de carta del grupo, en lote y con motivo. Pide menu.manage_policies en el grupo.';
revoke execute on function menu.save_service_periods(uuid, jsonb, text) from public;
grant execute on function menu.save_service_periods(uuid, jsonb, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 9. Lecturas para la pestaña Cartas
-- ---------------------------------------------------------------------------
-- Si una carta publicada tiene precios nuevos (aprobados después de publicarla y distintos del congelado).
create function menu.menu_has_new_prices(p_menu_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from menu.menu_versions v
      join menu.menu_version_items l on l.menu_version_id = v.id and l.deleted_at is null
      cross join lateral menu.menu_list_price(l.menu_item_id, v.menu_id) p
     where v.menu_id = p_menu_id and v.status = 'published' and v.deleted_at is null
       and p.list_value is distinct from l.list_value)
$$;
comment on function menu.menu_has_new_prices(uuid) is
  'Interna: si algún plato de la versión publicada tiene hoy otro precio que el congelado («Hay precios nuevos: armá una versión nueva»).';
revoke execute on function menu.menu_has_new_prices(uuid) from public;

-- El listado: las cartas que la sesión ve (con el local elegido arriba, las de su marca y las de ese local), con su
-- estado y lo necesario para el modal de alta.
create function menu.menus_overview(p_restaurant_id uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_r     org.restaurants;
  v_group uuid;
begin
  if p_restaurant_id is not null then
    select * into v_r from org.restaurants where id = p_restaurant_id and deleted_at is null;
    if v_r.id is null or not core.has_permission('menu.view', p_restaurant_id) then
      return null;
    end if;
    v_group := v_r.group_id;
  else
    select g into v_group from core.visible_group_ids('menu.view') g limit 1;
    if v_group is null then
      return null;
    end if;
  end if;
  return (
    with visible as (
      select m.* from menu.menus m
       where m.deleted_at is null and m.group_id = v_group
         and ((m.restaurant_id is null and m.brand_id in (select menu.visible_brand_ids('menu.view')))
              or m.restaurant_id in (select core.permitted_restaurant_ids('menu.view')))
         and (p_restaurant_id is null
              or (m.brand_id = v_r.brand_id and (m.restaurant_id is null or m.restaurant_id = p_restaurant_id)))
    ), rows as (
      select m.*, pub.version_number as published_number, pub.published_at,
             op.id as open_id, op.version_number as open_number, op.status as open_status,
             (select count(*) from menu.menu_version_items l
               where l.menu_version_id = coalesce(op.id, pub.id) and l.deleted_at is null) as items,
             case when op.status is not null then op.status::text
                  when pub.id is not null then 'published' else 'archived' end as status,
             pub.id is not null and menu.menu_has_new_prices(m.id) as new_prices
        from visible m
        left join menu.menu_versions pub on pub.menu_id = m.id and pub.status = 'published' and pub.deleted_at is null
        left join menu.menu_versions op on op.menu_id = m.id and op.status in ('draft', 'in_review') and op.deleted_at is null
    )
    select jsonb_build_object(
      'group_id', v_group,
      'menus', coalesce((select jsonb_agg(jsonb_build_object(
                  'id', r.id, 'code', r.code, 'name', r.name, 'brand_id', r.brand_id,
                  'brand_name', (select b.name from org.brands b where b.id = r.brand_id),
                  'restaurant_id', r.restaurant_id,
                  'restaurant_name', (select x.name from org.restaurants x where x.id = r.restaurant_id),
                  'channel_name', (select c.name from menu.sales_channels c where c.id = r.channel_id),
                  'period_name', (select s.name from menu.service_periods s where s.id = r.service_period_id),
                  'published_number', r.published_number, 'published_at', r.published_at,
                  'open_number', r.open_number, 'open_status', r.open_status, 'status', r.status,
                  'items', r.items, 'new_prices', r.new_prices)
                  order by r.name, r.code) from rows r), '[]'::jsonb),
      'counts', jsonb_build_object(
                  'published', (select count(*) from rows where published_number is not null),
                  'in_review', (select count(*) from rows where open_status = 'in_review'),
                  'draft', (select count(*) from rows where open_status = 'draft'),
                  'archived', (select count(*) from rows where published_number is null and open_status is null)),
      -- Para el modal de alta: las marcas donde arma cartas, sus locales, los canales y los horarios.
      'brands', coalesce((select jsonb_agg(jsonb_build_object(
                  'id', b.id, 'name', b.name,
                  'restaurants', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'name', x.name) order by x.name)
                                             from org.restaurants x where x.brand_id = b.id and x.deleted_at is null),
                                          '[]'::jsonb)) order by b.name)
                  from org.brands b
                 where b.group_id = v_group and b.deleted_at is null
                   and (p_restaurant_id is null or b.id = v_r.brand_id)
                   and core.has_permission_in_brand('menu.manage_items', b.id)), '[]'::jsonb),
      'channels', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name) order by c.sort_order, c.name)
                              from menu.sales_channels c where c.group_id = v_group and c.deleted_at is null), '[]'::jsonb),
      'periods', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name) order by s.sort_order, s.name)
                             from menu.service_periods s
                            where s.group_id = v_group and s.is_active and s.deleted_at is null), '[]'::jsonb)));
  end
$$;
comment on function menu.menus_overview(uuid) is
  'Listado de la pestaña Cartas: las cartas que la sesión ve (con un local, las de su marca y las propias de ese local), con su versión publicada, la abierta, la cantidad de platos y si hay precios nuevos; y las marcas, locales, canales y horarios para el modal de alta. Pide menu.view.';
revoke execute on function menu.menus_overview(uuid) from public;
grant execute on function menu.menus_overview(uuid) to authenticated;

-- La ficha de una carta: la versión pedida (por defecto, la abierta; si no, la publicada), sus platos, qué cambia, el
-- impacto sin mix (decisión 4: en el local de la carta o, en una de la marca, en el local elegido arriba), los platos
-- en prueba y las versiones.
create function menu.menu_sheet(p_menu_id uuid, p_version_id uuid default null, p_restaurant_id uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_m       menu.menus;
  v_v       menu.menu_versions;
  v_pub     menu.menu_versions;
  v_rest    uuid;
  v_margins boolean;
  v_base    uuid;
begin
  select * into v_m from menu.menus where id = p_menu_id and deleted_at is null;
  if v_m.id is null
     or not ((v_m.restaurant_id is null and v_m.brand_id in (select menu.visible_brand_ids('menu.view')))
             or (v_m.restaurant_id is not null and core.has_permission('menu.view', v_m.restaurant_id))) then
    return null;
  end if;
  select * into v_pub from menu.menu_versions where menu_id = v_m.id and status = 'published' and deleted_at is null;
  if p_version_id is not null then
    select * into v_v from menu.menu_versions where id = p_version_id and menu_id = v_m.id and deleted_at is null;
  end if;
  if v_v.id is null then
    select * into v_v from menu.menu_versions where menu_id = v_m.id and deleted_at is null
     order by (status in ('draft', 'in_review')) desc, (status = 'published') desc, version_number desc limit 1;
  end if;
  -- El local para el impacto: el de la carta o, en una de la marca, el elegido arriba si es de la marca.
  v_rest := coalesce(v_m.restaurant_id,
                     (select r.id from org.restaurants r where r.id = p_restaurant_id and r.brand_id = v_m.brand_id
                                                          and r.deleted_at is null
                                                          and core.has_permission('menu.view', r.id)));
  v_margins := v_rest is not null and menu.can_see_margins(v_rest);
  v_base := menu.base_channel(v_m.group_id);
  return (
    with lines as (select * from menu.version_lines(v_v.id)),
         econ as (
           select l.menu_item_id, e.net_margin, e.food_cost_rate, e.reliability
             from lines l
             cross join lateral menu.item_economics(l.menu_item_id, v_rest, v_m.channel_id, recipes.today(),
                                                    false, null, null, v_base) e
            where v_margins),
         pub_econ as (
           select e.net_margin, e.food_cost_rate
             from menu.version_lines(v_pub.id, false) l
             cross join lateral menu.item_economics(l.menu_item_id, v_rest, v_m.channel_id, recipes.today(),
                                                    false, null, null, v_base) e
            where v_margins and v_pub.id is not null and v_pub.id <> v_v.id)
    select jsonb_build_object(
      'menu', jsonb_build_object(
        'id', v_m.id, 'code', v_m.code, 'name', v_m.name, 'brand_id', v_m.brand_id,
        'brand_name', (select b.name from org.brands b where b.id = v_m.brand_id),
        'restaurant_id', v_m.restaurant_id,
        'restaurant_name', (select r.name from org.restaurants r where r.id = v_m.restaurant_id),
        'channel_name', (select c.name from menu.sales_channels c where c.id = v_m.channel_id),
        'period_name', (select s.name from menu.service_periods s where s.id = v_m.service_period_id)),
      'version', jsonb_build_object(
        'id', v_v.id, 'number', v_v.version_number, 'status', v_v.status, 'reason', v_v.reason,
        'submitted_by_name', core.display_name(v_v.submitted_by), 'submitted_at', v_v.submitted_at,
        'published_by_name', core.display_name(v_v.published_by), 'published_at', v_v.published_at,
        'archived_at', v_v.archived_at, 'request_id', v_v.request_id),
      'versions', coalesce((select jsonb_agg(jsonb_build_object(
                    'id', x.id, 'number', x.version_number, 'status', x.status, 'reason', x.reason,
                    'published_at', x.published_at, 'published_by_name', core.display_name(x.published_by),
                    'archived_at', x.archived_at, 'created_at', x.created_at) order by x.version_number desc)
                    from menu.menu_versions x where x.menu_id = v_m.id and x.deleted_at is null), '[]'::jsonb),
      'lines', coalesce((select jsonb_agg(jsonb_build_object(
                 'menu_item_id', l.menu_item_id, 'code', l.code, 'section', l.section, 'sort_order', l.sort_order,
                 'display_name', l.display_name, 'description', l.description, 'list_value', l.list_value,
                 'vat_rate', l.vat_rate, 'channel_fallback', l.channel_fallback, 'allergens', l.allergens,
                 'gluten_free', l.gluten_free, 'item_status', l.item_status,
                 'description_override', (select vi.description_override from menu.menu_version_items vi
                                           where vi.menu_version_id = v_v.id and vi.menu_item_id = l.menu_item_id
                                             and vi.deleted_at is null))
                 order by l.sort_order, l.display_name) from lines l), '[]'::jsonb),
      'diff', menu.version_diff(v_v.id),
      -- Sin mix de ventas (decisión 4): promedio simple por plato. Solo con márgenes y con un local.
      'impact', case when not v_margins then null else jsonb_build_object(
        'restaurant_id', v_rest,
        'restaurant_name', (select r.name from org.restaurants r where r.id = v_rest),
        'items', (select count(*) from econ),
        'reliable', (select count(*) from econ where net_margin is not null and reliability <> 'incomplete'),
        'avg_net_margin', (select round(avg(net_margin), 4) from econ where net_margin is not null),
        'avg_food_cost_rate', (select round(avg(food_cost_rate), 6) from econ where food_cost_rate is not null),
        'published_avg_net_margin', (select round(avg(net_margin), 4) from pub_econ where net_margin is not null),
        'published_avg_food_cost_rate', (select round(avg(food_cost_rate), 6) from pub_econ where food_cost_rate is not null))
        end,
      'impact_reason', case when v_rest is null then 'Elegí un local arriba para ver el impacto: los costos cambian por local.'
                            when not v_margins then 'No ves costos ni márgenes en este local.' end,
      -- Platos en prueba con su período de gracia (de la política; 35 días si no hay).
      'trial', coalesce((select jsonb_agg(jsonb_build_object(
                 'menu_item_id', l.menu_item_id, 'display_name', l.display_name, 'listed_on', l.listed_on,
                 'grace_days', g.days, 'days_left', greatest(0, l.listed_on + g.days - recipes.today()))
                 order by l.listed_on, l.display_name)
                 from lines l
                 cross join lateral (select coalesce(
                   (select p.grace_days from menu.resolve_policy(l.menu_item_id, v_rest, v_m.channel_id) p
                     where v_rest is not null), 35) as days) g
                where l.item_status = 'trial'), '[]'::jsonb),
      -- Platos de la marca que se pueden agregar (solo en un borrador y para quien arma cartas).
      'candidates', case when v_v.status = 'draft' and core.has_permission_in_brand('menu.manage_items', v_m.brand_id) then
        coalesce((select jsonb_agg(jsonb_build_object('menu_item_id', i.id, 'code', i.code, 'display_name', i.display_name,
                                                      'section', menu.item_section(i.id)) order by i.display_name)
                    from menu.menu_items i
                   where i.brand_id = v_m.brand_id and i.deleted_at is null and i.status <> 'retired'
                     and not exists (select 1 from menu.menu_version_items vi where vi.menu_version_id = v_v.id
                                                                             and vi.menu_item_id = i.id and vi.deleted_at is null)
                     and menu.item_fits_menu(i.id, v_m.id)), '[]'::jsonb) else '[]'::jsonb end,
      -- Las secciones para elegir (criterio 9): las que ya usan las cartas de la marca y los rubros de sus platos.
      'sections', case when v_v.status = 'draft' and core.has_permission_in_brand('menu.manage_items', v_m.brand_id) then
        coalesce((select jsonb_agg(s.section order by s.section)
                    from (select distinct on (catalog.list_key(z.section)) z.section
                            from (select x.section from menu.menu_version_items x
                                    join menu.menu_versions xv on xv.id = x.menu_version_id
                                    join menu.menus xm on xm.id = xv.menu_id
                                   where xm.brand_id = v_m.brand_id and x.deleted_at is null
                                  union all
                                  select menu.item_section(i.id) from menu.menu_items i
                                   where i.brand_id = v_m.brand_id and i.deleted_at is null) z
                           order by catalog.list_key(z.section), z.section) s), '[]'::jsonb) else '[]'::jsonb end,
      'new_prices', v_pub.id is not null and menu.menu_has_new_prices(v_m.id),
      'can_edit', v_v.status = 'draft' and core.has_permission_in_brand('menu.manage_items', v_m.brand_id),
      'can_new_version', v_pub.id is not null
                         and not exists (select 1 from menu.menu_versions x where x.menu_id = v_m.id
                                                                            and x.status in ('draft', 'in_review')
                                                                            and x.deleted_at is null)
                         and core.has_permission_in_brand('menu.manage_items', v_m.brand_id),
      'can_see_margins', v_margins));
  end
$$;
comment on function menu.menu_sheet(uuid, uuid, uuid) is
  'Ficha de una carta: la versión pedida (o la abierta, o la publicada) con sus platos, qué cambia contra la publicada, el impacto sin mix de ventas (promedio simple por plato, en el local de la carta o en el elegido arriba; solo con márgenes), los platos en prueba con su gracia, las versiones y qué puede hacer la sesión. Pide menu.view.';
revoke execute on function menu.menu_sheet(uuid, uuid, uuid) from public;
grant execute on function menu.menu_sheet(uuid, uuid, uuid) to authenticated;

-- La carta para imprimir (mejora 5): sin costos. Publicada o archivada, lo congelado; abierta, lo vigente y marcada
-- como borrador. Al pie, la versión y quién la aprobó (criterio 14).
create function menu.menu_print(p_version_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_v menu.menu_versions;
  v_m menu.menus;
begin
  select * into v_v from menu.menu_versions where id = p_version_id and deleted_at is null;
  select * into v_m from menu.menus where id = v_v.menu_id and deleted_at is null;
  if v_v.id is null or v_m.id is null
     or not ((v_m.restaurant_id is null and v_m.brand_id in (select menu.visible_brand_ids('menu.view')))
             or (v_m.restaurant_id is not null and core.has_permission('menu.view', v_m.restaurant_id))) then
    return null;
  end if;
  return jsonb_build_object(
    'menu_id', v_m.id, 'code', v_m.code, 'name', v_m.name,
    'brand_name', (select b.name from org.brands b where b.id = v_m.brand_id),
    'restaurant_name', (select r.name from org.restaurants r where r.id = v_m.restaurant_id),
    'channel_name', (select c.name from menu.sales_channels c where c.id = v_m.channel_id),
    'period_name', (select s.name from menu.service_periods s where s.id = v_m.service_period_id),
    'version_number', v_v.version_number, 'status', v_v.status,
    'published_by_name', core.display_name(v_v.published_by), 'published_at', v_v.published_at,
    'gluten_marked', exists (select 1 from catalog.allergens a where a.group_id = v_m.group_id and a.is_gluten
                                                              and a.deleted_at is null),
    'lines', coalesce((select jsonb_agg(jsonb_build_object(
               'section', l.section, 'display_name', l.display_name, 'description', l.description,
               'list_value', l.list_value, 'allergens', l.allergens, 'gluten_free', l.gluten_free)
               order by l.sort_order, l.display_name) from menu.version_lines(v_v.id) l), '[]'::jsonb));
end
$$;
comment on function menu.menu_print(uuid) is
  'La carta para imprimir: nombre de fantasía, descripción, precio con IVA, alérgenos y sin TACC por sección, con la versión, quién la aprobó y cuándo. Nunca costos. Publicada o archivada, lo congelado; abierta, lo vigente (la pantalla la marca como borrador). Pide menu.view.';
revoke execute on function menu.menu_print(uuid) from public;
grant execute on function menu.menu_print(uuid) to authenticated;
