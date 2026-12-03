-- Pedido automático de la lista nueva (ADR-0072): las correcciones de la revisión de base y de seguridad.
--   pg_net cerrado a los roles de la API; no se le pide a un proveedor desactivado; el despacho con el JWT real de la
--   clave de servidor (pasa por la guarda de auditoría y queda auditado como edge_function); cancela lo que ya no
--   corresponde y sigue al correo actual; la reserva vencida se vuelve a tomar; lo trabado al quinto intento pasa a
--   «falló»; mark_message ignora lo que no es un pedido de lista reservado; las restricciones de la cola; y la lectura
--   para la pantalla (el mail de la lista vigente, los contactos solo para quien ve proveedores).
-- Seed: listas 1302 (Frigorífico 902, canal correo pedidos.frigorifico@…), 1303 (Lácteos 903) y 1304 (Verdulería 901,
-- vencida). Compras 408.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(25);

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
    v := 'ERROR ' || sqlstate;
  end;
  reset role;
  perform set_config('request.jwt.claims', '', true);
  return v;
end
$$;
-- Lo mismo que manda PostgREST con la clave de servidor: el rol y el JWT de service_role.
create function pg_temp.svc(p_sql text)
returns text
language plpgsql
as $$
declare
  v text;
begin
  perform set_config('request.jwt.claims', json_build_object('role', 'service_role')::text, true);
  set local role service_role;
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
grant execute on function pg_temp.u(int) to authenticated, service_role;
create function pg_temp.msg(p_list int) returns uuid language sql as $$
  select id from purchasing.outbound_messages where source_table = 'price_lists' and source_id = pg_temp.u(p_list)
$$;

-- ---------------------------------------------------------------------------
-- 1. pg_net, solo para el disparador
-- ---------------------------------------------------------------------------
select is((select extnamespace::regnamespace::text from pg_extension where extname = 'pg_net'), 'extensions',
          'pg_net vive en extensions, no en public');
-- Los permisos que Supabase da sobre net son de supabase_admin y no se pueden quitar desde una migración (riesgo
-- aceptado, ADR-0072). Lo que sí se controla: solo los disparadores llaman a net (el de los mails y, desde ADR-0077, el
-- de las ventas), y nadie de la API los ejecuta.
select is((select array_agg(p.oid::regprocedure::text order by p.oid::regprocedure::text) from pg_proc p
            join pg_namespace n on n.oid = p.pronamespace
           where n.nspname not in ('net', 'extensions', 'supabase_functions', 'pg_catalog', 'information_schema')
             and p.prosrc like '%net.http%'),
          array['purchasing.trigger_dispatch()', 'sales.trigger_sync()'], 'solo los disparadores llaman a net');
select ok(not has_function_privilege('anon', 'purchasing.trigger_dispatch()', 'execute')
          and not has_function_privilege('authenticated', 'purchasing.trigger_dispatch()', 'execute')
          and not has_function_privilege('service_role', 'purchasing.trigger_dispatch()', 'execute'),
          'y ningún rol de la API lo ejecuta');
select is((select command from cron.job where jobname = 'grupo-lf-despachar-mensajes'),
          'select purchasing.trigger_dispatch()', 'lo corre el trabajo de cada 10 minutos');

-- ---------------------------------------------------------------------------
-- 2. Al vencer: solo proveedores activos
-- ---------------------------------------------------------------------------
update purchasing.price_lists set received_on = current_date - 90, valid_from = current_date - 90
 where id in (pg_temp.u(1302), pg_temp.u(1303));
update catalog.suppliers set is_active = false where id = pg_temp.u(903);
select is(purchasing.notify_expired_price_lists(), 2, 'avisa las dos listas vencidas de proveedores activos');
select ok(pg_temp.msg(1303) is null and (select expired_notified_at is null from purchasing.price_lists
                                          where id = pg_temp.u(1303)),
          'Lácteos está desactivado: no se le pide nada (y se avisa si se lo reactiva)');

-- ---------------------------------------------------------------------------
-- 3. El despacho, con el JWT de la clave de servidor
-- ---------------------------------------------------------------------------
-- Después de encolar: la Verdulería se desactiva y el Frigorífico cambia su correo de pedidos.
update catalog.suppliers set is_active = false where id = pg_temp.u(901);
update purchasing.supplier_terms set po_channel_target = 'nuevo.frigorifico@ejemplo.test'
 where supplier_id = pg_temp.u(902) and deleted_at is null;
select is(pg_temp.svc('select string_agg(target, '','') from purchasing.next_messages_to_send(20)'),
          'nuevo.frigorifico@ejemplo.test', 'sale solo el del Frigorífico, al correo actual');
select is((select status::text from purchasing.outbound_messages where id = pg_temp.msg(1304)), 'cancelled',
          'el de la Verdulería, desactivada, queda cancelado');
select ok(exists (select 1 from audit.audit_events e
                   where e.table_name = 'outbound_messages' and e.record_id = pg_temp.msg(1302)
                     and e.jwt_role = 'service_role' and e.source = 'edge_function'
                     and e.reason = 'Envío del pedido de lista'),
          'la reserva queda auditada: clave de servidor, origen edge_function y motivo');
select is(pg_temp.svc('select count(*)::text from purchasing.next_messages_to_send(20)'), '0',
          'reservado: otra corrida no lo toma');
-- La reserva vence (la función se cortó): se vuelve a tomar.
update purchasing.outbound_messages set next_attempt_at = now() - interval '1 minute' where id = pg_temp.msg(1302);
select is(pg_temp.svc('select count(*)::text from purchasing.next_messages_to_send(20)'), '1',
          'con la reserva vencida se vuelve a tomar');
select is((select attempts::int from purchasing.outbound_messages where id = pg_temp.msg(1302)), 2,
          'y suma el segundo intento');

-- mark_message: los escalones de reintento.
select is(pg_temp.svc(format($s$select purchasing.mark_message(%L, false, 'Error') ->> 'status'$s$,
                             pg_temp.msg(1302))), 'queued', 'al segundo error, en cola');
select ok((select next_attempt_at between now() + interval '59 minutes' and now() + interval '61 minutes'
             from purchasing.outbound_messages where id = pg_temp.msg(1302)),
          'el próximo intento, en una hora');
update purchasing.outbound_messages set attempts = 3 where id = pg_temp.msg(1302);
select pg_temp.svc(format($s$select purchasing.mark_message(%L, false, 'Error')::text$s$, pg_temp.msg(1302)));
select ok((select next_attempt_at between now() + interval '359 minutes' and now() + interval '361 minutes'
             from purchasing.outbound_messages where id = pg_temp.msg(1302)),
          'al tercero, en seis horas');

-- Trabado al quinto intento: reservado y la función se cortó antes de marcarlo.
update purchasing.outbound_messages set attempts = 5, next_attempt_at = now() - interval '1 minute'
 where id = pg_temp.msg(1302);
select is(pg_temp.svc('select count(*)::text from purchasing.next_messages_to_send(20)'), '0',
          'lo trabado al quinto intento no se vuelve a mandar');
select ok((select status = 'failed' from purchasing.outbound_messages where id = pg_temp.msg(1302))
          and exists (select 1 from core.notifications
                       where title = 'No pudimos mandar el pedido de lista a «Frigorífico Demo»'),
          'pasa a «falló» y Compras recibe el aviso');

-- mark_message ignora lo que no es un pedido de lista reservado.
insert into purchasing.outbound_messages (group_id, channel, target, subject, body, source_table, source_id,
                                          attempts)
values (pg_temp.u(1), 'email', 'otro@ejemplo.test', 'OC', 'OC de prueba', 'purchase_orders', gen_random_uuid(), 1);
select is(pg_temp.svc($s$select purchasing.mark_message((select id from purchasing.outbound_messages
                                                          where subject = 'OC'), true) ->> 'result'$s$),
          'ERROR 42501 permission denied for table outbound_messages',
          'la clave de servidor no lee la cola directamente');
select is((select purchasing.mark_message((select id from purchasing.outbound_messages where subject = 'OC'), true)
                  ->> 'result'), 'ignored', 'y una orden de compra no se marca como enviada');

-- ---------------------------------------------------------------------------
-- 4. Las restricciones de la cola
-- ---------------------------------------------------------------------------
select throws_ok($s$insert into purchasing.outbound_messages (group_id, channel, target, subject, body, source_table,
                                                              source_id, status)
                    values (pg_temp.u(1), 'email', 'a@ejemplo.test', 'x', 'x', 'price_lists', gen_random_uuid(),
                            'sent')$s$,
                 '23514', null, 'enviado sin fecha de envío: no');
select throws_ok($s$update purchasing.outbound_messages set attempts = 6 where subject = 'OC'$s$,
                 '23514', null, 'más de 5 intentos: no');
select is(purchasing.plain_line(E'Grupo\r\nBcc: otro@ejemplo.test', 200), 'Grupo Bcc: otro@ejemplo.test',
          'el asunto y el saludo van en un solo renglón (sin saltos que agreguen cabeceras)');

-- ---------------------------------------------------------------------------
-- 5. La lectura para la pantalla
-- ---------------------------------------------------------------------------
select is(pg_temp.q(pg_temp.u(408), format($s$select purchasing.price_list_request(%L) -> 'mail' ->> 'status'$s$,
                                           pg_temp.u(902))),
          'failed', 'Compras ve cómo va el pedido de la lista vigente');
-- Una lista nueva reemplaza a la vencida: el pedido viejo ya no dice nada.
update purchasing.price_lists set status = 'replaced' where id = pg_temp.u(1302);
select is(pg_temp.q(pg_temp.u(408), format($s$select (purchasing.price_list_request(%L) -> 'mail')::text$s$,
                                           pg_temp.u(902))),
          'null', 'el pedido de una lista reemplazada no se muestra');
-- Un rol con listas y sin proveedores: el texto sí, los contactos no.
update core.role_permissions set deleted_at = now()
 where permission_id = (select id from core.permissions where code = 'purchasing.view_suppliers');
select is(pg_temp.q(pg_temp.u(408), format($s$select concat_ws('|', r ->> 'whatsapp', r ->> 'email',
                                                               (r ->> 'body') is not null)
                                               from purchasing.price_list_request(%L) r$s$, pg_temp.u(901))),
          't', 'sin ver proveedores, no ve el WhatsApp ni el correo');

select * from finish();
rollback;
