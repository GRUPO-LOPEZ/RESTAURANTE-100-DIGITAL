-- Fase 4, Prompt 1 (ADR-0074): la lectura de márgenes de un local con 80 platos, con precio y condiciones, por
-- debajo de 300 ms (regla del proyecto para lo que leen las pantallas). Datos generados en la transacción.
-- Prompt 3 (ADR-0076): el control de alarmas de ese local y la bandeja de Alarmas, con los mismos 80 platos.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(4);

create function pg_temp.u(p_n int) returns uuid language sql as $$
  select format('00000000-0000-4000-8000-%s', lpad(p_n::text, 12, '0'))::uuid
$$;
-- Cuánto tarda una lectura, en milisegundos, con la sesión de una persona: la mediana de 3 corridas (una sola puede
-- salir alta por la máquina, no por la consulta).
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

-- 65 platos más de Pastas (con los 15 del seed, 80) (sobre las recetas del seed, P11), cada uno con su precio de salón y su costo al fijarlo.
select core.set_change_context('Prueba de rendimiento', 'maintenance');
insert into menu.menu_items (group_id, brand_id, recipe_id, code, display_name, status, listed_on)
select pg_temp.u(1), pg_temp.u(101), (array[pg_temp.u(1107), pg_temp.u(1108), pg_temp.u(1110)])[1 + g % 3],
       'CAR-PRU-' || lpad(g::text, 3, '0'), 'Plato de prueba ' || g, 'active', recipes.today() - 100
  from generate_series(1, 65) g;
insert into menu.sale_prices (group_id, menu_item_id, brand_id, channel_id, list_value, vat_rate, valid_from)
select pg_temp.u(1), i.id, i.brand_id, menu.base_channel(pg_temp.u(1)), 10000 + (row_number() over ()) * 100, 0.21,
       recipes.today() - 30
  from menu.menu_items i where i.code like 'CAR-PRU-%';
insert into menu.sale_price_costs (group_id, sale_price_id, restaurant_id, cost_at_set_amount)
select pg_temp.u(1), p.id, pg_temp.u(201), 3000 from menu.sale_prices p join menu.menu_items i on i.id = p.menu_item_id
 where i.code like 'CAR-PRU-%';

select is((select count(*)::int from menu.item_margins(pg_temp.u(201))), 0,
          'sin sesión, nada (la lectura pide permiso)');
select ok(pg_temp.ms(402, format('select count(*) from menu.item_margins(%L)', pg_temp.u(201))) < 300,
          'los márgenes de un local con 80 platos, en menos de 300 ms');

-- El primer control abre todas las alarmas (con su historia, su auditoría y la campana): es un trabajo de fondo y se
-- informa. El de todas las noches y el de cada minuto, sin cambios, tiene que entrar en 300 ms.
create temporary table started as select clock_timestamp() as at;
select menu.evaluate_alerts(pg_temp.u(1), array[pg_temp.u(201)]);
create temporary table first_ms as
  select (extract(epoch from clock_timestamp() - (select at from started)) * 1000)::numeric(10,0) as ms;
-- Sin cambios: la mediana de 3 controles (uno solo puede salir alto por la máquina, no por la función).
create function pg_temp.control_ms() returns numeric language plpgsql as $$
declare
  v_start timestamptz;
  v_times numeric[] := '{}';
begin
  for i in 1..3 loop
    v_start := clock_timestamp();
    perform menu.evaluate_alerts(pg_temp.u(1), array[pg_temp.u(201)]);
    v_times := v_times || (extract(epoch from clock_timestamp() - v_start) * 1000)::numeric;
  end loop;
  return (select x from unnest(v_times) x order by x offset 1 limit 1);
end
$$;
create temporary table control_ms as select pg_temp.control_ms()::numeric(10,0) as ms;
select diag('Control de alarmas de un local con 80 platos: el primero (abre ' ||
            (select count(*) from menu.alerts where restaurant_id = pg_temp.u(201)) || ' alarmas) ' ||
            (select ms from first_ms) || ' ms; sin cambios ' || (select ms from control_ms) || ' ms');
select ok((select ms from control_ms) < 300,
          'el control de alarmas de un local con 80 platos, sin cambios, en menos de 300 ms');
select ok(pg_temp.ms(402, format('select count(*) from menu.alerts_list(%L)', pg_temp.u(201))) < 300,
          'la bandeja de Alarmas del local, en menos de 300 ms');

select * from finish();
rollback;
