-- M2 de la revisión de Soy: el impacto de un precio antes de aprobarlo (costing.approval_price_impact y
-- costing.preview_price_impact). La proyección tiene que dar lo mismo que el costo que queda después de aprobar y
-- recalcular; solo lee; cuenta solo los locales donde el precio mandaría; y cada uno ve lo que le corresponde.
-- Personas del seed: ...0404 gerente de Demo Pastas Centro (...201), ...0407 controller, ...0408 compras, ...0409 cocinera.
-- Aceite de oliva (...0833) tiene solo precio de grupo y lo usan, entre otras, la Salsa fileto y, por ella, el Spaghetti
-- al fileto (plato que usa la preparación).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(16);

create function pg_temp.u(n integer) returns uuid language sql as $$
  select ('00000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid
$$;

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

create function pg_temp.product(p_code text) returns uuid language sql as $$
  select id from catalog.purchase_products where code = p_code and deleted_at is null
$$;

create function pg_temp.recipe(p_name text) returns uuid language sql as $$
  select id from recipes.recipes where name = p_name and deleted_at is null and variant_of_recipe_id is null
$$;

create function pg_temp.place(p_name text) returns uuid language sql as $$
  select id from org.restaurants where name = p_name
$$;

-- Compras propone un precio de grupo para el aceite: 14.520 la caja de 12 × 500 ml, con factura y 21 % incluido.
create temp table req as
select pg_temp.q(pg_temp.u(408),
  format($f$select costing.propose_price(%L, 'group', null, null, %L, 14520, 'invoice', 21, true, 0, null, 'manual', null,
                                         'Prueba del impacto antes de aprobar')::text$f$,
         pg_temp.product('DEMO-PROD-033'), recipes.today()))::uuid as id;
grant select on req to authenticated;

-- Lo oficial antes de mirar el impacto (tiene que quedar igual).
create temp table before as
select (select count(*) from costing.recipe_cost_snapshots) as snapshots,
       (select count(*) from costing.cost_recalc_queue) as queue,
       (select coalesce(sum(total_cost), 0) from costing.recipe_cost_current) as current;

create temp table seen as
select * from costing.approval_price_impact((select id from req)) where false;

-- 1 a 4. El Controller ve el impacto en Aprobaciones, con la preparación y el plato que la usa.
select is(pg_temp.q(pg_temp.u(407),
  format('select count(*)::text from costing.approval_price_impact(%L) where recipe = %L', (select id from req), 'Salsa fileto')),
  '3', 'el Controller ve la Salsa fileto en los tres locales que la usan');
select is(pg_temp.q(pg_temp.u(407),
  format('select count(*)::text from costing.approval_price_impact(%L) where recipe = %L', (select id from req), 'Spaghetti al fileto')),
  '2', 'y el Spaghetti al fileto, que la usa como preparación, en los dos locales de Pastas');
select ok(pg_temp.q(pg_temp.u(407),
  format('select bool_and(cost_after is not null and cost_before is not null and difference = cost_after - cost_before)::text
            from costing.approval_price_impact(%L) where recipe = %L', (select id from req), 'Salsa fileto'))::boolean,
  'cada fila trae el costo de hoy, el simulado y su diferencia');
select is((select count(*)::text from costing.recipe_cost_snapshots) || '/' || (select count(*)::text from costing.cost_recalc_queue)
          || '/' || (select coalesce(sum(total_cost), 0)::text from costing.recipe_cost_current),
          (select snapshots::text || '/' || queue::text || '/' || current::text from before),
          'mirar el impacto no toca las fotos, la cola ni el costo vigente');

-- 5 a 7. Cada uno ve lo suyo.
select is(pg_temp.q(pg_temp.u(409), format('select count(*)::text from costing.approval_price_impact(%L)', (select id from req))),
  '0', 'la Cocinera (no ve la solicitud ni costos) no ve nada');
select is(pg_temp.q(pg_temp.u(404),
  format('select string_agg(distinct restaurant, %L) from costing.approval_price_impact(%L)', ', ', (select id from req))),
  'Demo Pastas Centro', 'el Gerente de Pastas Centro ve solo su local');
select is(pg_temp.q(pg_temp.u(407), format('select count(*)::text from costing.approval_price_impact(%L)', pg_temp.u(999999))),
  '0', 'una solicitud que no existe no devuelve nada');

-- 8 a 10. Al proponer: Compras ve cuántas recetas cambian, pero no los montos (no ve costos).
select is(pg_temp.q(pg_temp.u(408),
  format($f$select (costing.preview_price_impact(%L, 'group', null, null, 'invoice', 2.0, 2.42, null) ->> 'recipes')$f$,
         pg_temp.product('DEMO-PROD-033'))),
  (select count(distinct recipe_id)::text from costing.price_impact_preview_internal(
     '00000000-0000-4000-8000-000000000833', 'group', null, null, 'invoice', 2.0, 2.42, null, false) where difference <> 0),
  'Compras ve cuántas recetas cambian de costo');
select is(pg_temp.q(pg_temp.u(408),
  format($f$select coalesce(costing.preview_price_impact(%L, 'group', null, null, 'invoice', 2.0, 2.42, null) ->> 'top_difference', 'sin montos')$f$,
         pg_temp.product('DEMO-PROD-033'))),
  'sin montos', 'pero no la mayor suba: no ve costos');
select is(pg_temp.q(pg_temp.u(409),
  format($f$select costing.preview_price_impact(%L, 'group', null, null, 'invoice', 2.0, 2.42, null)::text$f$,
         pg_temp.product('DEMO-PROD-033'))),
  'ERROR 42501', 'la Cocinera no puede pedir la vista previa');

-- 11. Un local con un precio más cercano no se cuenta: con un precio de local en Parrilla, un precio de grupo no le cambia.
insert into costing.price_records (group_id, purchase_product_id, scope_type, restaurant_id, valid_from, package_price,
                                   document_type, vat_rate, price_includes_vat, source)
values (pg_temp.u(1), pg_temp.product('DEMO-PROD-033'), 'restaurant', pg_temp.place('Demo Parrilla Centro'), recipes.today(),
        15000, 'invoice', 21, true, 'test_value');
select is(pg_temp.q(pg_temp.u(407),
  format('select count(*)::text from costing.approval_price_impact(%L) where restaurant = %L', (select id from req),
         'Demo Parrilla Centro')),
  '0', 'Parrilla, con su propio precio, no se cuenta en un precio de grupo');

-- 12 a 14. Exactitud: lo proyectado es lo que queda después de aprobar y recalcular.
insert into seen
select restaurant_id, restaurant, recipe_id, recipe, cost_before, cost_after, difference, difference_pct
  from costing.price_impact_preview_internal(
  '00000000-0000-4000-8000-000000000833', 'group', null, null, 'invoice',
  ((select proposed_changes ->> 'net_unit_cost' from workflow.approval_requests where id = (select id from req)))::numeric,
  ((select proposed_changes ->> 'gross_unit_cost' from workflow.approval_requests where id = (select id from req)))::numeric,
  null, false);
insert into costing.price_records (group_id, purchase_product_id, scope_type, valid_from, package_price, document_type, vat_rate,
                                   price_includes_vat, source)
values (pg_temp.u(1), pg_temp.product('DEMO-PROD-033'), 'group', recipes.today(), 14520, 'invoice', 21, true, 'test_value');
select costing.process_recalc_queue(1000);
select is((select cost_after from seen where recipe = 'Salsa fileto' and restaurant = 'Demo Pastas Centro'),
          (select total_cost from costing.recipe_cost_current
            where recipe_id = pg_temp.recipe('Salsa fileto') and restaurant_id = pg_temp.place('Demo Pastas Centro')
              and deleted_at is null),
          'la Salsa fileto en Pastas Centro queda en lo que se proyectó');
select is((select cost_after from seen where recipe = 'Spaghetti al fileto' and restaurant = 'Demo Pastas Norte'),
          (select total_cost from costing.recipe_cost_current
            where recipe_id = pg_temp.recipe('Spaghetti al fileto') and restaurant_id = pg_temp.place('Demo Pastas Norte')
              and deleted_at is null),
          'y el Spaghetti al fileto en Pastas Norte, que la usa como preparación, también');
select is((select count(*)::integer from seen where cost_after is distinct from (
             select c.total_cost from costing.recipe_cost_current c
              where c.recipe_id = seen.recipe_id and c.restaurant_id = seen.restaurant_id and c.deleted_at is null)
           and restaurant <> 'Demo Parrilla Centro'),
          0, 'ninguna receta de los locales donde manda el precio queda distinta de lo proyectado');

-- 15. Un precio de grupo con fecha anterior al de grupo que ya rige (aprobado arriba, desde hoy) no manda en ningún local.
select is((select count(*)::integer from costing.price_impact_preview_internal(
             '00000000-0000-4000-8000-000000000833', 'group', null, null, 'invoice', 2.0, 2.42, recipes.today() - 1, false)),
          0, 'un precio con fecha anterior al vigente del mismo nivel no cambia ninguna receta');

-- 16. La interna no se puede llamar desde la sesión.
select is(pg_temp.q(pg_temp.u(407),
  $$select count(*)::text from costing.price_impact_preview_internal('00000000-0000-4000-8000-000000000833', 'group', null, null,
                                                                       'invoice', 2.0, 2.42, null, false)$$),
  'ERROR 42501', 'la cuenta interna no está abierta a la sesión');

select * from finish();
rollback;
