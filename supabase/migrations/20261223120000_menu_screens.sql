-- Fase 4, Prompt 2 (ADR-0075): lo que necesitan las pantallas de Precios y Carta (Platos, ficha del plato,
-- Configuración y el alta en modal).
--   1. «Volver al precio de la marca» (decisión de Joaco, 2026-12-01): una fila de local que sigue a la marca.
--   2. Canal en uso en un local («Lo usa» del boceto).
--   3. Sin TACC (P3): qué alérgeno del catálogo es el gluten.
--   4. Políticas resueltas por alcance (para sugerir el precio de una receta que todavía no es plato).
--   5. Lecturas: ficha del plato, rubros con cantidad, recetas para el alta y Configuración.
--   6. Escrituras en una transacción: ficha del plato, alta con precio y Configuración.

-- ---------------------------------------------------------------------------
-- 1. Volver al precio de la marca
-- ---------------------------------------------------------------------------
alter table menu.sale_prices add column follows_brand boolean not null default false;
alter table menu.sale_prices alter column list_value drop not null;
alter table menu.sale_prices add constraint sale_prices_follows_brand_check check (
  (follows_brand and list_value is null and restaurant_id is not null) or (not follows_brand and list_value is not null));
comment on column menu.sale_prices.follows_brand is
  'Si la fila cierra la excepción de un local: desde su fecha, el local vuelve a cobrar el precio de la marca (sin precio propio en la fila).';
comment on column menu.sale_prices.list_value is
  'Precio de carta con IVA, el que paga el cliente. Vacío solo en una fila que vuelve al precio de la marca.';

-- Precio que vale: por canal (el propio, después el de salón); en cada canal, la excepción del local si su última
-- fila no vuelve a la marca, y si no, el de la marca (regla 7.2, 7.3 y 7.4).
create or replace function menu.resolve_sale_price(p_menu_item_id uuid, p_restaurant_id uuid, p_channel_id uuid,
                                                   p_as_of date, p_base_channel_id uuid default null)
returns table (sale_price_id uuid, list_value numeric, vat_rate numeric, valid_from date, price_level text,
               channel_fallback boolean)
language plpgsql
stable
as $$
declare
  v_base  uuid := coalesce(p_base_channel_id,
                           (select sc.id from menu.sales_channels sc join menu.menu_items mi on mi.group_id = sc.group_id
                             where mi.id = p_menu_item_id and sc.is_base and sc.deleted_at is null));
  v_chan  uuid;
  v_local menu.sale_prices;
  v_brand menu.sale_prices;
begin
  foreach v_chan in array array[p_channel_id, v_base] loop
    continue when v_chan is null;
    select * into v_local from menu.sale_prices p
     where p.menu_item_id = p_menu_item_id and p.restaurant_id = p_restaurant_id and p.channel_id = v_chan
       and p.valid_from <= p_as_of
     order by p.valid_from desc, p.entry_number desc limit 1;
    if v_local.id is not null and not v_local.follows_brand then
      return query select v_local.id, v_local.list_value, v_local.vat_rate, v_local.valid_from, 'restaurant'::text,
                          v_chan <> p_channel_id;
      return;
    end if;
    select * into v_brand from menu.sale_prices p
     where p.menu_item_id = p_menu_item_id and p.restaurant_id is null and p.channel_id = v_chan
       and p.valid_from <= p_as_of
     order by p.valid_from desc, p.entry_number desc limit 1;
    if v_brand.id is not null then
      return query select v_brand.id, v_brand.list_value, v_brand.vat_rate, v_brand.valid_from, 'brand'::text,
                          v_chan <> p_channel_id;
      return;
    end if;
    v_local := null;
    v_brand := null;
  end loop;
end
$$;
comment on function menu.resolve_sale_price(uuid, uuid, uuid, date, uuid) is
  'Interna: el precio de carta vigente de un plato en un local y canal a una fecha. El del canal antes que el de salón; en cada canal, la excepción del local salvo que su última fila vuelva al precio de la marca, y si no, el de la marca; dentro de eso, el de vigencia más reciente con valid_from <= fecha (caso 11).';

-- ---------------------------------------------------------------------------
-- 2. Canal en uso en un local
-- ---------------------------------------------------------------------------
alter table menu.channel_terms add column in_use boolean not null default true;
comment on column menu.channel_terms.in_use is
  'Si el local usa el canal desde esa fecha («Lo usa»). Dejar de usarlo es una fila nueva con in_use falso.';

create or replace function menu.item_channel_margins(p_menu_item_id uuid, p_restaurant_id uuid)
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
     and (ch.is_base or coalesce((menu.resolve_terms(p_restaurant_id, ch.id, recipes.today())).in_use, false))
   order by ch.sort_order, ch.name;
end
$$;
comment on function menu.item_channel_margins(uuid, uuid) is
  'Para la ficha del plato: el plato en cada canal que el local usa (salón siempre), con precio, neto y, a quien ve márgenes, costos variables, MC1, MC2, food cost y el precio sugerido del canal.';

-- Canales que el local usa (para los botones de Platos).
create function menu.restaurant_channels(p_restaurant_id uuid)
returns table (channel_id uuid, code text, name text, is_base boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select ch.id, ch.code, ch.name, ch.is_base
    from org.restaurants r
    join menu.sales_channels ch on ch.group_id = r.group_id and ch.deleted_at is null
   where r.id = p_restaurant_id and core.has_permission('menu.view', p_restaurant_id)
     and (ch.is_base or coalesce((menu.resolve_terms(p_restaurant_id, ch.id, recipes.today())).in_use, false))
   order by ch.sort_order, ch.name
$$;
comment on function menu.restaurant_channels(uuid) is
  'Para Platos: los canales que usa el local (salón siempre y los que tienen «Lo usa» en sus condiciones). Pide menu.view en el local.';
revoke execute on function menu.restaurant_channels(uuid) from public;
grant execute on function menu.restaurant_channels(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 3. Sin TACC: qué alérgeno es el gluten
-- ---------------------------------------------------------------------------
alter table catalog.allergens add column is_gluten boolean not null default false;
create unique index allergens_gluten_key on catalog.allergens (group_id) where is_gluten and deleted_at is null;
comment on column catalog.allergens.is_gluten is
  'Si este alérgeno es el gluten (TACC): uno por grupo. «Sin TACC» en la carta = este alérgeno verificado como libre en la versión publicada de la receta (P3).';

-- ---------------------------------------------------------------------------
-- 4. Políticas por alcance (también para una receta que todavía no es plato)
-- ---------------------------------------------------------------------------
create function menu.resolve_policy_scope(p_group_id uuid, p_brand_id uuid, p_category_id uuid,
                                          p_restaurant_id uuid, p_channel_id uuid, p_menu_item_id uuid)
returns table (target_food_cost_rate numeric, max_food_cost_rate numeric, min_margin_amount numeric,
               max_drift_rate numeric, grace_days integer, min_list_value numeric, max_list_value numeric,
               rounding text)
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
         (array_agg(rounding order by rank) filter (where rounding is not null))[1]
    from p
$$;
comment on function menu.resolve_policy_scope(uuid, uuid, uuid, uuid, uuid, uuid) is
  'Interna: la política que vale en un alcance (grupo, marca, rubro, local, canal y plato, que puede faltar). Cada dato sale del nivel más específico que lo tenga, como resolve_policy.';
revoke execute on function menu.resolve_policy_scope(uuid, uuid, uuid, uuid, uuid, uuid) from public;

create or replace function menu.resolve_policy(p_menu_item_id uuid, p_restaurant_id uuid, p_channel_id uuid)
returns table (target_food_cost_rate numeric, max_food_cost_rate numeric, min_margin_amount numeric,
               max_drift_rate numeric, grace_days integer, min_list_value numeric, max_list_value numeric,
               rounding text)
language sql
stable
as $$
  select r.* from menu.menu_items mi
    join recipes.recipes rc on rc.id = mi.recipe_id
   cross join lateral menu.resolve_policy_scope(mi.group_id, mi.brand_id, rc.category_id, p_restaurant_id,
                                                 p_channel_id, mi.id) r
   where mi.id = p_menu_item_id
$$;

-- ---------------------------------------------------------------------------
-- 5. Lecturas para las pantallas
-- ---------------------------------------------------------------------------
-- Rubros de menú con la cantidad de platos que se venden en el local (panel izquierdo de Platos).
create function menu.category_counts(p_restaurant_id uuid)
returns table (category_id uuid, code text, name text, item_count integer)
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(pc.id, c.id), coalesce(pc.code, c.code), coalesce(pc.name, c.name), count(*)::int
    from org.restaurants r
    join menu.menu_items i on i.brand_id = r.brand_id and i.deleted_at is null and i.status <> 'retired'
    join recipes.recipes rc on rc.id = i.recipe_id
    join recipes.recipe_categories c on c.id = rc.category_id
    left join recipes.recipe_categories pc on pc.id = c.parent_id
   where r.id = p_restaurant_id and core.has_permission('menu.view', p_restaurant_id)
     and menu.sold_in(i.recipe_id, p_restaurant_id)
   group by 1, 2, 3
   order by 2
$$;
comment on function menu.category_counts(uuid) is
  'Para el panel izquierdo de Platos: los rubros de menú (de primer nivel) con la cantidad de platos que se venden en el local. Pide menu.view en el local.';
revoke execute on function menu.category_counts(uuid) from public;
grant execute on function menu.category_counts(uuid) to authenticated;

-- La ficha del plato: lo que no es económico (eso lo dan item_margins, item_channel_margins e item_price_history).
create function menu.item_sheet(p_menu_item_id uuid, p_restaurant_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_item    menu.menu_items;
  v_r       org.restaurants;
  v_recipe  uuid;
  v_version recipes.recipe_versions;
  v_gluten  uuid;
  v_base    uuid;
  v_local   menu.sale_prices;
begin
  select * into v_item from menu.menu_items where id = p_menu_item_id and deleted_at is null;
  select * into v_r from org.restaurants where id = p_restaurant_id and deleted_at is null;
  if v_item.id is null or v_r.id is null or v_r.brand_id <> v_item.brand_id
     or not core.has_permission('menu.view', p_restaurant_id) then
    return null;
  end if;
  v_recipe := menu.effective_recipe(v_item.recipe_id, p_restaurant_id);
  select * into v_version from recipes.recipe_versions
   where recipe_id = v_recipe and status = 'published' and deleted_at is null;
  select id into v_gluten from catalog.allergens where group_id = v_item.group_id and is_gluten and deleted_at is null;
  v_base := menu.base_channel(v_item.group_id);
  select * into v_local from menu.sale_prices p
   where p.menu_item_id = v_item.id and p.restaurant_id = p_restaurant_id and p.channel_id = v_base
     and p.valid_from <= recipes.today()
   order by p.valid_from desc, p.entry_number desc limit 1;
  return jsonb_build_object(
    'id', v_item.id, 'code', v_item.code, 'display_name', v_item.display_name,
    'menu_description', v_item.menu_description, 'status', v_item.status, 'listed_on', v_item.listed_on,
    'portion_factor', v_item.portion_factor, 'brand_id', v_item.brand_id,
    'recipe', (select jsonb_build_object('id', rc.id, 'code', rc.code, 'name', rc.name,
                                         'version_number', v_version.version_number,
                                         'portion_grams', v_version.portion_grams,
                                         'category_name', coalesce(pc.name, c.name))
                 from recipes.recipes rc left join recipes.recipe_categories c on c.id = rc.category_id
                 left join recipes.recipe_categories pc on pc.id = c.parent_id
                where rc.id = v_recipe),
    'tags', coalesce((select jsonb_agg(jsonb_build_object('tag', t.tag, 'reason', t.reason, 'valid_from', t.valid_from)
                                       order by t.valid_from)
                        from menu.menu_item_tags t
                       where t.menu_item_id = v_item.id and t.valid_to is null and t.deleted_at is null), '[]'::jsonb),
    'allergens', case when v_version.id is null then '[]'::jsonb else
      coalesce((select jsonb_agg(jsonb_build_object('name', a.name, 'status', a.status) order by a.name)
                  from recipes.version_allergens(v_version.id) a where a.status in ('contains', 'may_contain')),
               '[]'::jsonb) end,
    -- Sin TACC: solo si el grupo marcó cuál es el gluten y la receta lo tiene verificado como libre.
    'gluten_free', case when v_gluten is null or v_version.id is null then null
                        else exists (select 1 from recipes.version_allergens(v_version.id) a
                                      where a.allergen_id = v_gluten and a.status = 'free_verified') end,
    'gluten_marked', v_gluten is not null,
    'photo_path', (select m.storage_path from recipes.recipe_media m
                    where m.recipe_version_id = v_version.id and m.kind = 'final_product' and m.deleted_at is null
                    order by m.created_at limit 1),
    'local_exception', case when v_local.id is not null and not v_local.follows_brand then v_local.list_value end,
    'pending', coalesce((select jsonb_agg(jsonb_build_object('request_id', q.id, 'list_value',
                                                             q.proposed_changes -> 'list_value',
                                                             'follow_brand', coalesce((q.proposed_changes ->> 'follow_brand')::boolean, false),
                                                             'restaurant_id', q.restaurant_id,
                                                             'requested_by_name', core.display_name(q.requested_by),
                                                             'requested_at', q.created_at) order by q.created_at)
                           from workflow.approval_requests q join workflow.approval_workflows w on w.id = q.workflow_id
                          where w.code = 'menu.approve_price' and q.status = 'pending' and q.deleted_at is null
                            and q.proposed_changes ->> 'menu_item_id' = v_item.id::text
                            and (q.restaurant_id is null or q.restaurant_id = p_restaurant_id)), '[]'::jsonb),
    'can_edit', core.has_permission_in_brand('menu.manage_items', v_item.brand_id),
    'can_propose_brand', core.has_permission_in_brand('menu.propose_prices', v_item.brand_id),
    'can_propose_local', core.has_permission('menu.propose_prices', p_restaurant_id),
    'can_see_margins', menu.can_see_margins(p_restaurant_id));
end
$$;
comment on function menu.item_sheet(uuid, uuid) is
  'Para la ficha del plato: nombre de fantasía, descripción, estado, receta y versión publicada, etiquetas, alérgenos y sin TACC (de la receta), foto, si el local tiene precio propio, los precios pendientes de aprobar y qué puede hacer la sesión. Nulo si no ve la carta de ese local.';
revoke execute on function menu.item_sheet(uuid, uuid) from public;
grant execute on function menu.item_sheet(uuid, uuid) to authenticated;

-- Recetas de tipo plato de la marca del local, para el alta (con su costo de hoy y el precio sugerido de salón).
create function menu.new_item_candidates(p_restaurant_id uuid)
returns table (recipe_id uuid, recipe_name text, version_number integer, category_id uuid, category_name text,
               cost_value numeric, reliability costing.cost_reliability, suggested_list_value numeric,
               menu_items integer)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_r       org.restaurants;
  v_margins boolean;
  v_vat     org.vat_condition;
  v_base    uuid;
  v_terms   menu.channel_terms;
begin
  select * into v_r from org.restaurants where id = p_restaurant_id and deleted_at is null;
  if v_r.id is null or not core.has_permission_in_brand('menu.manage_items', v_r.brand_id) then
    return;
  end if;
  v_margins := menu.can_see_margins(p_restaurant_id);
  v_vat := menu.restaurant_vat(p_restaurant_id);
  v_base := menu.base_channel(v_r.group_id);
  v_terms := menu.resolve_terms(p_restaurant_id, v_base, recipes.today());
  return query
  select rc.id, rc.name, v.version_number, coalesce(pc.id, c.id), coalesce(pc.name, c.name),
         case when v_margins and cc.reliability <> 'incomplete' then cc.cost_per_portion end,
         case when v_margins then cc.reliability end,
         case when v_margins and cc.reliability <> 'incomplete' then
           (select s.recommended from menu.resolve_policy_scope(v_r.group_id, v_r.brand_id, rc.category_id,
                                                                p_restaurant_id, v_base, null) pol
             cross join lateral menu.suggested_list_values(
               cc.cost_per_portion, 0.21, v_vat, pol.target_food_cost_rate, pol.min_margin_amount,
               v_terms.iibb_rate + v_terms.payment_fee_rate + v_terms.channel_fee_rate, v_terms.packaging_amount,
               null, null, pol.rounding, pol.min_list_value, pol.max_list_value) s) end,
         (select count(*)::int from menu.menu_items mi where mi.recipe_id = rc.id and mi.brand_id = v_r.brand_id
                                                       and mi.deleted_at is null)
    from recipes.recipes rc
    join recipes.recipe_versions v on v.recipe_id = rc.id and v.status = 'published' and v.deleted_at is null
    left join recipes.recipe_categories c on c.id = rc.category_id
    left join recipes.recipe_categories pc on pc.id = c.parent_id
    left join costing.recipe_cost_current cc on cc.recipe_id = rc.id and cc.restaurant_id = p_restaurant_id
                                            and cc.deleted_at is null
   where rc.group_id = v_r.group_id and rc.recipe_type = 'dish' and rc.deleted_at is null
     and rc.variant_of_recipe_id is null
     and (rc.scope_type = 'group' or rc.brand_id = v_r.brand_id)
     and menu.sold_in(rc.id, p_restaurant_id)
   order by rc.name;
end
$$;
comment on function menu.new_item_candidates(uuid) is
  'Para el alta de un plato: las recetas de tipo plato publicadas, del grupo o de la marca del local, que se venden en ese local, con su rubro, cuántos platos ya las usan y, a quien ve márgenes, el costo de hoy y el precio sugerido de salón según la política. Pide menu.manage_items en la marca.';
revoke execute on function menu.new_item_candidates(uuid) from public;
grant execute on function menu.new_item_candidates(uuid) to authenticated;

-- Configuración: políticas por rubro, del grupo, canales del local y emblemas de cada marca.
create function menu.settings(p_group_id uuid, p_restaurant_id uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_local boolean;
begin
  if p_group_id is null or not (p_group_id in (select core.visible_group_ids('menu.view_margins'))) then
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
        'min_margin_amount', pp.min_margin_amount, 'max_drift_rate', pp.max_drift_rate) order by c.code)
        from recipes.recipe_categories c
        left join menu.pricing_policies pp on pp.category_id = c.id and pp.level = 'category' and pp.brand_id is null
                                          and pp.channel_id is null and pp.deleted_at is null
       where c.group_id = p_group_id and c.kind = 'menu' and c.parent_id is null and c.deleted_at is null
         and c.is_active), '[]'::jsonb),
    'channels', case when v_local then coalesce((select jsonb_agg(jsonb_build_object(
        'id', ch.id, 'code', ch.code, 'name', ch.name, 'is_base', ch.is_base,
        'in_use', coalesce(t.in_use, ch.is_base and t.id is not null), 'has_terms', t.id is not null,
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
comment on function menu.settings(uuid, uuid) is
  'Para Configuración: la política del grupo (redondeo, gracia, deriva), la de cada rubro de menú, los canales del local con sus condiciones vigentes (si se ven márgenes en el local) y los platos de cada marca con su marca de emblema. Pide menu.view_margins en el grupo.';
revoke execute on function menu.settings(uuid, uuid) from public;
grant execute on function menu.settings(uuid, uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 6. Escrituras de las pantallas (una transacción cada una)
-- ---------------------------------------------------------------------------
-- Política de un nivel: cambia solo los datos que vienen (los demás quedan como estaban).
create function menu.upsert_policy(p_group_id uuid, p_level menu.policy_level, p_category_id uuid, p_fields jsonb)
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
         grace_days = case when p_fields ? 'grace_days' then (p_fields ->> 'grace_days')::integer else grace_days end,
         rounding = case when p_fields ? 'rounding' then nullif(p_fields ->> 'rounding', '') else rounding end
   where id = v_id;
end
$$;
comment on function menu.upsert_policy(uuid, menu.policy_level, uuid, jsonb) is
  'Interna: crea o cambia la política del grupo o de un rubro, solo en los datos que vienen.';
revoke execute on function menu.upsert_policy(uuid, menu.policy_level, uuid, jsonb) from public;

-- Configuración, todo junto: políticas, condiciones de los canales del local y emblemas.
-- p_changes: {group: {rounding, grace_days, max_drift_rate}, categories: [{category_id, …}],
--             local: {iibb_rate, payment_fee_rate}, channels: [{channel_id, in_use, channel_fee_rate, packaging_amount}],
--             flagships: {on: [menu_item_id], off: [menu_item_id]}}
create function menu.save_settings(p_group_id uuid, p_restaurant_id uuid, p_changes jsonb, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_c       jsonb;
  v_ch      uuid;
  v_old     menu.channel_terms;
  v_iibb    numeric;
  v_pay     numeric;
  v_use     boolean;
  v_fee     numeric;
  v_pack    numeric;
  v_item    menu.menu_items;
  v_count   integer := 0;
begin
  if p_reason is null or length(btrim(p_reason)) < 3 then
    raise exception 'Escribí por qué cambia la regla.' using errcode = '22023';
  end if;
  -- Permisos, antes de cambiar nada.
  if (p_changes ? 'group' or p_changes ? 'categories')
     and not core.has_permission_in_group('menu.manage_policies', p_group_id) then
    return core.deny('menu.save_settings', 'No tenés permiso para cambiar las políticas.', null, null, p_group_id);
  end if;
  if (p_changes ? 'local' or p_changes ? 'channels')
     and (p_restaurant_id is null
          or not exists (select 1 from org.restaurants r where r.id = p_restaurant_id and r.group_id = p_group_id)
          or not core.has_permission('menu.manage_policies', p_restaurant_id)) then
    return core.deny('menu.save_settings', 'No tenés permiso para cambiar las condiciones de este local.', null, null,
                     p_group_id, null, p_restaurant_id);
  end if;
  for v_c in select * from jsonb_array_elements(coalesce(p_changes #> '{flagships,on}', '[]'::jsonb)
                                                || coalesce(p_changes #> '{flagships,off}', '[]'::jsonb)) loop
    select * into v_item from menu.menu_items where id = (v_c #>> '{}')::uuid and deleted_at is null;
    if v_item.id is null or v_item.group_id <> p_group_id
       or not core.has_permission_in_brand('menu.manage_items', v_item.brand_id) then
      return core.deny('menu.save_settings', 'No tenés permiso para cambiar los platos emblema de esa marca.', null,
                       null, p_group_id);
    end if;
  end loop;
  perform core.set_change_context(p_reason, 'manual');

  if p_changes ? 'group' then
    perform menu.upsert_policy(p_group_id, 'group', null, p_changes -> 'group');
    v_count := v_count + 1;
  end if;
  for v_c in select * from jsonb_array_elements(coalesce(p_changes -> 'categories', '[]'::jsonb)) loop
    if not exists (select 1 from recipes.recipe_categories c where c.id = (v_c ->> 'category_id')::uuid
                     and c.group_id = p_group_id and c.kind = 'menu') then
      raise exception 'El rubro no es un rubro de menú del grupo.' using errcode = '23514';
    end if;
    perform menu.upsert_policy(p_group_id, 'category', (v_c ->> 'category_id')::uuid, v_c - 'category_id');
    v_count := v_count + 1;
  end loop;

  -- Condiciones de los canales: el IIBB y el medio de pago del local valen para todos sus canales; la comisión y el
  -- packaging, por canal. Una fila nueva (desde hoy) solo para los canales que cambian.
  if p_changes ? 'local' or p_changes ? 'channels' then
    for v_ch in select ch.id from menu.sales_channels ch where ch.group_id = p_group_id and ch.deleted_at is null loop
      v_old := menu.resolve_terms(p_restaurant_id, v_ch, recipes.today());
      v_c := (select c from jsonb_array_elements(coalesce(p_changes -> 'channels', '[]'::jsonb)) c
               where (c ->> 'channel_id')::uuid = v_ch);
      v_iibb := coalesce((p_changes #>> '{local,iibb_rate}')::numeric, v_old.iibb_rate);
      v_pay := coalesce((p_changes #>> '{local,payment_fee_rate}')::numeric, v_old.payment_fee_rate);
      v_use := coalesce((v_c ->> 'in_use')::boolean, v_old.in_use,
                        (select is_base from menu.sales_channels where id = v_ch));
      v_fee := coalesce((v_c ->> 'channel_fee_rate')::numeric, v_old.channel_fee_rate, 0);
      v_pack := coalesce((v_c ->> 'packaging_amount')::numeric, v_old.packaging_amount, 0);
      -- Un canal que no se usa ni tenía condiciones no necesita fila.
      continue when v_old.id is null and not v_use;
      if v_iibb is null or v_pay is null then
        raise exception 'Faltan el IIBB y el medio de pago del local.' using errcode = '22023';
      end if;
      if v_old.id is null or v_old.iibb_rate <> v_iibb or v_old.payment_fee_rate <> v_pay or v_old.in_use <> v_use
         or v_old.channel_fee_rate <> v_fee or v_old.packaging_amount <> v_pack then
        insert into menu.channel_terms (group_id, restaurant_id, channel_id, iibb_rate, payment_fee_rate,
                                        channel_fee_rate, packaging_amount, valid_from, in_use)
        values (p_group_id, p_restaurant_id, v_ch, v_iibb, v_pay, v_fee, v_pack, recipes.today(), v_use);
        v_count := v_count + 1;
      end if;
    end loop;
  end if;

  for v_c in select * from jsonb_array_elements(coalesce(p_changes #> '{flagships,on}', '[]'::jsonb)) loop
    insert into menu.menu_item_tags (group_id, menu_item_id, tag, reason, valid_from)
    select p_group_id, (v_c #>> '{}')::uuid, 'flagship', left(btrim(p_reason), 300), recipes.today()
     where not exists (select 1 from menu.menu_item_tags t where t.menu_item_id = (v_c #>> '{}')::uuid
                         and t.tag = 'flagship' and t.valid_to is null and t.deleted_at is null);
    v_count := v_count + 1;
  end loop;
  for v_c in select * from jsonb_array_elements(coalesce(p_changes #> '{flagships,off}', '[]'::jsonb)) loop
    update menu.menu_item_tags set valid_to = greatest(recipes.today(), valid_from)
     where menu_item_id = (v_c #>> '{}')::uuid and tag = 'flagship' and valid_to is null and deleted_at is null;
    v_count := v_count + 1;
  end loop;
  return jsonb_build_object('result', 'applied', 'changes', v_count);
end
$$;
comment on function menu.save_settings(uuid, uuid, jsonb, text) is
  'Configuración en una sola transacción, con motivo: la política del grupo y la de cada rubro (menu.manage_policies en el grupo), las condiciones de los canales del local (menu.manage_policies en el local; una fila nueva desde hoy solo donde cambian) y los platos emblema (menu.manage_items en la marca). Se validan todos los permisos antes de cambiar nada.';
revoke execute on function menu.save_settings(uuid, uuid, jsonb, text) from public;
grant execute on function menu.save_settings(uuid, uuid, jsonb, text) to authenticated;

-- La ficha del plato, todo junto: nombre, descripción, estado y etiquetas.
create function menu.save_item_sheet(p_id uuid, p_changes jsonb, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_item menu.menu_items;
  v_t    text;
begin
  select * into v_item from menu.menu_items where id = p_id and deleted_at is null;
  if v_item.id is null or not core.has_permission_in_brand('menu.manage_items', v_item.brand_id) then
    return core.deny('menu.save_item_sheet', 'No tenés permiso para cambiar este plato.', null,
                     jsonb_build_object('menu_item_id', p_id), v_item.group_id, v_item.brand_id);
  end if;
  if p_reason is null or length(btrim(p_reason)) < 3 then
    raise exception 'Escribí el motivo del cambio.' using errcode = '22023';
  end if;
  if p_changes ? 'display_name' and length(btrim(coalesce(p_changes ->> 'display_name', ''))) = 0 then
    raise exception 'Falta el nombre de fantasía.' using errcode = '22023';
  end if;
  perform core.set_change_context(p_reason, 'manual');
  if p_changes ?| array['display_name', 'menu_description', 'status'] then
    update menu.menu_items
       set display_name = case when p_changes ? 'display_name' then btrim(p_changes ->> 'display_name') else display_name end,
           menu_description = case when p_changes ? 'menu_description'
                                   then nullif(btrim(p_changes ->> 'menu_description'), '') else menu_description end,
           status = case when p_changes ? 'status' then (p_changes ->> 'status')::menu.menu_item_status else status end
     where id = p_id;
  end if;
  for v_t in select * from jsonb_array_elements_text(coalesce(p_changes -> 'tags_on', '[]'::jsonb)) loop
    insert into menu.menu_item_tags (group_id, menu_item_id, tag, reason, valid_from)
    select v_item.group_id, p_id, v_t::menu.menu_tag, left(btrim(p_reason), 300), recipes.today()
     where not exists (select 1 from menu.menu_item_tags t where t.menu_item_id = p_id and t.tag = v_t::menu.menu_tag
                         and t.valid_to is null and t.deleted_at is null);
  end loop;
  for v_t in select * from jsonb_array_elements_text(coalesce(p_changes -> 'tags_off', '[]'::jsonb)) loop
    update menu.menu_item_tags set valid_to = greatest(recipes.today(), valid_from)
     where menu_item_id = p_id and tag = v_t::menu.menu_tag and valid_to is null and deleted_at is null;
  end loop;
  return jsonb_build_object('result', 'applied', 'id', p_id);
end
$$;
comment on function menu.save_item_sheet(uuid, jsonb, text) is
  'Guarda la ficha del plato en una transacción, con motivo: nombre de fantasía, descripción, estado (dar de baja) y etiquetas que se ponen o se quitan. Pide menu.manage_items en toda la marca.';
revoke execute on function menu.save_item_sheet(uuid, jsonb, text) from public;
grant execute on function menu.save_item_sheet(uuid, jsonb, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 7. Proponer y aplicar, con «volver al precio de la marca»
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
  v_follow  boolean;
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
    v_follow := coalesce((v_e ->> 'follow_brand')::boolean, false);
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
    if v_follow and v_rest is null then
      raise exception 'Volver al precio de la marca es para un local.' using errcode = '22023';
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
    v_value := case when v_follow then null else (v_e ->> 'list_value')::numeric end;
    if not v_follow and (v_value is null or v_value <= 0) then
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
    if v_follow and not exists (select 1 from menu.sale_prices p where p.menu_item_id = v_item.id
                                  and p.restaurant_id = v_rest and p.channel_id = v_chan) then
      raise exception '«%» no tiene precio propio en ese local: ya usa el de la marca.', v_item.display_name
        using errcode = '23514';
    end if;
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
                                           'vat_rate', v_vat, 'valid_from', v_from, 'follow_brand', v_follow);
  end loop;

  -- Segunda pasada: las solicitudes, una por plato, unidas por el lote.
  for v_row in select * from jsonb_array_elements(v_rows) loop
    select p.list_value, p.valid_from into v_prev from menu.sale_prices p
     where p.menu_item_id = (v_row ->> 'menu_item_id')::uuid and p.channel_id = (v_row ->> 'channel_id')::uuid
       and p.restaurant_id is not distinct from (v_row ->> 'restaurant_id')::uuid and p.valid_from <= recipes.today()
       and not p.follows_brand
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
  'Propone precios de carta para que los apruebe Dirección General (nunca quien propone): una solicitud por plato, unidas por un lote, con un solo aviso; todo o nada. {follow_brand: true, restaurant_id} propone que el local vuelva al precio de la marca. El precio de la marca pide menu.propose_prices en toda la marca; la excepción de un local (o volver a la marca), en ese local.';

create or replace function menu.apply_price(p_request_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_req    workflow.approval_requests;
  v_item   menu.menu_items;
  v_rest   uuid;
  v_follow boolean;
  v_price  uuid;
  v_r      record;
  v_cost   record;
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
  v_follow := coalesce((v_req.proposed_changes ->> 'follow_brand')::boolean, false);
  if v_rest is not null and (not exists (select 1 from org.restaurants r where r.id = v_rest
                                           and r.brand_id = v_item.brand_id and r.deleted_at is null)
                             or not menu.sold_in(v_item.recipe_id, v_rest)) then
    perform workflow.cannot_apply(format('«%s» ya no se vende en ese local.', v_item.display_name));
  end if;
  insert into menu.sale_prices (group_id, menu_item_id, brand_id, restaurant_id, channel_id, list_value, vat_rate,
                                valid_from, request_id, batch_id, follows_brand)
  values (v_item.group_id, v_item.id, v_item.brand_id, v_rest, (v_req.proposed_changes ->> 'channel_id')::uuid,
          case when v_follow then null else (v_req.proposed_changes ->> 'list_value')::numeric end,
          (v_req.proposed_changes ->> 'vat_rate')::numeric,
          greatest((v_req.proposed_changes ->> 'valid_from')::date, recipes.today()), v_req.id,
          (v_req.proposed_changes ->> 'batch_id')::uuid, v_follow)
  returning id into v_price;
  -- Volver a la marca no fija un precio nuevo: no hay costo al fijar (la deriva sigue la del precio de la marca).
  if v_follow then
    return;
  end if;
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

-- La historia del precio dice si una fila volvió a la marca.
drop function menu.item_price_history(uuid, uuid);
create function menu.item_price_history(p_menu_item_id uuid, p_restaurant_id uuid)
returns table (sale_price_id uuid, channel_name text, price_level text, list_value numeric, vat_rate numeric,
               valid_from date, follows_brand boolean, approved_at timestamptz, approved_by_name text,
               proposed_by_name text, reason text, cost_at_set numeric)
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
         p.valid_from, p.follows_brand, p.created_at, core.display_name(q.resolved_by), core.display_name(q.requested_by),
         q.reason, case when v_margins then c.cost_at_set_amount end
    from menu.sale_prices p
    join menu.sales_channels ch on ch.id = p.channel_id
    left join workflow.approval_requests q on q.id = p.request_id
    left join menu.sale_price_costs c on c.sale_price_id = p.id and c.restaurant_id = p_restaurant_id
   where p.menu_item_id = v_item.id and (p.restaurant_id is null or p.restaurant_id = p_restaurant_id)
   order by p.valid_from desc, p.entry_number desc;
end
$$;
comment on function menu.item_price_history(uuid, uuid) is
  'Para la ficha del plato: los precios de carta que valieron en el local (de la marca, sus excepciones y las vueltas al precio de la marca), con quién lo propuso, quién lo aprobó, el motivo y, a quien ve márgenes, el costo al fijarlo.';
revoke execute on function menu.item_price_history(uuid, uuid) from public;
grant execute on function menu.item_price_history(uuid, uuid) to authenticated;

-- Alta de un plato con su precio en un paso (modal «Nuevo plato»).
create function menu.create_menu_item_with_price(p_restaurant_id uuid, p_recipe_id uuid, p_display_name text,
                                                 p_list_value numeric, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_r        org.restaurants;
  v_created  jsonb;
  v_proposed jsonb;
begin
  select * into v_r from org.restaurants where id = p_restaurant_id and deleted_at is null;
  if v_r.id is null then
    raise exception 'Elegí el local.' using errcode = '22023';
  end if;
  if not menu.sold_in(p_recipe_id, p_restaurant_id) then
    raise exception 'La receta no se vende en ese local (no está asignada).' using errcode = '23514';
  end if;
  v_created := menu.create_menu_item(v_r.brand_id, p_recipe_id, p_display_name);
  if v_created ->> 'result' <> 'applied' then
    return v_created;
  end if;
  if p_list_value is not null then
    -- El precio de la marca si se puede proponer en toda la marca; si no, la excepción del local.
    v_proposed := menu.propose_prices(jsonb_build_array(jsonb_build_object(
                    'menu_item_id', v_created ->> 'id',
                    'restaurant_id', case when core.has_permission_in_brand('menu.propose_prices', v_r.brand_id)
                                          then null else p_restaurant_id end,
                    'list_value', p_list_value)),
                  coalesce(nullif(btrim(p_reason), ''), format('Precio del plato nuevo «%s»', btrim(p_display_name))));
    if v_proposed ->> 'result' <> 'applied' then
      raise exception '%', coalesce(v_proposed ->> 'message', 'No se pudo proponer el precio.') using errcode = '42501';
    end if;
  end if;
  return v_created || jsonb_build_object('proposed', p_list_value is not null);
end
$$;
comment on function menu.create_menu_item_with_price(uuid, uuid, text, numeric, text) is
  'Alta de un plato de carta en un paso: crea el plato (menu.manage_items en la marca) y, si viene precio, lo propone a Dirección General en la misma transacción (el de la marca si se puede; si no, la excepción del local). Si no se puede proponer, no se crea nada.';
revoke execute on function menu.create_menu_item_with_price(uuid, uuid, text, numeric, text) from public;
grant execute on function menu.create_menu_item_with_price(uuid, uuid, text, numeric, text) to authenticated;
