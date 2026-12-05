-- Fase 4, Prompt 6 (ADR-0080): rendimiento de la matriz. Un mes cerrado de Pastas Centro con 80 platos y 20.000
-- renglones de venta (6.000 tickets). Lo que leen las pantallas (la Matriz, los indicadores del Inicio y la ficha del
-- plato) tiene que entrar en 300 ms: leen la matriz guardada. El cálculo (menu.compute_matrix) corre de noche: se
-- informa, con un tope holgado. Datos generados en la transacción, sobre los del seed.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(5);

create function pg_temp.u(p_n int) returns uuid language sql as $$
  select format('00000000-0000-4000-8000-%s', lpad(p_n::text, 12, '0'))::uuid
$$;
-- Cuánto tarda una lectura, en milisegundos, con la sesión de una persona: la mediana de 3 corridas.
create function pg_temp.ms(p_user int, p_sql text) returns numeric language plpgsql as $$
declare
  v_start timestamptz;
  v_times numeric[] := '{}';
begin
  perform set_config('request.jwt.claims', json_build_object('sub', pg_temp.u(p_user), 'role', 'authenticated',
                                                             'aal', 'aal2')::text, true);
  set local role authenticated;
  execute p_sql;  -- La primera, para que los permisos de la sesión queden calculados.
  for i in 1..3 loop
    v_start := clock_timestamp();
    execute p_sql;
    v_times := v_times || (extract(epoch from clock_timestamp() - v_start) * 1000)::numeric;
  end loop;
  reset role;
  perform set_config('request.jwt.claims', '', true);
  return (select x from unnest(v_times) x order by x offset 1 limit 1);
end
$$;

create temporary table ctx as
select (date_trunc('month', recipes.today()) - interval '1 month')::date as m,
       (select id from sales.pos_stores where store_code = 'demo-pce') as store,
       menu.base_channel(pg_temp.u(1)) as salon;

-- 65 platos más de Pastas (con los 15 del seed, 80), con precio de salón desde antes del mes.
select core.set_change_context('Prueba de rendimiento', 'maintenance');
insert into menu.menu_items (group_id, brand_id, recipe_id, code, display_name, status, listed_on)
select pg_temp.u(1), pg_temp.u(101), (array[pg_temp.u(1107), pg_temp.u(1108), pg_temp.u(1110)])[1 + g % 3],
       'MAT-PRU-' || lpad(g::text, 3, '0'), 'Plato de prueba ' || g, 'active', recipes.today() - 200
  from generate_series(1, 65) g;
insert into menu.sale_prices (group_id, menu_item_id, brand_id, channel_id, list_value, vat_rate, valid_from)
select pg_temp.u(1), i.id, i.brand_id, (select salon from ctx), 10000 + (row_number() over ()) * 100, 0.21,
       recipes.today() - 150
  from menu.menu_items i where i.code like 'MAT-PRU-%';

-- Lo crudo de la prueba (los productos, los tickets y los renglones lo piden).
with q as (
  insert into sales.pos_sync_requests (group_id, restaurant_id, store_id, table_name, requested_date, status)
  select pg_temp.u(1), pg_temp.u(201), store, 'ventas', m, 'done' from ctx
  returning id)
insert into sales.pos_raw_payloads (group_id, sync_request_id, store_id, table_name, requested_date, payload, row_count)
select pg_temp.u(1), q.id, (select store from ctx), 'ventas', (select m from ctx), '{}'::jsonb, 0 from q;
create temporary table raw as select id from sales.pos_raw_payloads order by received_at desc limit 1;

-- Un producto mapeado por plato nuevo.
insert into sales.pos_products (group_id, restaurant_id, store_id, external_id, pos_name, pos_category, raw_payload_id)
select pg_temp.u(1), pg_temp.u(201), (select store from ctx), i.code, i.display_name, 'Pastas', (select id from raw)
  from menu.menu_items i where i.code like 'MAT-PRU-%';
insert into sales.pos_mappings (group_id, restaurant_id, pos_product_id, menu_item_id, confirmed_pos_name)
select pg_temp.u(1), pg_temp.u(201), p.id, i.id, p.pos_name
  from sales.pos_products p join menu.menu_items i on i.code = p.external_id
 where p.store_id = (select store from ctx) and i.code like 'MAT-PRU-%';

-- 6.000 tickets de salón en el mes, con 20.000 renglones de los platos nuevos (de 3 a 4 por ticket).
create temporary table plates as
select row_number() over (order by p.external_id) as n, p.id as product, p.external_id as code,
       10000 + row_number() over (order by p.external_id) * 100 as unit
  from sales.pos_products p where p.store_id = (select store from ctx) and p.external_id like 'MAT-PRU-%';
insert into sales.pos_ticket_lines (group_id, restaurant_id, store_id, external_id, ticket_ref, ordered_at,
                                    pos_product_id, product_name, type_name, quantity, unit_amount, charged_amount,
                                    raw_payload_id)
select pg_temp.u(1), pg_temp.u(201), (select store from ctx), 'PERF-' || t || '-' || k, 'PERF-' || t,
       ((select m from ctx) + (t % 28) + time '21:00') at time zone 'America/Argentina/Buenos_Aires', pl.product,
       pl.code, 'Salon', 1, pl.unit, pl.unit, (select id from raw)
  from generate_series(1, 6000) t
  cross join generate_series(1, 4) k
  join plates pl on pl.n = 1 + ((t * 7 + k * 13 + (t % 5) * k) % 65)
 where k <= 3 or t % 3 <> 0;
insert into sales.pos_tickets (group_id, restaurant_id, store_id, external_id, ticket_at, channel_id, covers,
                               total_amount, raw_payload_id)
select pg_temp.u(1), pg_temp.u(201), (select store from ctx), l.ticket_ref, min(l.ordered_at), (select salon from ctx),
       2, sum(l.charged_amount), (select id from raw)
  from sales.pos_ticket_lines l
 where l.ticket_ref like 'PERF-%'
 group by l.ticket_ref;
analyze sales.pos_ticket_lines;
analyze sales.pos_tickets;

select ok((select count(*) from sales.pos_ticket_lines where ticket_ref like 'PERF-%') >= 20000,
          'el mes de la prueba tiene 20.000 renglones o más');

-- El cálculo de la noche: se informa, con un tope holgado (corre de fondo, una vez por día y por local).
create temporary table started as select clock_timestamp() as at;
select menu.compute_matrix(pg_temp.u(201), (select m from ctx));
create temporary table compute_ms as
  select (extract(epoch from clock_timestamp() - (select at from started)) * 1000)::numeric(10,0) as ms;
select diag('Matriz de un mes con 80 platos y ' ||
            (select count(*) from sales.pos_ticket_lines l join sales.pos_stores s on s.id = l.store_id
              where s.store_code = 'demo-pce') || ' renglones: el cálculo ' || (select ms from compute_ms) || ' ms');
select ok((select ms from compute_ms) < 30000, 'el cálculo de la matriz del mes, en menos de 30 s');

-- Lo que leen las pantallas, con la sesión de Dirección General (402).
select ok(pg_temp.ms(402, format('select menu.matrix(%L, %L)', pg_temp.u(201), (select m from ctx))) < 300,
          'la Matriz del local (80 platos), en menos de 300 ms');
select ok(pg_temp.ms(402, format('select menu.sales_kpis(%L, null)', pg_temp.u(201))) < 300,
          'los indicadores con ventas del Inicio, en menos de 300 ms');
select ok(pg_temp.ms(402, format('select menu.item_sales_summary(%L, %L)',
                                 (select id from menu.menu_items where code = 'MAT-PRU-001'), pg_temp.u(201))) < 300,
          'las ventas del plato en la ficha, en menos de 300 ms');

select * from finish();
rollback;
