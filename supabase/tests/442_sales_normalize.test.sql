-- Fase 4, Prompt 5B (ADR-0079): ordenar desde lo crudo. Productos (de la carta web, que llega como «productos», y de
-- los renglones), renglones de venta (uno por bodyid, solo de inserción; caso 16), tickets con su turno, turnos
-- controlados contra sus tickets (el que no cierra se vuelve a pedir una sola vez), comprobantes sin datos del
-- cliente y notas de crédito que anulan sin tocar los renglones (caso 12; la del ticket que todavía no llegó espera).
-- La cola: la noche antes que el turno y el turno antes que el día; lo del día solo si sobran más de 10 consultas del
-- tope; el tope se cuenta en las últimas 24 horas.
-- Tienda del seed: «demo-pce» (fuente archivo) de Pastas Centro (201). Sin sesiones: todo lo corre la clave de servidor.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(50);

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
-- Una fecha y hora de la Argentina, a p_days días de hoy.
create function pg_temp.at(p_days int, p_hhmm text) returns text language sql as $$
  select to_char(sales.today() + p_days, 'YYYY-MM-DD') || 'T' || p_hhmm || ':00-03:00'
$$;
-- Una consulta en cola (lista para pedir).
create function pg_temp.req(p_table text, p_date date, p_priority int default 3) returns uuid language sql as $$
  insert into sales.pos_sync_requests (group_id, restaurant_id, store_id, table_name, requested_date, priority,
                                       next_attempt_at)
  values (pg_temp.u(1), pg_temp.u(201), pg_temp.store(), p_table::sales.pos_table,
          case when p_table = 'productosweb' then null else p_date end, p_priority, now() - interval '1 minute')
  returning id
$$;
-- La función de sincronización toma la siguiente (con el reloj libre).
create function pg_temp.take() returns uuid language plpgsql as $$
begin
  update sales.sync_clocks set last_request_at = now() - interval '1 hour' where source = 'file';
  return (sales.next_sync_request() ->> 'id')::uuid;
end
$$;
-- Pedir una tabla y que llegue esta respuesta.
create function pg_temp.load(p_table text, p_payload jsonb) returns jsonb language plpgsql as $$
declare
  v uuid;
begin
  perform pg_temp.req(p_table, sales.today() - 1);
  v := pg_temp.take();
  return sales.record_sync_result(v, 'ok', 200, p_payload, null);
end
$$;
-- Un renglón de venta como lo manda TapTapChef. Se vendió ayer a la hora dada (o p_days días atrás) y subió hoy.
create function pg_temp.line(p_body text, p_ticket text, p_code text, p_name text, p_qty numeric, p_unit numeric,
                             p_shift text default 'T1', p_days int default -1, p_rubro text default 'Pastas')
returns jsonb language sql as $$
  select jsonb_build_object('groupid', 'demo-pce', 'bodyid', p_body, 'headid', 'H-' || p_ticket, 'ticketid', p_ticket,
                            'turnoid', p_shift, 'orderdate', pg_temp.at(p_days, '21:30'),
                            'uploaddate', pg_temp.at(0, '01:05'), 'tiponame', 'salon', 'mesaname', 'Mesa 3',
                            'productocode', p_code, 'productoname', p_name, 'rubroname', p_rubro, 'cantidad', p_qty,
                            'unitario', p_unit, 'total', p_qty * p_unit, 'tienda', 'demo-pce')
$$;
create function pg_temp.ticket(p_id text, p_total numeric, p_shift text) returns jsonb language sql as $$
  select jsonb_build_object('ticketid', p_id, 'ticketdate', pg_temp.at(-1, '21:30'), 'uploaddate', pg_temp.at(0, '01:05'),
                            'tiponame', 'salon', 'mesaname', 'Mesa 3', 'comensales', 2, 'total', p_total,
                            'factura', '', 'turnoid', p_shift)
$$;
create function pg_temp.fiscal(p_type text, p_number text, p_ticket text, p_total numeric) returns jsonb
language sql as $$
  select jsonb_build_object('groupid', 'demo-pce', 'codigocte', p_type, 'factura', p_number, 'ticketid', p_ticket,
                            'turnoid', 'T1', 'fiscaldate', pg_temp.at(-1, '23:00'), 'uploaddate', pg_temp.at(0, '01:05'),
                            'micuit', '30000000007', 'cuit', '20000000001', 'razonsocial', 'Cliente de prueba',
                            'totalneto', round(p_total / 1.21, 2), 'totaliva', p_total - round(p_total / 1.21, 2),
                            'total', p_total, 'cae', '70000000000001', 'caefecha', to_char(sales.today() + 9, 'YYYY-MM-DD'))
$$;
create function pg_temp.lines(p_ticket text) returns bigint language sql as $$
  select count(*) from sales.pos_ticket_lines where store_id = pg_temp.store() and ticket_ref = p_ticket
$$;
create function pg_temp.net(p_ticket text) returns numeric language sql as $$
  select coalesce(sum(charged_amount), 0) from sales.pos_ticket_lines where store_id = pg_temp.store() and ticket_ref = p_ticket
$$;
create function pg_temp.shift(p_id text) returns text language sql as $$
  select check_status from sales.pos_shifts where store_id = pg_temp.store() and external_id = p_id
$$;
update sales.sync_settings set interval_seconds = 10 where group_id = pg_temp.u(1);

-- 1. Productos de la carta web --------------------------------------------
select is(pg_temp.load('productosweb', jsonb_build_object('productos', jsonb_build_array(
            jsonb_build_object('rubro', 'Pastas', 'codigo', 'P1', 'name', 'Spaghetti fileto', 'price', 12000, 'price2', 0,
                               'comments', '', 'enabled', true, 'ventasinprecio', false),
            jsonb_build_object('rubro', 'Pastas', 'codigo', 'P2', 'name', 'Ñoquis', 'price', 11000, 'price2', 0,
                               'comments', '', 'enabled', true, 'ventasinprecio', false)))) ->> 'rows',
          '2', 'productosweb llega como «productos»: se cuentan sus registros (en la 5A daba 0)');
select is((select count(*) from sales.pos_products where store_id = pg_temp.store() and in_catalog), 2::bigint,
          'Los productos de la carta web entran, uno por código');
select is((select list_price from sales.pos_products where store_id = pg_temp.store() and external_id = 'P1'),
          12000::numeric, 'Con su precio de la carta web');

-- 2. Renglones de venta ----------------------------------------------------
create temporary table sold as
  select jsonb_build_object('ventas', jsonb_build_array(
           pg_temp.line('B-1', 'V-1', 'P1', 'SPAGHETTI FILETO', 2, 12000),
           pg_temp.line('B-2', 'V-1', 'P3', 'Tiramisú', 1, 5000, 'T1', -1, 'Postres'),
           pg_temp.line('B-3', 'V-1', 'P9', 'Descuento 10 %', 1, -2900, 'T1', -1, 'Descuentos'),
           pg_temp.line('B-4', 'V-2', 'P2', 'Ñoquis', 1, 11000),
           pg_temp.line('B-5', 'V-3', 'P2', 'Ñoquis', 1, 5000, 'T2', -3))) as payload;
select is(pg_temp.load('ventas', (select payload from sold)) ->> 'rows', '5', 'Llegan 5 renglones');
select is((select count(*) from sales.pos_ticket_lines where store_id = pg_temp.store()), 5::bigint,
          'Entran los 5, uno por bodyid');
select is((select pos_name || ' · ' || in_catalog::text || ' · ' || pos_category from sales.pos_products
            where store_id = pg_temp.store() and external_id = 'P3'),
          'Tiramisú · false · Postres', 'Un producto que no está en la carta web se crea desde el renglón');
select is((select is_adjustment from sales.pos_ticket_lines where store_id = pg_temp.store() and external_id = 'B-3'),
          true, 'Un renglón con precio negativo es un descuento o ajuste: no se mapea');
select is((select ordered_at from sales.pos_ticket_lines where store_id = pg_temp.store() and external_id = 'B-5'),
          pg_temp.at(-3, '21:30')::timestamptz, 'La venta que se subió tarde entra con su fecha de pedido');
select is((select pos_name from sales.pos_products where store_id = pg_temp.store() and external_id = 'P1'),
          'Spaghetti fileto', 'El nombre de la carta web manda sobre el del renglón');
select lives_ok($$select pg_temp.load('ventas', (select payload from sold))$$, 'Pedir el mismo día otra vez');
select is((select count(*) from sales.pos_ticket_lines where store_id = pg_temp.store()), 5::bigint,
          'Caso 16: el mismo renglón dos veces entra una sola');
select throws_ok($$update sales.pos_ticket_lines set quantity = 3 where external_id = 'B-1'$$, '42501', null,
                 'Un renglón no se cambia');
select throws_ok($$delete from sales.pos_ticket_lines where external_id = 'B-1'$$, '42501', null,
                 'Un renglón no se borra');

-- 3. Tickets y turnos ------------------------------------------------------
select lives_ok($$select pg_temp.load('tickets', jsonb_build_object('tickets', jsonb_build_array(
                   pg_temp.ticket('V-1', 26100, 'T1'), pg_temp.ticket('V-2', 11000, 'T1'),
                   pg_temp.ticket('V-3', 5000, 'T2'))))$$, 'Llegan los tickets con su turno');
select is((select shift_ref from sales.pos_tickets where store_id = pg_temp.store() and external_id = 'V-1'), 'T1',
          'El ticket guarda su turno (turnoid)');
select lives_ok($$select pg_temp.load('turnos', jsonb_build_object('turnos', jsonb_build_array(
                   jsonb_build_object('turnoid', 'T1', 'desde', pg_temp.at(-1, '19:00'), 'hasta', pg_temp.at(-1, '23:59'),
                                      'uploaddate', pg_temp.at(0, '01:05'),
                                      'info', jsonb_build_object('sales', jsonb_build_object('totalmonto', 37100, 'salonseats', 5))),
                   jsonb_build_object('turnoid', 'T2', 'desde', pg_temp.at(-3, '19:00'), 'hasta', pg_temp.at(-3, '23:59'),
                                      'uploaddate', pg_temp.at(0, '01:05'),
                                      'info', jsonb_build_object('sales', jsonb_build_object('totalmonto', 50000, 'salonseats', 9))))))$$,
                'Llegan los turnos');
select is((select report_total_amount || ' · ' || report_covers || ' · ' || check_status from sales.pos_shifts
            where store_id = pg_temp.store() and external_id = 'T1'),
          '37100.0000 · 5 · pending', 'El turno guarda el total y los cubiertos de su informe, para controlar');
select is(sales.check_shifts(), 2, 'Sin nada pendiente de la tienda, se controlan los dos turnos');
select is(pg_temp.shift('T1'), 'ok', 'El turno cuyos tickets suman el informe cierra');
select is(pg_temp.shift('T2'), 'rechecking', 'El que no cierra se vuelve a pedir');
select is((select array_agg(table_name::text || ' ' || priority order by table_name) from sales.pos_sync_requests
            where store_id = pg_temp.store() and shift_ref = 'T2' and status = 'queued'),
          array['tickets 2', 'ventas 2'], 'Se piden tickets y ventas de ese turno, con prioridad 2');
select is(sales.check_shifts(), 0, 'Mientras haya consultas pendientes de la tienda, no se controla');
update sales.pos_sync_requests set status = 'done', finished_at = now() where shift_ref = 'T2' and status = 'queued';
select is(sales.check_shifts(), 1, 'Cuando llegaron, se controla otra vez');
select is(pg_temp.shift('T2'), 'mismatch', 'Si sigue sin cerrar, queda «no cierra» (una sola vez)');
select is(sales.check_shifts(), 0, 'Un turno que no cierra no se vuelve a pedir');

-- 4. Comprobantes y notas de crédito (caso 12) -----------------------------
create temporary table docs as
  select jsonb_build_object('fiscales', jsonb_build_array(
           pg_temp.fiscal('FCB', '0003-00000101', 'V-1', 26100),
           pg_temp.fiscal('NCB', '0003-00000007', 'V-2', -11000),
           pg_temp.fiscal('NCB', '0003-00000008', 'V-1', -5000),
           pg_temp.fiscal('NCB', '0003-00000009', 'V-9', -3000))) as payload;
select lives_ok($$select pg_temp.load('fiscales', (select payload from docs))$$, 'Llegan los comprobantes');
select is((select count(*) from sales.pos_fiscal_docs where store_id = pg_temp.store()), 4::bigint,
          'Uno por tipo y número');
select hasnt_column('sales', 'pos_fiscal_docs', 'cuit', 'El CUIT del cliente no se ordena (queda en lo crudo)');
select hasnt_column('sales', 'pos_fiscal_docs', 'razonsocial', 'Ni la razón social');
select is((select apply_result from sales.pos_fiscal_docs where store_id = pg_temp.store() and invoice_ref = '0003-00000007'),
          'voided', 'La nota de crédito por el ticket entero lo anula');
select is((select charged_amount || ' · ' || (ordered_at = pg_temp.at(-1, '21:30')::timestamptz)::text
             from sales.pos_ticket_lines where store_id = pg_temp.store() and ticket_ref = 'V-2' and voids_id is not null),
          '-11000.0000 · true', 'Con un renglón que anula al original, con su misma fecha');
select is((select charged_amount from sales.pos_ticket_lines where store_id = pg_temp.store() and external_id = 'B-4'),
          11000::numeric, 'El renglón original no se toca');
select is(pg_temp.net('V-2'), 0::numeric, 'La venta neta del ticket anulado es 0');
select is((select l.charged_amount || ' · ' || l.is_adjustment::text || ' · ' || p.external_id
             from sales.pos_ticket_lines l join sales.pos_products p on p.id = l.pos_product_id
            where l.store_id = pg_temp.store() and l.ticket_ref = 'V-1' and l.fiscal_doc_id is not null),
          '-5000.0000 · true · __NC__', 'Una nota de crédito parcial queda como un ajuste negativo del ticket');
select is((select applied_at from sales.pos_fiscal_docs where store_id = pg_temp.store() and invoice_ref = '0003-00000009'),
          null, 'La nota de un ticket que todavía no llegó espera');
select lives_ok($$select pg_temp.load('ventas', jsonb_build_object('ventas', jsonb_build_array(
                   pg_temp.line('B-9', 'V-9', 'P2', 'Ñoquis', 1, 3000))))$$, 'Llega el ticket de esa nota');
select is((select apply_result from sales.pos_fiscal_docs where store_id = pg_temp.store() and invoice_ref = '0003-00000009'),
          'voided', 'Y la nota se aplica');
select lives_ok($$select pg_temp.load('fiscales', (select payload from docs))$$, 'Pedir los comprobantes otra vez');
select is((select count(*) from sales.pos_ticket_lines where store_id = pg_temp.store() and fiscal_doc_id is not null),
          3::bigint, 'Una nota ya aplicada no se vuelve a aplicar');

-- 5. La cola: prioridad y tope diario -------------------------------------
delete from sales.pos_sync_requests where status in ('queued', 'running');
delete from sales.pos_request_log;
update sales.sync_clocks set daily_limit = 12 where source = 'file';
create temporary table ids (k text primary key, id uuid);
insert into ids values ('day', pg_temp.req('tickets', sales.today(), 3));
insert into ids values ('night', pg_temp.req('turnos', sales.today() - 1, 1));
select is(pg_temp.take(), (select id from ids where k = 'night'), 'La noche sale antes que lo del día');
update sales.pos_sync_requests set status = 'done', finished_at = now() where id = (select id from ids where k = 'night');
select is(pg_temp.take(), (select id from ids where k = 'day'),
          'Lo del día sale si sobran más de 10 consultas del tope (quedan 11)');
update sales.pos_sync_requests set status = 'done', finished_at = now() where id = (select id from ids where k = 'day');
insert into ids values ('day2', pg_temp.req('ventas', sales.today(), 3));
select is(pg_temp.take(), null, 'Con 10 libres, lo del día espera: quedan para la noche y los turnos');
insert into ids values ('night2', pg_temp.req('ventas', sales.today() - 1, 1));
select is(pg_temp.take(), (select id from ids where k = 'night2'), 'La noche sí sale');
insert into sales.pos_request_log (source, requested_at) select 'file', now() - interval '1 hour' from generate_series(1, 9);
insert into ids values ('night3', pg_temp.req('fiscales', sales.today() - 1, 1));
select ok((select x ? 'wait_seconds' and (x ->> 'wait_seconds')::numeric > 0
             from (select sales.next_sync_request() as x) y),
          'Con 12 consultas en las últimas 24 horas, ninguna más sale: espera a que venza la más vieja');
update sales.pos_request_log set requested_at = requested_at - interval '24 hours';
insert into sales.pos_request_log (source, requested_at) values ('file', now() - interval '3 days');
select is(pg_temp.take(), (select id from ids where k = 'night3'), 'El tope se cuenta en las últimas 24 horas');
select is((select count(*) from sales.pos_request_log where requested_at < now() - interval '2 days'), 0::bigint,
          'La bitácora del tope no guarda más de 2 días');
select is(sales.night_reserve('file'), 10, 'Con una tienda, la noche se reserva 10 consultas (el mínimo)');
insert into sales.pos_stores (group_id, restaurant_id, source, store_code)
values ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000202', 'file', 'demo-res-2'),
       ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000203', 'file', 'demo-res-3');
select is(sales.night_reserve('file'), 20,
          'Con 3 tiendas, 5 por tienda más 5 para los turnos: la noche entera entra aunque el día haya consultado');

-- 6. Reproceso y frecuencia de día ----------------------------------------
select is((select sales.reprocess_raw(r.id) from sales.pos_raw_payloads r
            where r.store_id = pg_temp.store() and r.table_name = 'ventas' order by r.received_at limit 1), 0,
          'reprocess_raw también ordena los renglones, sin duplicar');
select is((select day_every_hours from sales.sync_settings where group_id = pg_temp.u(1)), 0,
          'Solo de noche por defecto (decisión de Joaco del 2026-12-04)');

select * from finish();
rollback;
