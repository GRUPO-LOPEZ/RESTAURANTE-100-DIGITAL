-- Fase 4, Prompt 1 (ADR-0074): correcciones de la revisión de base y de seguridad de 20261222120000_menu_base.sql.
--   1. Moneda en todo monto (ARS, como costing).
--   2. Índices completos en las FK que solo tenían índices parciales.
--   3. Lectura por alcance: las políticas según su nivel; condiciones de canal y datos del mes, solo con márgenes.
--   4. Un plato se puede cambiar (o dar de baja) aunque su receta se haya borrado.
--   5. En las políticas, el subrubro gana sobre el rubro.
--   6. El «próximo precio» es el que de verdad va a valer.
--   7. Proponer precios: todo el lote o nada (se valida todo antes de crear), un solo grupo por lote, sin carreras
--      entre dos propuestas iguales, y el valor anterior de un precio de marca es el de la marca.
--   8. Aplicar un precio vuelve a validar: el plato no se dio de baja, la excepción sigue en un local que lo vende y
--      un precio aprobado tarde no vale para atrás.
--   9. «Aprobar todo» cuenta lo que realmente decidió.
--  10. Las partes de un combo son recetas del grupo o de la marca del plato.
-- Nota sobre las funciones sin search_path (sección 5 y 6 de la migración anterior): pg_catalog se busca primero
-- salvo que el search_path lo nombre más adelante; las que llaman a esas funciones fijan search_path = '' y nadie de la
-- API las ejecuta (lo vigila la 430).

-- ---------------------------------------------------------------------------
-- 1. Moneda
-- ---------------------------------------------------------------------------
do $$
declare
  t text;
begin
  foreach t in array array['menu.channel_terms', 'menu.pricing_policies', 'menu.sale_prices', 'menu.sale_price_costs',
                           'org.restaurant_month_targets'] loop
    execute format('alter table %s add column currency text not null default ''ARS'' check (currency = ''ARS'')', t);
    execute format('comment on column %s.currency is %L', t,
                   'Moneda de los montos de la fila. Por ahora solo pesos (ARS), como los costos del Recetario.');
  end loop;
end
$$;

-- ---------------------------------------------------------------------------
-- 2. Índices completos en las FK
-- ---------------------------------------------------------------------------
create index menu_item_tags_item_idx on menu.menu_item_tags (menu_item_id, group_id);
create index menu_item_components_item_all_idx on menu.menu_item_components (menu_item_id, group_id);
create index menu_items_brand_all_idx on menu.menu_items (brand_id, group_id);
create index sales_channels_group_idx on menu.sales_channels (group_id);
create index restaurant_month_targets_restaurant_idx on org.restaurant_month_targets (restaurant_id, group_id);

-- ---------------------------------------------------------------------------
-- 3. Lectura por alcance
-- ---------------------------------------------------------------------------
-- Las políticas dicen cuánto tiene que dejar un plato: cada una la ve quien ve márgenes y costos en su alcance (el
-- Gerente de un local no ve la de otra marca ni la de otro local).
drop policy pricing_policies_select on menu.pricing_policies;
create policy pricing_policies_select on menu.pricing_policies for select to authenticated
  using (deleted_at is null
         and group_id in (select core.visible_group_ids('recipes.view_costs'))
         and ((level = 'group' and group_id in (select core.visible_group_ids('menu.view_margins')))
              or (level = 'category' and brand_id is null
                  and group_id in (select core.visible_group_ids('menu.view_margins')))
              or (level in ('brand', 'category') and brand_id in (select menu.visible_brand_ids('menu.view_margins')))
              or (level = 'restaurant' and restaurant_id in (select core.permitted_restaurant_ids('menu.view_margins')))
              or (level = 'item' and menu_item_id in (select i.id from menu.menu_items i
                                                        where i.brand_id in (select menu.visible_brand_ids('menu.view_margins'))))));
-- Las condiciones del canal (comisiones, IIBB, packaging) son costos variables del plato: con márgenes y costos.
drop policy channel_terms_select on menu.channel_terms;
create policy channel_terms_select on menu.channel_terms for select to authenticated
  using (restaurant_id in (select core.permitted_restaurant_ids('menu.view_margins'))
         and restaurant_id in (select core.permitted_restaurant_ids('recipes.view_costs')));
-- Los datos del mes del local: quien los carga (org.manage, menu.manage_policies) o quien ve márgenes y costos.
drop policy restaurant_month_targets_select on org.restaurant_month_targets;
create policy restaurant_month_targets_select on org.restaurant_month_targets for select to authenticated
  using (deleted_at is null
         and (restaurant_id in (select core.permitted_restaurant_ids('org.manage'))
              or restaurant_id in (select core.permitted_restaurant_ids('menu.manage_policies'))
              or (restaurant_id in (select core.permitted_restaurant_ids('menu.view_margins'))
                  and restaurant_id in (select core.permitted_restaurant_ids('recipes.view_costs')))));

-- ---------------------------------------------------------------------------
-- 4. Un plato con la receta borrada se puede cambiar (para darlo de baja)
-- ---------------------------------------------------------------------------
create or replace function menu.check_menu_item()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_recipe recipes.recipes;
  v_brand  org.brands;
begin
  if tg_op = 'UPDATE' then
    if new.recipe_id is distinct from old.recipe_id or new.brand_id is distinct from old.brand_id
       or new.code is distinct from old.code then
      raise exception 'La receta, la marca y el código de un plato de carta no cambian: se da de alta otro.'
        using errcode = '23514';
    end if;
    return new;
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
  'Interna: un plato de carta nuevo va sobre una receta de tipo plato vigente, del grupo o de su marca; la receta, la marca y el código no cambian. Un plato cuya receta se borró se puede seguir cambiando (por ejemplo, para darlo de baja).';

-- ---------------------------------------------------------------------------
-- 5. Políticas: el subrubro gana sobre el rubro
-- ---------------------------------------------------------------------------
create or replace function menu.resolve_policy(p_menu_item_id uuid, p_restaurant_id uuid, p_channel_id uuid)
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
    -- Orden: plato; subrubro de la marca; rubro de la marca; subrubro; rubro; local; marca; grupo. Dentro de cada
    -- nivel, el del canal antes que el general.
    select pp.*,
           (case pp.level when 'item' then 1
                          when 'category' then case when pp.brand_id is not null then 2 else 4 end
                                               + (pp.category_id = i.parent_id and pp.category_id <> i.category_id)::int
                          when 'restaurant' then 6 when 'brand' then 7 else 8 end) * 2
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
  'Interna: la política que vale para un plato en un local y canal. Cada dato sale del nivel más específico que lo tenga: plato > subrubro de la marca > rubro de la marca > subrubro > rubro > local > marca > grupo, y dentro de cada nivel el del canal antes que el general.';

-- ---------------------------------------------------------------------------
-- 6. El próximo precio: el que de verdad va a valer
-- ---------------------------------------------------------------------------
create function menu.next_sale_price(p_menu_item_id uuid, p_restaurant_id uuid, p_channel_id uuid, p_as_of date,
                                     p_base_channel_id uuid)
returns table (list_value numeric, valid_from date)
language plpgsql
stable
as $$
declare
  v_current uuid;
  v_date    date;
  v_next    record;
begin
  select r.sale_price_id into v_current
    from menu.resolve_sale_price(p_menu_item_id, p_restaurant_id, p_channel_id, p_as_of, p_base_channel_id) r;
  -- Cada fecha futura en la que algo cambia, en orden: la primera en la que resuelve otro precio.
  for v_date in select distinct p.valid_from from menu.sale_prices p
                 where p.menu_item_id = p_menu_item_id and p.valid_from > p_as_of
                   and (p.restaurant_id = p_restaurant_id or p.restaurant_id is null)
                   and p.channel_id in (p_channel_id, p_base_channel_id)
                 order by p.valid_from limit 10 loop
    select * into v_next
      from menu.resolve_sale_price(p_menu_item_id, p_restaurant_id, p_channel_id, v_date, p_base_channel_id) r;
    if v_next.sale_price_id is distinct from v_current then
      return query select v_next.list_value, v_next.valid_from;
      return;
    end if;
  end loop;
end
$$;
comment on function menu.next_sale_price(uuid, uuid, uuid, date, uuid) is
  'Interna: el próximo precio de carta que de verdad va a valer en el local y canal (con la misma prioridad que resolve_sale_price): un precio futuro de la marca no se muestra si el local tiene su excepción.';
revoke execute on function menu.next_sale_price(uuid, uuid, uuid, date, uuid) from public;

create or replace function menu.item_margins(p_restaurant_id uuid, p_channel_id uuid default null,
                                             p_category_id uuid default null, p_search text default null)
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
    left join lateral menu.next_sale_price(i.id, p_restaurant_id, v_channel, v_today, v_base) nx on true
   where i.brand_id = v_r.brand_id and i.deleted_at is null and i.status <> 'retired'
     and menu.sold_in(i.recipe_id, p_restaurant_id)
     and (p_category_id is null or rc.category_id = p_category_id or c.parent_id = p_category_id)
     and (p_search is null or i.display_name ilike '%' || p_search || '%' or i.code ilike '%' || p_search || '%')
   order by c.name, i.display_name;
end
$$;

-- ---------------------------------------------------------------------------
-- 7. Proponer precios: todo el lote o nada
-- ---------------------------------------------------------------------------
create or replace function menu.propose_prices(p_items jsonb, p_reason text)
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
  v_group   uuid;
  v_rows    jsonb := '[]'::jsonb;
  v_row     jsonb;
  v_prev    record;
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

  -- Primera pasada: se valida todo. Si un renglón no se puede, no se crea ninguna solicitud.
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
    if v_group is null then
      v_group := v_item.group_id;
    elsif v_group <> v_item.group_id then
      raise exception 'Un lote de precios es de un solo grupo.' using errcode = '22023';
    end if;
    if v_rest is not null and not exists (select 1 from org.restaurants r where r.id = v_rest
                                            and r.brand_id = v_item.brand_id and r.deleted_at is null) then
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
    -- Dos propuestas al mismo tiempo para el mismo plato, alcance y canal se ordenan (no quedan las dos pendientes).
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(
      'menu.price:' || v_item.id || ':' || coalesce(v_rest::text, 'marca') || ':' || v_chan, 0));
    if exists (select 1 from workflow.approval_requests q join workflow.approval_workflows w on w.id = q.workflow_id
                where w.code = 'menu.approve_price' and q.status = 'pending' and q.deleted_at is null
                  and q.proposed_changes ->> 'menu_item_id' = v_item.id::text
                  and (q.proposed_changes ->> 'restaurant_id') is not distinct from v_rest::text
                  and q.proposed_changes ->> 'channel_id' = v_chan::text) then
      raise exception 'Ya hay un precio pendiente de aprobar para «%».', v_item.display_name using errcode = '23505';
    end if;
    if exists (select 1 from jsonb_array_elements(v_rows) r
                where r ->> 'menu_item_id' = v_item.id::text and (r ->> 'restaurant_id') is not distinct from v_rest::text
                  and r ->> 'channel_id' = v_chan::text) then
      raise exception '«%» está dos veces en el lote.', v_item.display_name using errcode = '23505';
    end if;
    v_rows := v_rows || jsonb_build_object('menu_item_id', v_item.id, 'display_name', v_item.display_name,
                                           'group_id', v_item.group_id, 'brand_id', v_item.brand_id,
                                           'restaurant_id', v_rest, 'channel_id', v_chan, 'list_value', v_value,
                                           'vat_rate', v_vat, 'valid_from', v_from);
  end loop;

  -- Segunda pasada: las solicitudes, una por plato, unidas por el lote.
  for v_row in select * from jsonb_array_elements(v_rows) loop
    -- El valor de hoy en el mismo alcance: el de la marca para un precio de marca, el del local para una excepción.
    select p.list_value, p.valid_from into v_prev from menu.sale_prices p
     where p.menu_item_id = (v_row ->> 'menu_item_id')::uuid and p.channel_id = (v_row ->> 'channel_id')::uuid
       and p.restaurant_id is not distinct from (v_row ->> 'restaurant_id')::uuid and p.valid_from <= recipes.today()
     order by p.valid_from desc, p.entry_number desc limit 1;
    v_id := workflow.request_approval(
      'menu.approve_price', (v_row ->> 'group_id')::uuid, (v_row ->> 'brand_id')::uuid,
      (v_row ->> 'restaurant_id')::uuid, null, (v_row ->> 'menu_item_id')::uuid,
      (v_row - 'group_id' - 'brand_id') || jsonb_build_object('batch_id', v_batch,
                                                              'excluded_approvers', jsonb_build_array(v_actor)),
      jsonb_build_object('list_value', v_prev.list_value, 'valid_from', v_prev.valid_from),
      btrim(p_reason));
    v_ids := v_ids || v_id;
  end loop;
  -- Un solo aviso por lote: los de las demás solicitudes del lote quedan leídos (todo el lote es de un grupo, así que
  -- quien recibió uno recibió el primero).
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

-- ---------------------------------------------------------------------------
-- 8. Aplicar un precio vuelve a validar
-- ---------------------------------------------------------------------------
create or replace function menu.apply_price(p_request_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_req   workflow.approval_requests;
  v_item  menu.menu_items;
  v_rest  uuid;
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
  if v_item.status = 'retired' then
    perform workflow.cannot_apply(format('«%s» se dio de baja mientras esperaba la aprobación.', v_item.display_name));
  end if;
  v_rest := (v_req.proposed_changes ->> 'restaurant_id')::uuid;
  if v_rest is not null and (not exists (select 1 from org.restaurants r where r.id = v_rest
                                           and r.brand_id = v_item.brand_id and r.deleted_at is null)
                             or not menu.sold_in(v_item.recipe_id, v_rest)) then
    perform workflow.cannot_apply(format('«%s» ya no se vende en ese local.', v_item.display_name));
  end if;
  -- Un precio aprobado después de su fecha vale desde hoy: nunca para atrás.
  insert into menu.sale_prices (group_id, menu_item_id, brand_id, restaurant_id, channel_id, list_value, vat_rate,
                                valid_from, request_id, batch_id)
  values (v_item.group_id, v_item.id, v_item.brand_id, v_rest, (v_req.proposed_changes ->> 'channel_id')::uuid,
          (v_req.proposed_changes ->> 'list_value')::numeric, (v_req.proposed_changes ->> 'vat_rate')::numeric,
          greatest((v_req.proposed_changes ->> 'valid_from')::date, recipes.today()), v_req.id,
          (v_req.proposed_changes ->> 'batch_id')::uuid)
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
  'Interna (aprobación menu.approve_price): Dirección General aprobó el precio. Vuelve a validar (el plato no se dio de baja; la excepción sigue en un local de la marca que lo vende), entra con su fecha (o desde hoy, si se aprobó tarde: nunca para atrás) y guarda la foto del costo del plato en cada local donde vale hoy (la base de la deriva).';

-- ---------------------------------------------------------------------------
-- 9. «Aprobar todo» cuenta lo que realmente decidió
-- ---------------------------------------------------------------------------
create or replace function menu.decide_price_batch(p_batch_id uuid, p_decision text, p_comment text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id      uuid;
  v_res     jsonb;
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
      v_res := workflow.decide_approval(v_id, p_decision, p_comment);
      if v_res ->> 'result' in ('approved', 'rejected') then
        v_count := v_count + 1;
      else
        v_skipped := v_skipped + 1;
      end if;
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
  'Aprueba o rechaza todos los precios pendientes de un lote que la sesión puede decidir, en una sola transacción (si uno falla al aplicarse, no se aplica ninguno). Cada uno pasa por workflow.decide_approval: nunca quien propuso. Devuelve cuántos decidió y cuántos salteó (la pantalla los muestra).';

-- ---------------------------------------------------------------------------
-- 10. Las partes de un combo: recetas vigentes del grupo o de la marca del plato
-- ---------------------------------------------------------------------------
create or replace function menu.set_menu_item_components(p_id uuid, p_components jsonb, p_reason text)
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
                                         and (r.scope_type = 'group' or r.brand_id = v_item.brand_id)
             where r.id is null) then
    raise exception 'Cada parte tiene que ser una receta vigente del grupo o de la marca del plato.' using errcode = '23514';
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
