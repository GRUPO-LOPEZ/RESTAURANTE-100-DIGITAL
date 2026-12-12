-- C4: la orden de compra completa para imprimir (purchasing.order_document) y el precio congelado al enviar.
-- Personas del seed: Compras 408, Cocinera 409 (Pastas Centro). OC del seed: PCE-0001 borrador (Verdulería 901),
-- PCE-0002 pendiente de aprobación (Frigorífico 902, lista aceptada 1302).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(12);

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
create function pg_temp.order_id(p_number text) returns uuid language sql security definer as $$
  select id from purchasing.purchase_orders where number = p_number
$$;
grant execute on function pg_temp.order_id(text) to authenticated;

-- Compras aprueba la del Frigorífico: se envía y congela los precios de la lista 1302.
select is(pg_temp.q(pg_temp.u(408), $$
  select workflow.decide_approval((select approval_request_id from purchasing.purchase_orders where number = 'PCE-0002'),
                                  'approved', 'Está bien') ->> 'result' $$),
  'approved', 'Compras aprueba la OC del Frigorífico');
select ok(not exists (
    select 1 from purchasing.purchase_order_lines ol
      join purchasing.price_list_items i on i.price_list_id = pg_temp.u(1302)
                                        and i.purchase_product_id = ol.purchase_product_id and i.deleted_at is null
     where ol.purchase_order_id = pg_temp.order_id('PCE-0002') and ol.deleted_at is null
       and ol.unit_price is distinct from purchasing.net_list_price(i.list_price, i.bonus1_pct, i.bonus2_pct,
                                                                    i.bonus_per_unit_amount))
  and exists (select 1 from purchasing.purchase_order_lines
               where purchase_order_id = pg_temp.order_id('PCE-0002') and unit_price is not null),
  'al enviarla, cada línea toma el neto de la lista aceptada');

create temp table frozen as
select id, unit_price from purchasing.purchase_order_lines where purchase_order_id = pg_temp.order_id('PCE-0002');
update purchasing.price_list_items set list_price = list_price * 2 where price_list_id = pg_temp.u(1302);
select ok(not exists (select 1 from purchasing.purchase_order_lines ol join frozen f on f.id = ol.id
                       where ol.unit_price is distinct from f.unit_price),
          'si la lista cambia después, la OC conserva su precio');

select is(pg_temp.q(pg_temp.u(408), $$ select (d ->> 'prices') || ' ' || ((d ->> 'total') is not null)::text
   from purchasing.order_document(pg_temp.order_id('PCE-0002')) d $$),
  'true true', 'Compras ve precios y total');
select isnt(pg_temp.q(pg_temp.u(408), $$ select d ->> 'approved_by' from purchasing.order_document(pg_temp.order_id('PCE-0002')) d $$),
  null, 'la hoja dice quién la aprobó');
select isnt(pg_temp.q(pg_temp.u(409), $$ select d ->> 'issued_by' from purchasing.order_document(pg_temp.order_id('PCE-0002')) d $$),
  null, 'y quién la emitió');
select is(pg_temp.q(pg_temp.u(409), $$ select (d ->> 'prices') || ' ' || coalesce(d ->> 'total', 'sin total') || ' '
          || jsonb_path_exists(d, '$.lines[*].unit_price')::text
   from purchasing.order_document(pg_temp.order_id('PCE-0002')) d $$),
  'false sin total false', 'la Cocinera ve la OC sin precios ni total');
select is(pg_temp.q(pg_temp.u(409), $$ select count(unit_price)::text from purchasing.purchase_order_lines $$),
  'ERROR 42501', 'y no puede leer el precio de las líneas directo');
select is(pg_temp.q(pg_temp.u(408), $$ select coalesce(purchasing.order_document(pg_temp.u(999999))::text, 'nada') $$),
  'nada', 'una OC que no existe no devuelve nada');
select is(pg_temp.q('00000000-0000-4000-8000-0000000fffff', $$
   select coalesce(purchasing.order_document(pg_temp.order_id('PCE-0002'))::text, 'nada') $$),
  'nada', 'quien no ve la OC no recibe nada');

-- Sin lista aceptada: se manda igual y las líneas quedan sin precio, contadas en la hoja.
update purchasing.price_lists set deleted_at = now()
 where supplier_id = pg_temp.u(901) and status = 'accepted';
select is(pg_temp.q(pg_temp.u(409), $$ select purchasing.submit_order(pg_temp.order_id('PCE-0001'), 'Mandar') ->> 'result' $$),
  'applied', 'sin lista vigente, la OC se manda igual');
select is(pg_temp.q(pg_temp.u(408), $$ select ((d ->> 'missing_prices')::int = jsonb_array_length(d -> 'lines'))::text
   from purchasing.order_document(pg_temp.order_id('PCE-0001')) d $$),
  'true', 'y la hoja cuenta sus líneas sin precio');

select * from finish();
rollback;
