-- Prueba de la Fase 4 (etapa 4.1) para Soy en staging: precios y carta. SOLO DATOS INVENTADOS.
-- Lo corre el flujo "Publicar en staging" de GitHub Actions, a pedido, con psql 15 o más, DESPUÉS de las pruebas de
-- las Fases 2 y 3 (usa sus 9 platos de Demo Pastas, el Frigorífico ficticio y el código y la razón social de Demo Pastas
-- Centro):
--   FILES_OUT=/tmp/fotos.txt psql -X --no-password -f supabase/staging/demo-menu.sql "$STAGING_DB_URL"
--
-- Todo se carga con las MISMAS funciones que usa la app y con la sesión de cada persona de prueba:
--   - la Directora General configura los canales y las políticas, y aprueba los precios;
--   - la Directora de Marca da de alta los platos de carta y propone los precios de la marca;
--   - el Gerente de Centro propone una excepción de precio en su local;
--   - Compras acepta una lista nueva del Frigorífico y carga su factura; la cocinera pide; el Gerente recibe; la
--     Controller da la factura por conforme.
-- Así cada paso pasa por los permisos, la aprobación por otra persona, el motor de márgenes, las alarmas y la auditoría.
-- No pasa por las políticas RLS de las tablas: el script corre como postgres. Cada motivo lleva la marca de la prueba.
-- Corre la cola de costos y la de alarmas como lo hace pg_cron cada minuto: procesan lo pendiente de todos los grupos
-- (en staging, solo datos ficticios), lo mismo que haría el cron un minuto después.
--
-- Casos a propósito (docs/guias/prueba-fase-4-soy.md):
--   - «Fettuccine Alfredo» sin precio: alarma «Sin precio»;
--   - «Peceto al vino blanco» con el food cost sobre el máximo;
--   - «Fettuccine pomodoro e basilico» más caro en PedidosYa que lo permitido: «Precio inconsistente»;
--   - «Pollo al romero» queda «En prueba»: no dispara alarmas de margen hasta que termina su período de gracia;
--   - «Tagliatelle de la nonna» pierde margen cuando la Controller da por conforme la factura del Frigorífico que sube el
--     osobuco: un solo aviso a Dirección y la alarma con el precio sugerido;
--   - el Risotto «incompleto» de la Fase 2 (sin precio del azafrán) da «Sin costo confiable».
--
-- Fotos: la recepción pide 2 y la factura 1. Como en la prueba de la Fase 3, quedan registradas en Storage sin archivo y
-- el flujo sube después la imagen «FACTURA DE PRUEBA» en las rutas que este script escribe en FILES_OUT.
--
-- Se puede correr más de una vez: si ya se cargó, no cambia nada (y lista solo las fotos que todavía no tienen archivo).
-- Si falta una prueba anterior o la carta de Demo Pastas ya tiene platos cargados a mano, frena sin tocar nada.
-- Con DRY_RUN definida (con cualquier valor, también 0) hace todo y al final lo deshace (rollback).

\set ON_ERROR_STOP on

\getenv run_id GITHUB_RUN_ID
\getenv dry_run DRY_RUN
\getenv files_out FILES_OUT
\if :{?run_id}
  \set change_reason 'Prueba de la Fase 4 para Soy (corrida ' :run_id ' de GitHub Actions)'
\else
  \set change_reason 'Prueba de la Fase 4 para Soy (a mano)'
\endif

-- Las rutas de las fotos de la prueba, para subir los archivos (también si ya estaba cargada).
create temporary table pru_files (path text primary key);

-- La marca de esta carga: el plato «Tagliatelle de la nonna» en Demo Pastas.
select exists (select 1 from menu.menu_items
                where brand_id = '00000000-0000-4000-8000-000000000101' and deleted_at is null
                  and display_name = 'Tagliatelle de la nonna') as menu_loaded \gset
\if :menu_loaded
  \echo 'La prueba de la Fase 4 ya estaba cargada: no se cambia nada.'
  -- Solo las fotos de la recepción y la factura de esta prueba (la A 0002-00010650 del Frigorífico) sin archivo.
  insert into pru_files
  select a.storage_path
    from purchasing.invoices i
    join catalog.suppliers s on s.id = i.supplier_id and s.tax_id = '30500000127'
    join purchasing.attachments a
      on (a.source_table = 'invoices' and a.source_id = i.id)
      or (a.source_table = 'receipts' and a.source_id in (select r.id from purchasing.receipts r
                                                           join purchasing.invoice_orders io
                                                             on io.purchase_order_id = r.purchase_order_id
                                                          where io.invoice_id = i.id))
   where i.group_id = '00000000-0000-4000-8000-000000000001' and i.point_of_sale = 2 and i.number = 10650
     and a.group_id = i.group_id
     and not exists (select 1 from storage.objects o
                      where o.bucket_id = 'purchasing-documents' and o.name = a.storage_path
                        and o.metadata ->> 'size' is not null);
  -- Las cartas (Prompt 7, ADR-0078), las ventas (Prompt 5B, ADR-0079) y la banda amarilla (ADR-0083) llegaron después:
  -- se cargan si faltan.
  begin;
  select set_config('pru.reason', :'change_reason', true);
  \ir demo-menu-cards.sql
  \ir demo-sales.sql
  \ir demo-menu-bands.sql
  \if :{?dry_run}
    rollback;
    \echo 'Ensayo (DRY_RUN) de las cartas: se hizo todo y se deshizo.'
  \else
    commit;
  \endif
\else

begin;

select set_config('pru.reason', :'change_reason', true);

create function pg_temp.as_user(p_user uuid) returns void language sql as $$
  select set_config('request.jwt.claims',
                    json_build_object('sub', p_user, 'role', 'authenticated', 'aal', 'aal2')::text, true)
$$;

-- Las funciones de la app no dan error cuando falta un permiso: devuelven {"result": "denied"}. Acá eso corta todo.
create function pg_temp.ok(p_res jsonb, p_step text) returns jsonb language plpgsql as $$
begin
  if p_res is null or p_res ->> 'result' = 'denied' then
    raise exception 'No se pudo %: %. No se cargó nada.', p_step, coalesce(p_res ->> 'message', 'sin respuesta');
  end if;
  return p_res;
end
$$;

-- El motivo de cada paso, siempre con la marca de la prueba.
create function pg_temp.why(p_text text) returns text language sql as $$
  select current_setting('pru.reason') || ': ' || p_text
$$;

-- Una foto de prueba, como en la prueba de la Fase 3: el registro en Storage con la ruta que pide la app, a nombre de la
-- sesión de ese momento. El archivo lo sube el flujo después.
create function pg_temp.photo(p_table text, p_id uuid) returns text language plpgsql as $$
declare
  v_path text := format('00000000-0000-4000-8000-000000000001/%s/%s/%s.jpg', p_table, p_id, gen_random_uuid());
begin
  insert into storage.objects (bucket_id, name, owner_id, metadata)
  values ('purchasing-documents', v_path, (select auth.uid())::text,
          '{"mimetype": "image/jpeg", "pru": "fase-4"}');
  insert into pru_files values (v_path);
  return v_path;
end
$$;

-- El pie que cierra con las líneas (factura A: neto + IVA por línea).
create function pg_temp.invoice_footer(p_invoice uuid) returns jsonb language sql as $$
  select jsonb_build_object(
           'net_amount', x.net, 'exempt_amount', x.exempt, 'vat_amount', x.vat, 'internal_tax_amount', x.internal,
           'perception_amount', 0, 'total_amount', x.net + x.exempt + x.vat + x.internal)
    from (select coalesce(sum(l.line_amount) filter (where not l.is_exempt), 0) as net,
                 coalesce(sum(l.line_amount) filter (where l.is_exempt), 0) as exempt,
                 coalesce(sum(round(l.line_amount * coalesce(l.vat_rate, 0) / 100, 2)), 0) as vat,
                 coalesce(sum(l.internal_tax_amount), 0) as internal
            from purchasing.invoice_lines l where l.invoice_id = p_invoice and l.deleted_at is null) x
$$;

create temporary table pru_ids (kind text, n text, id uuid) on commit drop;

-- Los platos: la receta de la Fase 2, el nombre de fantasía, la descripción de la carta, el precio de la marca (con
-- IVA; sin precio, null), el de PedidosYa si es propio, la excepción de Centro y si queda «En prueba».
create temporary table pru_items (n int, recipe text, display_name text, description text, brand_price numeric,
  delivery_price numeric, centro_price numeric, trial boolean) on commit drop;
insert into pru_items values
  (1, 'Tagliatelle al ragú de osobuco', 'Tagliatelle de la nonna',
   'Tagliatelle frescos con ragú de osobuco braseado y parmesano.', 15900, null, null, false),
  (2, 'Fettuccine al pomodoro', 'Fettuccine pomodoro e basilico',
   'Fettuccine de la casa con salsa de tomate, albahaca y oliva.', 9900, 11900, null, false),
  (3, 'Tagliatelle carbonara', 'Carbonara romana', 'Tagliatelle con panceta ahumada, yema y parmesano.',
   13500, null, null, false),
  (4, 'Fettuccine Alfredo', 'Fettuccine Alfredo', 'Fettuccine con crema, manteca y parmesano.', null, null, null, false),
  (5, 'Ñoquis de espinaca con manteca y salvia', 'Ñoquis verdes a la salvia',
   'Ñoquis de espinaca con manteca de salvia y parmesano.', 11500, null, null, false),
  (6, 'Risotto alla milanese', 'Risotto alla milanese', 'Arroz carnaroli con azafrán, mantecado con parmesano.',
   12900, null, null, false),
  (7, 'Pollo al romero con tomates cherry', 'Pollo al romero', 'Muslo de pollo al horno con romero y tomates cherry.',
   9500, null, null, true),
  (8, 'Lasaña de berenjenas', 'Lasaña de berenjenas', 'Capas de berenjena grillada, pomodoro y quesos gratinados.',
   14500, null, 15500, false),
  (9, 'Peceto braseado al vino blanco', 'Peceto al vino blanco', 'Peceto braseado con cebolla y vino blanco.',
   13500, null, null, false);

do $$
declare
  v_group    constant uuid := '00000000-0000-4000-8000-000000000001';
  v_pastas   constant uuid := '00000000-0000-4000-8000-000000000101';  -- Demo Pastas
  v_centro   constant uuid := '00000000-0000-4000-8000-000000000201';  -- Demo Pastas Centro
  v_gm       constant uuid := '00000000-0000-4000-8000-000000000402';  -- Directora General
  v_director constant uuid := '00000000-0000-4000-8000-000000000403';  -- Directora de Marca de Demo Pastas
  v_manager  constant uuid := '00000000-0000-4000-8000-000000000404';  -- Gerente de Demo Pastas Centro
  v_ctrl     constant uuid := '00000000-0000-4000-8000-000000000407';  -- Controller (grupo)
  v_buyer    constant uuid := '00000000-0000-4000-8000-000000000408';  -- Compras (grupo)
  v_cook     constant uuid := '00000000-0000-4000-8000-000000000409';  -- Cocinera de Demo Pastas Centro
  v_today    constant date := recipes.today();
  v_frigo    uuid;
  v_osobuco  uuid;
  v_channel  uuid;
  v_missing  text;
  v_res      jsonb;
  v_items    jsonb;
  v_id       uuid;
  v_list     uuid;
  v_order    uuid;
  v_receipt  uuid;
  v_invoice  uuid;
  v_lines    jsonb;
  r          record;
begin
  -- Guardas: las personas de prueba con su rol, las pruebas de las Fases 2 y 3, y una carta sin platos.
  select string_agg(x.who, ', ') into v_missing
    from (values (v_gm, 'general_management', null::uuid, null::uuid, 'Directora General'),
                 (v_director, 'brand_director', v_pastas, null, 'Directora de Marca de Demo Pastas'),
                 (v_manager, 'restaurant_manager', v_pastas, v_centro, 'Gerente de Demo Pastas Centro'),
                 (v_ctrl, 'controller', null, null, 'Controller'), (v_buyer, 'purchasing', null, null, 'Compras'),
                 (v_cook, 'cook', v_pastas, v_centro, 'Cocinera de Demo Pastas Centro')) as x (id, role, brand, place, who)
   where not exists (select 1 from core.user_role_assignments a join core.roles ro on ro.id = a.role_id
                      where a.user_id = x.id and ro.code = x.role and a.group_id = v_group
                        and a.brand_id is not distinct from x.brand and a.restaurant_id is not distinct from x.place
                        and a.deleted_at is null
                        and a.valid_from <= now() and (a.valid_until is null or a.valid_until > now()))
      or not exists (select 1 from core.user_profiles u
                      where u.id = x.id and u.status = 'active' and u.deleted_at is null
                        and (u.locked_until is null or u.locked_until <= now()));
  if v_missing is not null then
    raise exception 'Faltan personas de prueba activas y con su rol: %. Cargá primero demo-data.sql.', v_missing;
  end if;

  select string_agg(p.recipe, ', ') into v_missing
    from pru_items p
   where not exists (select 1 from recipes.recipes rc
                       join recipes.recipe_versions v on v.recipe_id = rc.id and v.status = 'published'
                      where rc.group_id = v_group and rc.brand_id = v_pastas and rc.name = p.recipe
                        and rc.recipe_type = 'dish' and rc.deleted_at is null);
  if v_missing is not null then
    raise exception 'Faltan las recetas publicadas de la prueba de la Fase 2: %. Primero corré «Cargar materias primas, precios y recetas de prueba».', v_missing;
  end if;

  select id into v_frigo from catalog.suppliers where group_id = v_group and tax_id = '30500000127' and deleted_at is null;
  select id into v_osobuco from catalog.purchase_products
   where group_id = v_group and code = 'PRU-010' and deleted_at is null and is_active;
  if v_frigo is null or v_osobuco is null
     or not exists (select 1 from purchasing.price_lists l where l.supplier_id = v_frigo and l.status = 'accepted'
                                                             and l.deleted_at is null)
     or (select code from org.restaurants where id = v_centro) is null
     or not exists (select 1 from org.restaurants where id = v_centro and status = 'active' and deleted_at is null
                                                   and legal_entity_id is not null) then
    raise exception 'Falta la prueba de la Fase 3 (el Frigorífico con su lista aceptada, y Demo Pastas Centro con código y razón social): primero corré «Cargar compras, facturas y pagos de prueba».';
  end if;
  if exists (select 1 from purchasing.invoices where supplier_id = v_frigo and point_of_sale = 2 and number = 10650) then
    raise exception 'El Frigorífico ya tiene una factura A 0002-00010650 cargada a mano. No se cargó nada.';
  end if;

  if exists (select 1 from menu.menu_items where brand_id = v_pastas and deleted_at is null) then
    raise exception 'La carta de Demo Pastas ya tiene platos cargados a mano. No se cargó nada.';
  end if;
  if exists (select 1 from menu.sales_channels where group_id = v_group and code = 'PEDIDOSYA' and deleted_at is null)
     or exists (select 1 from menu.pricing_policies where group_id = v_group and deleted_at is null)
     or exists (select 1 from menu.channel_terms where restaurant_id = v_centro) then
    raise exception 'El Grupo Demo ya tiene canales, políticas o condiciones de Centro cargadas a mano. No se cargó nada.';
  end if;

  -- 0. Los costos al día antes de fijar precios: lo que la cola de costos tenga pendiente (lo hace pg_cron cada minuto;
  --    en staging suele estar vacía). Si no, la deriva de un precio recién aprobado mediría un cambio de antes.
  perform costing.process_recalc_queue();
  perform menu.process_alert_queue();

  -- 1. Configuración (la Directora General): PedidosYa, las condiciones de Centro y las políticas. Las tasas, en
  --    fracción (0,28 = 28 %).
  perform pg_temp.as_user(v_gm);
  v_channel := (pg_temp.ok(menu.create_channel(v_group, 'PEDIDOSYA', 'PedidosYa', 40), 'cargar el canal PedidosYa')
                ->> 'id')::uuid;
  perform pg_temp.ok(menu.save_settings(v_group, v_centro, jsonb_build_object(
            'group', jsonb_build_object('max_drift_rate', 0.10, 'grace_days', 35, 'rounding', '00'),
            'categories', (select jsonb_agg(jsonb_build_object('category_id', c.id, 'target_food_cost_rate', x.target,
                                                               'max_food_cost_rate', x.max, 'min_margin_amount', x.floor,
                                                               'max_channel_spread_rate', 0.15))
                             from (values ('PL-PAS', 0.28, 0.32, 4500), ('PL-RIS', 0.28, 0.32, 4500),
                                          ('PL-VEG', 0.28, 0.32, 4500), ('PL-CAR', 0.30, 0.34, 5000))
                                  as x (code, target, max, floor)
                             join recipes.recipe_categories c
                               on c.group_id = v_group and c.code = x.code and c.kind = 'menu' and c.parent_id is null
                              and c.deleted_at is null and c.is_active),
            'local', jsonb_build_object('iibb_rate', 0.03, 'payment_fee_rate', 0.02),
            'channels', jsonb_build_array(jsonb_build_object('channel_id', v_channel, 'in_use', true,
                                                             'channel_fee_rate', 0.28, 'packaging_amount', 400))),
            pg_temp.why('canales, condiciones de Centro y políticas por rubro')), 'guardar la configuración');
  if (select count(*) from menu.pricing_policies where group_id = v_group and level = 'category' and deleted_at is null) <> 4 then
    raise exception 'Faltan rubros de menú activos (Pastas, Risottos y arroces, Principales vegetarianos y de carne). No se cargó nada.';
  end if;

  -- 2. Platos (la Directora de Marca): el alta sin precio, la descripción y el estado. Todos quedan «Activo» salvo el
  --    Pollo, que sigue «En prueba» (su período de gracia).
  perform pg_temp.as_user(v_director);
  for r in select p.*, rc.id as recipe_id from pru_items p
             join recipes.recipes rc on rc.group_id = v_group and rc.brand_id = v_pastas and rc.name = p.recipe
                                    and rc.recipe_type = 'dish' and rc.deleted_at is null
            order by p.n loop
    v_id := (pg_temp.ok(menu.create_menu_item_with_price(v_centro, r.recipe_id, r.display_name, null,
                                                         pg_temp.why('alta del plato')), 'dar de alta un plato')
             ->> 'id')::uuid;
    perform pg_temp.ok(menu.save_menu_item(v_id, jsonb_build_object(
              'menu_description', r.description, 'status', case when r.trial then 'trial' else 'active' end),
              pg_temp.why(case when r.trial then 'descripción; sigue en prueba' else 'descripción y pasa a la carta' end)),
              'completar un plato');
    insert into pru_ids values ('item', r.n::text, v_id);
  end loop;

  -- 3. Precios de la marca y el de PedidosYa del pomodoro: los propone la Directora de Marca y los aprueba la Directora
  --    General (nunca quien los propuso).
  select jsonb_agg(x.e order by x.n) into v_items
    from (select p.n, jsonb_build_object('menu_item_id', i.id, 'list_value', p.brand_price) as e
            from pru_items p join pru_ids i on i.kind = 'item' and i.n = p.n::text where p.brand_price is not null
          union all
          select p.n + 100, jsonb_build_object('menu_item_id', i.id, 'channel_id', v_channel, 'list_value', p.delivery_price)
            from pru_items p join pru_ids i on i.kind = 'item' and i.n = p.n::text where p.delivery_price is not null) x;
  v_res := pg_temp.ok(menu.propose_prices(v_items, pg_temp.why('precios de la carta')), 'proponer los precios de la marca');
  perform pg_temp.as_user(v_gm);
  v_res := menu.decide_price_batch((v_res ->> 'batch_id')::uuid, 'approved', pg_temp.why('precios revisados'));
  if v_res ->> 'result' is distinct from 'applied' then
    raise exception 'La Directora General no pudo aprobar los precios de la marca: %. No se cargó nada.', v_res;
  end if;

  --    La excepción de Centro: la propone su Gerente y la aprueba la Directora General.
  perform pg_temp.as_user(v_manager);
  select jsonb_agg(jsonb_build_object('menu_item_id', i.id, 'restaurant_id', v_centro, 'list_value', p.centro_price))
    into v_items
    from pru_items p join pru_ids i on i.kind = 'item' and i.n = p.n::text where p.centro_price is not null;
  v_res := pg_temp.ok(menu.propose_prices(v_items, pg_temp.why('en Centro la porción es más grande')),
                      'proponer la excepción de Centro');
  perform pg_temp.as_user(v_gm);
  v_res := menu.decide_price_batch((v_res ->> 'batch_id')::uuid, 'approved', pg_temp.why('excepción revisada'));
  if v_res ->> 'result' is distinct from 'applied' then
    raise exception 'La Directora General no pudo aprobar la excepción de Centro: %. No se cargó nada.', v_res;
  end if;

  --    Las alarmas con los precios nuevos, como lo hace la cola cada minuto.
  perform set_config('request.jwt.claims', '', true);
  perform menu.process_alert_queue();

  -- 4. El osobuco sube: el Frigorífico manda una lista nueva (el osobuco, un 35 % más caro; lo demás igual) y Compras la
  --    acepta. La cocinera pide osobuco, el Gerente lo recibe, Compras carga la factura y la Controller la da por
  --    conforme (firma otra persona que la que aceptó la lista).
  perform pg_temp.as_user(v_buyer);
  select jsonb_agg(jsonb_build_object('name', i.raw_name, 'sku', i.supplier_sku,
                                      'list_price', case when i.purchase_product_id = v_osobuco
                                                         then round(i.list_price * 1.35, 2) else i.list_price end,
                                      'vat_rate', i.vat_rate, 'includes_vat', i.includes_vat)
                   order by i.line_order) into v_items
    from purchasing.price_list_items i
   where i.deleted_at is null
     and i.price_list_id = (select l.id from purchasing.price_lists l
                             where l.supplier_id = v_frigo and l.status = 'accepted' and l.deleted_at is null
                             order by l.valid_from desc, l.created_at desc limit 1);
  v_list := (pg_temp.ok(purchasing.create_price_list(v_frigo, v_today, v_today, v_items, 'Prueba de la Fase 4 para Soy',
                                                     pg_temp.why('lista nueva: sube el osobuco')),
                        'cargar la lista nueva del Frigorífico') ->> 'price_list_id')::uuid;
  perform pg_temp.ok(purchasing.accept_price_list(v_list, pg_temp.why('lista revisada')), 'aceptar la lista nueva');

  perform pg_temp.as_user(v_cook);
  v_order := (pg_temp.ok(purchasing.save_order_draft(null, v_centro, v_frigo,
                           jsonb_build_array(jsonb_build_object('purchase_product_id', v_osobuco, 'quantity', 3)),
                           null, null, pg_temp.why('osobuco para el ragú')), 'armar la orden de compra')
              ->> 'purchase_order_id')::uuid;
  perform pg_temp.ok(purchasing.submit_order(v_order, pg_temp.why('osobuco para el ragú')), 'mandar la orden de compra');

  perform pg_temp.as_user(v_manager);
  v_receipt := (pg_temp.ok(purchasing.start_receipt(v_order), 'empezar la recepción') ->> 'receipt_id')::uuid;
  perform pg_temp.ok(purchasing.add_receipt_attachment(v_receipt, pg_temp.photo('receipts', v_receipt),
                                                       'receipt_original', 1::smallint), 'adjuntar la foto de la recepción');
  perform pg_temp.ok(purchasing.add_receipt_attachment(v_receipt, pg_temp.photo('receipts', v_receipt),
                                                       'receipt_signed', 1::smallint), 'adjuntar la foto de la recepción');
  select jsonb_agg(jsonb_build_object('purchase_order_line_id', l.id, 'ok', true) order by l.line_order) into v_lines
    from purchasing.purchase_order_lines l where l.purchase_order_id = v_order and l.deleted_at is null;
  perform pg_temp.ok(purchasing.close_receipt(v_receipt, 'invoice_remito', null, v_lines, null,
                                              pg_temp.why('llegó todo')), 'cerrar la recepción');

  perform pg_temp.as_user(v_buyer);
  v_invoice := (purchasing.create_invoice(v_frigo, v_centro, array[v_order],
                  jsonb_build_object('invoice_class', 'invoice_a', 'point_of_sale', 2, 'number', 10650,
                                     'authorization_kind', 'cae', 'authorization_code', '76000000000107',
                                     'issuer_tax_id', '30500000127',
                                     'receiver_tax_id', (select le.tax_id from org.restaurants rs
                                                          join org.legal_entities le on le.id = rs.legal_entity_id
                                                         where rs.id = v_centro),
                                     'issued_on', v_today), pg_temp.why('factura del osobuco')) ->> 'invoice_id')::uuid;
  if v_invoice is null then
    raise exception 'No se pudo crear la factura del osobuco. No se cargó nada.';
  end if;
  perform pg_temp.ok(purchasing.add_invoice_attachment('invoices', v_invoice, pg_temp.photo('invoices', v_invoice),
                                                       1::smallint), 'adjuntar la foto de la factura');
  perform pg_temp.ok(purchasing.save_invoice(v_invoice, pg_temp.invoice_footer(v_invoice), null, null,
                                             pg_temp.why('el pie como en el papel')), 'guardar el pie de la factura');
  perform pg_temp.ok(purchasing.run_invoice_checks(v_invoice), 'controlar la factura');
  insert into pru_ids values ('invoice', 'osobuco', v_invoice);

  perform pg_temp.as_user(v_ctrl);
  v_res := purchasing.approve_invoice(v_invoice, pg_temp.why('revisada contra la recepción y la lista'));
  if coalesce(v_res ->> 'result', '') not in ('applied', 'approved', 'released') then
    raise exception 'La Controller no pudo dar por conforme la factura del osobuco: %. No se cargó nada.',
      coalesce(v_res ->> 'message', v_res::text);
  end if;

  --    El costo nuevo y las alarmas, como lo hacen las colas cada minuto: el aviso de la factura va antes del control.
  perform set_config('request.jwt.claims', '', true);
  -- La factura dejó recetas para recalcular. Si la cola devuelve 0 es porque pg_cron la estaba procesando en ese
  -- momento (toma un candado): se corta con un aviso claro en lugar de fallar en el control final.
  if costing.process_recalc_queue() = 0 then
    raise exception 'La cola de costos estaba ocupada (pg_cron la procesa cada minuto). No se cargó nada: volvé a correrlo.';
  end if;
  perform menu.process_alert_queue();
end
$$;

-- Verificar, no suponer: si algo no quedó como dice la guía, se deshace todo.
do $$
declare
  v_centro constant uuid := '00000000-0000-4000-8000-000000000201';
  v_bad    text;
begin
  -- Los 9 platos, con su estado.
  select string_agg(format('%s: %s', p.display_name, coalesce(m.status::text, 'no está')), '; ') into v_bad
    from pru_items p
    left join pru_ids i on i.kind = 'item' and i.n = p.n::text
    left join menu.menu_items m on m.id = i.id
   where m.status is distinct from (case when p.trial then 'trial' else 'active' end)::menu.menu_item_status;
  if v_bad is not null then
    raise exception 'Los platos no quedaron como dice la guía: %. No se cargó nada.', v_bad;
  end if;

  -- Los precios vigentes en Centro: los de la guía (la excepción de Centro manda sobre el de la marca).
  select string_agg(format('%s: %s (se esperaba %s)', p.display_name, coalesce(sp.list_value::text, 'sin precio'),
                           coalesce(coalesce(p.centro_price, p.brand_price)::text, 'sin precio')), '; ') into v_bad
    from pru_items p
    join pru_ids i on i.kind = 'item' and i.n = p.n::text
    left join lateral menu.resolve_sale_price(i.id, v_centro, menu.base_channel('00000000-0000-4000-8000-000000000001'),
                                             recipes.today(),
                                             menu.base_channel('00000000-0000-4000-8000-000000000001')) sp on true
   where sp.list_value is distinct from coalesce(p.centro_price, p.brand_price);
  if v_bad is not null then
    raise exception 'Los precios de Centro no quedaron como dice la guía: %. No se cargó nada.', v_bad;
  end if;

  -- Las alarmas abiertas de Centro: exactamente las de la guía, plato por plato.
  with expected (n, kind) as (
    values ('1', 'cost_drift'), ('2', 'price_inconsistent'), ('4', 'no_price'), ('6', 'no_recipe'),
           ('9', 'food_cost_high')),
  actual as (
    select i.n, a.kind::text as kind from menu.alerts a join pru_ids i on i.kind = 'item' and i.id = a.menu_item_id
     where a.restaurant_id = v_centro and a.status <> 'resolved')
  select string_agg(format('%s %s', coalesce(e.n, x.n), coalesce(e.kind, x.kind))
                    || case when x.n is null then ' (falta)' else ' (sobra)' end, '; ') into v_bad
    from expected e full join actual x on x.n = e.n and x.kind = e.kind
   where e.n is null or x.n is null;
  if v_bad is not null then
    raise exception 'Las alarmas de Centro no son las de la guía: %. No se cargó nada.', v_bad;
  end if;

  -- Un solo aviso de la factura, de Centro, con el Tagliatelle.
  if (select count(*) from menu.invoice_drift_notices n
       where n.invoice_id = (select id from pru_ids where kind = 'invoice')) <> 1
     or not exists (select 1 from menu.invoice_drift_notices n
                     where n.invoice_id = (select id from pru_ids where kind = 'invoice') and n.restaurant_id = v_centro
                       and (select id from pru_ids where kind = 'item' and n = '1') = any (n.item_ids)) then
    raise exception 'No quedó el aviso de la factura del osobuco con el Tagliatelle. No se cargó nada.';
  end if;

  -- La factura conforme y sus 3 fotos.
  if (select status::text from purchasing.invoices where id = (select id from pru_ids where kind = 'invoice'))
     <> 'released' then
    raise exception 'La factura del osobuco no quedó conforme. No se cargó nada.';
  end if;
  if (select count(*) from purchasing.attachments a join pru_files f on f.path = a.storage_path) <> 3 then
    raise exception 'Faltan fotos adjuntas (se esperaban 3). No se cargó nada.';
  end if;
end
$$;

-- Las cartas (Prompt 7, ADR-0078): una publicada y una en revisión para que Soy la apruebe. Las ventas de ayer de
-- Centro, con 2 productos sin plato (Prompt 5B, ADR-0079).
\ir demo-menu-cards.sql
\ir demo-sales.sql
\ir demo-menu-bands.sql

-- Control: lo que quedó cargado en Centro, en el salón, para comparar con la guía (los costos son los de este
-- ambiente). Se lee como la ve la Directora General.
select pg_temp.as_user('00000000-0000-4000-8000-000000000402') is null as sesion_de_direccion;
select p.display_name as plato, x.status as estado, x.reliability as costo, round(x.cost_value, 2) as costo_porcion,
       x.list_value as precio, round(x.net_value, 2) as neto, round(x.food_cost_rate * 100, 1) as food_cost_pct,
       round(x.net_margin, 2) as contribucion, round(x.drift_rate * 100, 1) as deriva_pct,
       x.suggested_list_value as sugerido
  from pru_items p
  join pru_ids i on i.kind = 'item' and i.n = p.n::text
  left join menu.item_margins('00000000-0000-4000-8000-000000000201', null, null, null) x on x.menu_item_id = i.id
 order by p.n;
select set_config('request.jwt.claims', '', true) is not null as sin_sesion;
select p.display_name as plato, a.kind as alarma, a.severity as severidad, a.summary as que_paso
  from menu.alerts a join pru_ids i on i.kind = 'item' and i.id = a.menu_item_id
  join pru_items p on p.n::text = i.n
 where a.restaurant_id = '00000000-0000-4000-8000-000000000201' and a.status <> 'resolved'
 order by a.priority desc;

\if :{?dry_run}
  rollback;
  \echo 'Ensayo (DRY_RUN): se hizo todo y se deshizo. No quedó nada cargado.'
  truncate pru_files;
\else
  commit;
  \echo 'Prueba de la Fase 4 cargada: canales, políticas, platos, precios, la factura del osobuco, las alarmas y las cartas.'
\endif

\endif

\if :{?files_out}
  \set QUIET on
  \pset tuples_only on
  \pset format unaligned
  \o :files_out
  select path from pru_files order by path;
  \o
  \pset tuples_only off
  \pset format aligned
  \set QUIET off
  select count(*) as fotos_para_subir from pru_files;
\endif
