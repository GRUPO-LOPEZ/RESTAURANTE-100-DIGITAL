-- Errores que impiden publicar una receta (pedido de Joaco, 2026-12-15). Con el seed: DEMO-PAS-06 solo tiene un borrador
-- (v1; la primera prueba lo confirma). Personas: ...0405 Chef de la marca (trabaja la receta), ...0409 Cocinera (no ve borradores).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(16);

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
create function pg_temp.u(p_n int) returns uuid language sql as $$
  select format('00000000-0000-4000-8000-%s', lpad(p_n::text, 12, '0'))::uuid
$$;
create function pg_temp.ver() returns uuid language sql as $$
  select v.id from recipes.recipe_versions v join recipes.recipes r on r.id = v.recipe_id
   where r.code = 'DEMO-PAS-06' and v.version_number = 1
$$;
create function pg_temp.rec() returns uuid language sql as $$ select id from recipes.recipes where code = 'DEMO-PAS-06' $$;
-- Los errores de la ficha como texto: «tipo,tipo,…» en el orden en que salen.
create function pg_temp.kinds(p_user int) returns text language sql as $$
  select pg_temp.q(pg_temp.u(p_user),
    format($f$select string_agg(e ->> 'kind', ',') from jsonb_array_elements(recipes.publish_issues(%L) -> 'errors') e$f$, pg_temp.ver()))
$$;

-- Partida: la versión que se usa es un borrador (si el seed cambia, la prueba avisa en vez de comparar otra cosa).
select is((select status::text from recipes.recipe_versions where id = pg_temp.ver()), 'draft', 'la versión de prueba es un borrador');
-- Quién puede llamar: anónimo no; las internas, nadie (solo las dos de la ficha y del listado son de authenticated).
select ok(not has_function_privilege('anon', 'recipes.publish_issues(uuid)', 'execute'), 'anónimo no ve los errores de la ficha');
select ok(not has_function_privilege('anon', 'recipes.issue_summary(uuid[])', 'execute'), 'anónimo no ve los del listado');
select ok(not has_function_privilege('authenticated', 'recipes.version_errors(uuid)', 'execute'), 'la regla interna no se llama desde la aplicación');

-- Estado de partida: la receta del seed está completa (sin ingredientes ni pasos faltantes).
select ok(coalesce(pg_temp.kinds(405), '') !~ 'no_lines|no_steps|no_yield',
          'el borrador del seed tiene ingredientes, pasos y rendimiento: no sale ninguno de esos errores');

-- Sin pasos, sin ingredientes y sin rendimiento: los tres a la vez, no solo el primero.
update recipes.recipe_steps set deleted_at = now() where recipe_version_id = pg_temp.ver();
select is(pg_temp.kinds(405), 'no_steps', 'sin pasos: sale «no_steps»');
update recipes.recipe_versions set yield_quantity = null, yield_unit_id = null where id = pg_temp.ver();
select is(pg_temp.kinds(405), 'no_steps,no_yield', 'y sin rendimiento: salen los dos, juntos');
select is(pg_temp.q(pg_temp.u(405),
    format($$select e ->> 'message' from jsonb_array_elements(recipes.publish_issues(%L) -> 'errors') e where e ->> 'kind' = 'no_yield'$$, pg_temp.ver())),
  'Faltan las porciones: cargá el peso de la porción o pasá los ingredientes a gramos.',
  'un plato sin rendimiento dice que faltan las porciones');
update recipes.recipe_components set deleted_at = now() where recipe_version_id = pg_temp.ver();
select is(pg_temp.kinds(405), 'no_lines,no_steps,no_yield', 'sin ingredientes también: los tres, en orden');

-- Una línea que ya no sirve (la materia prima se dio de baja): sale con el nombre y el número de línea.
update recipes.recipe_components set deleted_at = null where recipe_version_id = pg_temp.ver();
update catalog.ingredients set is_active = false
 where id = (select ingredient_id from recipes.recipe_components
              where recipe_version_id = pg_temp.ver() and deleted_at is null and ingredient_id is not null order by line_order limit 1);
select ok(pg_temp.kinds(405) like '%line_invalid%', 'una materia prima dada de baja es un error de línea');
select is((pg_temp.q(pg_temp.u(405),
    format($$select recipes.publish_issues(%L) -> 'errors' -> (jsonb_array_length(recipes.publish_issues(%L) -> 'errors') - 1) ->> 'fix'$$, pg_temp.ver(), pg_temp.ver()))),
  'line', 'y dice que se arregla en la línea');
select is(pg_temp.q(pg_temp.u(405), format('select count(*)::text from jsonb_array_elements(recipes.publish_issues(%L) -> %L) e where e ->> %L = %L',
            pg_temp.ver(), 'errors', 'kind', 'line_invalid')),
  (select count(*)::text from recipes.invalid_lines(pg_temp.ver())),
  'hay un error por cada línea que no sirve (no solo la primera)');
select is((select line_order from recipes.first_invalid_line(pg_temp.ver())), (select min(line_order) from recipes.invalid_lines(pg_temp.ver())),
  'el pedido de revisión sigue avisando de la primera, con la misma regla');

-- El listado: cuántos errores tiene el borrador y cuál es el primero.
select is(pg_temp.q(pg_temp.u(405), format('select error_count::text from recipes.issue_summary(array[%L]::uuid[])', pg_temp.rec())),
  (select count(*)::text from recipes.version_errors(pg_temp.ver())), 'el listado cuenta los mismos errores que la ficha');
-- Quien no trabaja la receta no ve nada: ni la ficha ni el listado.
select is(pg_temp.q(pg_temp.u(409), format('select recipes.publish_issues(%L)::text', pg_temp.ver())), null,
  'la cocinera no ve los errores de un borrador');
select is(pg_temp.q(pg_temp.u(409), format('select count(*)::text from recipes.issue_summary(array[%L]::uuid[])', pg_temp.rec())), '0',
  'ni el listado le suma esa receta');

select * from finish();
rollback;
