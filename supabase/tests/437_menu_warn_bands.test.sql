-- Regla 2 de Soy, segunda parte (ADR-0083): el «Atención desde» de cada límite de la política. La regla única del
-- color en la base (menu.band_severity), los controles de la tabla, las alarmas amarillas cerca del límite (sin
-- campana), el paso a roja (con campana), la pospuesta que no avisa, el mail de las 8:00, Configuración y quién ve la
-- banda en Platos.
-- Personas: 402 Dirección, 403 Director de Marca (Pastas), 407 Controller, 408 Compras. Platos: 2001 Spaghetti.
-- Para no depender de la política del seed, cada caso carga una política del plato (la más específica).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(21);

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
-- El color de cada alarma que hoy dispara para el Spaghetti en Pastas Centro.
create function pg_temp.sev(p_kind text) returns text language sql as $$
  select string_agg(f.severity::text, ',') from menu.alert_findings(pg_temp.u(2001), pg_temp.u(201)) f
   where f.kind::text = p_kind
$$;
create function pg_temp.summary(p_kind text) returns text language sql as $$
  select string_agg(f.summary, ' | ') from menu.alert_findings(pg_temp.u(2001), pg_temp.u(201)) f
   where f.kind::text = p_kind
$$;
-- Los números de hoy del Spaghetti en salón (Pastas Centro).
create temporary table e as
select x.* from menu.item_economics(pg_temp.u(2001), pg_temp.u(201), menu.base_channel(pg_temp.u(1)), recipes.today()) x;
-- La diferencia de precio de PedidosYa contra salón (el seed la deja en 17,4 %).
create temporary table spread as
select abs(c.list_value / e.list_value - 1) as v
  from e, menu.sales_channels ch
 cross join lateral menu.item_economics(pg_temp.u(2001), pg_temp.u(201), ch.id, recipes.today()) c
 where ch.group_id = pg_temp.u(1) and ch.name = 'PedidosYa';

select core.set_change_context('Prueba de la banda amarilla', 'maintenance');
delete from core.notifications where kind = 'menu_alert';

-- ---------------------------------------------------------------------------
-- 1. La regla única del color
-- ---------------------------------------------------------------------------
select is(concat_ws(',',
            coalesce(menu.band_severity(0.33, 0.32, 0.30, 'max')::text, 'ok'),
            coalesce(menu.band_severity(0.31, 0.32, 0.30, 'max')::text, 'ok'),
            coalesce(menu.band_severity(0.30, 0.32, 0.30, 'max')::text, 'ok'),
            coalesce(menu.band_severity(0.32, 0.32, 0.30, 'max')::text, 'ok'),
            coalesce(menu.band_severity(0.29, 0.32, 0.30, 'max')::text, 'ok'),
            coalesce(menu.band_severity(0.31, 0.32, null, 'max')::text, 'ok'),
            coalesce(menu.band_severity(0.31, 0.32, 0.35, 'max')::text, 'ok'),
            coalesce(menu.band_severity(0.31, null, 0.30, 'max')::text, 'sin')),
          'red,yellow,yellow,yellow,ok,ok,ok,sin',
          'máximo: pasa el límite, rojo; desde «Atención desde» (y en el límite), amarillo; sin banda o banda del lado equivocado, nada; sin límite, nada');
select is(concat_ws(',',
            coalesce(menu.band_severity(9000, 10000, 11000, 'min')::text, 'ok'),
            coalesce(menu.band_severity(10500, 10000, 11000, 'min')::text, 'ok'),
            coalesce(menu.band_severity(12000, 10000, 11000, 'min')::text, 'ok'),
            coalesce(menu.band_severity(10500, 10000, 9000, 'min')::text, 'ok')),
          'red,yellow,ok,ok', 'mínimo: debajo, rojo; hasta «Atención desde», amarillo; arriba o banda equivocada, nada');

-- ---------------------------------------------------------------------------
-- 2. La tabla: la banda va del lado correcto del límite
-- ---------------------------------------------------------------------------
select throws_ok(format($s$insert into menu.pricing_policies (group_id, level, menu_item_id, max_food_cost_rate,
                                                               warn_food_cost_rate)
                          values (%L, 'item', %L, 0.32, 0.32)$s$, pg_temp.u(1), pg_temp.u(2001)),
                 '23514', null, 'el «Atención desde» del food cost tiene que ser menor que el máximo');
select throws_ok(format($s$insert into menu.pricing_policies (group_id, level, menu_item_id, min_margin_amount,
                                                               warn_margin_amount)
                          values (%L, 'item', %L, 10000, 9000)$s$, pg_temp.u(1), pg_temp.u(2001)),
                 '23514', null, 'y el de la contribución, mayor que la mínima');

-- ---------------------------------------------------------------------------
-- 3. Cerca del límite: alarmas amarillas, sin campana
-- ---------------------------------------------------------------------------
-- Una política del plato que deja cada número entre su «Atención desde» y su límite.
insert into menu.pricing_policies (group_id, level, menu_item_id, max_food_cost_rate, warn_food_cost_rate,
                                   min_margin_amount, warn_margin_amount, max_drift_rate, warn_drift_rate,
                                   max_channel_spread_rate, warn_channel_spread_rate)
select pg_temp.u(1), 'item', pg_temp.u(2001), round(e.food_cost_rate + 0.02, 6), round(e.food_cost_rate - 0.01, 6),
       round(e.net_margin * 0.9, 4), round(e.net_margin * 1.1, 4), round(e.drift_rate + 0.05, 6),
       round(e.drift_rate - 0.01, 6), round(s.v + 0.05, 6), round(s.v - 0.01, 6)
  from e, spread s;
select is(concat_ws(',', pg_temp.sev('food_cost_high'), pg_temp.sev('margin_below_floor'), pg_temp.sev('cost_drift'),
                    pg_temp.sev('price_inconsistent')),
          'yellow,yellow,yellow,yellow',
          'food cost, contribución, suba del costo y diferencia entre canales cerca del límite: las 4 amarillas');
select ok(pg_temp.summary('food_cost_high') like 'Food cost %: cerca del máximo % (atención desde %).'
          and pg_temp.summary('cost_drift') like 'El costo subió %: cerca del máximo % (atención desde %).'
          and pg_temp.summary('margin_below_floor') like 'Deja % por plato: cerca de la contribución mínima de % (atención desde %).'
          and pg_temp.summary('price_inconsistent') like '%, atención desde %).',
          'cada una dice el valor, el límite y desde dónde se presta atención');
select menu.evaluate_alerts(pg_temp.u(1), array[pg_temp.u(201)], array[pg_temp.u(2001)]);
select is((select string_agg(distinct a.severity::text, ',') from menu.alerts a
            where a.menu_item_id = pg_temp.u(2001) and a.restaurant_id = pg_temp.u(201) and a.status <> 'resolved'
              and a.channel_id is null and a.kind in ('food_cost_high', 'margin_below_floor', 'cost_drift')),
          'yellow', 'las alarmas abiertas del Spaghetti pasan a amarillas (siguen abiertas: el plato sigue cerca)');
-- (Con salón dentro del límite, PedidosYa sí puede quedar «no rentable», roja: esa sí suena.)
select ok(not exists (select 1 from core.notifications n where n.kind = 'menu_alert' and n.created_at = now()
                       and n.title in ('Perdió margen: Spaghetti al fileto', 'Food cost alto: Spaghetti al fileto',
                                       'Contribución bajo el mínimo: Spaghetti al fileto')),
          'amarilla: nada en la campana');
-- Las alarmas abiertas del Spaghetti salen en el mail de las 8:00, en «Para mirar».
select menu.deliver_alerts();
select ok(exists (select 1 from purchasing.outbound_messages m
                       where m.source_table = 'menu_alert_digests' and m.body like '%Para mirar:%cerca del%'),
          'el mail de las 8:00 las lista en «Para mirar»');

-- ---------------------------------------------------------------------------
-- 4. Pasa el límite: roja, con campana; pospuesta, sin campana
-- ---------------------------------------------------------------------------
update menu.pricing_policies set max_drift_rate = round((select drift_rate from e) - 0.01, 6),
                                 warn_drift_rate = round((select drift_rate from e) - 0.02, 6)
 where level = 'item' and menu_item_id = pg_temp.u(2001) and deleted_at is null;
select menu.evaluate_alerts(pg_temp.u(1), array[pg_temp.u(201)], array[pg_temp.u(2001)]);
select ok((select a.severity = 'red' from menu.alerts a where a.menu_item_id = pg_temp.u(2001)
             and a.restaurant_id = pg_temp.u(201) and a.kind = 'cost_drift' and a.status <> 'resolved')
          and exists (select 1 from core.notifications n where n.recipient_user_id = pg_temp.u(402)
                       and n.kind = 'menu_alert' and n.created_at = now() and n.title = 'Perdió margen: Spaghetti al fileto'),
          'pasa la máxima: la amarilla se vuelve roja y Dirección recibe la campana');
delete from core.notifications where kind = 'menu_alert';
set local session_replication_role = replica;
update menu.alerts set status = 'snoozed', snoozed_until = now() + interval '7 days'
 where menu_item_id = pg_temp.u(2001) and restaurant_id = pg_temp.u(201) and kind = 'cost_drift' and status <> 'resolved';
set local session_replication_role = origin;
select menu.notify_new_red(a.id) from menu.alerts a
 where a.menu_item_id = pg_temp.u(2001) and a.restaurant_id = pg_temp.u(201) and a.kind = 'cost_drift'
   and a.status = 'snoozed';
select ok(not exists (select 1 from core.notifications n where n.kind = 'menu_alert'),
          'pospuesta: aunque sea roja, no suena en la campana (decisión de Joaco, 2026-12-08)');
-- Vence la posposición y sigue roja: ahora sí suena, una vez.
set local session_replication_role = replica;
update menu.alerts set snoozed_until = now() - interval '1 minute'
 where menu_item_id = pg_temp.u(2001) and restaurant_id = pg_temp.u(201) and kind = 'cost_drift' and status = 'snoozed';
set local session_replication_role = origin;
select menu.evaluate_alerts(pg_temp.u(1), array[pg_temp.u(201)], array[pg_temp.u(2001)]);
select is((select count(*)::int from core.notifications n where n.recipient_user_id = pg_temp.u(402)
            and n.kind = 'menu_alert' and n.title = 'Perdió margen: Spaghetti al fileto'),
          1, 'vence la posposición y sigue roja: vuelve a abrirse y suena en la campana, una sola vez');

-- ---------------------------------------------------------------------------
-- 5. Configuración: se carga y se lee junto con cada límite
-- ---------------------------------------------------------------------------
select is(pg_temp.q(pg_temp.u(407), format($s$select menu.save_settings(%L, null, jsonb_build_object(
            'categories', jsonb_build_array(jsonb_build_object('category_id', %L::uuid, 'max_food_cost_rate', 0.34,
              'warn_food_cost_rate', 0.31, 'min_margin_amount', 9000, 'warn_margin_amount', 10000,
              'max_drift_rate', 0.1, 'warn_drift_rate', 0.08, 'max_channel_spread_rate', 0.15,
              'warn_channel_spread_rate', 0.12))), 'Atención desde de Parrilla') ->> 'result'$s$,
            pg_temp.u(1), pg_temp.u(1063))),
          'applied', 'el Controller carga el «Atención desde» de cada límite de un rubro');
select is(pg_temp.q(pg_temp.u(407), format($s$select concat_ws('/', c ->> 'warn_food_cost_rate', c ->> 'warn_margin_amount',
                                                          c ->> 'warn_drift_rate', c ->> 'warn_channel_spread_rate')
                                              from jsonb_array_elements(menu.settings(%L) -> 'categories') c
                                             where c ->> 'id' = %L$s$, pg_temp.u(1), pg_temp.u(1063))),
          '0.310000/10000.0000/0.080000/0.120000', 'Configuración lo muestra al lado de cada límite');
select ok(exists (select 1 from audit.audit_events e where e.table_name = 'pricing_policies'
                     and e.reason = 'Atención desde de Parrilla' and e.new_values ->> 'warn_food_cost_rate' = '0.310000'),
          'el cambio de banda queda auditado con su motivo');
select is(pg_temp.q(pg_temp.u(407), format($s$select menu.save_settings(%L, null, jsonb_build_object(
            'categories', jsonb_build_array(jsonb_build_object('category_id', %L::uuid, 'max_drift_rate', null,
              'warn_drift_rate', 6))), 'Fuera de rango') ->> 'result'$s$, pg_temp.u(1), pg_temp.u(1063))),
          'ERROR 23514', 'un «Atención desde» fuera de rango (suba del costo de 600 %) no se guarda');
select is(pg_temp.q(pg_temp.u(407), format($s$select menu.save_settings(%L, null, jsonb_build_object(
            'categories', jsonb_build_array(jsonb_build_object('category_id', %L::uuid, 'warn_food_cost_rate', 0.36))),
            'Banda del lado equivocado') ->> 'result'$s$, pg_temp.u(1), pg_temp.u(1063))),
          'ERROR 23514', 'un «Atención desde» del lado equivocado del máximo no se guarda');
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.save_settings(%L, null, jsonb_build_object(
            'categories', jsonb_build_array(jsonb_build_object('category_id', %L::uuid, 'warn_food_cost_rate', 0.30))),
            'Prueba') ->> 'result'$s$, pg_temp.u(1), pg_temp.u(1063))),
          'denied', 'el Director de Marca no cambia la banda');
select is((select warn_food_cost_rate from menu.pricing_policies
            where level = 'category' and category_id = pg_temp.u(1063) and brand_id is null and channel_id is null
              and deleted_at is null),
          0.310000::numeric, 'y queda la que cargó el Controller');

-- ---------------------------------------------------------------------------
-- 6. Platos: la banda la ve quien ve márgenes
-- ---------------------------------------------------------------------------
select is(pg_temp.q(pg_temp.u(402), format($s$select (warn_food_cost_rate is not null)::text from menu.item_margins(%L)
                                              where menu_item_id = %L$s$, pg_temp.u(201), pg_temp.u(2001))),
          'true', 'Dirección ve el «Atención desde» de cada plato en Platos');
select is(pg_temp.q(pg_temp.u(408), format($s$select coalesce(warn_food_cost_rate::text, 'vacío') from menu.item_margins(%L)
                                              where menu_item_id = %L$s$, pg_temp.u(201), pg_temp.u(2001))),
          'vacío', 'Compras, que no ve márgenes, tampoco ve la banda');

select * from finish();
rollback;
