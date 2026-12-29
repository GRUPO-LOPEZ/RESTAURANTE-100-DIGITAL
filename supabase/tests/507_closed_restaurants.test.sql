-- Locales cerrados y borrado de un local vacío (ADR-0099). Personas del seed: ...0401 superadministrador, ...0402
-- Dirección General, ...0403 directora de Demo Pastas (...101). Locales: ...201 Demo Pastas Centro (con datos).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(22);

create function pg_temp.q(p_user int, p_sql text)
returns text
language plpgsql
as $$
declare
  v text;
begin
  perform set_config('request.jwt.claims', json_build_object('sub',
    format('00000000-0000-4000-8000-%s', lpad(p_user::text, 12, '0')), 'role', 'authenticated', 'aal', 'aal2')::text, true);
  set local role authenticated;
  begin
    execute p_sql into v;
  exception when others then
    v := 'ERROR ' || sqlerrm;
  end;
  reset role;
  perform set_config('request.jwt.claims', '', true);
  return v;
end
$$;
create function pg_temp.u(p_n int) returns uuid language sql as $$
  select format('00000000-0000-4000-8000-%s', lpad(p_n::text, 12, '0'))::uuid
$$;
-- Las tablas con filas del local 201 que la persona sigue viendo, sin contar las de su ficha y las de roles.
create function pg_temp.seen(p_user int) returns text language plpgsql as $$
declare
  c record; v text; v_out text[] := '{}';
begin
  for c in select k.conrelid::regclass::text as t, a.attname as col
             from pg_constraint k join pg_attribute a on a.attrelid = k.conrelid and a.attnum = k.conkey[1]
            where k.contype = 'f' and k.confrelid = 'org.restaurants'::regclass
              and k.conrelid::regclass::text <> all (array['org.restaurants', 'org.areas', 'org.restaurant_legal_entities',
                    'org.restaurant_month_targets', 'core.user_profiles', 'core.user_memberships',
                    'core.user_role_assignments', 'workflow.approval_requests'])
  loop
    -- Una tabla que la app no puede leer contesta con error: tampoco muestra nada.
    v := pg_temp.q(p_user, format('select count(*) from %s where %I = %L', c.t, c.col, pg_temp.u(201)));
    if v not like 'ERROR %' and v <> '0' then v_out := v_out || c.t; end if;
  end loop;
  return (select coalesce(string_agg(distinct x, ', ' order by x), '') from unnest(v_out) x);
end
$$;

select is(pg_temp.q(401, format('select core.has_permission(''menu.view'', %L)::text', pg_temp.u(201))), 'true',
  'abierto: el superadministrador lo opera');
select ok((select count(*) from menu.alerts where restaurant_id = pg_temp.u(201)) > 0, 'el local tiene datos cargados');

select is(pg_temp.q(403, format('select org.close_restaurant(%L, ''Cierre de prueba'')::text', pg_temp.u(201))), '',
  'la Directora de Marca lo cierra');
select is(pg_temp.q(401, format('select core.has_permission(''menu.view'', %L)::text', pg_temp.u(201))), 'false',
  'cerrado: ni con rol de grupo se opera');
select is(pg_temp.q(401, format('select core.has_permission(''org.view'', %L)::text', pg_temp.u(201))), 'true',
  'pero se sigue viendo en el Panel');
select is(pg_temp.q(401, format('select count(*)::text from core.permitted_restaurant_ids(''purchasing.view_invoices'') x where x = %L', pg_temp.u(201))),
  '0', 'no está entre los locales de Compras');
select is(pg_temp.q(401, format('select count(*)::text from core.my_scopes() where restaurant_id = %L', pg_temp.u(201))), '0',
  'no está en el selector');
select is(pg_temp.q(401, format('select core.set_active_restaurant(%L)::text', pg_temp.u(201))),
  'ERROR Ese local no es uno de los tuyos.', 'no se puede elegir');
select is(pg_temp.seen(401), '', 'no se ve nada de lo que tenía cargado');
select ok(not core.user_has_permission_for_scope(pg_temp.u(404), 'menu.view', 'restaurant',
            '00000000-0000-4000-8000-000000000001', pg_temp.u(101), pg_temp.u(201)), 'su gerente no lo opera');
select is(core.user_missing_permissions_for_role(pg_temp.u(401), (select id from core.roles where code = 'restaurant_manager'),
            'restaurant', '00000000-0000-4000-8000-000000000001', pg_temp.u(101), pg_temp.u(201)), '{}'::text[],
  'pero quien administra sigue pudiendo suspenderlo o quitarle el rol');
select throws_ok(format('update menu.menus set name = name where restaurant_id = %L', pg_temp.u(201)), '23514',
  'El local está cerrado: reabrilo para trabajar su carta.', 'no se escribe su carta');

select is(pg_temp.q(403, format('select org.reopen_restaurant(%L, ''Reapertura de prueba'')::text', pg_temp.u(201))), '',
  'la Directora de Marca lo reabre');
select ok(pg_temp.seen(401) like '%menu.alerts%', 'y vuelve a verse todo');

-- Borrar.
select is(pg_temp.q(402, format('select org.set_deleted(''restaurants'', %L, true, ''Prueba'')::text', pg_temp.u(201))),
  'ERROR No se puede borrar: el local tiene personas asignadas. Podés cerrarlo.', 'con datos no se borra');
create temporary table made (id uuid);
insert into made select pg_temp.q(403, format(
  'select org.create_restaurant(%L, ''Vacío'', ''restaurant'', ''Local nuevo de prueba'')::text', pg_temp.u(101)))::uuid;
select matches(pg_temp.q(403, format('select org.set_deleted(''restaurants'', %L, true, ''Error de carga'')::text', (select id from made))),
  '^ERROR ', 'la Directora de Marca no lo borra');
insert into org.areas (group_id, restaurant_id, name)
  values ('00000000-0000-4000-8000-000000000001', (select id from made), 'Cocina');
select is(pg_temp.q(402, format('select org.set_deleted(''restaurants'', %L, true, ''Error de carga'')::text', (select id from made))), '',
  'Dirección borra un local vacío');
select ok((select deleted_at is not null from org.restaurants where id = (select id from made)), 'el borrado es lógico');
select ok(exists (select 1 from audit.audit_events where table_name = 'restaurants' and record_id = (select id from made)
                    and reason = 'Error de carga'), 'queda en la auditoría con el motivo');
select is(pg_temp.q(401, format('select core.has_permission(''menu.view'', %L)::text', (select id from made))), 'false',
  'borrado: tampoco se opera');
select is(pg_temp.q(401, format('select count(*)::text from core.my_scopes() where restaurant_id = %L', (select id from made))), '0',
  'ni está en el selector');
select is(pg_temp.q(403, format('select org.create_restaurant(%L, ''Vacío'', ''restaurant'', ''Otra vez'') is not null', pg_temp.u(101))),
  'true', 'se puede volver a crear con la misma zona');

select * from finish();
rollback;
