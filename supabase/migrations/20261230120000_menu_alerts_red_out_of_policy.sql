-- Regla 2 de Soy (revisión de staging del 2026-12-08, ADR-0082): un indicador fuera de su parámetro va en rojo,
-- siempre. Las alarmas de la carta que comparan contra un límite de la política pasan a rojas apenas lo pasan: deriva
-- (antes roja recién con 1,5 veces la máxima), food cost alto (antes con 5 puntos de más), canal no rentable, precio
-- inconsistente entre canales y fuga por descuentos. Quedan amarillas las que no comparan contra un límite: cambió el
-- nombre en TapTapChef y cae la popularidad. La banda amarilla configurable («cerca del límite») llega en otro PR.
-- Solo cambia el color: la misma función, con la misma firma y los mismos permisos (sigue interna).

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

  -- DERIVA_COSTO: roja apenas pasa la máxima (regla 2 de Soy, ADR-0082).
  if e.drift_rate is not null and e.max_drift_rate is not null and e.drift_rate > e.max_drift_rate then
    return query select 'cost_drift'::menu.alert_kind, null::uuid,
      'red'::menu.alert_severity, 'rate',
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
  -- FOOD_COST_ALTO: roja apenas pasa el máximo (ADR-0082).
  if e.food_cost_rate is not null and e.max_food_cost_rate is not null and e.food_cost_rate > e.max_food_cost_rate then
    return query select 'food_cost_high'::menu.alert_kind, null::uuid,
      'red'::menu.alert_severity,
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
      return query select 'channel_unprofitable'::menu.alert_kind, ch.id, 'red'::menu.alert_severity,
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
        return query select 'price_inconsistent'::menu.alert_kind, ch.id, 'red'::menu.alert_severity, 'rate',
          round(abs(c.list_value / e.list_value - 1), 6), v_spread, null::numeric, c.reliability,
          format('En %s cuesta %s, un %s %s que en salón (%s; máximo %s).', ch.name, menu.money_text(c.list_value),
                 menu.rate_text(abs(c.list_value / e.list_value - 1)),
                 case when c.list_value > e.list_value then 'más' else 'menos' end,
                 menu.money_text(e.list_value), menu.rate_text(v_spread)),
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
  'Interna: las alarmas que hoy disparan para un plato en un local, con el motor de siempre (menu.item_economics): sin costo confiable, sin precio, deriva y food cost alto (rojas apenas pasan el máximo: regla 2 de Soy, ADR-0082), contribución bajo el mínimo, cambió el nombre en TapTapChef (ADR-0079), canal no rentable (cumple en salón y no en el canal) y precio inconsistente entre canales, rojas. Las que pasan un parámetro son rojas (ADR-0082); quedan amarillas las que no comparan contra un límite (cambió el nombre, cae la popularidad). Con ventas (ADR-0080): fuga por descuentos (últimos 7 días, roja), cae la popularidad (N meses cerrados seguidos), Enigma (rinde y se vende poco) y cambio de cuadrante, de la matriz del último mes cerrado. Sin política, sin alarma de margen. Un plato en prueba dentro de su gracia no dispara las de margen.';
revoke execute on function menu.alert_findings(uuid, uuid, date) from public;

-- Las alarmas abiertas toman el color nuevo en el próximo control: se anota uno por grupo en la cola de siempre.
-- La reevaluación actualiza el color, guarda el cambio en la historia y avisa las que pasan a rojas.
select menu.enqueue_alert_check(g.id, 'policy')
  from org.groups g
 where g.deleted_at is null;
