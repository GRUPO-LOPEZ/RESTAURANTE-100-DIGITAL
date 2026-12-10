-- Rol para siempre o hasta una fecha desde la ficha (ADR-0084, revisión de staging de Soy, A4): valid_until en roles_add,
-- hasta el final de ese día en Argentina, de hoy a 2 años; un rol vencido no da permisos y la auditoría lo registra.
-- Personas del seed: ...0403 directora de Demo Pastas (...101), ...0409 cocinera de ...201.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(17);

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
    v := 'ERROR ' || sqlerrm;
  end;
  reset role;
  perform set_config('request.jwt.claims', '', true);
  return v;
end
$$;
create function pg_temp.u(p_n int) returns uuid language sql strict as $$
  select format('00000000-0000-4000-8000-%s', lpad(p_n::text, 12, '0'))::uuid
$$;
create function pg_temp.state(p_user int, p_target int) returns jsonb language sql as $$
  select pg_temp.q(pg_temp.u(p_user), format('select core.user_sheet_state(%L)::text', pg_temp.u(p_target)))::jsonb
$$;
-- Guarda con el sello vigente y devuelve «resultado: mensaje», o el error.
create function pg_temp.save(p_user int, p_target int, p_changes jsonb, p_reason text default 'Cambio de prueba')
returns text language sql as $$
  select pg_temp.q(pg_temp.u(p_user), format(
    'select (r ->> ''result'') || '': '' || (r ->> ''message'') from core.save_user_sheet(%L, %L, %L, %L) r',
    pg_temp.u(p_target), core.user_sheet_stamp_internal(pg_temp.u(p_target)), p_changes, p_reason))
$$;
create function pg_temp.role_at(p_role text, p_scope text, p_brand int default null, p_rest int default null)
returns jsonb language sql as $$
  select jsonb_build_object('role_code', p_role, 'scope_type', p_scope, 'group_id', pg_temp.u(1),
                            'brand_id', pg_temp.u(p_brand), 'restaurant_id', pg_temp.u(p_rest))
$$;
create function pg_temp.ar_day(p_days int) returns text language sql as $$
  select ((now() at time zone 'America/Argentina/Buenos_Aires')::date + p_days)::text
$$;
create function pg_temp.cook_until(p_day text) returns jsonb language sql as $$
  select jsonb_build_object(
    'roles_remove', (select jsonb_agg(id) from core.user_role_assignments where user_id = pg_temp.u(409) and deleted_at is null),
    'roles_add', jsonb_build_array(pg_temp.role_at('cook', 'restaurant', 101, 201) || jsonb_build_object('valid_until', p_day)))
$$;

select alike(pg_temp.save(403, 409, pg_temp.cook_until(pg_temp.ar_day(-1))), '%desde hoy y hasta dentro de 2 años%',
  'una fecha pasada se rechaza');
select alike(pg_temp.save(403, 409, pg_temp.cook_until(pg_temp.ar_day(800))), '%desde hoy y hasta dentro de 2 años%',
  'a más de 2 años, también');
select alike(pg_temp.save(403, 409, pg_temp.cook_until('31/12/2026')), '%no es válida%', 'la fecha va en aaaa-mm-dd');
select alike(pg_temp.save(403, 409, pg_temp.cook_until('2027-02-30')), '%no es válida%', 'y tiene que existir');

select is(pg_temp.save(403, 409, pg_temp.cook_until(pg_temp.ar_day(10)), 'Cubre vacaciones'), 'applied: Cambios guardados.',
  'se da el rol hasta una fecha');
select is((select valid_until from core.user_role_assignments where user_id = pg_temp.u(409) and deleted_at is null),
  ((pg_temp.ar_day(11))::date::timestamp at time zone 'America/Argentina/Buenos_Aires'),
  'vale hasta el final de ese día en Argentina');
select ok(exists (select 1 from audit.audit_events e join core.user_role_assignments a on a.id = e.record_id
                   where e.table_name = 'user_role_assignments' and a.user_id = pg_temp.u(409) and a.deleted_at is null
                     and e.reason = 'Cubre vacaciones' and e.new_values ->> 'valid_until' is not null),
  'la auditoría registra la fecha y el motivo');
select is(pg_temp.q(pg_temp.u(409), format('select core.has_permission(''recipes.view'', %L)::text', pg_temp.u(201))), 'true',
  'mientras vale, da sus permisos');
select isnt(pg_temp.q(pg_temp.u(403), format(
    'select roles -> 0 ->> ''valid_until'' from core.users_dashboard(p_user_id => %L)', pg_temp.u(409))), null,
  'la ficha recibe hasta cuándo vale');
-- Hoy es el primer día que se acepta; sin fecha, para siempre.
select is(pg_temp.save(403, 409, pg_temp.cook_until(pg_temp.ar_day(0))), 'applied: Cambios guardados.', 'hasta hoy se acepta');
select is(pg_temp.save(403, 409, jsonb_build_object(
    'roles_remove', (select jsonb_agg(id) from core.user_role_assignments where user_id = pg_temp.u(409) and deleted_at is null),
    'roles_add', jsonb_build_array(pg_temp.role_at('cook', 'restaurant', 101, 201)))), 'applied: Cambios guardados.',
  'sin fecha también');
select is((select count(*)::int from core.user_role_assignments
            where user_id = pg_temp.u(409) and deleted_at is null and valid_until is null), 1, 'y queda para siempre');
-- Un rol que ya venció: se lo corre al pasado sin los triggers (la vigencia solo se acorta y no antes de empezar).
set local session_replication_role = replica;
update core.user_role_assignments set valid_from = now() - interval '2 days', valid_until = now() - interval '1 minute'
 where user_id = pg_temp.u(409) and deleted_at is null;
set local session_replication_role = origin;
select is(pg_temp.q(pg_temp.u(409), format('select core.has_permission(''recipes.view'', %L)::text', pg_temp.u(201))), 'false',
  'vencido, no da permisos');

-- Quien no da roles, tampoco con fecha.
select alike(pg_temp.save(410, 409, pg_temp.cook_until(pg_temp.ar_day(5))), 'denied:%', 'el Auditor no da roles con fecha');

-- Un rol que espera aprobación lleva la fecha al pedido; si se aprueba cuando ya pasó, no se aplica.
select is(pg_temp.save(403, 406, jsonb_build_object('roles_add', jsonb_build_array(
    pg_temp.role_at('executive_chef', 'brand', 101) || jsonb_build_object('valid_until', pg_temp.ar_day(5))))),
  'pending_approval: Guardado. Un cambio de rol queda pendiente hasta que otra persona lo apruebe.', 'el rol sensible espera');
select isnt((select proposed_changes ->> 'valid_until' from workflow.approval_requests
              where status = 'pending' and proposed_changes ->> 'user_id' = pg_temp.u(406)::text
              order by created_at desc limit 1), null, 'y el pedido guarda la fecha');
-- Un pedido que se aprueba después de su fecha: se lo corre al pasado sin los triggers (un pedido no cambia).
set local session_replication_role = replica;
update workflow.approval_requests set proposed_changes = proposed_changes || jsonb_build_object('valid_until', now() - interval '1 hour')
 where status = 'pending' and proposed_changes ->> 'user_id' = pg_temp.u(406)::text;
set local session_replication_role = origin;
select pg_temp.q(pg_temp.u(402), format('select workflow.decide_approval(%L, ''approved'', ''Va bien así'')::text',
  (select id from workflow.approval_requests where status = 'pending' and proposed_changes ->> 'user_id' = pg_temp.u(406)::text
    order by created_at desc limit 1)));
select is((select count(*)::int from core.user_role_assignments a join core.roles r on r.id = a.role_id
            where a.user_id = pg_temp.u(406) and r.code = 'executive_chef' and a.deleted_at is null), 0,
  'aprobado cuando la fecha ya pasó, no se aplica');

select * from finish();
rollback;
