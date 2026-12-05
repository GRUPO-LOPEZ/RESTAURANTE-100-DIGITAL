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

-- La matriz de la prueba (Prompt 6, ADR-0080). SOLO DATOS INVENTADOS. Dos meses de ventas de salón de Centro (desde el
-- 1 del mes anterior al pasado hasta anteayer), para que la etapa 4.2 de la guía tenga matriz, alarmas con ventas e
-- informe. En el mes cerrado, la Tagliatelle es Estrella (vende y deja mucho), los Ñoquis Caballo de batalla (venden
-- mucho y dejan menos), la Carbonara Enigma (deja bien y vende poco) y el Fettuccine pomodoro Perro: en el mes anterior
-- era el que más vendía, así que cambia de cuadrante. Los platos de la prueba se dieron de alta el día de la carga: su
-- alta se corre dos meses antes del período (si no, quedan «en gracia» y con pocos días en carta, y no arma matriz). Los precios son los de hoy (staging no tiene precios viejos). Con los
-- datos del mes de Centro (gastos fijos, cubiertos y ganancia), para la contribución por cubierto contra el objetivo.
-- Si Centro ya tiene ventas de antes de ayer, no cambia nada.
do $$
declare
  v_group  constant uuid := '00000000-0000-4000-8000-000000000001';
  v_pastas constant uuid := '00000000-0000-4000-8000-000000000101';
  v_centro constant uuid := '00000000-0000-4000-8000-000000000201';
  v_reason constant text := coalesce(nullif(current_setting('pru.reason', true), ''), 'Prueba de la Fase 4 para Soy');
  v_today  date := sales.today();
  -- El mes cerrado es el pasado; la historia empieza el 1 del anterior.
  v_m1     date := (date_trunc('month', sales.today()) - interval '1 month')::date;
  v_from   date := (date_trunc('month', sales.today()) - interval '2 months')::date;
  v_store  sales.pos_stores;
  v_salon  uuid := menu.base_channel('00000000-0000-4000-8000-000000000001');
  d        date;
  v_up     text;
  v_req    uuid;
  v_raw    uuid;
  v_b      record;
  v_missing text;
begin
  select * into v_store from sales.pos_stores where restaurant_id = v_centro and deleted_at is null;
  if v_store.id is null then
    raise exception 'Demo Pastas Centro no tiene tienda de ventas. No se cargó nada.';
  end if;
  -- La marca propia de esta historia: sus tickets empiezan con «H» (las ventas reales de TapTapChef, no).
  if exists (select 1 from sales.pos_tickets t where t.store_id = v_store.id and t.external_id like 'H%') then
    raise notice 'Demo Pastas Centro ya tiene la historia de ventas: no se cambia.';
    return;
  end if;
  create temp table pru_sales_plan (code text, name text, pos_name text, m2 integer, m1 integer) on commit drop;
  insert into pru_sales_plan values
    ('2001', 'Tagliatelle de la nonna', 'TAGLIATELLE NONNA', 130, 120),
    ('2002', 'Fettuccine pomodoro e basilico', 'FETTUCCINE POMODORO', 170, 25),
    ('2003', 'Carbonara romana', 'CARBONARA ROMANA', 30, 30),
    ('2004', 'Ñoquis verdes a la salvia', 'ÑOQUIS VERDES', 40, 150);
  select string_agg(p.name, ', ') into v_missing
    from pru_sales_plan p
   where not exists (select 1 from menu.menu_items i
                      where i.brand_id = v_pastas and i.deleted_at is null and i.display_name = p.name);
  if v_missing is not null then
    raise exception 'Faltan estos platos de Demo Pastas: %. No se cargó nada.', v_missing;
  end if;

  perform core.set_change_context(v_reason, 'maintenance');
  -- Dos meses antes del período: ni en gracia ni con pocos días en carta.
  update menu.menu_items i set listed_on = (v_from - interval '2 months')::date
    from pru_sales_plan p
   where i.brand_id = v_pastas and i.deleted_at is null and i.display_name = p.name
     and i.listed_on > (v_from - interval '2 months')::date;
  -- Las condiciones de los canales (de solo inserción) rigen desde que se cargó la carta, después del comienzo de la
  -- historia: una versión igual a la vigente, desde dos meses antes, vale para esos meses (sin ella, la contribución
  -- queda sin calcular). Las de hoy siguen mandando desde su fecha.
  insert into menu.channel_terms (group_id, restaurant_id, channel_id, iibb_rate, payment_fee_rate, channel_fee_rate,
                                  packaging_amount, valid_from)
  select t.group_id, t.restaurant_id, t.channel_id, t.iibb_rate, t.payment_fee_rate, t.channel_fee_rate,
         t.packaging_amount, (v_from - interval '2 months')::date
    from (select distinct on (x.channel_id) x.* from menu.channel_terms x
           where x.restaurant_id = v_centro order by x.channel_id, x.valid_from, x.entry_number) t
   where t.valid_from > (v_from - interval '2 months')::date;

  for d in select g::date from generate_series(v_from, v_today - 2, interval '1 day') g loop
    v_up := to_char(d + 1, 'YYYY-MM-DD') || 'T01:05:00-03:00';
    with q as (
      -- Las unidades del día: el total del mes repartido parejo entre sus días.
      select p.*, (floor(p.u * (p.k + 1)::numeric / p.l) - floor(p.u * p.k::numeric / p.l))::integer as qty
        from (select s.*, i.id as item, case when d < v_m1 then s.m2 else s.m1 end as u,
                     extract(day from d)::integer - 1 as k,
                     extract(day from date_trunc('month', d) + interval '1 month - 1 day')::integer as l
                from pru_sales_plan s
                join menu.menu_items i on i.brand_id = v_pastas and i.deleted_at is null
                                      and i.display_name = s.name) p),
    priced as (
      select q.*, coalesce((select x.list_value from menu.resolve_sale_price(q.item, v_centro, v_salon, d) x),
                           (select x.list_value from menu.resolve_sale_price(q.item, v_centro, v_salon, v_today) x))
                    as unit
        from q where q.qty > 0),
    lines as (
      -- De a 3 platos por ticket, dos cubiertos por ticket.
      select format('H%s-%s', to_char(d, 'YYYYMMDD'), (x.rn - 1) / 3) as ticket, x.code, x.pos_name, x.qty,
             x.unit::numeric as unit, row_number() over (partition by (x.rn - 1) / 3 order by x.code) as n
        from (select priced.*, row_number() over (order by priced.code) as rn from priced
               where priced.unit is not null) x)
    select jsonb_build_object('ventas', jsonb_agg(jsonb_build_object(
             'groupid', 'demo-pce', 'uploaddate', v_up, 'orderdate', to_char(d, 'YYYY-MM-DD') || 'T21:00:00-03:00',
             'turnoid', '', 'mesaname', '', 'tiponame', 'salon', 'productocode', l.code, 'productoname', l.pos_name,
             'cantidad', l.qty, 'unitario', l.unit, 'total', l.qty * l.unit, 'ticketid', l.ticket,
             'rubroname', 'Pastas', 'headid', l.ticket || '-H1', 'bodyid', l.ticket || '-' || l.n,
             'tienda', 'demo-pce') order by l.ticket, l.n)) as ventas,
           jsonb_build_object('tickets', (
             select jsonb_agg(jsonb_build_object(
                      'groupid', 'demo-pce', 'ticketid', k.ticket, 'turnoid', '', 'tiponame', 'salon', 'mesaname', '',
                      'comensales', k.covers, 'total', k.total, 'factura', '',
                      'ticketdate', to_char(d, 'YYYY-MM-DD') || 'T21:00:00-03:00', 'uploaddate', v_up)
                      order by k.ticket)
               from (select l2.ticket, sum(l2.qty * l2.unit) as total, greatest(1, sum(l2.qty)) as covers
                       from lines l2 group by l2.ticket) k)) as tickets,
           count(*) as n, count(distinct l.ticket) as tn
      into v_b
      from lines l;
    continue when v_b.n = 0;
    -- Primero los tickets (el canal sale de ahí), después sus renglones: como la sincronización.
    insert into sales.pos_sync_requests (group_id, restaurant_id, store_id, table_name, requested_date, status, attempts,
                                         started_at, finished_at, http_status, row_count, skipped_count, priority)
    values (v_group, v_centro, v_store.id, 'tickets', d, 'done', 0, now(), now(), 200, v_b.tn, 0, 1)
    returning id into v_req;
    insert into sales.pos_raw_payloads (group_id, sync_request_id, store_id, table_name, requested_date, payload,
                                        row_count)
    values (v_group, v_req, v_store.id, 'tickets', d, v_b.tickets, v_b.tn)
    returning id into v_raw;
    perform sales.normalize(v_raw);
    insert into sales.pos_sync_requests (group_id, restaurant_id, store_id, table_name, requested_date, status, attempts,
                                         started_at, finished_at, http_status, row_count, skipped_count, priority)
    values (v_group, v_centro, v_store.id, 'ventas', d, 'done', 0, now(), now(), 200, v_b.n, 0, 1)
    returning id into v_req;
    insert into sales.pos_raw_payloads (group_id, sync_request_id, store_id, table_name, requested_date, payload,
                                        row_count)
    values (v_group, v_req, v_store.id, 'ventas', d, v_b.ventas, v_b.n)
    returning id into v_raw;
    perform sales.normalize(v_raw);
  end loop;

  -- Los datos del mes de Centro: contribución objetivo por cubierto de $ 3.750 ((18.000.000 + 4.500.000) / 6.000).
  perform core.set_change_context(v_reason, 'maintenance');
  insert into org.restaurant_month_targets (group_id, restaurant_id, month, fixed_costs_amount, expected_covers,
                                            target_profit_amount)
  select v_group, v_centro, m.month, 18000000, 6000, 4500000
    from (values (v_m1), (date_trunc('month', v_today)::date)) as m (month)
   where not exists (select 1 from org.restaurant_month_targets t
                      where t.restaurant_id = v_centro and t.month = m.month and t.deleted_at is null);

  -- La matriz de los meses, en orden (cada una compara con la anterior). Cada mañana la recalcula el trabajo
  -- programado (grupo-lf-carta-matriz).
  perform menu.compute_matrix(v_centro, v_from);
  perform menu.compute_matrix(v_centro, v_m1);
  if date_trunc('month', v_today - 1)::date > v_m1 then
    perform menu.compute_matrix(v_centro, date_trunc('month', v_today - 1)::date);
  end if;
  raise notice 'Historia de ventas de Demo Pastas Centro cargada desde el %, con la matriz.', v_from;
end
$$;
