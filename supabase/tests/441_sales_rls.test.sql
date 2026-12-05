-- Fase 4, Prompt 5A (ADR-0077): quién ve las ventas y quién cambia la sincronización. sales.view lo tienen Dirección,
-- el Director de Marca (su marca), el Gerente (su local), el Chef, el Controller y el Auditor; Compras, el Jefe de
-- cocina y el Cocinero no ven nada. Lo crudo y el reloj no se leen desde la app, y nadie escribe directo en las
-- tablas. La pestaña (sync_overview) muestra solo los locales de la persona; el guardado (save_sync_settings) pide
-- menu.manage_policies para la sincronización y las equivalencias y sales.manage_stores (solo Dirección, decisión de
-- Joaco del 2026-12-03) para el ID de tienda, revisa todo antes de cambiar nada, rechaza el lote entero ante un dato inválido y queda auditado con su motivo.
-- Personas: 401 superadmin, 402 Dirección, 403 Director de Marca (Pastas: 201 y 202), 404 Gerente (201),
-- 405 Chef (Pastas), 406 Jefe de cocina (201), 407 Controller, 408 Compras, 409 Cocinero (201), 410 Auditor.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(49);

-- El historial de ventas del seed (Prompt 6, ADR-0080) es para la matriz: esta prueba arranca como antes de él, con
-- los 4 tickets de ayer de Pastas Centro.
set local session_replication_role = replica;
delete from menu.menu_engineering_results;
delete from menu.menu_engineering_runs;
delete from sales.pos_ticket_lines l using sales.pos_stores s
 where s.id = l.store_id and s.store_code = 'demo-pce' and l.ticket_ref not in ('T-1001', 'T-1002', 'T-1003', 'T-1004');
delete from sales.pos_tickets t using sales.pos_stores s
 where s.id = t.store_id and s.store_code = 'demo-pce' and t.external_id not in ('T-1001', 'T-1002', 'T-1003', 'T-1004');
delete from sales.pos_raw_payloads r using sales.pos_sync_requests q
 where q.id = r.sync_request_id and q.requested_date < sales.today() - 1;
delete from sales.pos_sync_requests q where q.requested_date < sales.today() - 1;
delete from sales.pos_channel_map where source = 'file' and type_name = 'PedidosYa';
delete from menu.menu_item_tags where menu_item_id = '00000000-0000-4000-8000-000000002019' and tag = 'flagship';
set local session_replication_role = origin;

-- El seed carga en demo-pce ventas ordenadas y mapeos de prueba (Prompt 5B), para las pantallas. Esta prueba arranca
-- sin ellos, con los 4 tickets de la 5A: se sacan dentro de esta transacción (que se deshace al final), con los
-- disparadores apagados porque lo importado es solo de inserción.
set local session_replication_role = replica;
delete from sales.pos_mappings m using sales.pos_products p, sales.pos_stores s
 where p.id = m.pos_product_id and s.id = p.store_id and s.store_code = 'demo-pce';
delete from sales.pos_ticket_lines l using sales.pos_stores s where s.id = l.store_id and s.store_code = 'demo-pce';
delete from sales.pos_fiscal_docs f using sales.pos_stores s where s.id = f.store_id and s.store_code = 'demo-pce';
delete from sales.pos_shifts h using sales.pos_stores s where s.id = h.store_id and s.store_code = 'demo-pce';
delete from sales.pos_products p using sales.pos_stores s where s.id = p.store_id and s.store_code = 'demo-pce';
delete from sales.pos_raw_payloads r using sales.pos_stores s
 where s.id = r.store_id and s.store_code = 'demo-pce' and r.table_name <> 'tickets';
delete from sales.pos_sync_requests q using sales.pos_stores s
 where s.id = q.store_id and s.store_code = 'demo-pce' and q.table_name <> 'tickets';
update sales.pos_tickets t set shift_ref = null from sales.pos_stores s
 where s.id = t.store_id and s.store_code = 'demo-pce';
set local session_replication_role = origin;

create function pg_temp.u(p_n int) returns uuid language sql as $$
  select format('00000000-0000-4000-8000-%s', lpad(p_n::text, 12, '0'))::uuid
$$;
grant execute on function pg_temp.u(int) to authenticated;
create function pg_temp.q(p_user int, p_sql text)
returns text
language plpgsql
as $$
declare
  v text;
begin
  perform set_config('request.jwt.claims',
                     json_build_object('sub', pg_temp.u(p_user), 'role', 'authenticated', 'aal', 'aal2')::text, true);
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
-- Guarda como una persona y devuelve el resultado, sin el id del evento de seguridad del rechazo (o 'ERROR <código>').
create function pg_temp.save(p_user int, p_changes jsonb, p_reason text default 'Prueba de ventas') returns text
language sql as $$
  select case when v like 'ERROR%' then v else (v::jsonb - 'security_event_id')::text end
    from pg_temp.q(p_user, format('select sales.save_sync_settings(%L, %L::jsonb, %L)::text',
                                  pg_temp.u(1), p_changes, p_reason)) v
$$;

-- Una tienda y un ticket en Demo Parrilla Centro (203, otra marca), para ver los alcances.
do $$
declare
  v_store uuid;
  v_req   uuid;
  v_raw   uuid;
begin
  perform core.set_change_context('Prueba de ventas', 'maintenance');
  insert into sales.pos_stores (group_id, restaurant_id, source, store_code)
  values (pg_temp.u(1), pg_temp.u(203), 'file', 'demo-par') returning id into v_store;
  insert into sales.pos_sync_requests (group_id, restaurant_id, store_id, table_name, requested_date, status,
                                       finished_at, row_count)
  values (pg_temp.u(1), pg_temp.u(203), v_store, 'tickets', '2026-12-02', 'done', now(), 1) returning id into v_req;
  insert into sales.pos_raw_payloads (group_id, sync_request_id, store_id, table_name, requested_date, payload, row_count)
  values (pg_temp.u(1), v_req, v_store, 'tickets', '2026-12-02',
          '{"tickets": [{"ticketid": "P-1", "ticketdate": "2026-12-01T21:00:00-03:00", "tiponame": "Salon", "total": 1}]}',
          1) returning id into v_raw;
  perform sales.normalize_tickets(v_raw);
end
$$;

-- 1. Quién ve qué -----------------------------------------------------------
select is(pg_temp.q(402, 'select count(*) from sales.pos_tickets'), '5', 'Dirección ve los tickets de todos los locales');
select is(pg_temp.q(410, 'select count(*) from sales.pos_tickets'), '5', 'El Auditor ve todos');
select is(pg_temp.q(407, 'select count(*) from sales.pos_tickets'), '5', 'El Controller ve todos');
select is(pg_temp.q(403, 'select count(*) from sales.pos_tickets'), '4', 'El Director de Marca ve solo los de su marca');
select is(pg_temp.q(405, 'select count(*) from sales.pos_tickets'), '4', 'El Chef de la marca ve los de su marca');
select is(pg_temp.q(404, 'select count(*) from sales.pos_tickets'), '4', 'El Gerente ve solo los de su local');
select is(pg_temp.q(408, 'select count(*) from sales.pos_tickets'), '0', 'Compras no ve ventas');
select is(pg_temp.q(406, 'select count(*) from sales.pos_tickets'), '0', 'El Jefe de cocina no ve ventas');
select is(pg_temp.q(409, 'select count(*) from sales.pos_tickets'), '0', 'El Cocinero no ve ventas');
select is(pg_temp.q(404, 'select count(*) from sales.pos_stores'), '1', 'El Gerente ve la tienda de su local, no la de otro');
select is(pg_temp.q(404, 'select count(*) from sales.pos_sync_requests'), '1',
          'El Gerente ve la cola de su local, no la de otro');
select is(pg_temp.q(409, 'select count(*) from sales.pos_sync_requests'), '0', 'El Cocinero no ve la cola');
select is(pg_temp.q(408, 'select count(*) from sales.sync_settings'), '0', 'Compras no ve la configuración');
select is(pg_temp.q(402, 'select count(*) from sales.sync_settings'), '1', 'Dirección ve la configuración de su grupo');
select is(pg_temp.q(408, 'select count(*) from sales.pos_channel_map'), '0', 'Compras no ve las equivalencias');
select is(pg_temp.q(404, 'select count(*) from sales.pos_channel_map'), '2', 'El Gerente ve las equivalencias del grupo');
select is(pg_temp.q(402, 'select count(*) from sales.pos_raw_payloads'), 'ERROR 42501',
          'Lo crudo no se lee desde la app, ni Dirección');
select is(pg_temp.q(401, 'select count(*) from sales.sync_clocks'), 'ERROR 42501', 'El reloj tampoco, ni el superadmin');
select is(pg_temp.q(402, $$select sales.next_sync_request()::text$$), 'ERROR 42501',
          'Nadie desde la app toma consultas de la cola');
select is(pg_temp.q(402, $$select sales.record_sync_result(gen_random_uuid(), 'ok')::text$$), 'ERROR 42501',
          'ni registra resultados');
select is(pg_temp.q(402, $$select sales.enqueue_sync('night')::text$$), 'ERROR 42501', 'ni encola');
select is(pg_temp.q(402, $$update sales.sync_settings set interval_seconds = 10 returning 1$$), 'ERROR 42501',
          'Nadie cambia la configuración directo en la tabla');
select is(pg_temp.q(402, $$update sales.pos_tickets set total_amount = 0 returning 1$$), 'ERROR 42501',
          'ni los tickets');

-- 2. La pestaña -------------------------------------------------------------
select is(pg_temp.q(408, format('select sales.sync_overview(%L)::text', pg_temp.u(1))), null,
          'Compras no ve la pestaña Ventas');
select is(pg_temp.q(404, format($$select jsonb_array_length(sales.sync_overview(%L) -> 'stores')$$, pg_temp.u(1))), '1',
          'El Gerente ve solo su local');
select is(pg_temp.q(404, format($$select sales.sync_overview(%L) ->> 'can_edit_settings'$$, pg_temp.u(1))), 'false',
          'y no cambia la sincronización');
select is(pg_temp.q(404, format($$select sales.sync_overview(%L) -> 'stores' -> 0 ->> 'can_edit'$$, pg_temp.u(1))), 'false',
          'ni el ID de tienda (lo carga Dirección)');
select is(pg_temp.q(403, format($$select sales.sync_overview(%L) ->> 'can_edit_stores'$$, pg_temp.u(1))), 'false',
          'El Director de Marca ve el ID de tienda pero no lo cambia');
select is(pg_temp.q(402, format($$select sales.sync_overview(%L) ->> 'can_edit_stores'$$, pg_temp.u(1))), 'true',
          'Dirección carga el ID de tienda');
select is(pg_temp.q(407, format($$select jsonb_array_length(sales.sync_overview(%L) -> 'stores')$$, pg_temp.u(1))), '4',
          'El Controller ve los 4 locales');
select is(pg_temp.q(407, format($$select sales.sync_overview(%L) ->> 'can_edit_settings'$$, pg_temp.u(1))), 'true',
          'y cambia la sincronización');
select is(pg_temp.q(407, format($$select string_agg(x ->> 'status', ',' order by x ->> 'name') from jsonb_array_elements(sales.sync_overview(%L) -> 'stores') x$$, pg_temp.u(1))),
          'no_store,ok,ok,no_store',
          'Cada local con su estado: sin tienda (Café y Pastas Norte) o al día (Parrilla y Pastas Centro)');

-- 3. El guardado ------------------------------------------------------------
select is(pg_temp.save(404, '{"settings": {"interval_seconds": 10}}'), '{"result": "denied", "message": "No tenés permiso para cambiar la sincronización ni las equivalencias de canal."}',
          'El Gerente no cambia la sincronización');
select is(pg_temp.save(404, jsonb_build_object('stores', jsonb_build_array(
            jsonb_build_object('restaurant_id', pg_temp.u(203), 'store_code', 'otro')))),
          '{"result": "denied", "message": "No tenés permiso para cambiar el ID de tienda de los locales."}',
          'ni el ID de tienda');
select is(pg_temp.save(407, jsonb_build_object('settings', jsonb_build_object('interval_seconds', 10),
                                               'stores', jsonb_build_array(jsonb_build_object(
                                                 'restaurant_id', pg_temp.u(201), 'store_code', 'otro')))),
          '{"result": "denied", "message": "No tenés permiso para cambiar el ID de tienda de los locales."}',
          'El Controller no carga ID de tienda (lo carga Dirección)');
select is((select interval_seconds from sales.sync_settings where group_id = pg_temp.u(1)), 60,
          'y un lote rechazado no guarda nada: la sincronización sigue en 60 s');
select is(pg_temp.save(407, '{"settings": {"interval_seconds": 10}}', ' '), 'ERROR 22023', 'Sin motivo no se guarda');
select is(pg_temp.save(407, '{"settings": {"interval_seconds": 30}}'), 'ERROR 22023',
          'Un intervalo que no es 10 ni 60 se rechaza');
select is(pg_temp.save(407, jsonb_build_object(
            'settings', jsonb_build_object('interval_seconds', 10, 'day_every_hours', 0),
            'channel_map', (select jsonb_agg(jsonb_build_object('id', m.id, 'channel_id', menu.base_channel(pg_temp.u(1))))
                              from sales.pos_channel_map m where m.type_name = 'Delivery')),
            'La credencial nueva es de 10 s'),
          '{"result": "applied", "changes": 2}', 'El Controller cambia la sincronización y la equivalencia de Delivery');
select is((select reason from audit.audit_events where table_schema = 'sales' and table_name = 'sync_settings'
            and action = 'update' order by sequence_number desc limit 1), 'La credencial nueva es de 10 s',
          'El cambio de la sincronización queda auditado con su motivo');
select is((select reason from audit.audit_events where table_schema = 'sales' and table_name = 'pos_channel_map'
            and action = 'update' order by sequence_number desc limit 1), 'La credencial nueva es de 10 s',
          'y el de la equivalencia también');
select is(pg_temp.save(403, jsonb_build_object('stores', jsonb_build_array(
            jsonb_build_object('restaurant_id', pg_temp.u(202), 'store_code', 'pno-1')))),
          '{"result": "denied", "message": "No tenés permiso para cambiar el ID de tienda de los locales."}',
          'El Director de Marca no carga el ID de tienda, ni de su marca');
select is((select count(*) from sales.pos_tickets where type_name = 'Delivery' and channel_id is null), 0::bigint,
          'Los tickets de Delivery ya llegados toman el canal');
select is(pg_temp.save(402, jsonb_build_object('stores', jsonb_build_array(
            jsonb_build_object('restaurant_id', pg_temp.u(202), 'store_code', 'pno-1'),
            jsonb_build_object('restaurant_id', pg_temp.u(201), 'store_code', 'mal código')))),
          'ERROR 22023', 'Un ID de tienda con espacios se rechaza');
select is((select count(*) from sales.pos_stores where restaurant_id = pg_temp.u(202)), 0::bigint,
          'y el lote entero no se guarda (Pastas Norte sigue sin tienda)');
select is(pg_temp.save(402, jsonb_build_object('stores', jsonb_build_array(
            jsonb_build_object('restaurant_id', pg_temp.u(202), 'store_code', 'pno-1'),
            jsonb_build_object('restaurant_id', pg_temp.u(201), 'store_code', ''))), 'Alta de la tienda de Pastas Norte'),
          '{"result": "applied", "changes": 2}', 'Dirección carga el ID de Pastas Norte y saca el de Centro');
select is((select reason from audit.audit_events where table_schema = 'sales' and table_name = 'pos_stores'
            and action = 'insert' order by sequence_number desc limit 1), 'Alta de la tienda de Pastas Norte',
          'El alta de la tienda queda auditada con su motivo');
select is((select format('%s/%s', count(*) filter (where deleted_at is null), count(*) filter (where deleted_at is not null))
             from sales.pos_stores where restaurant_id = pg_temp.u(201)), '0/1',
          'La tienda sin ID se da de baja, con su historia');
select is(pg_temp.save(402, jsonb_build_object('stores', jsonb_build_array(
            jsonb_build_object('restaurant_id', pg_temp.u(201), 'store_code', 'pno-1')))),
          'ERROR 23505', 'Un ID de tienda que ya es de otro local se rechaza');

select * from finish();
rollback;
