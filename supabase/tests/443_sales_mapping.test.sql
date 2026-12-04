-- Fase 4, Prompt 5B (ADR-0079): el mapeo de productos de TapTapChef a platos. sales.map_items lo tienen el Gerente (su
-- local), Dirección General, el Controller y el superadmin. El panel «Sin mapear» sugiere primero el plato del mismo
-- código en otro local de la marca y después por nombre; el guardado es un lote con motivo, todo o nada, auditado; el
-- plato tiene que ser de la marca y venderse en el local. La cobertura cuenta la venta mapeada sin descuentos ni $0
-- y nunca da 100 % sin ventas; un rubro con un producto sin mapear queda bloqueado (caso 15). MAPEO_FALTANTE avisa al
-- Gerente una vez por día; el nombre cambiado en TapTapChef abre una alarma que se resuelve al reconfirmar.
-- Personas: 402 Dirección, 404 Gerente (201), 405 Chef (Pastas), 407 Controller, 408 Compras, 410 Auditor,
-- 411 Gerente (201 y 202). Tiendas: «demo-pce» (201, del seed) y «demo-pno» (202, de esta prueba).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(47);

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
create function pg_temp.store(p_code text) returns uuid language sql as $$
  select id from sales.pos_stores where store_code = p_code and deleted_at is null
$$;
create function pg_temp.product(p_store text, p_code text) returns uuid language sql as $$
  select id from sales.pos_products where store_id = pg_temp.store(p_store) and external_id = p_code
$$;
grant execute on function pg_temp.product(text, text) to authenticated;
grant execute on function pg_temp.store(text) to authenticated;
-- Que llegue esta respuesta del POS para una tienda (como la función de sincronización).
create function pg_temp.load(p_store text, p_table text, p_payload jsonb) returns jsonb language plpgsql as $$
declare
  v_store sales.pos_stores;
  v       uuid;
begin
  select * into v_store from sales.pos_stores where id = pg_temp.store(p_store);
  insert into sales.pos_sync_requests (group_id, restaurant_id, store_id, table_name, requested_date, priority,
                                       next_attempt_at)
  values (v_store.group_id, v_store.restaurant_id, v_store.id, p_table::sales.pos_table,
          case when p_table = 'productosweb' then null else sales.today() - 1 end, 1, now() - interval '1 minute');
  update sales.sync_clocks set last_request_at = now() - interval '1 hour' where source = 'file';
  v := (sales.next_sync_request() ->> 'id')::uuid;
  return sales.record_sync_result(v, 'ok', 200, p_payload, null);
end
$$;
create function pg_temp.line(p_body text, p_code text, p_name text, p_rubro text, p_qty numeric, p_unit numeric)
returns jsonb language sql as $$
  select jsonb_build_object('bodyid', p_body, 'headid', 'H-1', 'ticketid', 'M-' || p_body, 'turnoid', 'T1',
                            'orderdate', to_char(sales.today() - 1, 'YYYY-MM-DD') || 'T21:00:00-03:00',
                            'uploaddate', to_char(sales.today(), 'YYYY-MM-DD') || 'T01:00:00-03:00',
                            'tiponame', 'salon', 'productocode', p_code, 'productoname', p_name, 'rubroname', p_rubro,
                            'cantidad', p_qty, 'unitario', p_unit, 'total', p_qty * p_unit)
$$;
-- Mapear como una persona (p_changes: pares código de producto → plato; null = quitar).
create function pg_temp.map(p_user int, p_restaurant int, p_store text, p_pairs text[][], p_reason text default 'Mapeo de prueba')
returns text language plpgsql as $$
declare
  v_changes jsonb := '[]';
  i int;
begin
  for i in 1 .. array_length(p_pairs, 1) loop
    v_changes := v_changes || jsonb_build_object('pos_product_id', pg_temp.product(p_store, p_pairs[i][1]),
                                                 'menu_item_id', p_pairs[i][2]);
  end loop;
  return (select case when v like 'ERROR%' then v else (v::jsonb - 'security_event_id' - 'message')::text end
            from pg_temp.q(p_user, format('select sales.save_mappings(%L, %L::jsonb, %L)::text',
                                          pg_temp.u(p_restaurant), v_changes, p_reason)) v);
end
$$;
create function pg_temp.cov(p_user int, p_restaurant int, p_key text) returns text language sql as $$
  select pg_temp.q(p_user, format('select sales.coverage(%L) ->> %L', pg_temp.u(p_restaurant), p_key))
$$;
create function pg_temp.unmapped(p_user int, p_restaurant int) returns jsonb language sql as $$
  select pg_temp.q(p_user, format('select sales.unmapped_products(%L)::text', pg_temp.u(p_restaurant)))::jsonb
$$;
create function pg_temp.active(p_store text, p_code text) returns bigint language sql as $$
  select count(*) from sales.pos_mappings
   where pos_product_id = pg_temp.product(p_store, p_code) and is_active and deleted_at is null
$$;

-- Lo que se vendió ayer: Pastas Centro (201) y una tienda nueva de Pastas Norte (202).
do $$
begin
  perform core.set_change_context('Prueba de mapeo', 'maintenance');
  insert into sales.pos_stores (group_id, restaurant_id, source, store_code)
  values (pg_temp.u(1), pg_temp.u(202), 'file', 'demo-pno');
end
$$;
create temporary table loaded_pce as select pg_temp.load('demo-pce', 'ventas', jsonb_build_object('ventas', jsonb_build_array(
  pg_temp.line('C-1', 'P1', 'SPAGHETTI AL FILETO', 'Pastas', 3, 12000),
  pg_temp.line('C-2', 'P2', 'Ñoquis de papa', 'Pastas', 2, 11000),
  pg_temp.line('C-3', 'P3', 'Tiramisú', 'Postres', 1, 5000),
  pg_temp.line('C-4', 'P4', 'Ñoquis a la rosa', 'Pastas', 1, 9000),
  pg_temp.line('C-5', 'P9', 'Descuento', 'Descuentos', 1, -2900),
  pg_temp.line('C-6', 'P0', 'Agua de cortesía', 'Bebidas', 1, 0))));
create temporary table loaded_pno as select pg_temp.load('demo-pno', 'ventas', jsonb_build_object('ventas', jsonb_build_array(
  pg_temp.line('N-1', 'P1', 'SPAGHETTI AL FILETO', 'Pastas', 1, 12000),
  pg_temp.line('N-2', 'P5', 'Sorrentinos', 'Pastas', 1, 13000))));

-- 1. Permisos ---------------------------------------------------------------
select is((select array_agg(r.code::text order by r.code) from core.role_permissions rp
             join core.roles r on r.id = rp.role_id join core.permissions p on p.id = rp.permission_id
            where p.code = 'sales.map_items'),
          array['controller', 'general_management', 'restaurant_manager', 'superadmin'],
          'Mapean el Gerente, Dirección General, el Controller y el superadmin');
select is(pg_temp.q(408, $$select count(*)::text from sales.pos_mappings$$) || ' · '
          || pg_temp.q(408, $$select count(*)::text from sales.pos_products$$) || ' · '
          || pg_temp.q(408, $$select count(*)::text from sales.pos_ticket_lines$$),
          '0 · 0 · 0', 'Compras no ve productos, renglones ni mapeos');
select is(pg_temp.q(408, $$select count(*)::text from sales.pos_fiscal_docs$$) || ' · '
          || pg_temp.q(408, $$select count(*)::text from sales.pos_shifts$$),
          '0 · 0', 'Compras tampoco ve comprobantes ni turnos');
insert into sales.pos_shifts (group_id, restaurant_id, store_id, external_id, raw_payload_id)
select s.group_id, s.restaurant_id, s.id, 'S-RLS', (select r.id from sales.pos_raw_payloads r where r.store_id = s.id limit 1)
  from sales.pos_stores s where s.store_code in ('demo-pce', 'demo-pno') and s.deleted_at is null;
select is(pg_temp.q(404, $$select count(*)::text from sales.pos_shifts where external_id = 'S-RLS'$$) || ' · '
          || pg_temp.q(402, $$select count(*)::text from sales.pos_shifts where external_id = 'S-RLS'$$),
          '1 · 2', 'Un turno de cada local: el Gerente ve solo el de su local; Dirección, los dos');
select is(pg_temp.q(404, $$select count(distinct restaurant_id)::text from sales.pos_products$$), '1',
          'El Gerente de Centro ve solo los productos de su local');
select is(pg_temp.q(404, format($$insert into sales.pos_mappings (group_id, restaurant_id, pos_product_id, menu_item_id,
                                    confirmed_pos_name) values (%L, %L, %L, %L, 'x') returning id::text$$,
                                pg_temp.u(1), pg_temp.u(201), pg_temp.product('demo-pce', 'P1'), pg_temp.u(2001))),
          'ERROR 42501', 'Nadie escribe directo en los mapeos');
select is(pg_temp.unmapped(408, 201), null, 'Compras no ve el panel «Sin mapear»');
select is(pg_temp.unmapped(405, 201) ->> 'can_map', 'false', 'El Chef ve el panel pero no mapea');
select is(pg_temp.map(405, 201, 'demo-pce', array[['P1', pg_temp.u(2001)::text]]) ::jsonb ->> 'result', 'denied',
          'El Chef no mapea');
select is(pg_temp.map(404, 202, 'demo-pno', array[['P1', pg_temp.u(2001)::text]])::jsonb ->> 'result', 'denied',
          'El Gerente de Centro no mapea Norte');
select is(pg_temp.map(404, 201, 'demo-pce', array[['P1', pg_temp.u(2001)::text]], ' ')::text, 'ERROR 22023',
          'Sin motivo no se guarda');

-- 2. El mapeo ---------------------------------------------------------------
select is(pg_temp.map(411, 202, 'demo-pno', array[['P5', pg_temp.u(2005)::text]]), 'ERROR 23514',
          'Un plato que no se vende en el local no se mapea (Sorrentinos solo está en Centro)');
select is(pg_temp.map(411, 202, 'demo-pno', array[['P1', pg_temp.u(2001)::text]])::jsonb ->> 'changes', '1',
          'El Gerente de los dos locales mapea Norte');
select is((select count(*) from jsonb_array_elements(pg_temp.unmapped(404, 201) -> 'products')), 4::bigint,
          'Sin mapear en Centro: 4 productos (sin el descuento ni lo que se vendió en $0)');
select is(pg_temp.unmapped(404, 201) ->> 'total', '4', 'El total de sin mapear cuenta los mismos 4');
select is((select x #>> '{suggestions,0,reason}' || ' · ' || (x #>> '{suggestions,0,menu_item_id}')
             from jsonb_array_elements(pg_temp.unmapped(404, 201) -> 'products') x where x ->> 'code' = 'P1'),
          'other_place · ' || pg_temp.u(2001), 'Primero sugiere el plato del mismo código en otro local de la marca');
select is((select x #>> '{suggestions,0,menu_item_id}'
             from jsonb_array_elements(pg_temp.unmapped(404, 201) -> 'products') x where x ->> 'code' = 'P2'),
          pg_temp.u(2003)::text, 'Después, por nombre');
select is(pg_temp.cov(404, 201, 'rate') || ' · ' || pg_temp.cov(404, 201, 'unmapped_count') || ' · '
          || pg_temp.cov(404, 201, 'total_amount'),
          '0.0000 · 4 · 72000.0000', 'Cobertura sin mapeos: 0 % de $72.000 (sin el descuento)');
select is(pg_temp.map(404, 201, 'demo-pce', array[['P1', pg_temp.u(2001)::text], ['P2', pg_temp.u(2006)::text]]),
          'ERROR 22023', 'Un plato de otra marca rechaza el lote entero');
select is((select count(*) from sales.pos_mappings where restaurant_id = pg_temp.u(201)), 0::bigint,
          'Y no guarda nada');
select is(pg_temp.map(404, 201, 'demo-pno', array[['P1', pg_temp.u(2001)::text]]), 'ERROR 22023',
          'Un producto de otro local, con el local propio, rechaza el lote');
select is(pg_temp.map(404, 201, 'demo-pce', array[['P1', pg_temp.u(2001)::text], ['P2', pg_temp.u(2003)::text]],
                      'Mapeo inicial de Centro')::jsonb ->> 'changes', '2', 'El Gerente confirma dos en un lote');
select is((select count(*) from audit.audit_events
            where table_schema = 'sales' and table_name = 'pos_mappings' and action = 'insert'
              and reason = 'Mapeo inicial de Centro'), 2::bigint, 'Queda auditado con su motivo');
select is(pg_temp.cov(404, 201, 'rate'), '0.8056', 'La cobertura sube: $58.000 de $72.000');
select is((select string_agg(x ->> 'name' || ' ' || (x ->> 'blocked'), ', ' order by x ->> 'name')
             from jsonb_array_elements(pg_temp.q(404, format('select sales.coverage(%L)::text', pg_temp.u(201)))::jsonb
                                       -> 'categories') x),
          'Bebidas false, Pastas true, Postres true',
          'Caso 15: un rubro con un producto sin mapear queda bloqueado (lo de $0 no bloquea)');
select is(pg_temp.map(404, 201, 'demo-pce', array[['P2', pg_temp.u(2004)::text]])::jsonb ->> 'changes', '1',
          'Cambiar de plato');
select is(pg_temp.active('demo-pce', 'P2'), 1::bigint, 'Queda un solo mapeo activo');
select is((select count(*) from sales.pos_mappings where pos_product_id = pg_temp.product('demo-pce', 'P2')), 2::bigint,
          'El anterior queda en la historia');
select is(pg_temp.map(404, 201, 'demo-pce', array[['P2', null]])::jsonb ->> 'changes', '1', 'Quitar un mapeo');
select is(pg_temp.active('demo-pce', 'P2'), 0::bigint, 'Sin mapeo activo');
select is(pg_temp.map(404, 201, 'demo-pce', array[['P2', pg_temp.u(2003)::text]])::jsonb ->> 'changes', '1',
          'Volver a mapearlo');

-- 3. Plato nuevo desde un producto -----------------------------------------
select is(pg_temp.q(404, format('select sales.create_item_from_product(%L, %L, null, null, null) ->> %L',
                                pg_temp.product('demo-pce', 'P4'), pg_temp.u(1109), 'result')),
          'denied', 'El Gerente no da de alta platos (menu.manage_items)');
select is(pg_temp.q(407, format('select sales.create_item_from_product(%L, %L, null, 13000, %L) ->> %L',
                                pg_temp.product('demo-pce', 'P4'), pg_temp.u(1109), 'Plato nuevo de TapTapChef', 'mapped')),
          'true', 'El Controller crea el plato desde el producto y queda mapeado');
select is((select i.display_name from sales.pos_mappings m join menu.menu_items i on i.id = m.menu_item_id
            where m.pos_product_id = pg_temp.product('demo-pce', 'P4') and m.is_active),
          'Ñoquis a la rosa', 'Con el nombre de TapTapChef');

-- 4. MAPEO_FALTANTE ---------------------------------------------------------
select is(sales.check_unmapped(),
          (select count(*)::int from sales.mapping_recipients(pg_temp.u(201)))
          + (select count(*)::int from sales.mapping_recipients(pg_temp.u(202))),
          'Avisa a los Gerentes de cada local que vendió ayer algo sin plato');
select is((select count(*) from core.notifications n
             join core.user_role_assignments a on a.user_id = n.recipient_user_id and a.deleted_at is null
             join core.roles r on r.id = a.role_id
            where n.kind = 'sales_mapping_missing' and r.code <> 'restaurant_manager'), 0::bigint,
          'Solo al Gerente');
select is((select count(*) from core.notifications where kind = 'sales_mapping_missing'
             and recipient_user_id = pg_temp.u(404)
             and link = format('/precios-y-carta/platos?local=%s&estado=sin-mapear', pg_temp.u(201))), 1::bigint,
          'Con el enlace al panel «Sin mapear» de su local');
select is((select count(*) from purchasing.outbound_messages where source_table = 'sales_notices'
             and subject like '%sin plato'), (select count(*) from core.notifications where kind = 'sales_mapping_missing'),
          'Y un mail por cada aviso');
select is(sales.check_unmapped(), 0, 'Una vez por día');

-- 5. Cambió el nombre en TapTapChef ----------------------------------------
select lives_ok($$select pg_temp.load('demo-pce', 'productosweb', jsonb_build_object('productos', jsonb_build_array(
                   jsonb_build_object('codigo', 'P1', 'name', 'Spaghetti fileto clásico', 'rubro', 'Pastas', 'price', 12500,
                                      'enabled', true, 'ventasinprecio', false))))$$,
                'En TapTapChef cambian el nombre de un producto mapeado');
select is((select previous_name from sales.pos_products where id = pg_temp.product('demo-pce', 'P1')),
          'SPAGHETTI AL FILETO', 'Se guarda el nombre anterior');
select lives_ok($$select menu.evaluate_alerts(pg_temp.u(1), array[pg_temp.u(201)], array[pg_temp.u(2001)])$$,
                'El control de alarmas del plato');
select is((select severity::text || ' · ' || summary from menu.alerts
            where menu_item_id = pg_temp.u(2001) and restaurant_id = pg_temp.u(201) and kind = 'pos_name_changed'
              and status <> 'resolved'),
          'yellow · En TapTapChef ahora se llama «Spaghetti fileto clásico» (antes «SPAGHETTI AL FILETO»).',
          'Abre «Cambió el nombre en TapTapChef»');
select is(pg_temp.q(404, format('select sales.item_pos_products(%L, %L) #>> %L', pg_temp.u(2001), pg_temp.u(201),
                                '{products,0,renamed}')), 'true', 'La ficha del plato lo muestra');
select is(pg_temp.map(404, 201, 'demo-pce', array[['P1', pg_temp.u(2001)::text]], 'Sigue siendo el mismo plato')::jsonb
            ->> 'changes', '1', 'El Gerente lo reconfirma');
select ok(menu.evaluate_alerts(pg_temp.u(1), array[pg_temp.u(201)], array[pg_temp.u(2001)]) >= 1,
          'El control vuelve a pasar');
select is((select count(*) from menu.alerts where menu_item_id = pg_temp.u(2001) and restaurant_id = pg_temp.u(201)
             and kind = 'pos_name_changed' and status <> 'resolved'), 0::bigint, 'Y la alarma se resuelve sola');

select * from finish();
rollback;
