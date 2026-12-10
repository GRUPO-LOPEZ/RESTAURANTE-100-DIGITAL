-- S6 de la revisión de Soy (ADR-0085): motivos que se entienden en todo el sistema (core.is_meaningful_text, que
-- controla core.set_change_context con origen manual) y comentarios en los pedidos de aprobación.
-- Personas del seed: ...0402 Dirección General, ...0403 directora de Demo Pastas (...101), ...0406 jefe de cocina y
-- ...0409 cocinera de ...201.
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

-- La regla: los mismos casos que tests/unit/meaningful-text.test.ts.
select is(array(select core.is_meaningful_text(t) from unnest(array['Vacaciones', 'Cubre vacaciones', 'Cambio de proveedor',
            'OC duplicada', 'Precio nuevo', 'Envío según pedido', 'Ñandú']) t), array[true, true, true, true, true, true, false], 'los motivos que se entienden pasan');
select is(array(select core.is_meaningful_text(t) from unnest(array['jhjh', '...', 'asd', 'xx xx', 'a e', '12345', 'ok',
            'Error']) t), array[false, false, false, false, false, false, false, false], 'la basura no');
select throws_ok($$ select core.set_change_context('jhjh', 'manual') $$, '22023',
  'Escribí un motivo que se entienda (por ejemplo, «Cambio de proveedor»).', 'una persona no puede guardar con «jhjh»');
select lives_ok($$ select core.set_change_context('Carga', 'seed') $$, 'los orígenes del sistema llevan sus textos fijos');
select alike(pg_temp.save(403, 409, jsonb_build_object('profile', jsonb_build_object('job_title', 'Cocinera')), '...'),
  'ERROR Escribí un motivo que se entienda%', 'la ficha de una persona tampoco se guarda con «...»');

-- Un pedido pendiente: la directora pide un rol que aprueba para el jefe de cocina.
select is(pg_temp.save(403, 406, jsonb_build_object('roles_add', jsonb_build_array(pg_temp.role_at('executive_chef', 'brand', 101)))),
  'pending_approval: Guardado. Un cambio de rol queda pendiente hasta que otra persona lo apruebe.', 'hay un pedido pendiente');
create function pg_temp.req() returns uuid language sql as $$
  select r.id from workflow.approval_requests r
   where r.status = 'pending' and r.subject_user_id = pg_temp.u(406) and r.requested_by = pg_temp.u(403)
   order by r.created_at desc limit 1
$$;
create function pg_temp.comment(p_user int, p_body text) returns text language sql as $$
  select pg_temp.q(pg_temp.u(p_user), format('select workflow.comment_approval(%L, %L) ->> ''result''', pg_temp.req(), p_body))
$$;

select is(pg_temp.comment(402, 'Antes de aprobar, confirmá el horario'), 'applied', 'Dirección comenta el pedido');
select is((select status::text from workflow.approval_requests where id = pg_temp.req()), 'pending', 'y el pedido sigue pendiente');
select ok(exists (select 1 from core.notifications where recipient_user_id = pg_temp.u(403) and kind = 'approval_commented'
                   and request_id = pg_temp.req()), 'quien lo pidió recibe el aviso');
select ok(exists (select 1 from audit.audit_events where table_name = 'approval_comments'
                   and actor_user_id = pg_temp.u(402) and reason = 'Antes de aprobar, confirmá el horario'),
  'el comentario queda en la auditoría');
select is(pg_temp.q(pg_temp.u(403), format('select count(*)::text from workflow.approval_comments where request_id = %L', pg_temp.req())),
  '1', 'quien pidió ve el comentario');
select is(pg_temp.q(pg_temp.u(409), format('select count(*)::text from workflow.approval_comments where request_id = %L', pg_temp.req())),
  '0', 'la cocinera no ve el pedido ni sus comentarios');
select is(pg_temp.comment(409, 'Yo también opino sobre esto'), 'denied', 'ni lo puede comentar');
select alike(pg_temp.comment(402, 'jhjh'), 'ERROR Escribí un motivo que se entienda%', 'un comentario basura se rechaza');
select throws_ok(format('update workflow.approval_comments set body = ''Otro texto'' where request_id = %L', pg_temp.req()),
  '42501', 'Un comentario de aprobación no se cambia ni se borra.', 'un comentario no se cambia');
select alike(pg_temp.q(pg_temp.u(402), format('select workflow.decide_approval(%L, ''rejected'', ''...'') ->> ''result''', pg_temp.req())),
  'ERROR Escribí un motivo que se entienda%', 'rechazar con «...» tampoco');
select is(pg_temp.q(pg_temp.u(402), format('select workflow.decide_approval(%L, ''rejected'', ''Falta el horario'') ->> ''result''', pg_temp.req())),
  'rejected', 'con un motivo real, sí');

select * from finish();
rollback;
