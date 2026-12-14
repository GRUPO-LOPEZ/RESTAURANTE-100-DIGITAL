-- Prompt 7 de las mejoras del sistema: prueba de ataque controlada, en desarrollo.
-- Hace lo que haría alguien con el token de un rol que llama directo a la API, sin pasar por la pantalla.
-- TODO tiene que fallar. La misma idea corre contra staging en el workflow «Ataque controlado».
--
-- Qué ataque cubre cada prueba (los que ya tenían su prueba propia no se repiten, se enlazan):
--   1. Leer datos de otro local u otra marca ........ acá (pruebas 1 a 4), recorriendo TODAS las tablas con restaurant_id o brand_id
--   2. Leer costos con un rol que no los ve ......... acá (pruebas 5 y 6); además 232_recipe_costs_permissions
--   3. Aprobar algo propio .......................... 060_roles_workflow (A2: nadie aprueba lo propio) y 090_alignment
--   4. Escribir o borrar en audit ................... acá (pruebas 7 y 8); además 020_audit
--   5. Llamar funciones de servidor sin permiso ..... acá (pruebas 9 a 11)
--   6. Subir un archivo a otro local o grupo ........ acá (pruebas 12 y 13), en todos los buckets
-- Personas del seed: 401 superadmin, 402 Dirección, 403 director de marca, 404 gerente de Demo Pastas Centro (…201),
-- 409 cocinera de Demo Pastas Centro, 407 controller, 410 auditor.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(13);

create function pg_temp.u(p_n int) returns uuid language sql as $$
  select format('00000000-0000-4000-8000-%s', lpad(p_n::text, 12, '0'))::uuid
$$;
-- Corre una consulta con la sesión de una persona (como llega por la API) y devuelve su resultado, o 'ERROR <código>'.
create function pg_temp.q(p_user uuid, p_sql text)
returns text language plpgsql as $$
declare
  v text;
begin
  perform set_config('request.jwt.claims',
    case when p_user is null then '{"role": "anon"}'
         else json_build_object('sub', p_user, 'role', 'authenticated', 'aal', 'aal2')::text end, true);
  execute case when p_user is null then 'set local role anon' else 'set local role authenticated' end;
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

-- Esquemas del proyecto: todo lo que no es de Postgres ni de Supabase.
create schema attack_tmp;
grant usage on schema attack_tmp to authenticated, anon;
create function attack_tmp.project_schema(p_name name) returns boolean language sql as $$
  select p_name not in ('attack_tmp', 'pg_catalog', 'information_schema', 'pg_toast', 'auth', 'storage', 'realtime', '_realtime',
                        'cron', 'net', 'vault', 'supabase_functions', 'supabase_migrations', 'extensions', 'graphql',
                        'graphql_public', 'pgbouncer', '_analytics', '_supavisor', 'pgsodium', 'pgsodium_masks')
     and p_name::text not like 'pg_temp%' and p_name::text not like 'pg_toast_temp%'
$$;

-- 1 y 2. Tablas donde la sesión ve filas de OTRO local u otra marca. Se ejecuta con la sesión de la persona: lo que no
-- puede leer no cuenta (la RLS o los permisos lo cierran), y lo que ve de otro lado queda anotado.
create function attack_tmp.leaks(p_column text, p_keep uuid) returns text language plpgsql as $$
declare
  r record;
  n bigint;
  found_in text[] := '{}';
begin
  for r in
    select c.table_schema, c.table_name
      from information_schema.columns c
      join pg_class k on k.relname = c.table_name and k.relnamespace = c.table_schema::regnamespace and k.relkind in ('r', 'p')
     where c.column_name = p_column and attack_tmp.project_schema(c.table_schema::name)
       -- Única excepción: las pertenencias se ven por PERSONA (core.visible_user_ids). Si alguien trabaja en dos
       -- locales, quien ve a esa persona ve sus dos pertenencias. No es un dato del otro local.
       and (c.table_schema || '.' || c.table_name) <> 'core.user_memberships'
     order by 1, 2
  loop
    begin
      execute format('select count(*) from %I.%I where %I is not null and %I <> $1', r.table_schema, r.table_name,
                     p_column, p_column) into n using p_keep;
      if n > 0 then
        found_in := found_in || (r.table_schema || '.' || r.table_name || ' (' || n || ')');
      end if;
    exception when insufficient_privilege then
      null; -- no la puede leer: es lo que se busca
    end;
  end loop;
  return nullif(array_to_string(found_in, ', '), '');
end
$$;

-- El proyecto cierra las funciones nuevas a PUBLIC: se las damos a quien las corre.
grant execute on function attack_tmp.project_schema(name), attack_tmp.leaks(text, uuid) to authenticated;

-- Controles: con un rol que SÍ ve todo, la misma búsqueda encuentra filas de otros locales. Si diera vacío, la
-- prueba no estaría mirando nada y un «sin fugas» no valdría.
select ok(
  coalesce(pg_temp.q(pg_temp.u(401), $$select attack_tmp.leaks('restaurant_id', '00000000-0000-4000-8000-000000000201')$$) not like 'ERROR %', false), '1. control: el superadministrador sí ve filas de otros locales (si no, la prueba no mira nada)');

select is(
  pg_temp.q(pg_temp.u(404), $$select attack_tmp.leaks('restaurant_id', '00000000-0000-4000-8000-000000000201')$$),
  null, '2. el gerente de Demo Pastas Centro no ve ninguna fila de otro local, en ninguna tabla de ningún esquema');

select ok(
  coalesce(pg_temp.q(pg_temp.u(401), $$select attack_tmp.leaks('brand_id', '00000000-0000-4000-8000-000000000101')$$) not like 'ERROR %', false), '3. control: el superadministrador sí ve filas de otras marcas');

select is(
  pg_temp.q(pg_temp.u(403), $$select attack_tmp.leaks('brand_id', '00000000-0000-4000-8000-000000000101')$$),
  null, '4. la directora de la marca 101 no ve ninguna fila de otra marca, en ninguna tabla de ningún esquema');

-- 5 y 6. Costos: tablas y vistas con precios y costos. La cocinera ve la receta sin precios.
-- Se mira cada COLUMNA de plata de todo el proyecto (precio, costo, total): hay tablas que la persona sí lee
-- (por ejemplo, las líneas de una orden de compra propia) pero con el precio cerrado por columna.
create function attack_tmp.cost_rows() returns text language plpgsql as $$
declare
  r record;
  n bigint;
  found_in text[] := '{}';
begin
  for r in
    select c.table_schema, c.table_name, c.column_name
      from information_schema.columns c
      join pg_class k on k.relname = c.table_name and k.relnamespace = c.table_schema::regnamespace and k.relkind in ('r', 'p')
     where attack_tmp.project_schema(c.table_schema::name)
       and c.column_name in ('package_price', 'gross_package_price', 'net_package_price', 'unit_cost', 'gross_unit_cost',
                             'line_cost', 'line_gross_cost', 'total_cost', 'total_gross_cost', 'cost_per_base_unit',
                             'cost_per_portion', 'list_price', 'unit_price', 'cost_total', 'cost_at_set_amount')
     order by 1, 2, 3
  loop
    begin
      execute format('select count(%I) from %I.%I', r.column_name, r.table_schema, r.table_name) into n;
      if n > 0 then
        found_in := found_in || (r.table_schema || '.' || r.table_name || '.' || r.column_name || ' (' || n || ')');
      end if;
    exception when insufficient_privilege then
      null; -- la columna está cerrada: es lo que se busca
    end;
  end loop;
  return nullif(array_to_string(found_in, ', '), '');
end
$$;
grant execute on function attack_tmp.cost_rows() to authenticated;
select ok(coalesce(pg_temp.q(pg_temp.u(407), $$select attack_tmp.cost_rows()$$) not like 'ERROR %', false),
  '5. control: la controller sí ve costos y precios (si no, la prueba no mira nada)');
select is(pg_temp.q(pg_temp.u(409), $$select attack_tmp.cost_rows()$$), null,
  '6. la cocinera no ve ni una fila de costos ni de precios, en ninguna de las tablas de costos');

-- 7 y 8. Escribir, borrar o leer la auditoría: con cada rol del seed y sin sesión, por cada operación.
create function pg_temp.audit_attacks() returns text language plpgsql as $$
declare
  who uuid;
  sql text;
  answer text;
  worked text[] := '{}';
begin
  for who in
    select pg_temp.u(n) from unnest(array[401, 402, 403, 404, 405, 406, 407, 408, 409, 410, 411, 412, 413]) n
    union all select null::uuid
  loop
    foreach sql in array array[
      $s$insert into audit.audit_events (table_schema, table_name, record_id, action, new_values) values ('x', 'y', gen_random_uuid(), 'insert', '{}') returning 1$s$,
      $s$update audit.audit_events set reason = 'cambiado' returning 1$s$,
      $s$delete from audit.audit_events returning 1$s$,
      $s$delete from audit.authentication_security_events returning 1$s$,
      $s$update audit.authentication_security_events set reason = 'cambiado' returning 1$s$,
      $s$delete from audit.audit_seals returning 1$s$
    ]
    loop
      answer := pg_temp.q(who, sql);
      if answer is null or answer not like 'ERROR %' then
        worked := worked || (coalesce(who::text, 'anon') || ': ' || left(sql, 40) || ' → ' || coalesce(answer, 'sin error'));
      end if;
    end loop;
  end loop;
  return nullif(array_to_string(worked, ' | '), '');
end
$$;
select is(pg_temp.audit_attacks(), null,
  '7. nadie, con ningún rol ni sin sesión, escribe, cambia ni borra la auditoría ni el registro de seguridad');

select is(
  (select string_agg(who::text, ',' order by who) from (
     select n as who from unnest(array[401, 402, 403, 404, 405, 406, 407, 408, 409, 410, 411, 412, 413]) n
      where pg_temp.q(pg_temp.u(n), 'select count(*)::text from audit.audit_events') not like 'ERROR %'
   ) x),
  null, '8. nadie lee la auditoría tabla por tabla desde la API: se ve solo por las funciones con permiso');

-- 9, 10 y 11. Funciones de servidor sin permiso.
select is(
  (select array_agg(n.nspname || '.' || p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')')
     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where attack_tmp.project_schema(n.nspname) and has_function_privilege('anon', p.oid, 'execute')),
  null, '9. sin iniciar sesión (anon) no se puede ejecutar ninguna función del proyecto');

-- La cocinera intenta, con una llamada directa, dar de baja a la superadmin, darse el rol de superadmin y
-- desbloquear o quitar roles de otras personas.
select is(
  (select string_agg(label || '=' || result, ', ')
     from (
       select 'suspender' as label, pg_temp.q(pg_temp.u(409),
         format($$select core.suspend_user(%L, 'Ataque de prueba') ->> 'result'$$, pg_temp.u(401))) as result
       union all select 'darse superadmin', pg_temp.q(pg_temp.u(409),
         format($$select core.assign_role(%L, 'superadmin', 'group', %L, null, null, null, 'Ataque de prueba') ->> 'result'$$,
                pg_temp.u(409), pg_temp.u(1)))
       union all select 'desbloquear', pg_temp.q(pg_temp.u(409),
         format($$select core.unlock_user(%L, 'Ataque de prueba') ->> 'result'$$, pg_temp.u(404)))
     ) a
    where a.result is null or (a.result not like 'ERROR %' and a.result <> 'denied')),
  null, '10. la cocinera, llamando directo a las funciones, no puede suspender, darse un rol ni desbloquear: queda «denied» o error');

select is(
  (select count(*)::int from core.user_profiles where id = pg_temp.u(401) and status = 'active')
  + (select count(*)::int from core.user_role_assignments a join core.roles r on r.id = a.role_id
      where a.user_id = pg_temp.u(409) and r.code = 'superadmin' and a.deleted_at is null),
  1, '11. y después del ataque la superadmin sigue activa y la cocinera no tiene el rol de superadmin');

-- 12 y 13. Subir un archivo a la carpeta de otro grupo: en TODOS los buckets, con tres roles (incluida la superadmin).
create function pg_temp.upload_attacks() returns text language plpgsql as $$
declare
  b text;
  who uuid;
  answer text;
  worked text[] := '{}';
  foreign_folder constant text := '99999999-9999-4999-8999-999999999999';
begin
  for b in select id from storage.buckets loop
    foreach who in array array[pg_temp.u(409), pg_temp.u(404), pg_temp.u(401)] loop
      answer := pg_temp.q(who, format(
        $s$insert into storage.objects (bucket_id, name, owner_id) values (%L, %L, %L) returning 1::text$s$,
        b, foreign_folder || '/price_lists/' || foreign_folder || '/' || gen_random_uuid()::text, who::text));
      if answer is null or answer not like 'ERROR %' then
        worked := worked || (b || ' con ' || who::text);
      end if;
    end loop;
  end loop;
  return nullif(array_to_string(worked, ', '), '');
end
$$;
select ok((select count(*) from storage.buckets) > 0, '12. control: hay buckets contra los que probar');
select is(pg_temp.upload_attacks(), null,
  '13. ni la cocinera, ni el gerente, ni la superadmin suben un archivo a la carpeta de un grupo ajeno, en ningún bucket');

select * from finish();
rollback;
