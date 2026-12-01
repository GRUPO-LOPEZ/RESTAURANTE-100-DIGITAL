-- Fase 4, Prompt 1 (ADR-0074): el motor de márgenes de la carta. Las cuentas puras con los casos del plan
-- (docs/fases/fase-4-plan.md, punto 7; los mismos de tests/unit/menu-math.test.ts) y el motor sobre el seed:
-- herencia marca → local (caso 8), precio con fecha futura (caso 11), sin costo confiable no hay número (caso 9),
-- canal sin precio propio, política campo por campo, deriva, y un costo que sube sin tocar lo guardado (caso 7).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(30);

create function pg_temp.q(p_user uuid, p_sql text)
returns text
language plpgsql
as $$
declare
  v text;
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_user, 'role', 'authenticated', 'aal', 'aal2')::text, true);
  set local role authenticated;
  begin
    execute p_sql into v;
  exception when others then
    v := 'ERROR ' || sqlstate;
  end;
  reset role;
  perform set_config('request.jwt.claims', '', true);
  return v;
end
$$;
create function pg_temp.u(p_n int) returns uuid language sql as $$
  select format('00000000-0000-4000-8000-%s', lpad(p_n::text, 12, '0'))::uuid
$$;
grant execute on function pg_temp.u(int) to authenticated;
-- Un dato de item_margins de un plato en un local, con la sesión de una persona.
create function pg_temp.m(p_user int, p_item int, p_col text, p_local int default 201) returns text language sql as $$
  select pg_temp.q(pg_temp.u(p_user), format('select (%s)::text from menu.item_margins(%L) where menu_item_id = %L',
                                             p_col, pg_temp.u(p_local), pg_temp.u(p_item)))
$$;

-- ---------------------------------------------------------------------------
-- 1. Las cuentas (puras)
-- ---------------------------------------------------------------------------
select is((select row(net_value, variable_costs, gross_margin, net_margin, food_cost_rate)::text
             from menu.margin_math(12100, 0.21, 'registered', 3000, 0, 0, 0, 0)),
          '(10000.0000,0.0000,7000.0000,7000.0000,0.300000)', 'caso 1: neto 10.000, MC2 7.000, food cost 30 %');
select is((select net_margin from menu.margin_math(12100, 0.21, 'registered', 3000, 0, 0, 0.28, 400)), 3800.0000,
          'caso 2: en PedidosYa (28 % y $ 400) deja 3.800');
select is((select row(net_value, gross_margin, food_cost_rate)::text
             from menu.margin_math(12100, 0.21, 'monotax', 3630, 0, 0, 0, 0)),
          '(12100.0000,8470.0000,0.300000)', '7.1 monotributo: no hay IVA que restar y el costo ya viene con IVA');
select ok((select net_margin is null and gross_margin = 7000 from menu.margin_math(12100, 0.21, 'registered', 3000,
                                                                                    null, null, null, null)),
          'sin condiciones del canal: MC1 sí, MC2 vacío (no se inventa)');
select is(menu.round_list_value(12437, '00') || '/' || menu.round_list_value(12437, '50'), '12500/12450',
          '7.5 redondeo, siempre hacia arriba');
select is((select row(by_food_cost, by_margin, recommended)::text
             from menu.suggested_list_values(3000, 0.21, 'registered', 0.28, 7500, 0.05, 0, null, null, '00', null, null)),
          '(13000,13400,13400)', '7.6 sugeridos: por food cost 13.000, por contribución 13.400; recomienda el mayor');
select is((select recommended || ' / ' || conflict
             from menu.suggested_list_values(3000, 0.21, 'registered', 0.28, 7500, 0.05, 0, null, null, '00', null, 13000)),
          '13000 / La política pide más que el precio máximo: se sugiere el máximo.',
          'con precio máximo 13.000: conflicto, y no elige solo');
select is((select to_recover from menu.suggested_list_values(3500, 0.21, 'registered', null, null, null, null, 3000, 10000,
                                                             '00', null, null)),
          14200::numeric, '7.7 recuperar el food cost que tenía al fijarlo: 14.200');
select is(menu.weighted_food_cost('[{"cost_value": 0.2, "net_value": 1, "quantity": 1},
                                    {"cost_value": 0.4, "net_value": 1, "quantity": 9}]'), 0.380000,
          'caso 6: food cost ponderado 38 %, no 30 %');

-- ---------------------------------------------------------------------------
-- 2. El motor sobre el seed (Pastas Centro 0201, Dirección 402)
-- ---------------------------------------------------------------------------
select is(pg_temp.m(402, 2001, 'list_value') || '/' || pg_temp.m(402, 2001, 'net_value'), '12100.0000/10000.0000',
          'el Spaghetti: $ 12.100 de carta, $ 10.000 neto (responsable inscripto)');
select is(pg_temp.m(402, 2001, 'drift_rate'), '0.150000',
          'perdió margen: el costo subió un 15 % desde que se fijó el precio');
select is(pg_temp.m(402, 2001, 'target_food_cost_rate') || '/' || pg_temp.m(402, 2001, 'max_drift_rate'),
          '0.280000/0.100000', 'política campo por campo: el food cost del rubro Pastas y la deriva del grupo');
select ok(pg_temp.m(402, 2001, 'suggested_to_recover')::numeric > 12100,
          'y sugiere el precio que recupera el margen');
select is(pg_temp.m(402, 2004, 'cost_value') || '|' || coalesce(pg_temp.m(402, 2004, 'net_margin'), 'vacío') || '|'
            || pg_temp.m(402, 2004, 'missing'),
          null, 'caso 9: la Lasaña tiene el costo incompleto: sin costo ni contribución');
select is(pg_temp.m(402, 2004, 'missing'), '{"Costo incompleto en el Recetario"}', 'con el motivo, nunca 0');
select is(pg_temp.m(402, 2005, 'missing'), '{"Sin precio"}', 'los Sorrentinos no tienen precio, y lo dice');
select is(pg_temp.m(402, 2003, 'list_value') || '/' || pg_temp.m(402, 2003, 'next_list_value') || '/'
            || pg_temp.m(402, 2003, 'next_valid_from'),
          '11500.0000/12400.0000/' || (recipes.today() + 10)::text,
          'caso 11: el precio nuevo de los Ñoquis con fecha futura no vale antes; se ve como el próximo');
select is((select list_value from menu.resolve_sale_price(pg_temp.u(2003), pg_temp.u(201), menu.base_channel(pg_temp.u(1)),
                                                          recipes.today() + 10)), 12400.0000,
          'y desde su fecha, vale');
select is(pg_temp.m(402, 2002, 'list_value') || '/' || pg_temp.m(402, 2002, 'list_value', 202)
            || '/' || pg_temp.m(402, 2002, 'price_level', 202),
          '13900.0000/14500.0000/restaurant', 'caso 8: los Ravioles valen 13.900 en Centro y 14.500 en Norte (excepción)');
select isnt(pg_temp.m(402, 2002, 'net_margin'), pg_temp.m(402, 2002, 'net_margin', 202),
            'con contribuciones distintas en cada local');
select is(pg_temp.q(pg_temp.u(402), format(
            $s$select string_agg(channel_name || ':' || list_value || ':' || channel_fallback, ', ' order by channel_name)
                 from menu.item_channel_margins(%L, %L)$s$, pg_temp.u(2001), pg_temp.u(201))),
          'PedidosYa:14200.0000:false, Salón:12100.0000:false', 'el Spaghetti tiene precio propio en PedidosYa');
select is(pg_temp.q(pg_temp.u(402), format(
            $s$select list_value || ':' || channel_fallback from menu.item_channel_margins(%L, %L)
                where channel_name = 'PedidosYa'$s$, pg_temp.u(2003), pg_temp.u(201))),
          '11500.0000:true', 'los Ñoquis no: en PedidosYa usan el de salón con los costos de PedidosYa (P12)');
select is(pg_temp.m(402, 2006, 'missing', 203),
          '{"Faltan IIBB y comisiones del canal","Sin política: cargala en Configuración"}',
          'Parrilla Centro no tiene condiciones ni política: el motor no inventa nada');
select ok(pg_temp.m(402, 2006, 'gross_margin', 203) is not null and pg_temp.m(402, 2006, 'net_margin', 203) is null,
          'MC1 sí, MC2 vacío');
select is(pg_temp.m(402, 2010, 'net_value', 204), '9600.0000', 'el local monotributo: el neto es el precio de carta');

-- ---------------------------------------------------------------------------
-- 3. Quién ve qué
-- ---------------------------------------------------------------------------
select is(pg_temp.q(pg_temp.u(408), format($s$select count(*) || '/' || count(list_value) || '/' || count(cost_value)
                                             || '/' || count(net_margin) from menu.item_margins(%L)$s$, pg_temp.u(201))),
          '15/14/0/0', 'Compras ve los 15 platos y sus precios, sin costos ni márgenes');
select is(pg_temp.q(pg_temp.u(409), format('select count(*) from menu.item_margins(%L)', pg_temp.u(201))), '0',
          'el Cocinero no ve nada');
select is(pg_temp.q(pg_temp.u(404), format('select count(*) from menu.item_margins(%L)', pg_temp.u(202))), '0',
          'el Gerente de Centro no ve Norte');

-- ---------------------------------------------------------------------------
-- 4. Caso 7: sube un insumo → cambia el costo vigente y la deriva; lo guardado no se toca
-- ---------------------------------------------------------------------------
create temporary table before as
  select (select list_value from menu.sale_prices where menu_item_id = pg_temp.u(2001) and restaurant_id is null
           and channel_id = menu.base_channel(pg_temp.u(1))) as list_value,
         (select c.cost_at_set_amount from menu.sale_price_costs c join menu.sale_prices p on p.id = c.sale_price_id
           where p.menu_item_id = pg_temp.u(2001) and c.restaurant_id = pg_temp.u(201)
             and p.channel_id = menu.base_channel(pg_temp.u(1))) as at_set,
         pg_temp.m(402, 2001, 'cost_value')::numeric as cost,
         pg_temp.m(402, 2001, 'drift_rate')::numeric as drift;
-- El Recetario recalcula: el costo del Spaghetti en Centro sube un 10 %.
update costing.recipe_cost_current set cost_per_portion = cost_per_portion * 1.1
 where recipe_id = pg_temp.u(1107) and restaurant_id = pg_temp.u(201);
select ok(pg_temp.m(402, 2001, 'cost_value')::numeric > (select cost from before)
          and pg_temp.m(402, 2001, 'drift_rate')::numeric > (select drift from before),
          'sube el costo y con él la deriva');
select ok((select list_value from menu.sale_prices where menu_item_id = pg_temp.u(2001) and restaurant_id is null
            and channel_id = menu.base_channel(pg_temp.u(1))) = (select list_value from before)
          and (select c.cost_at_set_amount from menu.sale_price_costs c join menu.sale_prices p on p.id = c.sale_price_id
                where p.menu_item_id = pg_temp.u(2001) and c.restaurant_id = pg_temp.u(201)
                  and p.channel_id = menu.base_channel(pg_temp.u(1))) = (select at_set from before),
          'el precio de carta y el costo al fijarlo no se tocan');

select * from finish();
rollback;
