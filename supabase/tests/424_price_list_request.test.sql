-- Pedido automático de la lista nueva (ADR-0072): al vencer, un mail por lista al proveedor (al correo de pedidos si
-- lo eligió, si no al de contacto; nada si no tiene); el despacho (solo pedidos de lista, con reserva, reintentos y
-- «falló» al quinto intento, con aviso); el disparador sin Vault no hace nada; y la lectura para la pantalla.
-- Seed: la lista 1304 de la Verdulería (901, canal WhatsApp, correo ventas.verduleria@…) está vencida; la 1302 del
-- Frigorífico (902, canal correo pedidos.frigorifico@…) y la 1303 de Lácteos (903) no. Compras 408, Cocinera 409.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(22);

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
create function pg_temp.u(p_n int) returns uuid language sql as $$
  select format('00000000-0000-4000-8000-%s', lpad(p_n::text, 12, '0'))::uuid
$$;
grant execute on function pg_temp.u(int) to authenticated;

-- Las listas del Frigorífico y de Lácteos, vencidas a propósito; Lácteos, sin correo.
update purchasing.price_lists set received_on = current_date - 90, valid_from = current_date - 90
 where id in (pg_temp.u(1302), pg_temp.u(1303));
update catalog.suppliers set email = null where id = pg_temp.u(903);

-- ---------------------------------------------------------------------------
-- 1. Encolar al vencer
-- ---------------------------------------------------------------------------
select is(purchasing.notify_expired_price_lists(), 3, 'avisa las tres listas vencidas');
select is((select target from purchasing.outbound_messages
            where source_table = 'price_lists' and source_id = pg_temp.u(1304)),
          'ventas.verduleria@ejemplo.test', 'la Verdulería pide por WhatsApp: el mail va a su correo de contacto');
select is((select target from purchasing.outbound_messages
            where source_table = 'price_lists' and source_id = pg_temp.u(1302)),
          'pedidos.frigorifico@ejemplo.test', 'el Frigorífico eligió el correo: va al de pedidos');
select is((select count(*)::int from purchasing.outbound_messages
            where source_table = 'price_lists' and source_id = pg_temp.u(1303)),
          0, 'Lácteos no tiene correo: no se encola nada');
select ok(exists (select 1 from core.notifications n
                   where n.kind = 'price_list_expired' and n.body like '%no tiene correo: pedíselo por WhatsApp%'),
          'y Compras recibe el aviso de pedírselo por WhatsApp');
select ok((select subject like 'Pedido de lista de precios — %' and body like 'Hola, Verdulería Demo%'
             from purchasing.outbound_messages where source_id = pg_temp.u(1304)),
          'el asunto y el texto del pedido');
select is(purchasing.notify_expired_price_lists(), 0, 'una sola vez por lista');
select is((select count(*)::int from purchasing.outbound_messages where source_table = 'price_lists'), 2,
          'y un solo mail por lista');

-- ---------------------------------------------------------------------------
-- 2. El despacho (con la clave de servicio)
-- ---------------------------------------------------------------------------
-- Una orden de compra en cola: no sale (decisión de Joaco).
insert into purchasing.outbound_messages (group_id, channel, target, subject, body, source_table, source_id)
values (pg_temp.u(1), 'email', 'otro@ejemplo.test', 'OC', 'OC de prueba', 'purchase_orders', gen_random_uuid());
create temporary table taken as select * from purchasing.next_messages_to_send(20) limit 0;
grant all on taken to service_role;
set local role service_role;
insert into taken select * from purchasing.next_messages_to_send(20);
reset role;
select is((select count(*)::int from taken), 2, 'la función de envío toma los dos pedidos de lista');
select ok(not exists (select 1 from taken where subject = 'OC'), 'y no las órdenes de compra');
select is((select string_agg(distinct attempts::text, ',') from purchasing.outbound_messages
            where id in (select id from taken)), '1', 'cada uno suma su intento');
select is((select count(*)::int from purchasing.next_messages_to_send(20)), 0,
          'reservados: otra corrida no los vuelve a tomar');

set local role service_role;
select is((select purchasing.mark_message((select id from taken where target like 'pedidos.%'), true) ->> 'status'),
          'sent', 'uno salió');
select is((select purchasing.mark_message((select id from taken where target like 'ventas.%'), false,
                                          'Conexión rechazada') ->> 'status'),
          'queued', 'el otro falló: queda en cola para reintentar');
reset role;
select ok((select status = 'sent' and sent_at is not null from purchasing.outbound_messages
            where id = (select id from taken where target like 'pedidos.%')),
          'el enviado queda con su fecha');
select ok((select next_attempt_at > now() + interval '14 minutes' and last_error = 'Conexión rechazada'
             from purchasing.outbound_messages where id = (select id from taken where target like 'ventas.%')),
          'el fallido, con su error y el próximo intento a los 15 minutos');
-- Al quinto intento, «falló» y el aviso a Compras.
update purchasing.outbound_messages set attempts = 5 where id = (select id from taken where target like 'ventas.%');
set local role service_role;
select is((select purchasing.mark_message((select id from taken where target like 'ventas.%'), false, 'Otra vez')
                  ->> 'status'),
          'failed', 'al quinto intento queda «falló»');
reset role;
select ok(exists (select 1 from core.notifications where title like 'No pudimos mandar el pedido de lista%'),
          'y Compras recibe el aviso');

-- ---------------------------------------------------------------------------
-- 3. Permisos, disparador y lectura
-- ---------------------------------------------------------------------------
select ok(not has_function_privilege('authenticated', 'purchasing.next_messages_to_send(integer)', 'execute')
          and not has_function_privilege('authenticated', 'purchasing.mark_message(uuid, boolean, text)', 'execute')
          and not has_function_privilege('authenticated', 'purchasing.trigger_dispatch()', 'execute')
          and not has_function_privilege('anon', 'purchasing.price_list_request(uuid)', 'execute'),
          'la app no despacha ni marca; anon no lee el pedido');
select is(purchasing.trigger_dispatch(), false, 'sin la dirección y la clave en Vault, el disparador no hace nada');
select is(pg_temp.q(pg_temp.u(408), format($s$select purchasing.price_list_request(%L) ->> 'whatsapp'$s$,
                                           pg_temp.u(901))),
          '+54 11 5000-0001', 'Compras ve el WhatsApp de pedidos y el texto para mandarlo');
select is(pg_temp.q(pg_temp.u(409), format('select purchasing.price_list_request(%L)::text', pg_temp.u(901))),
          null, 'la cocinera no ve listas: nada');

select * from finish();
rollback;
