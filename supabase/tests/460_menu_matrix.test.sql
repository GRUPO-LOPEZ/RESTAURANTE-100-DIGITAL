-- Precios y Carta, Prompt 6 (ADR-0080): la matriz de ingeniería de menú. Estructura y metodología, las ventas de un
-- plato (descuentos repartidos, anulaciones, canales), Kasavana y Smith con los casos 3, 4, 5 y 6 y las reglas 7.9 y
-- 7.10, Pavesic, el rubro bloqueado (caso 15) y el de pocos datos, las versiones (solo de inserción, caso 13; una venta
-- que llega tarde crea otra) y quién la ve.
-- Arranca sin las ventas del seed de Pastas Centro: arma las suyas en el último mes cerrado, a precio de carta.
-- Personas del seed: 402 Dirección General, 404 Gerente (Pastas Centro 0201), 406 Jefe de cocina, 408 Compras,
-- 410 Auditor. Platos de Pastas con costo: 2001 Spaghetti al fileto, 2002 Ravioles de ricota, 2003 Ñoquis (emblema),
-- 2011 Para compartir, 2013 Lasaña individual, 2014 Pesto, 2016 Lasaña de verduras, 2017 Puttanesca, 2019 Lasaña para
-- dos (emblema desde el Prompt 6) y 2020 Albóndigas. Sin costo confiable: 2004, 2012, 2015 y 2018. En prueba: 2005.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(46);

-- Sin las ventas del seed: ni renglones, ni tickets, ni productos, ni mapeos, ni matrices de Pastas Centro.
set local session_replication_role = replica;
delete from menu.menu_engineering_results;
delete from menu.menu_engineering_runs;
delete from sales.pos_mappings m using sales.pos_products p, sales.pos_stores s
 where p.id = m.pos_product_id and s.id = p.store_id and s.store_code = 'demo-pce';
delete from sales.pos_ticket_lines l using sales.pos_stores s where s.id = l.store_id and s.store_code = 'demo-pce';
delete from sales.pos_tickets t using sales.pos_stores s where s.id = t.store_id and s.store_code = 'demo-pce';
delete from sales.pos_fiscal_docs f using sales.pos_stores s where s.id = f.store_id and s.store_code = 'demo-pce';
delete from sales.pos_products p using sales.pos_stores s where s.id = p.store_id and s.store_code = 'demo-pce';
-- Los precios del seed rigen desde hace 20 días: se corren 4 meses para que valgan en todo el mes de la prueba.
update menu.sale_prices set valid_from = valid_from - 120;
-- Los Sorrentinos (2005) se dan de alta en el seed hace 10 días: del 11 a fin de mes eso cae en el mes en curso y
-- quedan fuera del mes de la prueba. Se fija su alta el día 21 del mes de la prueba: entran, y con 35 días de gracia
-- siguen en ella al cerrarlo.
update menu.menu_items set listed_on = (date_trunc('month', recipes.today()) - interval '1 month')::date + 20
 where id = '00000000-0000-4000-8000-000000002005';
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

-- El mes de la prueba: el último cerrado. Las fechas de venta, dentro de él.
create temporary table dates as
select (date_trunc('month', recipes.today()) - interval '1 month')::date as m,
       (date_trunc('month', recipes.today()) - interval '1 day')::date as m_end;
grant select on dates to authenticated;
create function pg_temp.m() returns date language sql as $$ select m from dates $$;
grant execute on function pg_temp.m() to authenticated;
insert into ids values ('centro', pg_temp.u(201)), ('norte', pg_temp.u(202)),
                       ('salon', menu.base_channel(pg_temp.u(1))),
                       ('pya', (select id from menu.sales_channels where group_id = pg_temp.u(1) and code = 'PEDIDOSYA')),
                       ('store', (select id from sales.pos_stores where store_code = 'demo-pce'));
-- Lo crudo de la prueba (los tickets y los productos lo piden).
with q as (
  insert into sales.pos_sync_requests (group_id, restaurant_id, store_id, table_name, requested_date, status)
  values (pg_temp.u(1), pg_temp.k('centro'), pg_temp.k('store'), 'ventas', pg_temp.m(), 'done')
  returning id),
x as (
  insert into sales.pos_raw_payloads (group_id, sync_request_id, store_id, table_name, requested_date, payload, row_count)
  select pg_temp.u(1), q.id, pg_temp.k('store'), 'ventas', pg_temp.m(), '{}'::jsonb, 0 from q
  returning id)
insert into ids select 'raw', id from x;

-- Un producto de TapTapChef por plato, mapeado (código = el del plato sin el prefijo).
create function pg_temp.product(p_code text, p_item int, p_category text default 'Pastas') returns uuid
language plpgsql as $$
declare
  v uuid;
begin
  insert into sales.pos_products (group_id, restaurant_id, store_id, external_id, pos_name, pos_category, raw_payload_id)
  values (pg_temp.u(1), pg_temp.k('centro'), pg_temp.k('store'), p_code, 'Producto ' || p_code, p_category,
          pg_temp.k('raw'))
  returning id into v;
  if p_item is not null then
    insert into sales.pos_mappings (group_id, restaurant_id, pos_product_id, menu_item_id, confirmed_pos_name)
    values (pg_temp.u(1), pg_temp.k('centro'), v, pg_temp.u(p_item), 'Producto ' || p_code);
  end if;
  insert into ids values ('p' || p_code, v);
  return v;
end
$$;
select pg_temp.product(x.code, x.item)
  from (values ('2001', 2001), ('2002', 2002), ('2003', 2003), ('2011', 2011), ('2013', 2013), ('2014', 2014),
               ('2016', 2016), ('2017', 2017), ('2019', 2019), ('2020', 2020)) x(code, item);
select pg_temp.product('9001', null, 'Descuentos');

-- Precio de carta de un plato en un canal ese día.
create function pg_temp.list(p_item int, p_channel text, p_day date) returns numeric language sql as $$
  select list_value from menu.resolve_sale_price(pg_temp.u(p_item), pg_temp.k('centro'), pg_temp.k(p_channel), p_day)
$$;
-- Un ticket: renglones (código, cantidad, unitario) a una hora del día, en un canal.
create function pg_temp.sell(p_ticket text, p_day date, p_channel text, p_lines jsonb) returns void
language plpgsql as $$
declare
  x     jsonb;
  n     integer := 0;
  v_tot numeric := 0;
begin
  for x in select * from jsonb_array_elements(p_lines) loop
    n := n + 1;
    insert into sales.pos_ticket_lines (group_id, restaurant_id, store_id, external_id, ticket_ref, ordered_at,
                                        pos_product_id, product_name, type_name, quantity, unit_amount, charged_amount,
                                        raw_payload_id)
    values (pg_temp.u(1), pg_temp.k('centro'), pg_temp.k('store'), p_ticket || '-' || n, p_ticket,
            (p_day + time '21:00') at time zone 'America/Argentina/Buenos_Aires', pg_temp.k('p' || (x ->> 'c')),
            x ->> 'c', case p_channel when 'salon' then 'Salon' else 'PedidosYa' end, (x ->> 'q')::numeric,
            (x ->> 'u')::numeric, (x ->> 'q')::numeric * (x ->> 'u')::numeric, pg_temp.k('raw'));
    v_tot := v_tot + (x ->> 'q')::numeric * (x ->> 'u')::numeric;
  end loop;
  insert into sales.pos_tickets (group_id, restaurant_id, store_id, external_id, ticket_at, channel_id, covers,
                                 total_amount, raw_payload_id)
  values (pg_temp.u(1), pg_temp.k('centro'), pg_temp.k('store'), p_ticket,
          (p_day + time '21:00') at time zone 'America/Argentina/Buenos_Aires', pg_temp.k(p_channel), 2, v_tot,
          pg_temp.k('raw'));
end
$$;
-- Una venta a precio de carta: un ticket por plato.
create function pg_temp.sell_at_list(p_ticket text, p_day date, p_channel text, p_item int, p_qty numeric) returns void
language sql as $$
  select pg_temp.sell(p_ticket, p_day, p_channel,
                      jsonb_build_array(jsonb_build_object('c', p_item::text, 'q', p_qty,
                                                           'u', pg_temp.list(p_item, p_channel, p_day))))
$$;

-- El mes: 360 unidades de salón, el día 10.
select pg_temp.sell_at_list('S-' || x.item, pg_temp.m() + 9, 'salon', x.item, x.qty)
  from (values (2001, 100), (2003, 80), (2002, 60), (2020, 50), (2011, 40), (2013, 10), (2014, 8), (2016, 5),
               (2017, 5), (2019, 2)) x(item, qty);
-- Un ticket con descuento del 10 %: Spaghetti y Ñoquis, y el ajuste (decisión 2: se reparte en proporción).
select pg_temp.sell('S-DESC', pg_temp.m() + 11, 'salon', jsonb_build_array(
  jsonb_build_object('c', '2001', 'q', 1, 'u', pg_temp.list(2001, 'salon', pg_temp.m() + 11)),
  jsonb_build_object('c', '2003', 'q', 1, 'u', pg_temp.list(2003, 'salon', pg_temp.m() + 11)),
  jsonb_build_object('c', '9001', 'q', 1,
                     'u', -round(0.10 * (pg_temp.list(2001, 'salon', pg_temp.m() + 11)
                                         + pg_temp.list(2003, 'salon', pg_temp.m() + 11)), 2))));
-- Una anulación (caso 12): el Pesto vendido y anulado el día 13 no suma.
select pg_temp.sell('S-ANUL', pg_temp.m() + 12, 'salon', jsonb_build_array(
  jsonb_build_object('c', '2014', 'q', 1, 'u', pg_temp.list(2014, 'salon', pg_temp.m() + 12)),
  jsonb_build_object('c', '2014', 'q', -1, 'u', pg_temp.list(2014, 'salon', pg_temp.m() + 12))));
-- Delivery: 6 unidades en PedidosYa (pocos datos).
select pg_temp.sell_at_list('P-' || x.item, pg_temp.m() + 9, 'pya', x.item, x.qty)
  from (values (2001, 4), (2020, 2)) x(item, qty);

-- ---------------------------------------------------------------------------
-- 1. Estructura y metodología
-- ---------------------------------------------------------------------------
select is((select popularity_factor::text || ',' || min_availability_rate || ',' || min_category_units || ','
                  || popularity_drop_periods || ',' || discount_leak_rate || ',' || discount_leak_min_units
             from menu.engineering_settings where group_id = pg_temp.u(1) and deleted_at is null),
          '0.70,0.80,30,2,0.95,10', 'la metodología del grupo nace con los valores de Joaco (0,70; 80 %; 30 u.; 2; 0,95; 10)');
select is(pg_temp.q(pg_temp.u(404), format($s$select menu.save_settings(%L, null,
            '{"engineering":{"min_category_units":20}}', 'Pruebo')->>'result'$s$, pg_temp.u(1))),
          'denied', 'el Gerente no cambia la metodología');
select is(pg_temp.q(pg_temp.u(402), format($s$select menu.save_settings(%L, null,
            '{"engineering":{"popularity_factor":0.3}}', 'Pruebo')->>'result'$s$, pg_temp.u(1))),
          'ERROR 22023', 'un factor fuera de rango no se guarda');
select is(pg_temp.q(pg_temp.u(402), format($s$select menu.save_settings(%L, null,
            '{"engineering":{"min_category_units":25}}', 'Lo confirmo')->>'result'$s$, pg_temp.u(1))),
          'applied', 'Dirección cambia la metodología con motivo');
select ok(exists (select 1 from audit.audit_events a where a.table_name = 'engineering_settings'
                     and a.reason = 'Lo confirmo'),
          'el cambio de la metodología queda en la auditoría, con su motivo');
select is(pg_temp.q(pg_temp.u(408), 'select count(*) from menu.engineering_settings'), '0',
          'Compras no ve la metodología');

-- ---------------------------------------------------------------------------
-- 2. Las ventas de un plato
-- ---------------------------------------------------------------------------
select is((select charged_amount from menu.item_sales(pg_temp.k('centro'), pg_temp.m() + 11, pg_temp.m() + 11,
                                                      pg_temp.u(2001))),
          round(0.90 * pg_temp.list(2001, 'salon', pg_temp.m() + 11), 4),
          'el descuento del ticket se reparte en proporción a lo cobrado (decisión 2): el Spaghetti paga el 90 %');
select is((select units from menu.item_sales(pg_temp.k('centro'), pg_temp.m() + 12, pg_temp.m() + 12,
                                             pg_temp.u(2014))),
          0::numeric, 'una venta anulada no suma unidades (caso 12)');
select is((select string_agg(c.code || ':' || s.units::int, ',' order by c.code)
             from menu.item_sales(pg_temp.k('centro'), pg_temp.m(), pg_temp.m() + 27, pg_temp.u(2001)) s
             join menu.sales_channels c on c.id = s.channel_id),
          'PEDIDOSYA:4,SALON:101', 'salón y delivery van por separado, cada uno con su canal');
select is((select net_amount from menu.item_sales(pg_temp.k('centro'), pg_temp.m() + 9, pg_temp.m() + 9,
                                                  pg_temp.u(2020)) where channel_id = pg_temp.k('salon')),
          round(50 * pg_temp.list(2020, 'salon', pg_temp.m() + 9) / 1.21, 4),
          'la venta neta saca el IVA del plato (el local es responsable inscripto)');

-- ---------------------------------------------------------------------------
-- 3. Kasavana y Smith
-- ---------------------------------------------------------------------------
insert into ids values ('run1', menu.compute_matrix(pg_temp.k('centro'), pg_temp.m()));
create function pg_temp.r(p_item int, p_channel text default 'salon') returns menu.menu_engineering_results
language sql as $$
  select * from menu.menu_engineering_results
   where run_id = menu.latest_run(pg_temp.k('centro'), pg_temp.m()) and menu_item_id = pg_temp.u(p_item)
     and channel_id = pg_temp.k(p_channel)
$$;
select is((pg_temp.r(2001)).category_n, 10, 'n cuenta los 10 platos de Pastas con exposición suficiente');
select is((pg_temp.r(2001)).popularity_cut, 0.070000, 'rubro de 10 platos: corte de popularidad del 7 % (caso 3)');
select is((select string_agg(distinct x.status, ',' order by x.status) from menu.menu_engineering_results x
            where x.run_id = pg_temp.k('run1') and x.channel_id = pg_temp.k('salon')
              and x.menu_item_id in (pg_temp.u(2004), pg_temp.u(2012), pg_temp.u(2015), pg_temp.u(2018))),
          'no_cost', 'los platos sin costo confiable quedan afuera, con su motivo');
select is((pg_temp.r(2005)).status, 'grace', 'los Sorrentinos, recién dados de alta, están en su gracia');
select is((pg_temp.r(2001)).margin_cut,
          (select round(sum(x.cm_total) / sum(x.units), 4) from menu.menu_engineering_results x
            where x.run_id = pg_temp.k('run1') and x.channel_id = pg_temp.k('salon') and x.status = 'classified'),
          'corte de contribución: la contribución total sobre las unidades (ponderado, regla 7.9)');
select isnt((pg_temp.r(2001)).margin_cut,
            (select round(avg(x.cm_unit), 4) from menu.menu_engineering_results x
              where x.run_id = pg_temp.k('run1') and x.channel_id = pg_temp.k('salon') and x.status = 'classified'),
            'y no el promedio simple de las contribuciones');
select ok(abs((pg_temp.r(2020)).cm_unit
              - (select m.net_margin
                   from menu.resolve_sale_price(pg_temp.u(2020), pg_temp.k('centro'), pg_temp.k('salon'),
                                                pg_temp.m() + 9) p,
                        menu.item_cost(pg_temp.u(2020), pg_temp.k('centro')) c,
                        menu.resolve_terms(pg_temp.k('centro'), pg_temp.k('salon'), pg_temp.m() + 27) t,
                        menu.margin_math(p.list_value, p.vat_rate, 'registered', c.cost_value, t.iibb_rate,
                                         t.payment_fee_rate, t.channel_fee_rate, t.packaging_amount) m)) < 0.01,
          'vendido a precio de carta, la contribución real por unidad es la MC2 del motor (regla 7.10)');
select is((select string_agg(i.code || ':' || x.quadrant, ',' order by i.code)
             from menu.menu_engineering_results x join menu.menu_items i on i.id = x.menu_item_id
            where x.run_id = pg_temp.k('run1') and x.channel_id = pg_temp.k('salon') and x.quadrant is not null
              and ((x.share >= x.popularity_cut) <> (x.quadrant in ('star', 'plowhorse'))
                   or (x.cm_unit >= x.margin_cut) <> (x.quadrant in ('star', 'puzzle')))),
          null, 'cada plato cae en el cuadrante que dicen sus dos cortes');
select is((select count(distinct x.quadrant)::int from menu.menu_engineering_results x
            where x.run_id = pg_temp.k('run1') and x.channel_id = pg_temp.k('salon')), 4,
          'los 4 cuadrantes aparecen');
select is((pg_temp.r(2019)).quadrant || ':' || (pg_temp.r(2019)).strategic_dog, 'dog:true',
          'la Lasaña para dos, emblema, es Perro estratégico (caso 5)');
select unalike(menu.quadrant_action('dog', true, true), 'Evaluar la baja%',
              'un Perro estratégico no lleva sugerencia de baja, aunque use un insumo exclusivo');
select is((select string_agg(distinct x.status, ',') from menu.menu_engineering_results x
            where x.run_id = pg_temp.k('run1') and x.channel_id = pg_temp.k('pya')
              and x.status not in ('no_cost', 'grace')),
          'insufficient', 'delivery tiene 6 unidades: «Pocos datos», sin cuadrantes (salón y delivery no se mezclan)');
select is((pg_temp.r(2001)).units, 101::numeric, 'el delivery no suma en salón');
select is((select round(sum(x.cost_total) / sum(x.net_sales), 6) from menu.menu_engineering_results x
            where x.run_id = pg_temp.k('run1') and x.cost_total is not null and x.net_sales is not null),
          ((menu.sales_summary(pg_temp.k('centro'), pg_temp.m())) ->> 'food_cost_rate')::numeric,
          'el food cost del mes es el ponderado: costo sobre venta neta (caso 6)');
select isnt(((menu.sales_summary(pg_temp.k('centro'), pg_temp.m())) ->> 'food_cost_rate')::numeric,
            (select round(avg(x.food_cost_rate), 6) from menu.menu_engineering_results x
              where x.run_id = pg_temp.k('run1') and x.food_cost_rate is not null),
            'y no el promedio de los porcentajes');
select is((select count(*)::int from menu.menu_engineering_results x
            where x.run_id = pg_temp.k('run1') and x.quadrant is not null and x.pavesic is null), 0,
          'cada plato clasificado tiene su lectura de Pavesic');

-- ---------------------------------------------------------------------------
-- 4. Versiones: solo de inserción; una venta tarde crea otra
-- ---------------------------------------------------------------------------
select is(menu.compute_matrix(pg_temp.k('centro'), pg_temp.m()), pg_temp.k('run1'),
          'si nada cambió, no se guarda otra versión');
select throws_ok($$update menu.menu_engineering_results set units = 0$$, '42501', null,
                 'la matriz no se cambia (caso 13)');
select throws_ok($$delete from menu.menu_engineering_runs$$, '42501', null, 'ni se borra');
-- Una venta que llega tarde, y la Lasaña individual dada de alta hace 20 días del fin del mes (gracia de 35, caso 4).
select pg_temp.sell_at_list('S-TARDE', pg_temp.m() + 20, 'salon', 2017, 3);
update menu.menu_items set listed_on = (select m_end from dates) - 20 where id = pg_temp.u(2013);
insert into ids values ('run2', menu.compute_matrix(pg_temp.k('centro'), pg_temp.m()));
select is((select version from menu.menu_engineering_runs where id = pg_temp.k('run2')), 2,
          'una venta que llega tarde crea la versión 2 (regla 7.11)');
select is((select units from menu.menu_engineering_results where run_id = pg_temp.k('run1')
              and menu_item_id = pg_temp.u(2017) and channel_id = pg_temp.k('salon')),
          5::numeric, 'la versión 1 queda como estaba');
select is((pg_temp.r(2017)).units, 8::numeric, 'la que vale es la nueva');
select is((pg_temp.r(2013)).status, 'grace', 'un plato con alta hace 20 días y gracia de 35 queda afuera (caso 4)');
select is((pg_temp.r(2001)).category_n || ':' || (pg_temp.r(2001)).popularity_cut, '9:0.077778',
          'y el corte se recalcula con los 9 que quedan');

-- ---------------------------------------------------------------------------
-- 5. Rubro bloqueado (caso 15)
-- ---------------------------------------------------------------------------
select pg_temp.product('7777', null, 'Pastas');
select pg_temp.sell('S-SINPLATO', pg_temp.m() + 21, 'salon',
                    jsonb_build_array(jsonb_build_object('c', '7777', 'q', 1, 'u', 9000)));
select menu.compute_matrix(pg_temp.k('centro'), pg_temp.m());
select is((select string_agg(distinct x.category_status, ',') from menu.menu_engineering_results x
            where x.run_id = menu.latest_run(pg_temp.k('centro'), pg_temp.m()) and x.channel_id = pg_temp.k('salon')),
          'blocked', 'un producto de Pastas sin plato bloquea la matriz del rubro (caso 15)');
select is((select count(*)::int from menu.menu_engineering_results x
            where x.run_id = menu.latest_run(pg_temp.k('centro'), pg_temp.m()) and x.quadrant is not null), 0,
          'y nadie tiene cuadrante');

-- ---------------------------------------------------------------------------
-- 6. Quién la ve
-- ---------------------------------------------------------------------------
select menu.compute_matrix(pg_temp.k('norte'), pg_temp.m());
select is(pg_temp.q(pg_temp.u(408), 'select count(*) from menu.menu_engineering_results'), '0',
          'Compras no ve la matriz');
select is(pg_temp.q(pg_temp.u(406), 'select count(*) from menu.menu_engineering_runs'), '0',
          'el Jefe de cocina tampoco');
select is(pg_temp.q(pg_temp.u(408), format('select menu.matrix(%L) is null', pg_temp.k('centro'))), 'true',
          'ni por la función de la pantalla');
select is(pg_temp.q(pg_temp.u(404), format('select count(*) from menu.menu_engineering_runs where restaurant_id = %L',
                                           pg_temp.k('norte'))), '0',
          'el Gerente de Centro no ve la de Norte');
select is(pg_temp.q(pg_temp.u(404), format($s$select menu.matrix(%L, %L, null, null) -> 'run' ->> 'version'$s$,
                                           pg_temp.k('centro'), pg_temp.m())), '3',
          'el Gerente ve la de su local, la última versión');
select is(pg_temp.q(pg_temp.u(410), format($s$select jsonb_array_length(menu.matrix(%L, %L, %L, null) -> 'items')$s$,
                                           pg_temp.k('centro'), pg_temp.m(), pg_temp.k('salon'))),
          (select count(*)::text from menu.menu_engineering_results x
            where x.run_id = menu.latest_run(pg_temp.k('centro'), pg_temp.m())
              and x.channel_id = pg_temp.k('salon')
              and x.category_id = (select coalesce(c.parent_id, c.id) from recipes.recipes r
                                     join recipes.recipe_categories c on c.id = r.category_id
                                    where r.id = (select recipe_id from menu.menu_items where id = pg_temp.u(2001)))),
          'el Auditor lee la matriz entera del rubro');
select is(pg_temp.q(pg_temp.u(404), format($s$select menu.sales_kpis(%L, %L) -> 'current' ->> 'units'$s$,
                                           pg_temp.k('centro'), pg_temp.m())),
          (select sum(x.units)::text from menu.menu_engineering_results x
            where x.run_id = menu.latest_run(pg_temp.k('centro'), pg_temp.m())),
          'los indicadores con ventas salen de la misma matriz');

-- La comparación entre locales: sin ningún local de la marca a la vista, nada (ni el nombre de la marca).
select is(pg_temp.q(pg_temp.u(408), format('select menu.matrix_compare(%L) is null', pg_temp.u(101))), 'true',
          'Compras no ve la comparación de la marca');

-- 7. Un canal sin condiciones: la contribución no se inventa en cero (queda afuera, «sin contribución calculable»).
-- Las condiciones no se borran: la prueba las saca de su transacción, sin los triggers.
set local session_replication_role = replica;
delete from menu.channel_terms where restaurant_id = pg_temp.k('centro') and channel_id = pg_temp.k('pya');
set local session_replication_role = origin;
select menu.compute_matrix(pg_temp.k('centro'), pg_temp.m());
select is((select x.status from menu.menu_engineering_results x
            where x.run_id = menu.latest_run(pg_temp.k('centro'), pg_temp.m())
              and x.channel_id = pg_temp.k('pya') and x.menu_item_id = pg_temp.u(2001)),
          'no_margin', 'sin condiciones del canal, el plato queda afuera por no tener contribución calculable');
select ok((select bool_and(x.cm_total is null and x.quadrant is null) from menu.menu_engineering_results x
            where x.run_id = menu.latest_run(pg_temp.k('centro'), pg_temp.m()) and x.channel_id = pg_temp.k('pya')),
          'ni contribución ni cuadrante en ese canal');

select * from finish();
rollback;
