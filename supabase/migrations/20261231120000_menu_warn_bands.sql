-- Regla 2 de Soy (ADR-0082), segunda parte: la banda amarilla configurable (ADR-0083, decisiones de Joaco del
-- 2026-12-08).
--
-- 1. Cada límite de la política lleva su «Atención desde», en la misma unidad: food cost (amarillo desde ese food
--    cost), contribución (amarillo desde esa contribución hacia abajo), suba del costo y diferencia entre canales.
--    Vacío: sin banda (no hay amarillo por cercanía). Cada dato se resuelve como los límites: del nivel más específico.
-- 2. Una sola regla decide el color en la base: menu.band_severity (la misma que thresholdState de lib/metrics.ts).
--    Fuera del límite, roja; desde el «Atención desde», amarilla; si la banda queda del lado equivocado del límite
--    (por ejemplo, vienen de niveles distintos), no cuenta.
-- 3. Las alarmas de margen y de canal se abren amarillas cerca del límite: van a la bandeja y al mail de las 8:00, sin
--    campana. Si pasan el límite se vuelven rojas y ahí avisan.
-- 4. Una alarma pospuesta que pasa a roja no avisa en la campana.

alter table menu.pricing_policies
  add column warn_food_cost_rate numeric(9,6) check (warn_food_cost_rate > 0 and warn_food_cost_rate < 1),
  add column warn_margin_amount numeric(18,4) check (warn_margin_amount > 0),
  add column warn_drift_rate numeric(9,6) check (warn_drift_rate > 0 and warn_drift_rate < 5),
  add column warn_channel_spread_rate numeric(9,6) check (warn_channel_spread_rate > 0 and warn_channel_spread_rate < 5),
  add constraint pricing_policies_warn_food_cost_check
    check (warn_food_cost_rate is null or max_food_cost_rate is null or warn_food_cost_rate < max_food_cost_rate),
  add constraint pricing_policies_warn_margin_check
    check (warn_margin_amount is null or min_margin_amount is null or warn_margin_amount > min_margin_amount),
  add constraint pricing_policies_warn_drift_check
    check (warn_drift_rate is null or max_drift_rate is null or warn_drift_rate < max_drift_rate),
  add constraint pricing_policies_warn_spread_check
    check (warn_channel_spread_rate is null or max_channel_spread_rate is null
           or warn_channel_spread_rate < max_channel_spread_rate);
comment on column menu.pricing_policies.warn_food_cost_rate is
  'Atención desde (ADR-0083): food cost desde el que el plato sale amarillo «cerca del límite», como fracción (0,30 = 30 %). Menor que el máximo. Vacío: sin banda.';
comment on column menu.pricing_policies.warn_margin_amount is
  'Atención desde (ADR-0083): contribución por plato desde la que, hacia abajo, el plato sale amarillo «cerca del límite». Mayor que la mínima. Vacío: sin banda.';
comment on column menu.pricing_policies.warn_drift_rate is
  'Atención desde (ADR-0083): suba del costo desde que se fijó el precio desde la que el plato sale amarillo, como fracción. Menor que la máxima. Vacío: sin banda.';
comment on column menu.pricing_policies.warn_channel_spread_rate is
  'Atención desde (ADR-0083): diferencia del precio de un canal contra salón desde la que la alarma es amarilla, como fracción. Menor que la máxima. Vacío: sin banda.';

-- La regla única del color contra un parámetro, en la base (gemela de thresholdState en lib/metrics.ts).
create function menu.band_severity(p_value numeric, p_limit numeric, p_warn numeric, p_direction text)
returns menu.alert_severity
language sql
immutable
set search_path = ''
as $$
  select case
           when p_value is null or p_limit is null then null
           when (p_direction = 'max' and p_value > p_limit) or (p_direction = 'min' and p_value < p_limit) then 'red'
           when p_warn is not null
                and ((p_direction = 'max' and p_warn < p_limit and p_value >= p_warn)
                     or (p_direction = 'min' and p_warn > p_limit and p_value <= p_warn)) then 'yellow'
         end::menu.alert_severity
$$;
comment on function menu.band_severity(numeric, numeric, numeric, text) is
  'Interna: el color de un valor contra su límite (regla 2 de Soy, ADR-0082 y ADR-0083). max: rojo si pasa el máximo; min: rojo si queda debajo del mínimo. Amarillo desde el «Atención desde», si está del lado correcto del límite. Igual al límite está dentro. Sin valor o sin límite, vacío. La misma regla que thresholdState (lib/metrics.ts).';
revoke execute on function menu.band_severity(numeric, numeric, numeric, text) from public;

drop function menu.resolve_policy(uuid, uuid, uuid);
drop function menu.resolve_policy_scope(uuid, uuid, uuid, uuid, uuid, uuid);
create function menu.resolve_policy_scope(p_group_id uuid, p_brand_id uuid, p_category_id uuid,
                                          p_restaurant_id uuid, p_channel_id uuid, p_menu_item_id uuid)
returns table (target_food_cost_rate numeric, max_food_cost_rate numeric, min_margin_amount numeric,
               max_drift_rate numeric, grace_days integer, min_list_value numeric, max_list_value numeric,
               rounding text, max_channel_spread_rate numeric,
               warn_food_cost_rate numeric, warn_margin_amount numeric, warn_drift_rate numeric,
               warn_channel_spread_rate numeric)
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
         (array_agg(max_channel_spread_rate order by rank) filter (where max_channel_spread_rate is not null))[1],
         (array_agg(warn_food_cost_rate order by rank) filter (where warn_food_cost_rate is not null))[1],
         (array_agg(warn_margin_amount order by rank) filter (where warn_margin_amount is not null))[1],
         (array_agg(warn_drift_rate order by rank) filter (where warn_drift_rate is not null))[1],
         (array_agg(warn_channel_spread_rate order by rank) filter (where warn_channel_spread_rate is not null))[1]
    from p
$$;
comment on function menu.resolve_policy_scope(uuid, uuid, uuid, uuid, uuid, uuid) is
  'Interna: la política que vale en un alcance (grupo, marca, rubro, local, canal y plato, que puede faltar). Cada dato sale del nivel más específico que lo tenga, como resolve_policy, también el «Atención desde» de cada límite (ADR-0083).';
revoke execute on function menu.resolve_policy_scope(uuid, uuid, uuid, uuid, uuid, uuid) from public;

create function menu.resolve_policy(p_menu_item_id uuid, p_restaurant_id uuid, p_channel_id uuid)
returns table (target_food_cost_rate numeric, max_food_cost_rate numeric, min_margin_amount numeric,
               max_drift_rate numeric, grace_days integer, min_list_value numeric, max_list_value numeric,
               rounding text, max_channel_spread_rate numeric,
               warn_food_cost_rate numeric, warn_margin_amount numeric, warn_drift_rate numeric,
               warn_channel_spread_rate numeric)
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
  'Interna: la política que vale para un plato en un local y un canal, con el «Atención desde» de cada límite (ADR-0083).';
revoke execute on function menu.resolve_policy(uuid, uuid, uuid) from public;

-- La política de un nivel guarda también el «Atención desde» de cada límite (ADR-0083).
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
         warn_food_cost_rate = case when p_fields ? 'warn_food_cost_rate' then (p_fields ->> 'warn_food_cost_rate')::numeric else warn_food_cost_rate end,
         warn_margin_amount = case when p_fields ? 'warn_margin_amount' then (p_fields ->> 'warn_margin_amount')::numeric else warn_margin_amount end,
         warn_drift_rate = case when p_fields ? 'warn_drift_rate' then (p_fields ->> 'warn_drift_rate')::numeric else warn_drift_rate end,
         warn_channel_spread_rate = case when p_fields ? 'warn_channel_spread_rate' then (p_fields ->> 'warn_channel_spread_rate')::numeric else warn_channel_spread_rate end,
         grace_days = case when p_fields ? 'grace_days' then (p_fields ->> 'grace_days')::integer else grace_days end,
         rounding = case when p_fields ? 'rounding' then nullif(p_fields ->> 'rounding', '') else rounding end
   where id = v_id;
end
$$;

drop function menu.item_economics(uuid, uuid, uuid, date, boolean, org.vat_condition, menu.channel_terms, uuid);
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
  missing text[], warn_food_cost_rate numeric, warn_margin_amount numeric, warn_drift_rate numeric)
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
    v_sug.by_food_cost, v_sug.by_margin, v_sug.to_recover, v_sug.recommended, v_sug.conflict, v_missing,
    v_pol.warn_food_cost_rate, v_pol.warn_margin_amount, v_pol.warn_drift_rate;
end
$$;
comment on function menu.item_economics(uuid, uuid, uuid, date, boolean, org.vat_condition, menu.channel_terms, uuid) is
  'Interna (el corazón del motor): precio vigente, neto, costo, confiabilidad, costos variables, MC1, MC2, food cost, markup, deriva desde que se fijó el precio, política resuelta (con el «Atención desde» de cada límite, ADR-0083), precios sugeridos y la lista de lo que falta para cada dato vacío. Sin dato, vacío con motivo, nunca 0.';
revoke execute on function menu.item_economics(uuid, uuid, uuid, date, boolean, org.vat_condition, menu.channel_terms, uuid)
  from public;

drop function menu.item_margins(uuid, uuid, uuid, text);
create function menu.item_margins(p_restaurant_id uuid, p_channel_id uuid default null,
                                             p_category_id uuid default null, p_search text default null)
returns table (
  menu_item_id uuid, code text, display_name text, status menu.menu_item_status, category_id uuid,
  category_name text, recipe_id uuid, recipe_name text, list_value numeric, vat_rate numeric, price_level text,
  price_valid_from date, channel_fallback boolean, next_list_value numeric, next_valid_from date, net_value numeric,
  cost_value numeric, reliability costing.cost_reliability, variable_costs numeric, gross_margin numeric,
  net_margin numeric, food_cost_rate numeric, markup numeric, drift_rate numeric, target_food_cost_rate numeric,
  max_food_cost_rate numeric, min_margin_amount numeric, max_drift_rate numeric, has_policy boolean,
  suggested_by_food_cost numeric, suggested_by_margin numeric, suggested_to_recover numeric,
  suggested_list_value numeric, suggestion_conflict text, missing text[], pending_request boolean,
  warn_food_cost_rate numeric, warn_margin_amount numeric, warn_drift_rate numeric)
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
                    and (q.restaurant_id is null or q.restaurant_id = p_restaurant_id)),
         case when v_margins then e.warn_food_cost_rate end, case when v_margins then e.warn_margin_amount end,
         case when v_margins then e.warn_drift_rate end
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
comment on function menu.item_margins(uuid, uuid, uuid, text) is
  'Para la pestaña Platos: los platos de carta que se venden en un local (receta asignada), con su precio vigente y el próximo, y, a quien ve márgenes (menu.view_margins y recipes.view_costs), costo, MC1, MC2, food cost, deriva, política (con el «Atención desde» de cada límite, ADR-0083) y precios sugeridos. Quien solo ve la carta (Compras) recibe el precio y nada de costos. Sin menu.view en el local, nada.';
revoke execute on function menu.item_margins(uuid, uuid, uuid, text) from public;
grant execute on function menu.item_margins(uuid, uuid, uuid, text) to authenticated;

create or replace function menu.alert_findings(p_menu_item_id uuid, p_restaurant_id uuid, p_as_of date default null)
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
  v_wspread numeric;
  v_sev     menu.alert_severity;
  v_sevm    menu.alert_severity;
  v_sevf    menu.alert_severity;
  v_by_m    boolean;
  v_set     menu.engineering_settings;
  v_month   date;
  v_shares  numeric[];
  sx        record;
  mx        record;
begin
  select * into v_item from menu.menu_items where id = p_menu_item_id;
  select * into v_r from org.restaurants where id = p_restaurant_id;
  v_base := menu.base_channel(v_item.group_id);
  select * into e from menu.item_economics(p_menu_item_id, p_restaurant_id, v_base, v_today);
  select * into v_pol from menu.resolve_policy(p_menu_item_id, p_restaurant_id, v_base);
  -- Un plato en prueba dentro de su gracia no dispara alarmas de margen (sí las de costo y precio).
  v_grace := v_item.status = 'trial' and v_item.listed_on + coalesce(v_pol.grace_days, 35) > v_today;

  -- POS_NAME_CHANGED (ADR-0079): un producto de TapTapChef mapeado a este plato cambió de nombre desde que se confirmó.
  -- Se resuelve sola cuando el Gerente lo vuelve a confirmar (o lo mapea a otro plato).
  return query
    select 'pos_name_changed'::menu.alert_kind, null::uuid, 'yellow'::menu.alert_severity, null::text,
      null::numeric, null::numeric, null::numeric, e.reliability,
      left(format('En TapTapChef ahora se llama «%s» (antes «%s»).', p.pos_name, m.confirmed_pos_name), 300),
      'Confirmá en Platos → «Sin mapear en TapTapChef» o en la ficha que sigue siendo este plato, o mapealo a otro.',
      null::numeric
      from sales.pos_mappings m
      join sales.pos_products p on p.id = m.pos_product_id
     where m.menu_item_id = p_menu_item_id and m.restaurant_id = p_restaurant_id and m.is_active
       and m.deleted_at is null and p.pos_name is distinct from m.confirmed_pos_name
     order by p.pos_name
     limit 1;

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

  -- DERIVA_COSTO: roja apenas pasa la máxima (regla 2 de Soy, ADR-0082); amarilla desde el «Atención desde» (ADR-0083).
  v_sev := menu.band_severity(e.drift_rate, e.max_drift_rate, e.warn_drift_rate, 'max');
  if v_sev is not null then
    return query select 'cost_drift'::menu.alert_kind, null::uuid,
      v_sev, 'rate',
      e.drift_rate, e.max_drift_rate, greatest(e.cost_value - e.cost_at_set, 0), e.reliability,
      case when v_sev = 'red'
           then format('El costo subió %s desde que se fijó el precio (máximo %s): %s menos por plato.',
                       menu.rate_text(e.drift_rate), menu.rate_text(e.max_drift_rate),
                       menu.money_text(greatest(e.cost_value - e.cost_at_set, 0)))
           else format('El costo subió %s desde que se fijó el precio: cerca del máximo %s (atención desde %s).',
                       menu.rate_text(e.drift_rate), menu.rate_text(e.max_drift_rate),
                       menu.rate_text(e.warn_drift_rate)) end,
      case when coalesce(e.suggested_to_recover, e.suggested_list_value) is not null
           then format('Subí el precio a %s para recuperar el margen que tenía.',
                       menu.money_text(coalesce(e.suggested_to_recover, e.suggested_list_value)))
           else 'Revisá el precio o la receta.' end,
      coalesce(e.suggested_to_recover, e.suggested_list_value);
  end if;
  -- FOOD_COST_ALTO: roja apenas pasa el máximo (ADR-0082); amarilla desde el «Atención desde» (ADR-0083).
  v_sev := menu.band_severity(e.food_cost_rate, e.max_food_cost_rate, e.warn_food_cost_rate, 'max');
  if v_sev is not null then
    return query select 'food_cost_high'::menu.alert_kind, null::uuid,
      v_sev,
      'rate', e.food_cost_rate, e.max_food_cost_rate,
      round(greatest(e.cost_value - e.max_food_cost_rate * e.net_value, 0), 4), e.reliability,
      case when v_sev = 'red'
           then format('Food cost %s (máximo %s).', menu.rate_text(e.food_cost_rate), menu.rate_text(e.max_food_cost_rate))
           else format('Food cost %s: cerca del máximo %s (atención desde %s).', menu.rate_text(e.food_cost_rate),
                       menu.rate_text(e.max_food_cost_rate), menu.rate_text(e.warn_food_cost_rate)) end,
      case when e.suggested_list_value is not null
           then format('Revisá la receta (gramajes, mermas) o subí el precio a %s.',
                       menu.money_text(e.suggested_list_value))
           else 'Revisá la receta (gramajes, mermas) o el precio.' end,
      e.suggested_list_value;
  end if;
  -- CM_BAJO_PISO: la contribución de salón por debajo de la mínima; amarilla desde el «Atención desde» (ADR-0083).
  v_sev := menu.band_severity(e.net_margin, e.min_margin_amount, e.warn_margin_amount, 'min');
  if v_sev is not null then
    return query select 'margin_below_floor'::menu.alert_kind, null::uuid, v_sev, 'amount',
      e.net_margin, e.min_margin_amount, round(greatest(e.min_margin_amount - e.net_margin, 0), 4), e.reliability,
      case when v_sev = 'red'
           then format('Deja %s por plato, debajo de la contribución mínima de %s.', menu.money_text(e.net_margin),
                       menu.money_text(e.min_margin_amount))
           else format('Deja %s por plato: cerca de la contribución mínima de %s (atención desde %s).',
                       menu.money_text(e.net_margin), menu.money_text(e.min_margin_amount),
                       menu.money_text(e.warn_margin_amount)) end,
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
    -- CANAL_NO_RENTABLE: cumple en salón y no en el canal (roja); cerca del límite en el canal, amarilla (ADR-0083).
    v_sevm := menu.band_severity(c.net_margin, c.min_margin_amount, c.warn_margin_amount, 'min');
    v_sevf := menu.band_severity(c.food_cost_rate, c.max_food_cost_rate, c.warn_food_cost_rate, 'max');
    -- Manda la contribución, salvo que solo el food cost esté en rojo.
    v_by_m := v_sevm is not null and (v_sevm = 'red' or v_sevf is distinct from 'red');
    v_sev := case when v_by_m then v_sevm else v_sevf end;
    v_fails := v_sev is not null;
    if v_base_ok and v_fails then
      return query select 'channel_unprofitable'::menu.alert_kind, ch.id, v_sev,
        case when v_by_m then 'amount' else 'rate' end,
        case when v_by_m then c.net_margin else c.food_cost_rate end,
        case when v_by_m then c.min_margin_amount else c.max_food_cost_rate end,
        round(greatest(case when v_by_m then c.min_margin_amount - c.net_margin
                            else c.cost_value - c.max_food_cost_rate * c.net_value end, 0), 4),
        c.reliability,
        case when v_by_m and v_sev = 'red'
             then format('En %s deja %s por plato (mínimo %s); en salón cumple.', ch.name,
                         menu.money_text(c.net_margin), menu.money_text(c.min_margin_amount))
             when v_by_m
             then format('En %s deja %s por plato: cerca del mínimo %s (atención desde %s).', ch.name,
                         menu.money_text(c.net_margin), menu.money_text(c.min_margin_amount),
                         menu.money_text(c.warn_margin_amount))
             when v_sev = 'red'
             then format('En %s el food cost es %s (máximo %s); en salón cumple.', ch.name,
                         menu.rate_text(c.food_cost_rate), menu.rate_text(c.max_food_cost_rate))
             else format('En %s el food cost es %s: cerca del máximo %s (atención desde %s).', ch.name,
                         menu.rate_text(c.food_cost_rate), menu.rate_text(c.max_food_cost_rate),
                         menu.rate_text(c.warn_food_cost_rate)) end,
        case when c.suggested_list_value is not null
             then format('Cargá un precio propio de %s: sugerido %s.', ch.name, menu.money_text(c.suggested_list_value))
             else format('Revisá el precio y las comisiones de %s.', ch.name) end,
        c.suggested_list_value;
    end if;
    -- PRECIO_INCONSISTENTE: el precio propio del canal se aleja del de salón más que la política.
    if not coalesce(c.channel_fallback, true) and c.list_value is not null and e.list_value > 0 then
      select p.max_channel_spread_rate, p.warn_channel_spread_rate into v_spread, v_wspread
        from menu.resolve_policy(p_menu_item_id, p_restaurant_id, ch.id) p;
      v_sev := menu.band_severity(abs(c.list_value / e.list_value - 1), v_spread, v_wspread, 'max');
      if v_sev is not null then
        return query select 'price_inconsistent'::menu.alert_kind, ch.id, v_sev, 'rate',
          round(abs(c.list_value / e.list_value - 1), 6), v_spread, null::numeric, c.reliability,
          format('En %s cuesta %s, un %s %s que en salón (%s; máximo %s%s).', ch.name, menu.money_text(c.list_value),
                 menu.rate_text(abs(c.list_value / e.list_value - 1)),
                 case when c.list_value > e.list_value then 'más' else 'menos' end,
                 menu.money_text(e.list_value), menu.rate_text(v_spread),
                 case when v_sev = 'yellow' then ', atención desde ' || menu.rate_text(v_wspread) else '' end),
          format('Acercá el precio de %s al de salón o cambiá la política.', ch.name), null::numeric;
      end if;
    end if;
  end loop;

  -- Las alarmas con ventas (ADR-0080). El canal base va vacío, como las demás.
  select * into v_set from menu.engineering_settings where group_id = v_item.group_id and deleted_at is null;
  -- FUGA_DESCUENTO: en los últimos 7 días cerrados, el precio real promedio quedó debajo de 0,95 veces el de carta en
  -- un canal, con 10 unidades o más.
  for sx in
    select x.*, sc.name as channel_name
      from menu.item_sales(p_restaurant_id, v_today - 7, v_today - 1, p_menu_item_id) x
      join menu.sales_channels sc on sc.id = x.channel_id
     where x.listed_units >= v_set.discount_leak_min_units and x.list_amount > 0
       and x.listed_charged_amount < v_set.discount_leak_rate * x.list_amount
     order by sc.sort_order
  loop
    return query select 'discount_leak'::menu.alert_kind, nullif(sx.channel_id, v_base), 'red'::menu.alert_severity,
      'rate', round(sx.listed_charged_amount / sx.list_amount, 6), v_set.discount_leak_rate,
      round((sx.list_amount - sx.listed_charged_amount) / sx.listed_units, 4), e.reliability,
      left(format('En %s se cobró en promedio %s por plato, un %s menos que la carta (%s), en %s unidades de los últimos 7 días: unos %s por mes.',
                  sx.channel_name, menu.money_text(sx.listed_charged_amount / sx.listed_units),
                  menu.rate_text(1 - sx.listed_charged_amount / sx.list_amount),
                  menu.money_text(sx.list_amount / sx.listed_units), trim(to_char(sx.listed_units, 'FM999G999D##')),
                  menu.money_text((sx.list_amount - sx.listed_charged_amount) * 30 / 7)), 300),
      'Revisá los descuentos, las promociones y las cortesías que lo incluyen.', null::numeric;
  end loop;
  -- Las de la matriz, del último mes cerrado.
  v_month := (date_trunc('month', v_today) - interval '1 month')::date;
  for mx in
    select x.*, sc.name as channel_name, x.channel_id = v_base as is_base
      from menu.menu_engineering_results x
      join menu.sales_channels sc on sc.id = x.channel_id
     where x.run_id = menu.latest_run(p_restaurant_id, v_month) and x.menu_item_id = p_menu_item_id
       and x.status = 'classified'
     order by sc.sort_order
  loop
    -- CAIDA_POPULARIDAD: la participación cayó N meses cerrados seguidos (en el mismo canal, clasificado cada mes).
    select array_agg(x.share order by k.k) into v_shares
      from generate_series(0, v_set.popularity_drop_periods) k(k)
      left join lateral (
        select r.share from menu.menu_engineering_results r
         where r.run_id = menu.latest_run(p_restaurant_id, (v_month - make_interval(months => k.k))::date)
           and r.menu_item_id = p_menu_item_id and r.channel_id = mx.channel_id and r.status = 'classified') x on true;
    if not exists (select 1 from unnest(v_shares) z where z is null)
       and not exists (select 1 from generate_series(1, v_set.popularity_drop_periods) j
                        where v_shares[j] >= v_shares[j + 1]) then
      return query select 'popularity_drop'::menu.alert_kind, case when mx.is_base then null else mx.channel_id end,
        'yellow'::menu.alert_severity, 'rate', v_shares[1], v_shares[v_set.popularity_drop_periods + 1], null::numeric,
        e.reliability,
        left(format('En %s su participación cayó %s meses seguidos: de %s a %s del rubro.', mx.channel_name,
                    v_set.popularity_drop_periods, menu.rate_text(v_shares[v_set.popularity_drop_periods + 1]),
                    menu.rate_text(v_shares[1])), 300),
        'Mirá qué cambió: la receta, el precio, el lugar en la carta o un plato nuevo que lo reemplaza.', null::numeric;
    end if;
    -- ENIGMA_BAJA_EXPOSICION: rinde y se vende poco.
    if mx.quadrant = 'puzzle' then
      return query select 'puzzle_low_exposure'::menu.alert_kind, case when mx.is_base then null else mx.channel_id end,
        'info'::menu.alert_severity, 'rate', mx.share, mx.popularity_cut, null::numeric, e.reliability,
        left(format('En %s deja %s por plato (el corte es %s) y vende %s del rubro (el corte es %s).', mx.channel_name,
                    menu.money_text(mx.cm_unit), menu.money_text(mx.margin_cut), menu.rate_text(mx.share),
                    menu.rate_text(mx.popularity_cut)), 300),
        menu.quadrant_action('puzzle', false, false), null::numeric;
    end if;
    -- CAMBIO_CUADRANTE: cambió contra el mes anterior.
    if mx.previous_quadrant is not null and mx.previous_quadrant <> mx.quadrant then
      return query select 'quadrant_change'::menu.alert_kind, case when mx.is_base then null else mx.channel_id end,
        'info'::menu.alert_severity, null::text, null::numeric, null::numeric, null::numeric, e.reliability,
        left(format('En %s pasó de %s a %s en %s.', mx.channel_name, menu.quadrant_label(mx.previous_quadrant),
                    menu.quadrant_label(mx.quadrant),
                    (array['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre',
                           'octubre', 'noviembre', 'diciembre'])[extract(month from v_month)::int]), 300),
        menu.quadrant_action(mx.quadrant, mx.strategic_dog, mx.exclusive_ingredient), null::numeric;
    end if;
  end loop;
end
$$;
comment on function menu.alert_findings(uuid, uuid, date) is
  'Interna: las alarmas que hoy disparan para un plato en un local, con el motor de siempre (menu.item_economics): sin costo confiable, sin precio, deriva y food cost alto (rojas apenas pasan el máximo: regla 2 de Soy, ADR-0082), contribución bajo el mínimo, cambió el nombre en TapTapChef (ADR-0079), canal no rentable (cumple en salón y no en el canal) y precio inconsistente entre canales, rojas. Las que pasan un parámetro son rojas (ADR-0082) y las que están cerca, desde el «Atención desde» de la política, amarillas (ADR-0083); quedan amarillas las que no comparan contra un límite (cambió el nombre, cae la popularidad). Con ventas (ADR-0080): fuga por descuentos (últimos 7 días, roja), cae la popularidad (N meses cerrados seguidos), Enigma (rinde y se vende poco) y cambio de cuadrante, de la matriz del último mes cerrado. Sin política, sin alarma de margen. Un plato en prueba dentro de su gracia no dispara las de margen.';
revoke execute on function menu.alert_findings(uuid, uuid, date) from public;

create or replace function menu.notify_new_red(p_alert_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  a  menu.alerts;
  r  org.restaurants;
  u  uuid;
begin
  select * into a from menu.alerts where id = p_alert_id;
  -- Pospuesta: quien la pospuso ya la vio; no vuelve a sonar hasta que vence (decisión de Joaco, 2026-12-08).
  -- Solo suena lo rojo: una amarilla va a la bandeja y al mail de las 8:00 (ADR-0083).
  if a.id is null or a.status = 'snoozed' or a.severity <> 'red' then
    return;
  end if;
  select * into r from org.restaurants where id = a.restaurant_id;
  for u in select x.id from menu.alert_recipients(a.restaurant_id, menu.alert_audience(a.kind)) x(id)
            where not menu.alert_needs_sales(a.kind)
               or core.user_has_permission_for_scope(x.id, 'sales.view', 'restaurant', r.group_id, r.brand_id, r.id)
  loop
    if (select count(*) from core.notifications n
         where n.recipient_user_id = u and n.kind = 'menu_alert' and n.created_at = now()) < 5 then
      insert into core.notifications (recipient_user_id, group_id, kind, title, body, link)
      select u, a.group_id, 'menu_alert',
             left(format('%s: %s', menu.alert_kind_label(a.kind), i.display_name), 200),
             left(format('%s. %s', r.name, a.summary), 500),
             format('/precios-y-carta/alarmas?local=%s', a.restaurant_id)
        from menu.menu_items i
       where i.id = a.menu_item_id;
    end if;
  end loop;
end
$$;
comment on function menu.notify_new_red(uuid) is
  'Interna: avisa en la campana una alarma roja nueva (o que pasó a roja) a quien actúa, hasta 5 por persona en cada control (el resto queda en la bandeja y en el mail de las 8:00). Una pospuesta no avisa (ADR-0083). Las que salen de las ventas, solo a quien tiene sales.view en el local (ADR-0080).';
revoke execute on function menu.notify_new_red(uuid) from public;

-- Configuración muestra y guarda el «Atención desde» de cada rubro.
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
    -- La metodología de la matriz (ADR-0080).
    'engineering', (select jsonb_build_object(
                      'popularity_factor', s.popularity_factor, 'min_availability_rate', s.min_availability_rate,
                      'min_category_units', s.min_category_units, 'popularity_drop_periods', s.popularity_drop_periods,
                      'discount_leak_rate', s.discount_leak_rate, 'discount_leak_min_units', s.discount_leak_min_units)
                      from menu.engineering_settings s where s.group_id = p_group_id and s.deleted_at is null),
    'group_policy', (select jsonb_build_object('rounding', pp.rounding, 'grace_days', pp.grace_days,
                                               'max_drift_rate', pp.max_drift_rate)
                       from menu.pricing_policies pp
                      where pp.group_id = p_group_id and pp.level = 'group' and pp.channel_id is null
                        and pp.deleted_at is null),
    'categories', coalesce((select jsonb_agg(jsonb_build_object(
        'id', c.id, 'code', c.code, 'name', c.name,
        'target_food_cost_rate', pp.target_food_cost_rate, 'max_food_cost_rate', pp.max_food_cost_rate,
        'min_margin_amount', pp.min_margin_amount, 'max_drift_rate', pp.max_drift_rate,
        'max_channel_spread_rate', pp.max_channel_spread_rate,
        'warn_food_cost_rate', pp.warn_food_cost_rate, 'warn_margin_amount', pp.warn_margin_amount,
        'warn_drift_rate', pp.warn_drift_rate, 'warn_channel_spread_rate', pp.warn_channel_spread_rate) order by c.code)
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
comment on function menu.settings(uuid, uuid) is
  'Para Configuración: la política del grupo (redondeo, gracia, suba del costo), la de cada rubro de menú con el «Atención desde» de cada límite (ADR-0083), la metodología de la matriz (ADR-0080), los canales del local con sus condiciones vigentes (si se ven márgenes en el local) y los platos de cada marca con su marca de emblema. Pide menu.view_margins en el grupo.';

-- El control: una roja que estuvo pospuesta suena en la campana cuando vence el plazo (ADR-0083).
create or replace function menu.evaluate_alerts(p_group_id uuid, p_restaurant_ids uuid[] default null,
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
          -- Ya era roja: mientras estuvo pospuesta no sonó, así que suena ahora (ADR-0083). Si recién pasa a roja,
          -- avisa el cambio de color de abajo.
          if f.severity = 'red' and a.severity = 'red' then
            perform menu.notify_new_red(a.id);
          end if;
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
  'Interna (el control): para los platos que se venden en esos locales (vacíos: todos los del grupo), abre las alarmas que disparan, actualiza las abiertas, vuelve a abrir las pospuestas que vencieron y resuelve solas las que ya no disparan. Una cerrada a mano no se vuelve a abrir antes de 7 días. Las rojas nuevas avisan en la campana; una roja pospuesta avisa cuando vence la posposición (ADR-0083). Devuelve cuántas cambió.';
revoke execute on function menu.evaluate_alerts(uuid, uuid[], uuid[]) from public;
