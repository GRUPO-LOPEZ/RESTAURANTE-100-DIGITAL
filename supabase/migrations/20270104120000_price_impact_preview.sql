-- M2 de la revisión de staging de Soy (2026-12-08): el impacto de un precio ANTES de aprobarlo.
-- Hoy costing.price_impact compara las fotos de costo de antes y de después del recálculo: solo existe para un precio ya
-- aprobado. Acá se proyecta: el costo de hoy de cada receta que usa la materia prima (directo o por una preparación) y el
-- que tendría con el precio propuesto, con la misma cuenta de los escenarios (costing.recipe_totals_internal con un memo
-- de precios, como costing.scenario_result). Solo lee: no toca el costo vigente, las fotos, la cola ni los eventos.

-- ---------------------------------------------------------------------------
-- 1. La cuenta (interna)
-- ---------------------------------------------------------------------------
-- Por cada local del alcance del precio (con p_only_costs, solo donde la sesión ve costos), y donde ese precio mandaría (si el local ya tiene uno
-- más cercano, de local o de marca, un precio de grupo no le cambia nada), el costo de hoy y el simulado de cada receta
-- alcanzada. can_see dice si la sesión ve ese costo (ve costos en el local y ve la receta): lo que no ve solo se cuenta,
-- nunca se muestra. El costo que cuenta sigue la regla de costing.price_rows: el neto con factura y razón social
-- responsable inscripta; sin factura o con otra condición, el bruto; con factura y sin razón social, no hay costo.
create function costing.price_impact_preview_internal(p_ingredient_id uuid, p_scope core.scope_type, p_brand_id uuid,
                                                      p_restaurant_id uuid, p_document costing.price_document,
                                                      p_net_unit numeric, p_gross_unit numeric, p_valid_from date,
                                                      p_only_costs boolean)
returns table (restaurant_id uuid, restaurant text, recipe_id uuid, recipe text, cost_before numeric, cost_after numeric,
               difference numeric, difference_pct numeric, can_see boolean)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_costs    uuid[] := array(select core.permitted_restaurant_ids('recipes.view_costs'));
  v_today    date := greatest(coalesce(p_valid_from, recipes.today()), recipes.today());
  v_group    uuid;
  v_seeds    uuid[];
  v_affected uuid[];
  v_visible  uuid[] := array(select costing.visible_recipe_ids());
  v_rank     integer := case p_scope when 'restaurant' then 1 when 'brand' then 2 else 3 end;
  v_prices   jsonb;
  v_subs     jsonb;
  v_rows     jsonb := '[]';
  v_total    costing.recipe_cost_total;
  v_cur      record;
  v_cost     numeric;
  o          record;
  r          record;
begin
  select i.group_id into v_group from catalog.ingredients i where i.id = p_ingredient_id and i.deleted_at is null;
  if v_group is null or coalesce(p_net_unit, 0) <= 0 or coalesce(p_gross_unit, 0) <= 0 then
    return;
  end if;
  v_seeds := costing.recipes_using_ingredient(p_ingredient_id);
  if coalesce(cardinality(v_seeds), 0) = 0 then
    return;
  end if;
  v_affected := array(select costing.recipes_above(v_seeds));

  for o in
    select x.id, x.name, l.vat_condition
      from org.restaurants x
      left join org.legal_entities l on l.id = x.legal_entity_id and l.deleted_at is null
     where x.group_id = v_group and x.deleted_at is null
       and (p_scope = 'group'
            or (p_scope = 'brand' and x.brand_id = p_brand_id)
            or (p_scope = 'restaurant' and x.id = p_restaurant_id))
       and (not p_only_costs or x.id = any (v_costs))
     order by x.name, x.id
  loop
    -- ¿Manda el precio propuesto en este local? Uno de local gana a uno de marca y ese a uno de grupo.
    select p.price_record_id, p.price_level, p.valid_from into v_cur from costing.resolve_price_internal(p_ingredient_id, o.id, v_today) p;
    continue when v_cur.price_record_id is not null
                  and ((case v_cur.price_level when 'restaurant' then 1 when 'brand' then 2 else 3 end) < v_rank
                       or ((case v_cur.price_level when 'restaurant' then 1 when 'brand' then 2 else 3 end) = v_rank
                           and v_cur.valid_from > coalesce(p_valid_from, v_today)));
    v_cost := case when p_document = 'no_invoice' then p_gross_unit
                   when o.vat_condition is null then null
                   when o.vat_condition = 'registered' then p_net_unit
                   else p_gross_unit end;

    select coalesce(jsonb_object_agg(p.ingredient_id,
                                     jsonb_build_object('price_record_id', p.price_record_id, 'price_level', p.price_level,
                                                        'inherited', p.inherited, 'gross_unit_cost', p.gross_unit_cost,
                                                        'unit_cost', p.unit_cost, 'stale', p.stale, 'status', p.status)), '{}')
      into v_prices
      from costing.price_rows(o.id, v_today, null) p;
    v_prices := v_prices || jsonb_build_object(p_ingredient_id::text,
      jsonb_build_object('price_level', p_scope::text, 'inherited', p_scope <> 'restaurant', 'gross_unit_cost', round(p_gross_unit, 8),
                         'unit_cost', round(v_cost, 8), 'stale', false,
                         'status', case when v_cost is null then 'missing_legal_entity' else 'ok' end));
    v_subs := '{}';

    for r in
      select u.id as recipe_id, v.id as version_id, x.name, recipes.sub_depth(u.id) as depth, u.id = any (v_affected) as affected,
             u.id = any (v_visible) as visible
        from costing.restaurant_recipes(o.id) u (id)
        join recipes.recipe_versions v on v.recipe_id = u.id and v.status = 'published'
        join recipes.recipes x on x.id = u.id
       order by 4, 1
    loop
      -- Lo que no cambió solo se calcula si es una preparación: la puede usar un plato de arriba (como los escenarios).
      continue when not r.affected and not exists (select 1 from recipes.recipe_components c
                                                     where c.sub_recipe_id = r.recipe_id and c.deleted_at is null);
      v_total := costing.recipe_totals_internal(r.version_id, o.id, v_today,
                                                jsonb_build_object('prices', v_prices, 'subs', v_subs));
      v_subs := v_subs || jsonb_build_object(r.version_id::text, to_jsonb(v_total));
      if r.affected then
        v_rows := v_rows || jsonb_build_object('restaurant_id', o.id, 'restaurant', o.name, 'recipe_id', r.recipe_id,
                                               'recipe', r.name, 'simulated', v_total.total_cost,
                                               'can_see', r.visible and o.id = any (v_costs));
      end if;
    end loop;
  end loop;

  return query
    select w.restaurant_id, w.restaurant, w.recipe_id, w.recipe, c.total_cost, round(w.simulated, 4),
           round(w.simulated, 4) - c.total_cost,
           case when c.total_cost > 0 then round((round(w.simulated, 4) - c.total_cost) / c.total_cost * 100, 2) end,
           w.can_see
      from jsonb_to_recordset(v_rows) as w (restaurant_id uuid, restaurant text, recipe_id uuid, recipe text, simulated numeric,
                                            can_see boolean)
      left join costing.recipe_cost_current c on c.recipe_id = w.recipe_id and c.restaurant_id = w.restaurant_id
                                             and c.deleted_at is null
     order by abs(round(w.simulated, 4) - c.total_cost) desc nulls last, w.restaurant, w.recipe;
end
$$;
comment on function costing.price_impact_preview_internal(uuid, core.scope_type, uuid, uuid, costing.price_document, numeric, numeric, date, boolean) is
  'Interna: el costo de hoy y el que tendría cada receta que usa la materia prima (directo o por una preparación) con un precio propuesto, en los locales del alcance donde ese precio mandaría (con p_only_costs, solo donde la sesión ve costos). can_see: si la sesión ve ese costo. Solo lee: no toca el costo vigente, las fotos, la cola ni los eventos.';
revoke execute on function costing.price_impact_preview_internal(uuid, core.scope_type, uuid, uuid, costing.price_document, numeric, numeric, date, boolean) from public;

-- ---------------------------------------------------------------------------
-- 2. En Aprobaciones: el impacto de una solicitud de precio pendiente
-- ---------------------------------------------------------------------------
-- La solicitud tiene que verse con la misma regla que la política approval_requests_select (la función es security
-- definer y no pasa por la RLS). Sin ver la solicitud o sin ver costos, no devuelve filas.
create function costing.approval_price_impact(p_request_id uuid)
returns table (restaurant_id uuid, restaurant text, recipe_id uuid, recipe text, cost_before numeric, cost_after numeric,
               difference numeric, difference_pct numeric)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_req  workflow.approval_requests;
  v_code text;
  v      jsonb;
begin
  select * into v_req from workflow.approval_requests q
   where q.id = p_request_id and q.status = 'pending' and q.deleted_at is null;
  if v_req.id is null then
    return;
  end if;
  select w.code into v_code from workflow.approval_workflows w where w.id = v_req.workflow_id;
  if v_code is null or v_code not in ('costing.approve_price', 'costing.approve_price_direction') then
    return;
  end if;
  if not (((v_req.requested_by = core.current_actor_id() or v_req.subject_user_id = core.current_actor_id())
           and core.current_session_ok())
          or (v_req.brand_id is null and v_req.group_id in (select core.permitted_group_ids('approvals.view')))
          or (v_req.brand_id is not null and v_req.restaurant_id is null
              and v_req.brand_id in (select core.permitted_brand_ids('approvals.view')))
          or v_req.restaurant_id in (select core.permitted_restaurant_ids('approvals.view'))) then
    return;
  end if;
  v := v_req.proposed_changes;
  return query
    select i.restaurant_id, i.restaurant, i.recipe_id, i.recipe, i.cost_before, i.cost_after, i.difference, i.difference_pct
      from costing.price_impact_preview_internal(
        (v ->> 'ingredient_id')::uuid, (v ->> 'scope_type')::core.scope_type, (v ->> 'brand_id')::uuid,
        (v ->> 'restaurant_id')::uuid, (v ->> 'document_type')::costing.price_document,
        (v ->> 'net_unit_cost')::numeric, (v ->> 'gross_unit_cost')::numeric, (v ->> 'valid_from')::date, true) i
     where i.can_see;
end
$$;
comment on function costing.approval_price_impact(uuid) is
  'Aprobaciones: antes de aprobar un precio pendiente, cuánto cambiaría el costo de cada receta que usa esa materia prima, en los locales donde la sesión ve costos. Pide ver la solicitud (la regla de approval_requests_select) y recipes.view_costs; si no, no devuelve filas. Solo lee.';
revoke execute on function costing.approval_price_impact(uuid) from public;
grant execute on function costing.approval_price_impact(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 3. Al proponer: el resumen, con los importes que ya calculó costing.preview_price
-- ---------------------------------------------------------------------------
create function costing.preview_price_impact(p_purchase_product_id uuid, p_scope_type text, p_brand_id uuid,
                                             p_restaurant_id uuid, p_document_type text, p_net_unit_cost numeric,
                                             p_gross_unit_cost numeric, p_valid_from date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_product catalog.purchase_products;
  v_scope   core.scope_type;
  v_doc     costing.price_document;
  v_out     jsonb;
begin
  select * into v_product from catalog.purchase_products where id = p_purchase_product_id and deleted_at is null;
  if p_scope_type is null or p_scope_type not in ('group', 'brand', 'restaurant') then
    raise exception 'Elegí para quién vale el precio: el grupo, una marca o un local.' using errcode = '22023';
  end if;
  if p_document_type is null or p_document_type not in (select unnest(enum_range(null::costing.price_document))::text) then
    raise exception 'Elegí el comprobante del precio.' using errcode = '22023';
  end if;
  v_scope := p_scope_type::core.scope_type;
  v_doc := p_document_type::costing.price_document;
  perform org.require(v_product.id is not null
                      and costing.has_scope_permission('prices.propose', v_scope, v_product.group_id, p_brand_id, p_restaurant_id),
                      'ver cómo queda un precio en ese lugar');
  select jsonb_build_object(
           -- Cambia de verdad: con costo antes y después, y distinto. Sin costo completo no se puede decir: van aparte.
           'recipes', count(distinct i.recipe_id) filter (where i.difference <> 0),
           'restaurants', count(distinct i.restaurant_id) filter (where i.difference <> 0),
           'incomplete', count(distinct i.recipe_id) filter (where i.difference is null),
           -- La mayor suba, solo entre lo que la sesión ve (ve costos en el local y ve la receta).
           'top_recipe', (array_agg(i.recipe order by i.difference desc nulls last, i.restaurant, i.recipe) filter (where i.can_see))[1],
           'top_restaurant', (array_agg(i.restaurant order by i.difference desc nulls last, i.restaurant, i.recipe) filter (where i.can_see))[1],
           'top_difference', max(i.difference) filter (where i.can_see),
           'top_difference_pct', (array_agg(i.difference_pct order by i.difference desc nulls last, i.restaurant, i.recipe) filter (where i.can_see))[1])
    into v_out
    from costing.price_impact_preview_internal(v_product.ingredient_id, v_scope, p_brand_id, p_restaurant_id, v_doc,
                                               p_net_unit_cost, p_gross_unit_cost, p_valid_from, false) i;
  return v_out;
end
$$;
comment on function costing.preview_price_impact(uuid, text, uuid, uuid, text, numeric, numeric, date) is
  'Al proponer un precio: cuántas recetas y locales cambiarían de costo si se aprueba, cuántas usan la materia prima sin costo completo, y la mayor suba. Recibe los costos por unidad que devuelve costing.preview_price. Pide prices.propose en el lugar. Cuenta todos los locales del alcance (una cantidad no muestra costos); la mayor suba, solo donde la sesión ve costos y la receta. Solo lee.';
revoke execute on function costing.preview_price_impact(uuid, text, uuid, uuid, text, numeric, numeric, date) from public;
grant execute on function costing.preview_price_impact(uuid, text, uuid, uuid, text, numeric, numeric, date) to authenticated;
