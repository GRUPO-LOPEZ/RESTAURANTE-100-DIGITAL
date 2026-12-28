-- Precios y Carta, Prompt 6 (ADR-0080): las alarmas con ventas (fuga por descuentos, cae la popularidad, Enigma y
-- cambio de cuadrante), el aviso aparte de la contribución por cubierto (decisión 4 de Joaco) y el informe mensual (C2).
-- Arranca sin las ventas del seed de Pastas Centro: arma 3 meses cerrados y la última semana, a precio de carta.
-- Personas del seed: 402 Dirección General, 403 Director de Marca, 404 Gerente (Pastas Centro 0201), 408 Compras.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(27);

set local session_replication_role = replica;
delete from menu.menu_engineering_results;
delete from menu.menu_engineering_runs;
delete from menu.alerts;
delete from sales.pos_mappings m using sales.pos_products p, sales.pos_stores s
 where p.id = m.pos_product_id and s.id = p.store_id and s.store_code = 'demo-pce';
delete from sales.pos_ticket_lines l using sales.pos_stores s where s.id = l.store_id and s.store_code = 'demo-pce';
delete from sales.pos_tickets t using sales.pos_stores s where s.id = t.store_id and s.store_code = 'demo-pce';
delete from sales.pos_fiscal_docs f using sales.pos_stores s where s.id = f.store_id and s.store_code = 'demo-pce';
delete from sales.pos_products p using sales.pos_stores s where s.id = p.store_id and s.store_code = 'demo-pce';
-- Los precios del seed rigen desde hace 20 días: se corren 5 meses. Los platos, en carta un mes antes de los 3 meses:
-- así ya pasaron los 35 días de gracia cuando cierra el más viejo, cualquiera sea el día en que corra la prueba.
update menu.sale_prices set valid_from = valid_from - 150;
update menu.menu_items set listed_on = least(listed_on, (date_trunc('month', recipes.today()) - interval '4 months')::date)
 where brand_id = '00000000-0000-4000-8000-000000000101' and status <> 'trial';
set local session_replication_role = origin;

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
create temporary table ids (k text primary key, id uuid);
grant all on ids to authenticated;
create function pg_temp.k(p_k text) returns uuid language sql as $$ select id from ids where k = p_k $$;
grant execute on function pg_temp.k(text) to authenticated;
-- Los meses cerrados: m1 (el último), m2 y m3.
create function pg_temp.m(p_n int) returns date language sql as $$
  select (date_trunc('month', recipes.today()) - make_interval(months => p_n))::date
$$;
grant execute on function pg_temp.m(int) to authenticated;
insert into ids values ('centro', pg_temp.u(201)), ('salon', menu.base_channel(pg_temp.u(1))),
                       ('store', (select id from sales.pos_stores where store_code = 'demo-pce'));
with q as (
  insert into sales.pos_sync_requests (group_id, restaurant_id, store_id, table_name, requested_date, status)
  values (pg_temp.u(1), pg_temp.k('centro'), pg_temp.k('store'), 'ventas', pg_temp.m(1), 'done')
  returning id),
x as (
  insert into sales.pos_raw_payloads (group_id, sync_request_id, store_id, table_name, requested_date, payload, row_count)
  select pg_temp.u(1), q.id, pg_temp.k('store'), 'ventas', pg_temp.m(1), '{}'::jsonb, 0 from q
  returning id)
insert into ids select 'raw', id from x;

create function pg_temp.product(p_code text, p_item int) returns uuid
language plpgsql as $$
declare
  v uuid;
begin
  insert into sales.pos_products (group_id, restaurant_id, store_id, external_id, pos_name, pos_category, raw_payload_id)
  values (pg_temp.u(1), pg_temp.k('centro'), pg_temp.k('store'), p_code, 'Producto ' || p_code, 'Pastas',
          pg_temp.k('raw'))
  returning id into v;
  insert into sales.pos_mappings (group_id, restaurant_id, pos_product_id, menu_item_id, confirmed_pos_name)
  values (pg_temp.u(1), pg_temp.k('centro'), v, pg_temp.u(p_item), 'Producto ' || p_code);
  insert into ids values ('p' || p_code, v);
  return v;
end
$$;
select pg_temp.product(x::text, x)
  from unnest(array[2001, 2002, 2003, 2011, 2013, 2014, 2016, 2017, 2019, 2020]) x;

create function pg_temp.list(p_item int, p_day date) returns numeric language sql as $$
  select list_value from menu.resolve_sale_price(pg_temp.u(p_item), pg_temp.k('centro'), pg_temp.k('salon'), p_day)
$$;
-- Una venta de salón en su propio ticket, a una parte del precio de carta.
create function pg_temp.sell(p_ticket text, p_day date, p_item int, p_qty numeric, p_rate numeric default 1)
returns void language plpgsql as $$
begin
  insert into sales.pos_ticket_lines (group_id, restaurant_id, store_id, external_id, ticket_ref, ordered_at,
                                      pos_product_id, product_name, type_name, quantity, unit_amount, charged_amount,
                                      raw_payload_id)
  values (pg_temp.u(1), pg_temp.k('centro'), pg_temp.k('store'), p_ticket || '-1', p_ticket,
          (p_day + time '21:00') at time zone 'America/Argentina/Buenos_Aires', pg_temp.k('p' || p_item), p_item::text,
          'Salon', p_qty, round(pg_temp.list(p_item, p_day) * p_rate, 2),
          p_qty * round(pg_temp.list(p_item, p_day) * p_rate, 2), pg_temp.k('raw'));
  insert into sales.pos_tickets (group_id, restaurant_id, store_id, external_id, ticket_at, channel_id, covers,
                                 total_amount, raw_payload_id)
  values (pg_temp.u(1), pg_temp.k('centro'), pg_temp.k('store'), p_ticket,
          (p_day + time '21:00') at time zone 'America/Argentina/Buenos_Aires', pg_temp.k('salon'), p_qty,
          p_qty * round(pg_temp.list(p_item, p_day) * p_rate, 2), pg_temp.k('raw'));
end
$$;
-- Tres meses: los Ravioles (2002) caen 2 meses seguidos; la Puttanesca (2017) pasa de vender mucho a poco (rinde y se
-- vende poco: Enigma) y cambia de cuadrante.
select pg_temp.sell(format('M%s-%s', x.n, x.item), pg_temp.m(x.n) + 9, x.item, x.qty)
  from (values (3, 2001, 100), (3, 2003, 80), (3, 2002, 90), (3, 2020, 50), (3, 2011, 40), (3, 2013, 10),
               (3, 2014, 8), (3, 2016, 5), (3, 2017, 60), (3, 2019, 2),
               (2, 2001, 100), (2, 2003, 80), (2, 2002, 60), (2, 2020, 50), (2, 2011, 40), (2, 2013, 10),
               (2, 2014, 8), (2, 2016, 5), (2, 2017, 60), (2, 2019, 2),
               (1, 2001, 100), (1, 2003, 80), (1, 2002, 30), (1, 2020, 50), (1, 2011, 40), (1, 2013, 10),
               (1, 2014, 8), (1, 2016, 5), (1, 2017, 5), (1, 2019, 2)) x(n, item, qty);
-- La última semana: 12 Spaghetti al fileto al 85 % de la carta (fuga por descuentos).
select pg_temp.sell('SEMANA-' || d, recipes.today() - d, 2001, 2, 0.85) from generate_series(1, 6) d;
select menu.compute_matrix(pg_temp.k('centro'), pg_temp.m(3));
select menu.compute_matrix(pg_temp.k('centro'), pg_temp.m(2));
select menu.compute_matrix(pg_temp.k('centro'), pg_temp.m(1));
select menu.compute_matrix(pg_temp.k('centro'), date_trunc('month', recipes.today() - 1)::date);

create function pg_temp.alert(p_item int, p_kind text) returns menu.alerts language sql as $$
  select * from menu.alerts where restaurant_id = pg_temp.k('centro') and menu_item_id = pg_temp.u(p_item)
     and kind::text = p_kind and status <> 'resolved' and deleted_at is null
$$;

-- ---------------------------------------------------------------------------
-- 1. Las alarmas con ventas
-- ---------------------------------------------------------------------------
select ok(menu.evaluate_alerts(pg_temp.u(1), array[pg_temp.k('centro')]) > 0, 'corre el control de Pastas Centro');
select is((pg_temp.alert(2001, 'discount_leak')).severity::text || ':'
          || (pg_temp.alert(2001, 'discount_leak')).observed_margin_value,
          'red:0.850000', 'FUGA_DESCUENTO: el Spaghetti se cobró al 85 % de la carta la última semana (roja, ADR-0082)');
select ok((pg_temp.alert(2001, 'discount_leak')).summary like '%12 unidades%por mes%',
          'dice cuántas unidades y cuánto se pierde por mes');
select is(pg_temp.q(pg_temp.u(402), format($s$select audience from menu.alerts_list(%L) a
            where a.menu_item_id = %L and a.kind = 'discount_leak'$s$, pg_temp.k('centro'), pg_temp.u(2001))),
          'Gerente', 'la fuga por descuentos le toca al Gerente');

-- La fuga ahora es roja (ADR-0082): al pasar de amarilla a roja avisa en la campana, y solo a quien ve ventas.
create temp table cnt as
select pg_temp.q(pg_temp.u(404), format('select menu.critical_alert_count(%L)', pg_temp.k('centro')))::int as n;
set local session_replication_role = replica;
delete from core.role_permissions rp using core.roles r, core.permissions p
 where rp.role_id = r.id and rp.permission_id = p.id and r.code = 'restaurant_manager' and p.code = 'sales.view';
update menu.alerts set severity = 'yellow' where id = (pg_temp.alert(2001, 'discount_leak')).id;
delete from core.notifications where recipient_user_id = pg_temp.u(404);
set local session_replication_role = origin;
select menu.evaluate_alerts(pg_temp.u(1), array[pg_temp.k('centro')]);
select ok((pg_temp.alert(2001, 'discount_leak')).severity = 'red'
          and not exists (select 1 from core.notifications n where n.recipient_user_id = pg_temp.u(404)
                           and n.kind = 'menu_alert' and n.body like '%unidades%'),
          'pasa a roja, pero el Gerente sin ventas no recibe en la campana los precios cobrados ni las unidades');
select is(pg_temp.q(pg_temp.u(404), format('select menu.critical_alert_count(%L)', pg_temp.k('centro')))::int,
          (select n - 1 from cnt), 'y el Inicio no se la cuenta: el conteo sigue la RLS de las alarmas');
set local session_replication_role = replica;
insert into core.role_permissions (role_id, permission_id)
select r.id, p.id from core.roles r, core.permissions p where r.code = 'restaurant_manager' and p.code = 'sales.view';
update menu.alerts set severity = 'yellow' where id = (pg_temp.alert(2001, 'discount_leak')).id;
set local session_replication_role = origin;
select menu.evaluate_alerts(pg_temp.u(1), array[pg_temp.k('centro')]);
select ok(exists (select 1 from core.notifications n where n.recipient_user_id = pg_temp.u(404)
                   and n.kind = 'menu_alert' and n.body like '%unidades%'),
          'con ventas, el Gerente sí recibe el aviso cuando pasa de amarilla a roja');
select is((pg_temp.alert(2002, 'popularity_drop')).severity::text, 'yellow',
          'CAIDA_POPULARIDAD: los Ravioles cayeron 2 meses cerrados seguidos (amarilla)');
select is((pg_temp.alert(2017, 'puzzle_low_exposure')).severity::text, 'info',
          'ENIGMA_BAJA_EXPOSICION: la Puttanesca rinde y se vende poco (información)');
select ok((pg_temp.alert(2017, 'quadrant_change')).summary like '%a Enigma%',
          'CAMBIO_CUADRANTE: la Puttanesca cambió de cuadrante contra el mes anterior');
select is(pg_temp.q(pg_temp.u(402), format($s$select audience from menu.alerts_list(%L) a
            where a.menu_item_id = %L and a.kind = 'quadrant_change'$s$, pg_temp.k('centro'), pg_temp.u(2017))),
          'Dirección', 'el cambio de cuadrante le toca a Dirección');
select ok(pg_temp.alert(2003, 'popularity_drop') is null and pg_temp.alert(2003, 'quadrant_change') is null,
          'los Ñoquis, que venden igual, no tienen alarmas con ventas');

-- Se resuelven solas: la fuga, si la metodología la tolera; las de la matriz, con las ventas que llegan tarde.
update menu.engineering_settings set discount_leak_rate = 0.80 where group_id = pg_temp.u(1);
select pg_temp.sell('TARDE-2017', pg_temp.m(1) + 20, 2017, 60);
select pg_temp.sell('TARDE-2002', pg_temp.m(1) + 20, 2002, 60);
select menu.compute_matrix(pg_temp.k('centro'), pg_temp.m(1));
select menu.evaluate_alerts(pg_temp.u(1), array[pg_temp.k('centro')]);
select ok(pg_temp.alert(2001, 'discount_leak') is null, 'con la tolerancia en 80 %, la fuga se resuelve sola');
select ok(pg_temp.alert(2002, 'popularity_drop') is null, 'con las ventas que llegaron tarde, la caída también');
select ok(pg_temp.alert(2017, 'puzzle_low_exposure') is null and pg_temp.alert(2017, 'quadrant_change') is null,
          'y la Puttanesca vuelve a su cuadrante: se resuelven las dos');
select is((select count(*)::int from menu.alerts where restaurant_id = pg_temp.k('centro')
              and kind in ('discount_leak', 'popularity_drop', 'puzzle_low_exposure', 'quadrant_change')
              and status = 'resolved' and resolution = 'auto'), 4, 'las 4 quedan resueltas, con su historia');

-- ---------------------------------------------------------------------------
-- 2. CM_CUBIERTO_BAJO: aviso aparte, una vez por semana, solo con los datos del mes
-- ---------------------------------------------------------------------------
delete from org.restaurant_month_targets where restaurant_id = pg_temp.k('centro');
select is(menu.check_cover_margin(), 0, 'sin los datos del mes, no hay aviso');
-- Un objetivo imposible: 100 millones de costos fijos para 1.000 cubiertos.
insert into org.restaurant_month_targets (group_id, restaurant_id, month, fixed_costs_amount, expected_covers,
                                          target_profit_amount)
values (pg_temp.u(1), pg_temp.k('centro'), date_trunc('month', recipes.today() - 1)::date, 100000000, 1000, 0);
select ok(menu.check_cover_margin() > 0, 'con la contribución por cubierto debajo del objetivo, avisa');
select ok(exists (select 1 from core.notifications n where n.kind = 'menu_cover_margin_low'
                     and n.recipient_user_id = pg_temp.u(402))
          and exists (select 1 from purchasing.outbound_messages m where m.source_table = 'menu_cover_notices'
                         and m.source_id = pg_temp.k('centro')),
          'a Dirección, por la campana y por mail');
select ok(not exists (select 1 from core.notifications n where n.kind = 'menu_cover_margin_low'
                         and n.recipient_user_id in (pg_temp.u(404), pg_temp.u(408))),
          'ni al Gerente ni a Compras');
select is(menu.check_cover_margin(), 0, 'una vez por semana y por local');
select is(pg_temp.q(pg_temp.u(404), format($s$select (menu.sales_kpis(%L, null) -> 'current' ->> 'cm_per_cover')::numeric
                                                   < (menu.sales_kpis(%L, null) -> 'current' ->> 'target_per_cover')::numeric$s$,
                                           pg_temp.k('centro'), pg_temp.k('centro'))),
          'true', 'el Inicio tiene con qué marcarlo en Crítico: la contribución por cubierto y el objetivo');

-- ---------------------------------------------------------------------------
-- 3. El informe mensual (C2)
-- ---------------------------------------------------------------------------
select ok(menu.send_monthly_reports(pg_temp.m(1)) > 0, 'sale el informe del mes cerrado');
select ok((select body from purchasing.outbound_messages m
            join menu.monthly_report_deliveries d on d.id = m.source_id
           where m.source_table = 'menu_monthly_reports' and d.user_id = pg_temp.u(402))
          ~ 'Estrellas.*Cambios contra el mes anterior.*Qué hacer con cada plato.*Las 5 decisiones del mes',
          'trae los cuadrantes por rubro, lo que cambió, la acción por plato y las 5 decisiones con más impacto');
select ok(not exists (select 1 from menu.monthly_report_deliveries where user_id = pg_temp.u(408)),
          'Compras no lo recibe');
select ok(menu.monthly_report_text(pg_temp.u(404), pg_temp.m(1)) like '%Demo Pastas Centro%'
          and menu.monthly_report_text(pg_temp.u(404), pg_temp.m(1)) not like '%Demo Parrilla%',
          'el del Gerente habla solo de su local');
select is(menu.send_monthly_reports(pg_temp.m(1)), 0, 'una sola vez por persona y mes');

select * from finish();
rollback;
