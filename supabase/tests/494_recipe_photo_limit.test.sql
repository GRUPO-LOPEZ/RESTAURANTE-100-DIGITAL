-- M9 de la revisión de staging de Soy (c14): hasta 5 fotos por versión de receta. La base lo controla en
-- recipes.add_media; al quitar una, entra otra. Persona: ...0406 Jefe de Cocina de Demo Pastas Centro.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(7);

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
    execute p_sql into v;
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
create function pg_temp.rec() returns uuid language sql as $$
  select id from recipes.recipes where code = 'DEMO-LOC-01'
$$;
grant execute on function pg_temp.u(int), pg_temp.rec() to authenticated;

-- Siete archivos ya subidos a la carpeta de la receta.
create temporary table files (n int primary key, path text);
grant select on files to authenticated;
insert into files select n, format('%s/%s/%s.jpg', pg_temp.u(1), pg_temp.rec(), gen_random_uuid())
  from generate_series(1, 7) n;
insert into storage.objects (bucket_id, name) select 'recipe-media', path from files;
create function pg_temp.add(p_n int) returns text language sql as $$
  select pg_temp.msg(pg_temp.u(406), format(
    $q$select recipes.add_media(pg_temp.rec(), %L, 'plating', null, 'Foto para la ficha') ->> 'result'$q$,
    (select path from files where n = p_n)))
$$;

select is(pg_temp.msg(pg_temp.u(406), $$select recipes.new_version(pg_temp.rec(), 'Fotos para la ficha') ->> 'result'$$),
  'applied', 'el Jefe de Cocina abre una versión nueva');
-- La versión nueva copia las fotos de la vigente: se completan hasta 5 (la cuenta se toma antes de agregar).
create temporary table copied as
  select count(*)::int as n from recipes.recipe_media m join recipes.recipe_versions v on v.id = m.recipe_version_id
   where v.recipe_id = pg_temp.rec() and v.status = 'draft' and m.deleted_at is null;
select ok((select n from copied) < 5, 'la versión vigente del seed trae menos de 5 fotos (si no, la prueba no prueba el tope)');
select is((select bool_and(pg_temp.add(f.n) = 'applied') from files f, copied c where f.n <= 5 - c.n),
  true, 'hasta la quinta foto, entran');
select is((select count(*)::int from recipes.recipe_media m join recipes.recipe_versions v on v.id = m.recipe_version_id
            where v.recipe_id = pg_temp.rec() and v.status = 'draft' and m.deleted_at is null),
  5, 'el borrador tiene 5 fotos');
select is(pg_temp.add(6), 'Van hasta 5 fotos por receta. Quitá una para agregar otra.', 'la sexta se rechaza');

select is(pg_temp.msg(pg_temp.u(406), format($q$select recipes.remove_media(%L, 'Sobraba una') ->> 'result'$q$,
            (select m.id from recipes.recipe_media m join recipes.recipe_versions v on v.id = m.recipe_version_id
              where v.recipe_id = pg_temp.rec() and v.status = 'draft' and m.deleted_at is null limit 1))),
  'applied', 'se quita una');
select is(pg_temp.add(7), 'applied', 'y entra otra');

select * from finish();
rollback;
