-- Fase 4, Prompt 5A (ADR-0077): la cola de ventas y lo que llega del POS. La cola encola sin repetir y respeta el
-- intervalo de la credencial (un rechazo también reinicia la espera); lo crudo se guarda tal cual y no se cambia; los
-- tickets no se duplican al pedir dos veces (caso 16) y el que llega tarde entra con su fecha de venta; un tipo de venta
-- nuevo entra sin canal y avisa una vez; la credencial inválida falla sin reintento y avisa; otro error reintenta a los
-- 5 min, 30 min y 2 h; «dato vencido» avisa una vez y se rearma; el guardado de la pestaña es un lote con motivo,
-- auditado, que revisa los permisos antes de cambiar nada.
-- Personas: 402 y 412 Dirección, 403 Director de Marca (Pastas), 404 Gerente (Centro 0201), 407 Controller,
-- 401 superadmin. Tienda del seed: «demo-pce» (fuente archivo) de Pastas Centro (201).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(76);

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
create function pg_temp.store() returns uuid language sql as $$
  select id from sales.pos_stores where store_code = 'demo-pce' and deleted_at is null
$$;
-- Una consulta lista para pedir (la única en cola).
create function pg_temp.req(p_table text, p_date date) returns uuid language sql as $$
  insert into sales.pos_sync_requests (group_id, restaurant_id, store_id, table_name, requested_date, next_attempt_at)
  values (pg_temp.u(1), pg_temp.u(201), pg_temp.store(), p_table::sales.pos_table, p_date, now() - interval '1 minute')
  returning id
$$;
-- La toma la función de sincronización (con el reloj libre).
create function pg_temp.take() returns uuid language plpgsql as $$
begin
  update sales.sync_clocks set last_request_at = now() - interval '1 hour' where source = 'file';
  return (sales.next_sync_request() ->> 'id')::uuid;
end
$$;
create function pg_temp.ticket(p_id text, p_sold text, p_tipo text, p_total numeric) returns jsonb language sql as $$
  select jsonb_build_object('ticketid', p_id, 'ticketdate', p_sold, 'uploaddate', '2026-12-02T01:05:00-03:00',
                            'tiponame', p_tipo, 'mesaname', 'Mesa 1', 'comensales', 2, 'total', p_total, 'factura', '')
$$;
create function pg_temp.notices(p_kind text) returns bigint language sql as $$
  select count(*) from core.notifications where kind = p_kind::core.notification_kind and read_at is null
$$;
create temporary table ids (k text primary key, id uuid);

-- 0. Quién llama a qué ------------------------------------------------------
select is((select array_agg(p.proname::text order by p.proname) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'sales' and has_function_privilege('service_role', p.oid, 'execute')),
          array['next_sync_request', 'record_sync_result', 'reprocess_raw'],
          'La clave de servidor solo toma consultas, registra resultados y reprocesa (el disparador y la cola no)');
select is((select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'sales' and has_function_privilege('anon', p.oid, 'execute')), 0::bigint,
          'Sin sesión no se llama a nada de ventas');
select is((select array_agg(jobname || ' ' || schedule order by jobname) from cron.job where jobname like 'grupo-lf-ventas-%'),
          array['grupo-lf-ventas-dia 5 * * * *', 'grupo-lf-ventas-disparar * * * * *', 'grupo-lf-ventas-mapeo 0 10 * * *',
                'grupo-lf-ventas-noche 0 6 * * *'],
          'Los trabajos: la noche a las 3 de la Argentina, el día cada hora, el disparador cada minuto y el aviso de productos sin plato a las 7 (ADR-0079)');

select tables_are('sales', array['pos_channel_map', 'pos_fiscal_docs', 'pos_mappings', 'pos_products', 'pos_raw_payloads',
                                  'pos_request_log', 'pos_shifts', 'pos_stores', 'pos_sync_requests', 'pos_ticket_lines',
                                  'pos_tickets', 'sync_clocks', 'sync_settings'], 'Las tablas de ventas');
select is((select count(*) from pg_class c join pg_namespace n on n.oid = c.relnamespace
            where n.nspname = 'sales' and c.relkind = 'r' and not c.relrowsecurity), 0::bigint,
          'Todas las tablas de ventas tienen RLS');
select is((select array_agg(c.relname::text order by c.relname) from pg_trigger t join pg_class c on c.oid = t.tgrelid
             join pg_namespace n on n.oid = c.relnamespace
            where n.nspname = 'sales' and t.tgname = 'log_change'),
          array['pos_channel_map', 'pos_mappings', 'pos_stores', 'sync_settings'],
          'Se audita la configuración (también el mapeo, ADR-0079); lo importado no, a propósito (ADR-0077: la traza es lo crudo)');
select is((select array_agg(c.relname::text order by c.relname) from pg_trigger t join pg_class c on c.oid = t.tgrelid
             join pg_namespace n on n.oid = c.relnamespace
            where n.nspname = 'sales' and t.tgname = 'reject_change'),
          array['pos_raw_payloads', 'pos_ticket_lines'], 'Lo crudo y los renglones de venta no se cambian ni se borran');

-- 1. La cola ----------------------------------------------------------------
update sales.sync_settings set interval_seconds = 60 where group_id = pg_temp.u(1);
update sales.sync_clocks set last_request_at = null;
select is(sales.enqueue_sync('night', pg_temp.u(1)), 5,
          'La corrida de la noche encola 5 consultas por local con tienda (turnos, tickets, ventas y fiscales de ayer, y productosweb; ADR-0079)');
select is(sales.enqueue_sync('night', pg_temp.u(1)), 0, 'Encolar de nuevo no repite lo que ya está pendiente');
select throws_ok($$select sales.enqueue_sync('mediodia')$$, '22023', null, 'Una corrida desconocida se rechaza');

insert into ids select 'first', (sales.next_sync_request() ->> 'id')::uuid;
select isnt((select id from ids where k = 'first'), null, 'Con el reloj libre, devuelve una consulta');
select is((select status::text from sales.pos_sync_requests where id = (select id from ids where k = 'first')), 'running',
          'La consulta queda «pedida»');
select ok((select last_request_at between now() and clock_timestamp() from sales.sync_clocks where source = 'file'),
          'El reloj de la credencial se pone en ahora (la hora real) ANTES de llamar');
select is((select last_request_at from sales.sync_clocks where source = 'taptapchef'), null,
          'Cada credencial tiene su reloj: las ventas de prueba no gastan el turno de TapTapChef');
select is(sales.next_sync_request(), '{"wait_seconds": 60}'::jsonb,
          'La siguiente espera el intervalo de la credencial (60 s)');
select is(sales.record_sync_result((select id from ids where k = 'first'), 'rate_limited', 429, null, 'Ratelimit superado')
            ->> 'status', 'queued', 'Un rechazo por límite vuelve a la cola');
select is((select attempts from sales.pos_sync_requests where id = (select id from ids where k = 'first')), 0,
          'El rechazo por límite no cuenta como falla');
select ok((select next_attempt_at > now() + interval '14 minutes' from sales.pos_sync_requests
            where id = (select id from ids where k = 'first')),
          'Y espera 15 minutos: si el POS corta antes de lo que contamos, no se insiste');
update sales.pos_sync_requests set next_attempt_at = now() where id = (select id from ids where k = 'first');
select is(sales.next_sync_request(), '{"wait_seconds": 60}'::jsonb,
          'Después de un rechazo, la espera vuelve a empezar desde la consulta rechazada');
update sales.sync_settings set interval_seconds = 10 where group_id = pg_temp.u(1);
select is(sales.next_sync_request(), '{"wait_seconds": 10}'::jsonb, 'Con la credencial de 10 s, espera 10 s');
select is(sales.record_sync_result((select id from ids where k = 'first'), 'ok', 200, '{"tickets": []}'::jsonb, null),
          '{"result": "ignored"}'::jsonb, 'El resultado de una consulta que no está pedida se ignora');

-- Lo demás de la cola, fuera: desde acá, una consulta por vez.
delete from sales.pos_sync_requests where status in ('queued', 'running');
select is(sales.next_sync_request(), '{"empty": true}'::jsonb, 'Sin nada en cola, avisa que está vacía');

insert into ids select 'stuck', pg_temp.req('turnos', '2026-12-01');
update sales.pos_sync_requests set status = 'running', started_at = now() - interval '11 minutes'
 where id = (select id from ids where k = 'stuck');
select is(sales.tidy_queue(), 1, 'Lo que quedó «pedido» más de 10 minutos (la función se cortó)');
select is((select status::text from sales.pos_sync_requests where id = (select id from ids where k = 'stuck')), 'queued',
          'vuelve a la cola, sin esperar a la corrida de la hora');
update sales.pos_stores set is_active = false where id = pg_temp.store();
select is(sales.next_sync_request(), '{"empty": true}'::jsonb, 'Lo pendiente de una tienda pausada no sale');
select is((select status::text || ' · ' || error_message from sales.pos_sync_requests
            where id = (select id from ids where k = 'stuck')),
          'failed · No se pidió: la tienda se dio de baja o se pausó, o el local cerró', 'y queda fallado con el motivo');
update sales.pos_stores set is_active = true where id = pg_temp.store();

-- 2. Lo que llega: crudo y tickets ------------------------------------------
insert into ids select 'r1', pg_temp.req('tickets', '2026-12-02');
select is(pg_temp.take(), (select id from ids where k = 'r1'), 'Toma la consulta de tickets');
select is(sales.record_sync_result((select id from ids where k = 'r1'), 'ok', 200,
            jsonb_build_object('tickets', jsonb_build_array(
              pg_temp.ticket('X-1', '2026-12-01T21:00:00-03:00', 'Salon', 30000),
              pg_temp.ticket('X-2', '2026-12-01T23:50:00-03:00', 'Salon', 20000),
              pg_temp.ticket('X-3', '2026-12-01T22:00:00-03:00', 'Rappi', 15000),
              jsonb_build_object('ticketid', '', 'ticketdate', '2026-12-01T22:00:00-03:00'),
              pg_temp.ticket('X-4', 'no es una fecha', 'Salon', 1000))), null),
          '{"result": "applied", "status": "done", "rows": 5, "skipped": 2}'::jsonb,
          'Una respuesta buena se guarda: 5 registros, 2 sin id o con una fecha que no se puede leer');
select is((select count(*) from sales.pos_raw_payloads where sync_request_id = (select id from ids where k = 'r1')), 1::bigint,
          'Lo crudo queda guardado, una vez');
select is((select payload -> 'tickets' -> 4 ->> 'ticketdate' from sales.pos_raw_payloads
            where sync_request_id = (select id from ids where k = 'r1')), 'no es una fecha',
          'Lo crudo es la respuesta tal cual, también lo que no se pudo leer');
select is((select count(*) from sales.pos_tickets where external_id like 'X-%'), 3::bigint,
          'Entran los 3 tickets que se pueden leer');
select is((select ticket_at from sales.pos_tickets where external_id = 'X-2'), '2026-12-01T23:50:00-03:00'::timestamptz,
          'El ticket que llega tarde (subido el 2, vendido el 1 a la noche) entra con su fecha de venta');
select is((select uploaded_at from sales.pos_tickets where external_id = 'X-2'), '2026-12-02T01:05:00-03:00'::timestamptz,
          'y guarda cuándo llegó a la nube del POS');
select is((select channel_id from sales.pos_tickets where external_id = 'X-1'), menu.base_channel(pg_temp.u(1)),
          'Un tipo de venta con equivalencia toma su canal');
select is((select channel_id from sales.pos_tickets where external_id = 'X-3'), null,
          'Un tipo de venta nuevo entra sin canal');
select is((select count(*) from sales.pos_channel_map where type_name = 'Rappi' and channel_id is null), 1::bigint,
          'y queda en las equivalencias, sin canal (nunca crea un canal)');
select is(pg_temp.notices('sales_unknown_channel'), 4::bigint,
          'y avisa a Dirección (2), al Director de Marca y al Controller');
select is((select array_agg(x order by x) from sales.recipients(pg_temp.u(201)) x),
          array[pg_temp.u(402), pg_temp.u(403), pg_temp.u(407), pg_temp.u(412)],
          'Los avisos de ventas de Pastas Centro van a Dirección, al Director de Marca y al Controller');

-- Caso 16: la misma fecha otra vez no duplica; si un ticket cambió, se actualiza.
insert into ids select 'r2', pg_temp.req('tickets', '2026-12-02');
select is(pg_temp.take(), (select id from ids where k = 'r2'), 'Toma la misma fecha otra vez');
select is(sales.record_sync_result((select id from ids where k = 'r2'), 'ok', 200,
            jsonb_build_object('tickets', jsonb_build_array(
              pg_temp.ticket('X-1', '2026-12-01T21:00:00-03:00', 'Salon', 30000),
              pg_temp.ticket('X-2', '2026-12-01T23:50:00-03:00', 'Salon', 22000),
              pg_temp.ticket('X-3', '2026-12-01T22:00:00-03:00', 'rappi', 15000))), null) ->> 'status',
          'done', 'La segunda respuesta también se guarda');
select is((select count(*) from sales.pos_tickets where external_id like 'X-%'), 3::bigint,
          'Pedir la misma fecha dos veces no duplica los tickets (caso 16)');
select is((select total_amount from sales.pos_tickets where external_id = 'X-2'), 22000::numeric,
          'Un ticket que cambió en el POS se actualiza');
select is((select raw_payload_id from sales.pos_tickets where external_id = 'X-2'),
          (select id from sales.pos_raw_payloads where sync_request_id = (select id from ids where k = 'r2')),
          'y apunta a la respuesta de la que salió');
select is(pg_temp.notices('sales_unknown_channel'), 4::bigint,
          'El tipo de venta sin canal avisa una sola vez (aunque cambien mayúsculas)');
select is((select count(*) from sales.pos_raw_payloads where store_id = pg_temp.store()), 3::bigint,
          'Lo crudo se suma: cada respuesta queda (la del seed y las 2 de la prueba)');

-- Lo crudo no se cambia ni se borra.
select throws_ok($$update sales.pos_raw_payloads set row_count = 0$$, '42501', null, 'Lo crudo no se cambia');
select throws_ok($$delete from sales.pos_raw_payloads$$, '42501', null, 'Lo crudo no se borra');
select is((select sales.reprocess_raw(id) from sales.pos_raw_payloads where sync_request_id = (select id from ids where k = 'r1')),
          2, 'Se puede reprocesar desde lo guardado, sin volver a pedir');
select is((select total_amount from sales.pos_tickets where external_id = 'X-2'), 20000::numeric,
          'y el reproceso deja los tickets como en esa respuesta');

-- 3. Cuando falla -----------------------------------------------------------
insert into ids select 'r3', pg_temp.req('ventas', '2026-12-02');
select is(pg_temp.take(), (select id from ids where k = 'r3'), 'Toma una consulta de ventas');
select is(sales.record_sync_result((select id from ids where k = 'r3'), 'unauthorized', 401, null, 'No autorizado') ->> 'status',
          'failed', 'La credencial inválida o el local no autorizado falla sin reintento');
select is(pg_temp.notices('sales_sync_failed'), 4::bigint, 'y avisa en la campana');
select is((select count(*) from purchasing.outbound_messages where source_table = 'sales_notices' and status = 'queued'),
          4::bigint, 'y por mail, por el despacho de ADR-0072');
insert into ids select 'r4', pg_temp.req('turnos', '2026-12-02');
select is(pg_temp.take(), (select id from ids where k = 'r4'), 'Toma otra consulta');
select is(sales.record_sync_result((select id from ids where k = 'r4'), 'no_credential', null, null, null) ->> 'status',
          'failed', 'Sin credencial cargada, también falla');
select is((select error_message from sales.pos_sync_requests where id = (select id from ids where k = 'r4')),
          'Sin credencial del POS cargada', 'con el motivo en palabras');
select is(pg_temp.notices('sales_sync_failed'), 4::bigint, 'El aviso de falla no se repite el mismo día');

insert into ids select 'r5', pg_temp.req('fiscales', '2026-12-02');
select is(pg_temp.take(), (select id from ids where k = 'r5'), 'Toma una consulta de fiscales');
select is(sales.record_sync_result((select id from ids where k = 'r5'), 'error', 500, null, 'Error interno') ->> 'status',
          'queued', 'Otro error vuelve a la cola');
select is((select next_attempt_at - now() from sales.pos_sync_requests where id = (select id from ids where k = 'r5')),
          interval '5 minutes', 'y se reintenta a los 5 minutos');
update sales.pos_sync_requests set next_attempt_at = now() - interval '1 minute' where id = (select id from ids where k = 'r5');
select is(pg_temp.take(), (select id from ids where k = 'r5'), 'segundo intento');
select lives_ok($$select sales.record_sync_result((select id from ids where k = 'r5'), 'error', 500, null, 'Error interno')$$,
                'segundo error');
select is((select next_attempt_at - now() from sales.pos_sync_requests where id = (select id from ids where k = 'r5')),
          interval '30 minutes', 'después, a los 30 minutos');
update sales.pos_sync_requests set next_attempt_at = now() - interval '1 minute' where id = (select id from ids where k = 'r5');
select is(pg_temp.take(), (select id from ids where k = 'r5'), 'tercer intento');
select lives_ok($$select sales.record_sync_result((select id from ids where k = 'r5'), 'error', 500, null, 'Error interno')$$,
                'tercer error');
update sales.pos_sync_requests set next_attempt_at = now() - interval '1 minute' where id = (select id from ids where k = 'r5');
select is(pg_temp.take(), (select id from ids where k = 'r5'), 'cuarto intento');
select is(sales.record_sync_result((select id from ids where k = 'r5'), 'error', 500, null, 'Error interno') ->> 'status',
          'failed', 'y al cuarto error, la consulta queda fallada');

-- 4. Dato vencido (decisión de Joaco: horas sin tickets NUEVOS, aunque el POS responda bien) ---------------
-- Los tickets y la tienda llegaron hace 30 horas (los triggers no dejan cambiar cuándo se creó: se apagan un momento).
set local session_replication_role = replica;
update sales.pos_tickets set created_at = now() - interval '30 hours' where store_id = pg_temp.store();
update sales.pos_stores set created_at = now() - interval '40 hours' where id = pg_temp.store();
set local session_replication_role = origin;
select is(sales.check_stale(), 1, 'Un local sin tickets nuevos en 24 horas se da por vencido');
select is(pg_temp.notices('sales_stale'), 4::bigint, 'y avisa a Dirección, al Director de Marca y al Controller');
select is(sales.check_stale(), 0, 'El aviso de vencido no se repite');
insert into ids select 'r6', pg_temp.req('tickets', '2026-12-03');
select is(pg_temp.take(), (select id from ids where k = 'r6'), 'El POS responde bien');
select lives_ok($$select sales.record_sync_result((select id from ids where k = 'r6'), 'ok', 200, '{"tickets": []}'::jsonb, null)$$,
                'pero sin tickets (el local dejó de subir ventas)');
select isnt((select stale_notified_at from sales.pos_stores where id = pg_temp.store()), null,
            'Una respuesta vacía no lo saca de vencido');
insert into ids select 'r7', pg_temp.req('tickets', '2026-12-03');
select is(pg_temp.take(), (select id from ids where k = 'r7'), 'Llegan tickets nuevos');
select lives_ok($$select sales.record_sync_result((select id from ids where k = 'r7'), 'ok', 200,
                  jsonb_build_object('tickets', jsonb_build_array(
                    pg_temp.ticket('X-9', '2026-12-02T21:00:00-03:00', 'Salon', 1000))), null)$$,
                'con una respuesta con un ticket que no estaba');
select is((select stale_notified_at from sales.pos_stores where id = pg_temp.store()), null,
          'y el local se rearma: si se vence otra vez, se vuelve a avisar');

select * from finish();
rollback;
