-- C3: aumento mensual e interanual de cada artículo de una lista (purchasing.price_list_trends).
-- Proveedor Lácteos 903 del seed. Las listas de la prueba van con fechas futuras para no cruzarse con las del seed:
-- A (+30, reemplazada), B (+360, reemplazada), R (+370, recibida: no cuenta) y la lista T (+400) que se mira.
-- Controller 407 ve las listas; Cocinera 409 no.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(7);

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

create temp table prods as
select purchase_product_id as id, row_number() over (order by line_order) as n
  from purchasing.price_list_items
 where price_list_id = pg_temp.u(1303) and purchase_product_id is not null and deleted_at is null
 order by line_order limit 2;
grant select on prods to authenticated;

insert into purchasing.price_lists (id, group_id, supplier_id, received_on, valid_from, status, accepted_at, accepted_by)
values (pg_temp.u(4951), pg_temp.u(1), pg_temp.u(903), recipes.today() + 30, recipes.today() + 30, 'replaced', now(), pg_temp.u(408)),
       (pg_temp.u(4952), pg_temp.u(1), pg_temp.u(903), recipes.today() + 360, recipes.today() + 360, 'replaced', now(), pg_temp.u(408)),
       (pg_temp.u(4953), pg_temp.u(1), pg_temp.u(903), recipes.today() + 370, recipes.today() + 370, 'received', null, null),
       (pg_temp.u(4954), pg_temp.u(1), pg_temp.u(903), recipes.today() + 400, recipes.today() + 400, 'received', null, null);

insert into purchasing.price_list_items (group_id, price_list_id, line_order, purchase_product_id, raw_name,
                                         list_price, bonus1_pct, bonus2_pct, bonus_per_unit_amount, vat_rate)
select pg_temp.u(1), v.list, v.ord, p.id, 'Artículo ' || p.n, v.price, v.b1, 0, 0, 21
  from (values (pg_temp.u(4951), 1, 1, 100::numeric, 0::numeric),
               (pg_temp.u(4952), 1, 1, 200, 10),
               (pg_temp.u(4953), 1, 1, 1, 0),
               (pg_temp.u(4954), 1, 1, 198, 0),
               (pg_temp.u(4954), 2, 2, 50, 0)) v(list, n, ord, price, b1)
  join prods p on p.n = v.n;

select is(pg_temp.q(pg_temp.u(407), $$ select monthly_pct::text from purchasing.price_list_trends(pg_temp.u(4954)) t
   join prods p on p.id = t.purchase_product_id and p.n = 1 $$), '10.00',
   'mensual: 198 contra el neto de la lista vigente un mes antes (200 con 10 % = 180) da 10 %');
select is(pg_temp.q(pg_temp.u(407), $$ select yearly_pct::text from purchasing.price_list_trends(pg_temp.u(4954)) t
   join prods p on p.id = t.purchase_product_id and p.n = 1 $$), '98.00',
   'interanual: 198 contra 100 de la lista vigente un año antes da 98 %');
select is(pg_temp.q(pg_temp.u(407), $$ select month_ref_price::text from purchasing.price_list_trends(pg_temp.u(4954)) t
   join prods p on p.id = t.purchase_product_id and p.n = 1 $$), '180.0000',
   'una lista recibida (sin aceptar) no cuenta como referencia');
select is(pg_temp.q(pg_temp.u(407), $$ select coalesce(monthly_pct::text, 'vacío') || ' ' || coalesce(yearly_pct::text, 'vacío')
   from purchasing.price_list_trends(pg_temp.u(4954)) t join prods p on p.id = t.purchase_product_id and p.n = 2 $$),
   'vacío vacío', 'un artículo que no estaba en las listas de referencia queda sin datos, no en 0 %');
select is(pg_temp.q(pg_temp.u(407), $$ select coalesce(yearly_pct::text, 'vacío')
   from purchasing.price_list_trends(pg_temp.u(4951)) t join prods p on p.id = t.purchase_product_id and p.n = 1 $$),
   'vacío', 'sin lista vigente un año antes, el interanual queda vacío');
select is(pg_temp.q(pg_temp.u(409), $$ select count(*)::text from purchasing.price_list_trends(pg_temp.u(4954)) $$), '0',
          'la Cocinera no ve los aumentos');
select is(pg_temp.q(pg_temp.u(407), $$ select count(*)::text
   from purchasing.price_list_trends('00000000-0000-4000-8000-0000ffffffff') $$), '0',
   'una lista que no existe no devuelve nada');

select * from finish();
rollback;
