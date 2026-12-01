-- Fase 4, Prompt 1 (ADR-0074): la lectura de márgenes de un local con 80 platos, con precio y condiciones, por
-- debajo de 300 ms (regla del proyecto para lo que leen las pantallas). Datos generados en la transacción.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(2);

create function pg_temp.u(p_n int) returns uuid language sql as $$
  select format('00000000-0000-4000-8000-%s', lpad(p_n::text, 12, '0'))::uuid
$$;
-- Cuánto tarda una lectura, en milisegundos, con la sesión de una persona (como 391).
create function pg_temp.ms(p_user int, p_sql text) returns numeric language plpgsql as $$
declare
  v_start timestamptz;
  v_end   timestamptz;
begin
  perform set_config('request.jwt.claims', json_build_object('sub', pg_temp.u(p_user), 'role', 'authenticated',
                                                             'aal', 'aal2')::text, true);
  set local role authenticated;
  execute p_sql;  -- La primera, para que los permisos de la sesión queden calculados.
  v_start := clock_timestamp();
  execute p_sql;
  v_end := clock_timestamp();
  reset role;
  perform set_config('request.jwt.claims', '', true);
  return extract(epoch from v_end - v_start) * 1000;
end
$$;

-- 75 platos más de Pastas (sobre las recetas del seed, P11), cada uno con su precio de salón y su costo al fijarlo.
select core.set_change_context('Prueba de rendimiento', 'maintenance');
insert into menu.menu_items (group_id, brand_id, recipe_id, code, display_name, status, listed_on)
select pg_temp.u(1), pg_temp.u(101), (array[pg_temp.u(1107), pg_temp.u(1108), pg_temp.u(1110)])[1 + g % 3],
       'CAR-PRU-' || lpad(g::text, 3, '0'), 'Plato de prueba ' || g, 'active', current_date - 100
  from generate_series(1, 75) g;
insert into menu.sale_prices (group_id, menu_item_id, brand_id, channel_id, list_value, vat_rate, valid_from)
select pg_temp.u(1), i.id, i.brand_id, menu.base_channel(pg_temp.u(1)), 10000 + (row_number() over ()) * 100, 0.21,
       current_date - 30
  from menu.menu_items i where i.code like 'CAR-PRU-%';
insert into menu.sale_price_costs (group_id, sale_price_id, restaurant_id, cost_at_set_amount)
select pg_temp.u(1), p.id, pg_temp.u(201), 3000 from menu.sale_prices p join menu.menu_items i on i.id = p.menu_item_id
 where i.code like 'CAR-PRU-%';

select is((select count(*)::int from menu.item_margins(pg_temp.u(201))), 0,
          'sin sesión, nada (la lectura pide permiso)');
select ok(pg_temp.ms(402, format('select count(*) from menu.item_margins(%L)', pg_temp.u(201))) < 300,
          'los márgenes de un local con 80 platos, en menos de 300 ms');

select * from finish();
rollback;
