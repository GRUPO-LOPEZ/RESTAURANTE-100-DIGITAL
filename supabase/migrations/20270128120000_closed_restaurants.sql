-- Locales cerrados y borrado de un local vacío (ADR-0099, pedido de Joaco del 2026-12-28).
--   1. Un local cerrado o borrado no se ve en ningún lado salvo el Panel de control: ni él ni lo que tiene cargado.
--   2. org.set_deleted borra un local solo si no tiene datos, y solo quien administra todo el grupo.

-- ---------------------------------------------------------------------------
-- 1. La regla, en un solo lugar
-- ---------------------------------------------------------------------------
-- Los permisos que sí llegan a un local cerrado: verlo y reabrirlo (org), la historia (audit) y quitarle roles
-- (users, roles, approvals, workflows).
create function core.restaurant_reachable(p_permission text, p_restaurant_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select split_part(p_permission, '.', 1) in ('audit', 'users', 'roles', 'approvals', 'workflows')
      or exists (select 1 from org.restaurants r
                  where r.id = p_restaurant_id and r.deleted_at is null
                    and (r.status = 'active' or split_part(p_permission, '.', 1) = 'org'))
$$;
comment on function core.restaurant_reachable(text, uuid) is
  'Si ese permiso llega a ese local: a uno cerrado solo llegan los de organización, auditoría, usuarios, roles y aprobaciones; a uno borrado, esos menos los de organización (ADR-0099). La usa también una política.';
revoke execute on function core.restaurant_reachable(text, uuid) from public;

create or replace function core.permitted_restaurant_ids(p_permission text)
returns setof uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_module text := split_part(p_permission, '.', 1);
  -- La misma regla que core.restaurant_reachable, calculada una sola vez (ADR-0099).
  v_closed boolean := v_module in ('org', 'audit', 'users', 'roles', 'approvals', 'workflows');
  v_deleted boolean := v_module in ('audit', 'users', 'roles', 'approvals', 'workflows');
begin
  return query
  select distinct r.id
    from core.actor_grants(p_permission) g
    join org.restaurants r
      on r.group_id = g.group_id
     and (g.scope_type = 'group'
          or (g.scope_type = 'brand' and r.brand_id = g.brand_id)
          or (g.scope_type = 'restaurant' and r.id = g.restaurant_id))
   where (v_closed or r.status = 'active') and (v_deleted or r.deleted_at is null);
end
$$;

-- El rol sin mirar si el local está abierto: para comparar lo que alguien tiene (suspender, quitar un rol).
create function core.user_holds_permission_for_scope(p_user_id uuid, p_permission text, p_scope_type core.scope_type,
                                                              p_group_id uuid, p_brand_id uuid default null,
                                                              p_restaurant_id uuid default null)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if p_user_id is null or p_group_id is null
     or (p_scope_type <> 'group' and p_brand_id is null)
     or (p_scope_type = 'restaurant' and p_restaurant_id is null) then
    return false;
  end if;
  -- El alcance pedido tiene que cuadrar con la estructura.
  if p_scope_type <> 'group'
     and not exists (select 1 from org.brands b where b.id = p_brand_id and b.group_id = p_group_id) then
    return false;
  end if;
  if p_scope_type = 'restaurant'
     and not exists (select 1 from org.restaurants r
                      where r.id = p_restaurant_id and r.brand_id = p_brand_id and r.group_id = p_group_id) then
    return false;
  end if;
  return exists (
    select 1
      from core.user_profiles u
      join core.user_role_assignments a on a.user_id = u.id
      join core.roles r on r.id = a.role_id and r.deleted_at is null
      join core.role_permissions rp on rp.role_id = r.id and rp.deleted_at is null
      join core.permissions p on p.id = rp.permission_id and p.deleted_at is null and p.code = p_permission
      join core.user_memberships m on m.user_id = a.user_id and m.group_id = a.group_id and m.deleted_at is null
                                  and m.starts_at <= now() and (m.ends_at is null or m.ends_at > now())
     where u.id = p_user_id
       and u.deleted_at is null and u.status = 'active'
       and (u.locked_until is null or u.locked_until <= now())
       and a.deleted_at is null
       and a.group_id = p_group_id
       and a.valid_from <= now() and (a.valid_until is null or a.valid_until > now())
       -- Un local o una marca cerrados o borrados no dan permisos (pregunta 2).
       and core.assignment_unit_open(a.brand_id, a.restaurant_id)
       and (
         a.scope_type = 'group'
         or (a.scope_type = 'brand' and p_scope_type in ('brand', 'restaurant') and a.brand_id = p_brand_id)
         or (a.scope_type = 'restaurant' and p_scope_type = 'restaurant' and a.restaurant_id = p_restaurant_id)
       )
  );
end
$$;

comment on function core.user_holds_permission_for_scope(uuid, text, core.scope_type, uuid, uuid, uuid) is
  'Interna. Si los roles vigentes de la persona dan ese permiso en ese alcance, sin mirar si el local está cerrado. Para comparar permisos al administrar personas.';
revoke execute on function core.user_holds_permission_for_scope(uuid, text, core.scope_type, uuid, uuid, uuid) from public;

-- La usan has_permission, purchasing.can_in_restaurant y los destinatarios de avisos y mails.
create or replace function core.user_has_permission_for_scope(p_user_id uuid, p_permission text, p_scope_type core.scope_type,
                                                              p_group_id uuid, p_brand_id uuid default null,
                                                              p_restaurant_id uuid default null)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  -- Un local cerrado o borrado no se opera ni se mira, tampoco con un rol de grupo (ADR-0099).
  select (p_scope_type is distinct from 'restaurant' or core.restaurant_reachable(p_permission, p_restaurant_id))
     and core.user_holds_permission_for_scope(p_user_id, p_permission, p_scope_type, p_group_id, p_brand_id, p_restaurant_id)
$$;

create or replace function core.user_missing_permissions_for_role(
  p_user_id       uuid,
  p_role_id       uuid,
  p_scope_type    core.scope_type,
  p_group_id      uuid,
  p_brand_id      uuid,
  p_restaurant_id uuid
)
returns text[]
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  return coalesce((
    select array_agg(p.code order by p.code)
      from core.role_permissions rp
      join core.permissions p on p.id = rp.permission_id and p.deleted_at is null
     where rp.role_id = p_role_id
       and rp.deleted_at is null
       and not core.user_holds_permission_for_scope(p_user_id, p.code, p_scope_type, p_group_id, p_brand_id, p_restaurant_id)
  ), '{}');
end
$$;

-- Los ensayos de rendimiento se leen por grupo: los de un local cerrado también se ocultan.
grant execute on function core.restaurant_reachable(text, uuid) to authenticated;
alter policy ingredient_yield_tests_select on catalog.ingredient_yield_tests
  using (group_id in (select core.visible_group_ids('catalog.view'))
         and (restaurant_id is null or core.restaurant_reachable('catalog.view', restaurant_id)));

-- El selector de arriba y los filtros: solo locales abiertos.
create or replace function core.my_scopes()
returns table (brand_id uuid, brand_name text, brand_code text, restaurant_id uuid, restaurant_name text, restaurant_code text)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_actor uuid := core.current_actor_id();
begin
  if v_actor is null or not core.current_session_ok() then
    return;
  end if;
  return query
  select distinct b.id, b.name, b.code, r.id, r.name, r.code
    from core.user_role_assignments a
    join core.roles ro on ro.id = a.role_id and ro.deleted_at is null
    join core.user_memberships m on m.user_id = a.user_id and m.group_id = a.group_id and m.deleted_at is null
                                and m.starts_at <= now() and (m.ends_at is null or m.ends_at > now())
    join org.restaurants r on r.group_id = a.group_id and r.deleted_at is null and r.status = 'active'
                          and (a.scope_type = 'group'
                               or (a.scope_type = 'brand' and r.brand_id = a.brand_id)
                               or (a.scope_type = 'restaurant' and r.id = a.restaurant_id))
    join org.brands b on b.id = r.brand_id and b.deleted_at is null
   where a.user_id = v_actor and a.deleted_at is null
     and a.valid_from <= now() and (a.valid_until is null or a.valid_until > now())
   order by b.name, r.name;
end
$$;

create or replace function core.my_active_restaurant()
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select p.last_restaurant_id from core.user_profiles p
    join org.restaurants r on r.id = p.last_restaurant_id and r.status = 'active' and r.deleted_at is null
   where p.id = core.current_actor_id() and core.current_session_ok()
$$;

-- Las cartas piden permiso de marca, no de local: un local cerrado no se ofrece ni se le escribe una carta.
create or replace function menu.menus_overview(p_restaurant_id uuid default null)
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
                                             from org.restaurants x where x.brand_id = b.id and x.deleted_at is null and x.status = 'active'),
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

create function menu.guard_menu_restaurant()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_restaurant uuid;
begin
  if tg_table_name = 'menus' then
    v_restaurant := new.restaurant_id;
  else
    select m.restaurant_id into v_restaurant from menu.menus m where m.id = new.menu_id;
  end if;
  if v_restaurant is not null and not core.restaurant_reachable('menu.manage_items', v_restaurant) then
    raise exception 'El local está cerrado: reabrilo para trabajar su carta.' using errcode = '23514';
  end if;
  return new;
end
$$;
comment on function menu.guard_menu_restaurant() is 'Trigger: no se crea ni se cambia la carta de un local cerrado o borrado (ADR-0099).';
revoke execute on function menu.guard_menu_restaurant() from public;
create trigger guard_restaurant before insert or update on menu.menus
  for each row execute function menu.guard_menu_restaurant();
create trigger guard_restaurant before insert or update on menu.menu_versions
  for each row execute function menu.guard_menu_restaurant();

-- ---------------------------------------------------------------------------
-- 2. Borrar un local vacío
-- ---------------------------------------------------------------------------
-- Recorre las claves foráneas que apuntan al local: una tabla nueva frena el borrado sin tocar esta función. No cuentan
-- las de su propia ficha (áreas, historial de razón social), el último local elegido ni los costos que calcula el motor.
create function org.restaurant_data_internal(p_id uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_fk    record;
  v_found boolean;
begin
  for v_fk in
    select c.conrelid::regclass::text as tbl, a.attname as col
      from pg_catalog.pg_constraint c
      -- La primera columna de la clave es siempre la del local.
      join pg_catalog.pg_attribute a on a.attrelid = c.conrelid and a.attnum = c.conkey[1]
     where c.contype = 'f' and c.confrelid = 'org.restaurants'::regclass
       and c.conrelid::regclass::text <> all (array[
             'org.areas', 'org.restaurant_legal_entities', 'core.user_profiles',
             'costing.recipe_cost_current', 'costing.recipe_cost_snapshots', 'costing.recipe_cost_snapshot_lines'])
     -- Primero las personas: es lo que hay que quitar antes.
     order by (c.conrelid::regclass::text like 'core.%') desc, 1, 2
  loop
    execute format('select exists (select 1 from %s where %I = $1%s)', v_fk.tbl, v_fk.col,
                   case v_fk.tbl
                     when 'core.user_role_assignments' then ' and deleted_at is null and (valid_until is null or valid_until > now())'
                     when 'core.user_memberships' then ' and deleted_at is null and (ends_at is null or ends_at > now())'
                     else ''
                   end) into v_found using p_id;
    if v_found then
      return case
        when v_fk.tbl in ('core.user_role_assignments', 'core.user_memberships') then 'personas asignadas'
        when v_fk.tbl like 'recipes.%' then 'recetas'
        when v_fk.tbl like 'purchasing.%' then 'compras'
        when v_fk.tbl like 'sales.%' then 'ventas'
        when v_fk.tbl like 'menu.%' then 'carta y precios'
        when v_fk.tbl like 'costing.%' then 'precios o costos cargados'
        else 'datos cargados'
      end;
    end if;
  end loop;
  return null;
end
$$;
comment on function org.restaurant_data_internal(uuid) is
  'Interna. Qué tiene cargado un local, en palabras, o nada si está vacío y se puede borrar (ADR-0099).';
revoke execute on function org.restaurant_data_internal(uuid) from public;

create or replace function org.set_deleted(p_table text, p_id uuid, p_deleted boolean, p_reason text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_allowed boolean;
  v_found   boolean;
  v_data    text;
  v_when    timestamptz;
begin
  if p_deleted is null then
    raise exception 'Hay que indicar si se borra (true) o se restaura (false).' using errcode = '22023';
  end if;
  if p_table = 'brands' then
    select true, core.has_permission_in_group('org.archive', b.group_id) into v_found, v_allowed
      from org.brands b where b.id = p_id;
  elsif p_table = 'restaurants' then
    -- Solo quien administra todo el grupo (Superadministrador y Dirección General).
    -- org.transfer es el permiso de estructura que tienen justo esos dos roles.
    select true, core.has_permission_in_group('org.transfer', r.group_id) into v_found, v_allowed
      from org.restaurants r where r.id = p_id;
  elsif p_table = 'areas' then
    select true, core.has_permission('org.archive', a.restaurant_id) into v_found, v_allowed
      from org.areas a where a.id = p_id;
  else
    raise exception 'Solo se pueden borrar o restaurar marcas, locales y áreas.' using errcode = '22023';
  end if;

  perform org.require(v_found and v_allowed, case when p_deleted then 'archivar esto' else 'restaurar esto' end);
  if p_table = 'restaurants' and p_deleted then
    -- La fila queda trabada: nadie le carga algo mientras se controla que esté vacío.
    perform 1 from org.restaurants where id = p_id for update;
    v_data := org.restaurant_data_internal(p_id);
    if v_data is not null then
      raise exception 'No se puede borrar: el local tiene %. Podés cerrarlo.', v_data using errcode = '23514';
    end if;
  end if;
  perform core.set_change_context(p_reason, 'manual');
  if p_table = 'restaurants' and p_deleted then
    update org.areas set deleted_at = now() where restaurant_id = p_id and deleted_at is null;
  elsif p_table = 'restaurants' then
    select deleted_at into v_when from org.restaurants where id = p_id;
  end if;
  execute format('update org.%I set deleted_at = case when $1 then now() end where id = $2', p_table)
    using p_deleted, p_id;
  if p_table = 'restaurants' and not p_deleted then
    -- Solo las que se fueron con él, en la misma transacción.
    update org.areas set deleted_at = null where restaurant_id = p_id and deleted_at = v_when;
  end if;
end
$$;
