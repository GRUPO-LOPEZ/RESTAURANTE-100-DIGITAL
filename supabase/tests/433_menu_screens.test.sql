-- Fase 4, Prompt 2 (ADR-0075): lo que usan las pantallas de Precios y Carta. Volver al precio de la marca, la ficha
-- del plato (lectura y guardado en una transacción), Configuración todo o nada, el canal en uso, sin TACC y el alta
-- con precio en un paso.
-- Personas: 402 y 412 Dirección, 403 Director de Marca (Pastas), 404 Gerente (Centro), 407 Controller, 408 Compras,
-- 409 Cocinero, 411 Gerente de Centro y Norte. Platos: 2001 Spaghetti, 2002 Ravioles (excepción en Norte 0202).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(33);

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
create function pg_temp.m(p_user int, p_item int, p_col text, p_local int) returns text language sql as $$
  select pg_temp.q(pg_temp.u(p_user), format('select (%s)::text from menu.item_margins(%L) where menu_item_id = %L',
                                             p_col, pg_temp.u(p_local), pg_temp.u(p_item)))
$$;
create temporary table ids (k text primary key, id uuid);
grant all on ids to authenticated;
create function pg_temp.k(p_k text) returns uuid language sql as $$ select id from ids where k = p_k $$;
grant execute on function pg_temp.k(text) to authenticated;
insert into ids select 'pedidosya', pg_temp.u(2101);

-- ---------------------------------------------------------------------------
-- 1. Volver al precio de la marca
-- ---------------------------------------------------------------------------
select is(pg_temp.m(402, 2002, 'list_value', 202) || '/' || pg_temp.m(402, 2002, 'price_level', 202),
          '14500.0000/restaurant', 'los Ravioles en Norte tienen precio propio');
insert into ids select 'vuelta', (pg_temp.q(pg_temp.u(411), format(
  $s$select menu.propose_prices(jsonb_build_array(jsonb_build_object('menu_item_id', %L::uuid, 'restaurant_id', %L::uuid,
       'follow_brand', true)), 'Norte vuelve a la carta de la marca') -> 'request_ids' ->> 0$s$,
  pg_temp.u(2002), pg_temp.u(202))))::uuid;
select ok(pg_temp.k('vuelta') is not null, 'el Gerente propone que su local vuelva al precio de la marca');
select is(pg_temp.q(pg_temp.u(412), format($s$select workflow.decide_approval(%L, 'approved', 'Todo en orden') ->> 'result'$s$,
                                           pg_temp.k('vuelta'))),
          'approved', 'Dirección lo aprueba');
select is(pg_temp.m(402, 2002, 'list_value', 202) || '/' || pg_temp.m(402, 2002, 'price_level', 202),
          '13900.0000/brand', 'y Norte cobra otra vez el de la marca');
select is(pg_temp.q(pg_temp.u(402), format($s$select string_agg(coalesce(list_value::text, 'marca') || ':' || follows_brand,
            ',' order by valid_from desc, list_value nulls first) from menu.item_price_history(%L, %L)$s$,
            pg_temp.u(2002), pg_temp.u(202))),
          'marca:true,13900.0000:false,14500.0000:false', 'la historia lo dice: volvió a la marca');
select is(pg_temp.q(pg_temp.u(404), format($s$select menu.propose_prices(jsonb_build_array(jsonb_build_object(
            'menu_item_id', %L::uuid, 'restaurant_id', %L::uuid, 'follow_brand', true)), 'Prueba') ->> 'result'$s$,
            pg_temp.u(2001), pg_temp.u(201))),
          'ERROR 23514', 'un local sin precio propio no tiene a qué volver');
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.propose_prices(jsonb_build_array(jsonb_build_object(
            'menu_item_id', %L::uuid, 'follow_brand', true)), 'Prueba') ->> 'result'$s$, pg_temp.u(2001))),
          'ERROR 22023', 'volver a la marca es para un local');

-- ---------------------------------------------------------------------------
-- 2. La ficha del plato
-- ---------------------------------------------------------------------------
select is(pg_temp.q(pg_temp.u(403), format($s$select (menu.item_sheet(%L, %L) -> 'recipe' ->> 'category_name')
            || '/' || (menu.item_sheet(%L, %L) ->> 'can_edit')$s$,
            pg_temp.u(2001), pg_temp.u(201), pg_temp.u(2001), pg_temp.u(201))),
          'Pastas/true', 'el Director de Marca lee la ficha y puede editarla');
select is(pg_temp.q(pg_temp.u(408), format($s$select (menu.item_sheet(%L, %L) ->> 'can_see_margins')
            || '/' || (menu.item_sheet(%L, %L) ->> 'can_edit')$s$,
            pg_temp.u(2001), pg_temp.u(201), pg_temp.u(2001), pg_temp.u(201))),
          'false/false', 'Compras la lee sin márgenes y sin editar');
select is(pg_temp.q(pg_temp.u(409), format('select menu.item_sheet(%L, %L)::text', pg_temp.u(2001), pg_temp.u(201))),
          null, 'el Cocinero, nada');
select is(pg_temp.q(pg_temp.u(402), format($s$select (menu.item_sheet(%L, %L) ->> 'gluten_free')
            || '/' || (menu.item_sheet(%L, %L) ->> 'gluten_marked')$s$,
            pg_temp.u(2001), pg_temp.u(201), pg_temp.u(2001), pg_temp.u(201))),
          'false/true', 'el Spaghetti no es sin TACC (tiene gluten, según la receta)');
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.save_item_sheet(%L, jsonb_build_object(
            'menu_description', 'Para la carta de verano', 'tags_on', jsonb_build_array('traffic_builder')),
            'Descripción de verano') ->> 'result'$s$, pg_temp.u(2001))),
          'applied', 'el Director de Marca guarda descripción y etiqueta juntas');
select ok((select menu_description = 'Para la carta de verano' from menu.menu_items where id = pg_temp.u(2001))
          and exists (select 1 from menu.menu_item_tags where menu_item_id = pg_temp.u(2001) and tag = 'traffic_builder'
                        and valid_to is null)
          and exists (select 1 from audit.audit_events e where e.table_name = 'menu_items'
                        and e.record_id = pg_temp.u(2001) and e.reason = 'Descripción de verano'),
          'las dos cosas, con su motivo en la auditoría');
select is(pg_temp.q(pg_temp.u(404), format($s$select menu.save_item_sheet(%L, '{"menu_description": "x"}', 'Prueba')
            ->> 'result'$s$, pg_temp.u(2001))),
          'denied', 'el Gerente no edita la ficha');

-- ---------------------------------------------------------------------------
-- 3. Configuración: todo o nada
-- ---------------------------------------------------------------------------
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.save_settings(%L, null, jsonb_build_object(
            'categories', jsonb_build_array(jsonb_build_object('category_id', %L::uuid, 'target_food_cost_rate', 0.3)),
            'flagships', jsonb_build_object('on', jsonb_build_array(%L::uuid))), 'Prueba') ->> 'result'$s$,
            pg_temp.u(1), pg_temp.u(1063), pg_temp.u(2004))),
          'denied', 'el Director de Marca no cambia políticas');
select ok(not exists (select 1 from menu.menu_item_tags where menu_item_id = pg_temp.u(2004) and tag = 'flagship'),
          'y no queda nada a medias (el emblema que sí podía poner tampoco)');
select is(pg_temp.q(pg_temp.u(407), format($s$select menu.save_settings(%L, %L, jsonb_build_object(
            'group', jsonb_build_object('rounding', '50'),
            'categories', jsonb_build_array(jsonb_build_object('category_id', %L::uuid, 'target_food_cost_rate', 0.3,
                                                               'max_food_cost_rate', 0.34, 'min_margin_amount', 9000)),
            'local', jsonb_build_object('iibb_rate', 0.035),
            'channels', jsonb_build_array(jsonb_build_object('channel_id', %L::uuid, 'in_use', false))),
            'Políticas de Parrilla y suba de IIBB') ->> 'result'$s$,
            pg_temp.u(1), pg_temp.u(201), pg_temp.u(1063), pg_temp.k('pedidosya'))),
          'applied', 'el Controller guarda políticas, el redondeo y las condiciones del local juntos');
select is((select rounding from menu.pricing_policies where group_id = pg_temp.u(1) and level = 'group'), '50',
          'el redondeo cambió');
select is((select max_drift_rate from menu.pricing_policies where group_id = pg_temp.u(1) and level = 'group'),
          0.100000, 'y lo que no vino quedó como estaba');
select is((select target_food_cost_rate || '/' || min_margin_amount from menu.pricing_policies
            where category_id = pg_temp.u(1063)), '0.300000/9000.0000', 'la política de Carnes, nueva');
select is(pg_temp.q(pg_temp.u(404), format($s$select string_agg(code, ',' order by code)
                                             from menu.restaurant_channels(%L)$s$, pg_temp.u(201))),
          'SALON', 'Centro dejó de usar PedidosYa (una fila nueva, la vieja queda)');
select is((select count(*)::int from menu.channel_terms where restaurant_id = pg_temp.u(201) and valid_from = recipes.today()),
          2, 'el IIBB nuevo vale para los dos canales desde hoy');

-- ---------------------------------------------------------------------------
-- 4. Alta con precio en un paso
-- ---------------------------------------------------------------------------
select is(pg_temp.q(pg_temp.u(403), format($s$select (menu.create_menu_item_with_price(%L, %L, 'Ravioles de la casa', 15500,
            'Plato nuevo de invierno') ->> 'proposed')$s$, pg_temp.u(201), pg_temp.u(1108))),
          'true', 'el Director de Marca da de alta un plato y propone su precio en un paso');
select is(pg_temp.q(pg_temp.u(402), format($s$select (menu.create_menu_item_with_price(%L, %L, 'Ravioles al pesto', 15000,
            'Prueba') ->> 'result')$s$, pg_temp.u(201), pg_temp.u(1108)))
            || '/' || (select count(*) from menu.menu_items where display_name = 'Ravioles al pesto'),
          'denied/0', 'Dirección no propone precios: el alta con precio no deja nada a medias');

-- ---------------------------------------------------------------------------
-- 5. Correcciones de la revisión (20261223120100)
-- ---------------------------------------------------------------------------
-- Norte ya volvió a la marca (sección 1): volver otra vez no tiene sentido.
select is(pg_temp.q(pg_temp.u(411), format($s$select menu.propose_prices(jsonb_build_array(jsonb_build_object(
            'menu_item_id', %L::uuid, 'restaurant_id', %L::uuid, 'follow_brand', true)), 'Otra vez') ->> 'result'$s$,
            pg_temp.u(2002), pg_temp.u(202))),
          'ERROR 23514', 'no se vuelve a la marca dos veces');
select throws_ok(format($s$insert into menu.sale_prices (group_id, menu_item_id, brand_id, restaurant_id, channel_id,
                    list_value, vat_rate, valid_from, follows_brand)
                  values (%L, %L, %L, %L, menu.base_channel(%L), 100, 0.21, recipes.today(), true)$s$,
                 pg_temp.u(1), pg_temp.u(2002), pg_temp.u(101), pg_temp.u(202), pg_temp.u(1)),
                 '23514', null, 'una vuelta a la marca no lleva precio');
-- Una vuelta con fecha futura: el próximo precio dice la fecha del cambio, no la vieja de la marca.
select core.set_change_context('Prueba', 'maintenance');
insert into menu.sale_prices (group_id, menu_item_id, brand_id, restaurant_id, channel_id, list_value, vat_rate,
                              valid_from)
values (pg_temp.u(1), pg_temp.u(2008), pg_temp.u(102), pg_temp.u(203), menu.base_channel(pg_temp.u(1)), 9900, 0.21,
        recipes.today() - 1);
insert into menu.sale_prices (group_id, menu_item_id, brand_id, restaurant_id, channel_id, vat_rate, valid_from,
                              follows_brand)
values (pg_temp.u(1), pg_temp.u(2008), pg_temp.u(102), pg_temp.u(203), menu.base_channel(pg_temp.u(1)), 0.21,
        recipes.today() + 5, true);
select is(pg_temp.m(402, 2008, 'next_list_value || ''/'' || next_valid_from', 203),
          '8900.0000/' || (recipes.today() + 5)::text, 'el próximo precio: el de la marca, desde la fecha de la vuelta');
select is(pg_temp.q(pg_temp.u(408), format('select menu.settings(%L, %L)::text', pg_temp.u(1), pg_temp.u(201))),
          null, 'Compras no ve la configuración');
select is(pg_temp.q(pg_temp.u(407), format($s$select menu.save_settings(%L, %L, jsonb_build_object('channels',
            jsonb_build_array(jsonb_build_object('channel_id', menu.base_channel(%L), 'in_use', false))), 'Prueba')
            ->> 'result'$s$, pg_temp.u(1), pg_temp.u(201), pg_temp.u(1))),
          'ERROR 42501', 'salón no se apaga');
select is(pg_temp.q(pg_temp.u(402), format($s$select menu.create_menu_item_with_price(%L, %L, 'Ravioles de Dirección',
            15000, 'Prueba') ->> 'result'$s$, pg_temp.u(201), pg_temp.u(1108)))
            || '/' || (select count(*) from menu.menu_items where display_name = 'Ravioles de Dirección'),
          'denied/0', 'Dirección no propone precios: se rechaza con registro, sin crear nada');
select is(pg_temp.q(pg_temp.u(402), format($s$select menu.create_menu_item_with_price(%L, %L, 'Ravioles de Dirección',
            null, 'Prueba') ->> 'result'$s$, pg_temp.u(201), pg_temp.u(1108))),
          'applied', 'sin precio, Dirección sí lo da de alta');
select is(pg_temp.q(pg_temp.u(404), format($s$select menu.create_menu_item_with_price(%L, %L, 'X', null, 'Prueba')
            ->> 'result'$s$, pg_temp.u(203), pg_temp.u(1113))),
          'denied', 'el Gerente, en un local ajeno: no se le dice nada de la receta');
select ok(pg_temp.q(pg_temp.u(408), format($s$select jsonb_array_length(menu.item_sheet(%L, %L) -> 'pending')
            || '/' || (menu.item_sheet(%L, %L) ->> 'pending_count')$s$,
            pg_temp.u(2005), pg_temp.u(201), pg_temp.u(2005), pg_temp.u(201))) like '0/%',
          'Compras no ve el detalle de lo pendiente (quién y cuánto), solo si hay algo');

select * from finish();
rollback;
