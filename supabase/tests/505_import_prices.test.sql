-- M10 (ADR-0098): al confirmar las materias primas de un recetario, cada una con presentación recibe su producto de compra
-- y los precios del Excel viajan en UNA solicitud para el Controller; al aprobarla entran juntos. La validación avisa qué falta.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(18);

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
    v := 'ERROR ' || sqlstate || ' ' || sqlerrm;
  end;
  reset role;
  perform set_config('request.jwt.claims', '', true);
  return v;
end
$$;
create function pg_temp.msg(p_user uuid, p_sql text)
returns text
language plpgsql
as $$
declare
  v text;
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_user, 'role', 'authenticated', 'aal', 'aal2')::text, true);
  set local role authenticated;
  begin
    execute p_sql;
    v := 'sin error';
  exception when others then
    v := sqlerrm;
  end;
  reset role;
  perform set_config('request.jwt.claims', '', true);
  return v;
end
$$;
create function pg_temp.u(p_n int) returns uuid language sql as $$
  select format('00000000-0000-4000-8000-%s', lpad(p_n::text, 12, '0'))::uuid
$$;
create function pg_temp.res(p_user uuid, p_call text) returns text language sql as $$
  select pg_temp.q(p_user, format('select (%s) ->> ''result''', p_call))
$$;
create temporary table ids (k text primary key, id uuid);
grant select on ids to authenticated;
create function pg_temp.id(p_k text) returns uuid language sql as $$ select id from ids where k = p_k $$;
grant execute on function pg_temp.u(int), pg_temp.id(text) to authenticated;
-- Un archivo "subido" al bucket por la Chef 405 (la prueba no pasa por la API de Storage, que pone owner_id).
create function pg_temp.upload(p_n int) returns text language plpgsql as $$
declare
  v_path text := format('%s/%s/%s.xlsx', pg_temp.u(1), pg_temp.u(101), pg_temp.u(9000 + p_n));
begin
  insert into storage.objects (bucket_id, name, owner_id) values ('imports', v_path, pg_temp.u(405)::text);
  return v_path;
end
$$;
create function pg_temp.sha(p_n int) returns text language sql as $$ select repeat(lpad(p_n::text, 2, '0'), 32) $$;

-- Chef 405 (marca 101), Compras 408, Controller 407. Grupo ...001.
insert into storage.objects (bucket_id, name, owner_id)
values ('imports', format('%s/%s/%s.xlsx', pg_temp.u(1), pg_temp.u(101), pg_temp.u(9011)), pg_temp.u(405)::text);
insert into ids values ('job', (pg_temp.q(pg_temp.u(405),
  format($$select imports.create_job(pg_temp.u(101), %L, 'precios.xlsx', %L, 'PRC', 'Recetario con precios') ->> 'id'$$,
         format('%s/%s/%s.xlsx', pg_temp.u(1), pg_temp.u(101), pg_temp.u(9011)), pg_temp.sha(11))))::uuid);
select is(pg_temp.res(pg_temp.u(405), format($$imports.stage_rows(%L, '[
  {"sheet": "INSUMOS", "row_number": 2, "kind": "ingredient", "source_code": "X201", "parsed": {"name": "Aceite con precio", "category": "Almacén", "presentation_grams": 900}, "price": {"price": 1800}},
  {"sheet": "INSUMOS", "row_number": 3, "kind": "ingredient", "source_code": "X202", "parsed": {"name": "Sal sin precio", "category": "Almacén", "presentation_grams": 1000}},
  {"sheet": "INSUMOS", "row_number": 4, "kind": "ingredient", "source_code": "X203", "parsed": {"name": "Pimienta sin envase", "category": "Almacén"}, "price": {"price": 500}},
  {"sheet": "INSUMOS", "row_number": 5, "kind": "ingredient", "source_code": "X204", "parsed": {"name": "Orégano por kilo", "category": "Almacén", "presentation_grams": 100}, "price": {"price_per_kg": 20000}},
  {"sheet": "pre-elaborado", "row_number": 2, "kind": "preparation", "source_code": "P1", "parsed": {"name": "Salsa sin peso"}},
  {"sheet": "PLATOS", "row_number": 2, "kind": "dish", "source_code": "D1", "parsed": {"name": "Plato sin porciones"}}
]')$$, pg_temp.id('job'))), 'applied', 'la Chef carga las filas con presentación y precio');
select is(pg_temp.res(pg_temp.u(405), format($$imports.validate_job(%L)$$, pg_temp.id('job'))), 'applied', 'valida');
select is((select string_agg(code, ', ' order by code) from imports.import_errors
            where job_id = pg_temp.id('job') and deleted_at is null and severity = 'warning'
              and code like 'missing\_%'),
  'missing_portions, missing_presentation, missing_price, missing_yield',
  'avisa qué falta: porciones, presentación, precio y peso total');
select is(pg_temp.res(pg_temp.u(408), format($$imports.confirm_ingredients(%L, 'Materias primas con precio')$$, pg_temp.id('job'))),
  'applied', 'Compras confirma las materias primas');
select is((select count(*)::int from imports.import_staging_rows where job_id = pg_temp.id('job') and purchase_product_id is not null),
  3, 'se crean 3 productos de compra: los que traen presentación');
select is((select p.description from catalog.purchase_products p
             join imports.import_staging_rows r on r.purchase_product_id = p.id
            where r.job_id = pg_temp.id('job') and r.source_code = 'X201'),
  'Envase de 900 g', 'el producto lleva el peso de la presentación del Excel');
select is((select (r.proposed_changes ->> 'count') || '/' || r.status::text || '/' || w.code
             from imports.import_jobs j join workflow.approval_requests r on r.id = j.price_request_id
             join workflow.approval_workflows w on w.id = r.workflow_id where j.id = pg_temp.id('job')),
  '2/pending/costing.approve_import_prices', 'queda UNA solicitud con los 2 precios que alcanzan, pendiente');
select is(pg_temp.q(pg_temp.u(405), format($$select proposed_changes::text from workflow.approval_requests
   where id = (select price_request_id from imports.import_jobs where id = %L)$$, pg_temp.id('job'))) like 'ERROR 42501%',
  true, 'quien no ve importes no lee los precios de la solicitud');
select is(pg_temp.q(pg_temp.u(408), format($$select workflow.decide_approval(
    (select price_request_id from imports.import_jobs where id = %L), 'approved', 'Me lo apruebo solo') ->> 'result'$$,
    pg_temp.id('job'))), 'denied', 'quien confirmó no aprueba sus precios');
select is((select count(*)::int from costing.price_records pr join imports.import_staging_rows r on r.purchase_product_id = pr.purchase_product_id
            where r.job_id = pg_temp.id('job')), 0, 'sin aprobar, no entra ningún precio');
-- Un lote trabado: si un producto deja de estar vigente antes de aprobar, no entra NINGÚN precio (todo o nada).
update catalog.purchase_products set is_active = false
 where id = (select purchase_product_id from imports.import_staging_rows where job_id = pg_temp.id('job') and source_code = 'X204');
select isnt(pg_temp.q(pg_temp.u(407), format($$select workflow.decide_approval(
    (select price_request_id from imports.import_jobs where id = %L), 'approved', 'Precios del recetario revisados') ->> 'result'$$,
    pg_temp.id('job'))), 'approved', 'con un producto desactivado, el lote no se aprueba');
select is((select count(*)::int from costing.price_records pr join imports.import_staging_rows r on r.purchase_product_id = pr.purchase_product_id
            where r.job_id = pg_temp.id('job')), 0, 'y no entró ni siquiera el precio de los productos que sí estaban vigentes');
update catalog.purchase_products set is_active = true
 where id = (select purchase_product_id from imports.import_staging_rows where job_id = pg_temp.id('job') and source_code = 'X204');
select is(pg_temp.q(pg_temp.u(407), format($$select workflow.decide_approval(
    (select price_request_id from imports.import_jobs where id = %L), 'approved', 'Precios del recetario revisados') ->> 'result'$$,
    pg_temp.id('job'))), 'approved', 'el Controller aprueba el lote');
select is((select count(*)::int || '/' || min(pr.source::text) || '/' || min(pr.scope_type::text)
             from costing.price_records pr join imports.import_staging_rows r on r.purchase_product_id = pr.purchase_product_id
            where r.job_id = pg_temp.id('job')),
  '2/excel_import/group', 'entran los 2 precios juntos, del Excel y para todo el grupo');
select is((select pr.package_price from costing.price_records pr join imports.import_staging_rows r
              on r.purchase_product_id = pr.purchase_product_id where r.job_id = pg_temp.id('job') and r.source_code = 'X204'),
  2000.0000::numeric, 'el precio por kilo se pasa a la presentación: 20.000 por kg, 100 g = 2.000');

select ok(not has_function_privilege('authenticated', 'costing.apply_import_prices(uuid)', 'execute')
          and not has_function_privilege('anon', 'costing.apply_import_prices(uuid)', 'execute')
          and not has_function_privilege('authenticated', 'imports.validate_job_core(uuid)', 'execute')
          and not has_function_privilege('anon', 'imports.validate_job_core(uuid)', 'execute'),
  'las funciones internas (aplicar el lote y validar de fondo) no las llama nadie desde la app');
select is(pg_temp.q(pg_temp.u(405), format($$select count(*)::text from workflow.inbox(false, 200) i
   where i.id = (select price_request_id from imports.import_jobs where id = %L)
     and i.proposed_changes::text like '%%"package_price": %%' and i.proposed_changes::text not like '%%[oculto]%%'$$, pg_temp.id('job'))),
  '0', 'por la bandeja, quien no ve precios no los ve: salen como [oculto]');
select is(pg_temp.q(pg_temp.u(407), format($$select (i.proposed_changes -> 'items' -> 0 ->> 'package_price') is not null
   from workflow.inbox(false, 200) i where i.id = (select price_request_id from imports.import_jobs where id = %L)$$, pg_temp.id('job'))),
  'true', 'el Controller sí ve los precios del lote');

select * from finish();
rollback;
