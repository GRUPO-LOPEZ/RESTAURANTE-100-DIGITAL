-- Ventas de la prueba de la Fase 4 (Prompt 5B, ADR-0079). SOLO DATOS INVENTADOS: nunca llama a TapTapChef (staging no
-- tiene la clave). Lo incluye demo-menu.sql (\ir), dentro de su transacción, después de las cartas.
-- Demo Pastas Centro queda con una tienda de la fuente «archivo» (demo-pce) y las ventas de ayer ya traídas y
-- ordenadas, como si hubiera corrido la noche: tickets, renglones que suman su ticket, el turno S1 (cierra), una
-- factura, una nota de crédito que anula el delivery T-3 (caso 12) y la carta web. Cuatro productos quedan mapeados a
-- platos de la prueba; «Tiramisú de la casa» y «Pasta del día» quedan sin plato: el panel «Sin mapear en TapTapChef»,
-- la cobertura del Inicio y el aviso al Gerente (docs/guias/prueba-fase-4-soy.md).
-- Lo crudo se ordena con las mismas funciones de la sincronización (sales.normalize). Si Centro ya tiene tienda, no
-- cambia nada.
do $$
declare
  v_group  constant uuid := '00000000-0000-4000-8000-000000000001';
  v_pastas constant uuid := '00000000-0000-4000-8000-000000000101';
  v_centro constant uuid := '00000000-0000-4000-8000-000000000201';
  v_reason constant text := coalesce(nullif(current_setting('pru.reason', true), ''), 'Prueba de la Fase 4 para Soy');
  v_day    date := sales.today() - 1;
  v_at     text;
  v_up     text;
  v_store  sales.pos_stores;
  v_req    uuid;
  v_raw    uuid;
  v_lines  jsonb;
  v_missing text;
  t        record;
begin
  if exists (select 1 from sales.pos_stores where restaurant_id = v_centro and deleted_at is null) then
    raise notice 'Demo Pastas Centro ya tiene tienda de ventas: no se cambia.';
    return;
  end if;
  -- Los platos de la prueba que se mapean (los carga demo-menu.sql) tienen que estar y venderse en Centro.
  select string_agg(x.name, ', ') into v_missing
    from unnest(array['Tagliatelle de la nonna', 'Fettuccine pomodoro e basilico', 'Carbonara romana',
                      'Ñoquis verdes a la salvia']) x(name)
   where not exists (select 1 from menu.menu_items i
                      where i.brand_id = v_pastas and i.deleted_at is null and i.status <> 'retired'
                        and i.display_name = x.name and menu.sold_in(i.recipe_id, v_centro));
  if v_missing is not null then
    raise exception 'Faltan estos platos de Demo Pastas en Centro: %. No se cargó nada.', v_missing;
  end if;
  perform core.set_change_context(v_reason, 'maintenance');

  insert into sales.pos_stores (group_id, restaurant_id, source, store_code)
  values (v_group, v_centro, 'file', 'demo-pce')
  returning * into v_store;
  -- «salon» va al salón (el canal base). «delivery» llega sin canal y avisa: se asigna en Ventas.
  insert into sales.pos_channel_map (group_id, source, type_name, channel_id)
  select v_group, 'file', 'salon', menu.base_channel(v_group)
   where not exists (select 1 from sales.pos_channel_map m
                      where m.group_id = v_group and m.source = 'file' and lower(m.type_name) = 'salon'
                        and m.deleted_at is null);

  v_at := to_char(v_day, 'YYYY-MM-DD');
  v_up := to_char(v_day + 1, 'YYYY-MM-DD') || 'T01:05:00-03:00';
  select jsonb_agg(jsonb_build_object('groupid', 'demo-pce', 'uploaddate', v_up,
                                      'orderdate', v_at || 'T' || x.hhmm || ':00-03:00', 'turnoid', 'S1',
                                      'mesaname', '', 'tiponame', x.tipo, 'productocode', x.code,
                                      'productoname', x.name, 'cantidad', x.qty, 'unitario', x.unit,
                                      'total', x.qty * x.unit, 'ticketid', x.ticket, 'rubroname', x.rubro,
                                      'headid', x.ticket || '-H1', 'bodyid', x.ticket || '-' || x.n,
                                      'tienda', 'demo-pce') order by x.ticket, x.n)
    into v_lines
    from (values
      ('T-1', 1, '21:15', 'salon', '2001', 'TAGLIATELLE NONNA', 'Pastas', 2, 15900),
      ('T-1', 2, '21:15', 'salon', '2005', 'TIRAMISU', 'Postres', 1, 7700),
      ('T-2', 1, '21:40', 'salon', '2002', 'FETTUCCINE POMODORO', 'Pastas', 1, 9900),
      ('T-2', 2, '21:40', 'salon', '2003', 'CARBONARA ROMANA', 'Pastas', 1, 13500),
      ('T-2', 3, '21:40', 'salon', '2099', 'Pasta del día', 'Pastas', 1, 8200),
      ('T-3', 1, '22:05', 'delivery', '2004', 'ÑOQUIS VERDES', 'Pastas', 1, 11500),
      ('T-3', 2, '22:05', 'delivery', '9001', 'Descuento delivery', 'Descuentos', 1, -1000),
      ('T-4', 1, '22:30', 'salon', '2001', 'TAGLIATELLE NONNA', 'Pastas', 1, 15900),
      ('T-4', 2, '22:30', 'salon', '2004', 'ÑOQUIS VERDES', 'Pastas', 2, 11500),
      ('T-4', 3, '22:30', 'salon', '2099', 'Pasta del día', 'Pastas', 1, 8600))
      as x (ticket, n, hhmm, tipo, code, name, rubro, qty, unit);

  for t in
    select * from (values
      ('productosweb', jsonb_build_object('productos', (
         select jsonb_agg(jsonb_build_object('rubro', p.rubro, 'codigo', p.code, 'name', p.name, 'price', p.price,
                                             'price2', 0, 'comments', '', 'enabled', true, 'ventasinprecio', false))
           from (values ('Pastas', '2001', 'Tagliatelle de la nonna', 15900),
                        ('Pastas', '2002', 'Fettuccine pomodoro e basilico', 9900),
                        ('Pastas', '2003', 'Carbonara romana', 13500),
                        ('Pastas', '2004', 'Ñoquis verdes a la salvia', 11500),
                        ('Postres', '2005', 'Tiramisú de la casa', 7700)) as p (rubro, code, name, price)))),
      -- Los tickets: la suma de sus renglones.
      ('tickets', jsonb_build_object('tickets', (
         select jsonb_agg(jsonb_build_object('groupid', 'demo-pce', 'ticketid', k.id, 'ticketdate', k.at,
                                             'uploaddate', v_up, 'turnoid', 'S1', 'tiponame', k.tipo,
                                             'mesaname', '', 'comensales', 2, 'factura', '', 'total', k.total)
                          order by k.id)
           from (select l ->> 'ticketid' as id, min(l ->> 'orderdate') as at, min(l ->> 'tiponame') as tipo,
                        sum((l ->> 'total')::numeric) as total
                   from jsonb_array_elements(v_lines) l group by l ->> 'ticketid') k))),
      ('ventas', jsonb_build_object('ventas', v_lines)),
      ('turnos', jsonb_build_object('turnos', jsonb_build_array(jsonb_build_object(
         'turnoid', 'S1', 'desde', v_at || 'T19:00:00-03:00', 'hasta', v_at || 'T23:59:00-03:00',
         'uploaddate', v_up, 'createdate', v_up,
         'info', jsonb_build_object('sales', jsonb_build_object(
           'totalmonto', (select sum((l ->> 'total')::numeric) from jsonb_array_elements(v_lines) l),
           'salonseats', 6)))))),
      ('fiscales', jsonb_build_object('fiscales', jsonb_build_array(
         jsonb_build_object('groupid', 'demo-pce', 'uploaddate', v_up, 'fiscaldate', v_at || 'T21:50:00-03:00',
                            'turnoid', 'S1', 'codigocte', 'FCB', 'factura', '0003-00000101', 'cuit', '0',
                            'razonsocial', 'Consumidor final', 'totalneto', 26115.70, 'totaliva', 5484.30,
                            'total', 31600, 'ticketid', 'T-2', 'cae', '70000000000101',
                            'caefecha', to_char(v_day + 10, 'YYYY-MM-DD')),
         jsonb_build_object('groupid', 'demo-pce', 'uploaddate', v_up, 'fiscaldate', v_at || 'T23:10:00-03:00',
                            'turnoid', 'S1', 'codigocte', 'NCB', 'factura', '0003-00000007', 'cuit', '0',
                            'razonsocial', 'Consumidor final', 'totalneto', -8677.69, 'totaliva', -1822.31,
                            'total', -10500, 'ticketid', 'T-3', 'cae', '70000000000102',
                            'caefecha', to_char(v_day + 10, 'YYYY-MM-DD'))))))
      as y (tbl, payload)
  loop
    insert into sales.pos_sync_requests (group_id, restaurant_id, store_id, table_name, requested_date, status, attempts,
                                         started_at, finished_at, http_status, row_count, skipped_count, priority)
    values (v_group, v_centro, v_store.id, t.tbl::sales.pos_table,
            case when t.tbl = 'productosweb' then null else v_day end, 'done', 0, now(), now(), 200,
            jsonb_array_length(sales.payload_rows(t.tbl::sales.pos_table, t.payload)), 0, 1)
    returning id into v_req;
    insert into sales.pos_raw_payloads (group_id, sync_request_id, store_id, table_name, requested_date, payload,
                                        row_count)
    values (v_group, v_req, v_store.id, t.tbl::sales.pos_table,
            case when t.tbl = 'productosweb' then null else v_day end, t.payload,
            jsonb_array_length(sales.payload_rows(t.tbl::sales.pos_table, t.payload)))
    returning id into v_raw;
    perform sales.normalize(v_raw);
  end loop;
  perform sales.check_shifts();

  -- check_shifts deja su propio motivo: los mapeos llevan el de la prueba.
  perform core.set_change_context(v_reason, 'maintenance');
  insert into sales.pos_mappings (group_id, restaurant_id, pos_product_id, menu_item_id, confirmed_pos_name)
  select v_group, v_centro, p.id, i.id, p.pos_name
    from (values ('2001', 'Tagliatelle de la nonna'), ('2002', 'Fettuccine pomodoro e basilico'),
                 ('2003', 'Carbonara romana'), ('2004', 'Ñoquis verdes a la salvia')) as m (code, item)
    join sales.pos_products p on p.store_id = v_store.id and p.external_id = m.code
    join menu.menu_items i on i.brand_id = v_pastas and i.deleted_at is null and i.display_name = m.item;
  raise notice 'Ventas de prueba de Demo Pastas Centro cargadas: 4 tickets, 4 productos mapeados y 2 sin plato.';
end
$$;
