-- Compras completa para Soy en staging (A1 de la revisión del 2026-12-08): los estados y medios que la prueba de la
-- Fase 3 no tenía, y aprobaciones pendientes pedidas por otras personas para que Dirección tenga qué aprobar.
-- SOLO DATOS INVENTADOS: los mismos 3 proveedores ficticios, números, CAE e importes de prueba.
--
-- Lo incluye demo-purchasing.sql (con \ir), DESPUÉS de cargar la Fase 3 o de ver que ya estaba: no se corre solo.
-- Usa sus variables (change_reason, dry_run) y su tabla de fotos (pru_files), y define sus propias funciones de ayuda
-- (iguales a las de demo-purchasing.sql), porque si la Fase 3 ya estaba cargada aquellas no existen en la sesión.
--
-- Como la Fase 3, todo pasa por las funciones de la app con la sesión de cada persona: la cocinera pide, el Gerente
-- recibe, Compras carga facturas, pagos y propuestas, la Controller aprueba la primera firma de un precio. Dirección no
-- hace nada: lo suyo queda pendiente para que lo apruebe Soy.
--
-- Se puede correr más de una vez: si ya está, no cambia nada. Si falta la Fase 3 (por ejemplo, en un ensayo DRY_RUN de
-- una base vacía, que la deshace), avisa y no carga nada. Si algo no queda como se espera, se deshace todo.
--
-- Qué suma (todo en Demo Pastas Centro):
--   Órdenes: un borrador, una pendiente de aprobación (la Distribuidora pasa a «requiere aprobación»), una con novedad
--            y una cancelada; y 6 más, recibidas, para las facturas de abajo.
--   Facturas: una cargada sin controlar, una cancelada, una observada para la Controller, un comprobante X y una nota a
--            mano de la Verdulería (que pasa a aceptarlos), y la de la Distribuidora conforme (no vencida).
--   Pagos: la orden de pago de la Distribuidora con 3 medios (transferencia, cheque y efectivo), un e-cheq, una tarjeta
--          y un pago con código al Frigorífico, y un pago anulado.
--   Aprobaciones: para Dirección, un precio con variación grande (ya aprobado por la Controller) y «proveedor sin
--                 aprobación de OC» (lo pide Compras); para la Controller, un precio de variación normal; para Compras,
--                 la orden pendiente.

select exists (select 1 from purchasing.price_lists
                where group_id = '00000000-0000-4000-8000-000000000001' and deleted_at is null
                  and notes = 'Prueba de la Fase 3 para Soy') as a1_base,
       exists (select 1 from purchasing.payment_orders
                where group_id = '00000000-0000-4000-8000-000000000001'
                  and notes = 'Prueba de Compras completa para Soy (A1)') as a1_loaded \gset

\if :a1_loaded
  \echo 'Compras completa (A1) ya estaba cargada: no se cambia nada.'
\elif :a1_base

begin;

select set_config('pru.reason', :'change_reason', true);

create or replace function pg_temp.as_user(p_user uuid) returns void language sql as $$
  select set_config('request.jwt.claims',
                    json_build_object('sub', p_user, 'role', 'authenticated', 'aal', 'aal2')::text, true)
$$;

create or replace function pg_temp.ok(p_res jsonb, p_step text) returns jsonb language plpgsql as $$
begin
  if p_res is null or p_res ->> 'result' = 'denied' then
    raise exception 'No se pudo %: %. No se cargó nada.', p_step, coalesce(p_res ->> 'message', 'sin respuesta');
  end if;
  return p_res;
end
$$;

create or replace function pg_temp.why(p_text text) returns text language sql as $$
  select current_setting('pru.reason') || ': ' || p_text
$$;

create or replace function pg_temp.photo(p_table text, p_id uuid) returns text language plpgsql as $$
declare
  v_path text := format('00000000-0000-4000-8000-000000000001/%s/%s/%s.jpg', p_table, p_id, gen_random_uuid());
begin
  insert into storage.objects (bucket_id, name, owner_id, metadata)
  values ('purchasing-documents', v_path, (select auth.uid())::text,
          '{"mimetype": "image/jpeg", "pru": "fase-3"}');
  insert into pru_files values (v_path);
  return v_path;
end
$$;

create or replace function pg_temp.product(p_n int) returns uuid language sql as $$
  select id from catalog.purchase_products
   where group_id = '00000000-0000-4000-8000-000000000001' and code = format('PRU-%s', lpad(p_n::text, 3, '0'))
     and deleted_at is null
$$;

create or replace function pg_temp.lines(p_items int[][]) returns jsonb language sql as $$
  select jsonb_agg(jsonb_build_object('purchase_product_id', pg_temp.product(p_items[i][1]), 'quantity', p_items[i][2])
                   order by i)
    from generate_subscripts(p_items, 1) i
$$;

create or replace function pg_temp.receive(p_order uuid, p_short boolean, p_paper purchasing.paper_kind, p_number text,
                                           p_cash numeric) returns uuid language plpgsql as $$
declare
  v_receipt uuid := (pg_temp.ok(purchasing.start_receipt(p_order), 'empezar una recepción') ->> 'receipt_id')::uuid;
  v_lines   jsonb;
begin
  perform pg_temp.ok(purchasing.add_receipt_attachment(v_receipt, pg_temp.photo('receipts', v_receipt),
                                                       'receipt_original', 1::smallint), 'adjuntar la foto de una recepción');
  perform pg_temp.ok(purchasing.add_receipt_attachment(v_receipt, pg_temp.photo('receipts', v_receipt),
                                                       'receipt_signed', 1::smallint), 'adjuntar la foto de una recepción');
  select jsonb_agg(case when p_short and l.line_order = 1
                        then jsonb_build_object('purchase_order_line_id', l.id, 'ok', false, 'issue', 'missing',
                                                'received_quantity', l.quantity - 1, 'note', 'Faltó un envase')
                        else jsonb_build_object('purchase_order_line_id', l.id, 'ok', true) end
                   order by l.line_order) into v_lines
    from purchasing.purchase_order_lines l where l.purchase_order_id = p_order and l.deleted_at is null;
  perform pg_temp.ok(purchasing.close_receipt(v_receipt, p_paper, p_number, v_lines, p_cash,
                                              pg_temp.why(case when p_short then 'faltó un envase del primer renglón'
                                                               else 'llegó todo' end)), 'cerrar una recepción');
  return v_receipt;
end
$$;

create or replace function pg_temp.invoice_lines(p_invoice uuid) returns jsonb language sql as $$
  select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
           'line_class', l.line_class, 'purchase_product_id', l.purchase_product_id,
           'purchase_order_line_id', l.purchase_order_line_id, 'raw_name', l.raw_name, 'supplier_sku', l.supplier_sku,
           'units', l.units, 'billed_quantity', l.billed_quantity, 'list_price', l.list_price,
           'bonus1_pct', l.bonus1_pct, 'bonus2_pct', l.bonus2_pct, 'bonus_per_unit_amount', l.bonus_per_unit_amount,
           'unit_price', l.unit_price, 'vat_rate', l.vat_rate, 'is_exempt', l.is_exempt,
           'internal_tax_amount', l.internal_tax_amount, 'line_amount', l.line_amount)) order by l.line_order), '[]')
    from purchasing.invoice_lines l where l.invoice_id = p_invoice and l.deleted_at is null
$$;

create or replace function pg_temp.invoice_footer(p_invoice uuid) returns jsonb language sql as $$
  select jsonb_build_object(
           'net_amount', x.net, 'exempt_amount', x.exempt, 'vat_amount', x.vat, 'internal_tax_amount', x.internal,
           'perception_amount', x.perception, 'total_amount', x.net + x.exempt + x.vat + x.internal + x.perception)
    from (select coalesce(sum(l.line_amount) filter (where not l.is_exempt), 0) as net,
                 coalesce(sum(l.line_amount) filter (where l.is_exempt), 0) as exempt,
                 case when purchasing.invoice_is_a(i.invoice_class)
                      then coalesce(sum(round(l.line_amount * coalesce(l.vat_rate, 0) / 100, 2)), 0) else 0 end as vat,
                 coalesce(sum(l.internal_tax_amount), 0) as internal,
                 coalesce((select sum(t.tax_amount) from purchasing.invoice_taxes t
                            where t.invoice_id = i.id and t.deleted_at is null), 0) as perception
            from purchasing.invoices i
            left join purchasing.invoice_lines l on l.invoice_id = i.id and l.deleted_at is null
           where i.id = p_invoice
           group by i.id, i.invoice_class) x
$$;

-- Una factura de una OC recibida, como la de la Fase 3, con dos diferencias: el CAE es opcional (el comprobante X y
-- la nota a mano no tienen) y el control también (p_check false: queda «cargada», como recién subida).
create or replace function pg_temp.a1_invoice(p_supplier uuid, p_order uuid, p_class text, p_pos int, p_number int,
                                              p_cae text, p_issued date, p_extra numeric, p_check boolean,
                                              p_reason text) returns uuid language plpgsql as $$
declare
  v_invoice uuid;
  v_lines   jsonb;
begin
  v_invoice := (purchasing.create_invoice(p_supplier, '00000000-0000-4000-8000-000000000201', array[p_order],
                  jsonb_strip_nulls(jsonb_build_object(
                    'invoice_class', p_class, 'point_of_sale', p_pos, 'number', p_number,
                    'authorization_kind', case when p_cae is not null then 'cae' end, 'authorization_code', p_cae,
                    'issuer_tax_id', (select tax_id from catalog.suppliers where id = p_supplier),
                    'receiver_tax_id', (select le.tax_id from org.restaurants r
                                         join org.legal_entities le on le.id = r.legal_entity_id
                                        where r.id = '00000000-0000-4000-8000-000000000201'),
                    'issued_on', p_issued)), pg_temp.why(p_reason)) ->> 'invoice_id')::uuid;
  if v_invoice is null then
    raise exception 'No se pudo crear la factura % (%).', p_number, p_reason;
  end if;
  perform pg_temp.ok(purchasing.add_invoice_attachment('invoices', v_invoice, pg_temp.photo('invoices', v_invoice),
                                                       1::smallint), 'adjuntar la foto de una factura');
  if p_extra <> 0 then
    v_lines := pg_temp.invoice_lines(v_invoice);
    v_lines := jsonb_set(jsonb_set(v_lines, '{0,unit_price}',
                                   to_jsonb((v_lines -> 0 ->> 'unit_price')::numeric + p_extra)),
                         '{0,line_amount}', to_jsonb((v_lines -> 0 ->> 'line_amount')::numeric
                                                     + p_extra * (v_lines -> 0 ->> 'billed_quantity')::numeric));
    perform pg_temp.ok(purchasing.save_invoice(v_invoice, '{}', v_lines, '[]', pg_temp.why('las líneas como en el papel')),
                       'guardar las líneas de una factura');
  end if;
  perform pg_temp.ok(purchasing.save_invoice(v_invoice, pg_temp.invoice_footer(v_invoice), null, null,
                                             pg_temp.why('el pie como en el papel')), 'guardar el pie de una factura');
  if p_check then
    perform pg_temp.ok(purchasing.run_invoice_checks(v_invoice), 'controlar una factura');
  end if;
  return v_invoice;
end
$$;

-- Un cambio en la ficha de un proveedor de la prueba: solo las condiciones de p_terms (lo demás queda como esté, también
-- lo que alguien haya cambiado a mano) y las cuentas de p_accounts, que se suman a las que tiene.
create or replace function pg_temp.a1_supplier(p_supplier uuid, p_terms jsonb, p_accounts jsonb, p_reason text)
returns void language plpgsql as $$
begin
  perform pg_temp.ok(purchasing.save_supplier_sheet(p_supplier, purchasing.supplier_sheet_stamp_internal(p_supplier),
            jsonb_strip_nulls(jsonb_build_object('terms', p_terms, 'accounts', p_accounts)),
            pg_temp.why(p_reason)), 'cambiar la ficha de un proveedor');
end
$$;

create temporary table a1_ids (kind text, n text, id uuid) on commit drop;
-- Las fotos que ya estaban en la lista (las de la Fase 3), para contar y, en un ensayo, sacar solo las de A1.
create temporary table a1_files_before on commit drop as select path from pru_files;

do $$
declare
  v_group    constant uuid := '00000000-0000-4000-8000-000000000001';
  v_centro   constant uuid := '00000000-0000-4000-8000-000000000201';  -- Demo Pastas Centro
  v_admin    constant uuid := '00000000-0000-4000-8000-000000000401';  -- Sofía, Superadministradora (grupo)
  v_manager  constant uuid := '00000000-0000-4000-8000-000000000404';  -- Gonzalo, Gerente de Demo Pastas Centro
  v_ctrl     constant uuid := '00000000-0000-4000-8000-000000000407';  -- Camila, Controller (grupo)
  v_buyer    constant uuid := '00000000-0000-4000-8000-000000000408';  -- Pablo, Compras (grupo)
  v_cook     constant uuid := '00000000-0000-4000-8000-000000000409';  -- Lucía, cocinera de Demo Pastas Centro
  v_today    constant date := recipes.today();
  v_verdu    uuid;
  v_frigo    uuid;
  v_distri   uuid;
  v_le       uuid;
  v_missing  text;
  v_bank     uuid;
  v_cash     uuid;
  v_card     uuid;
  v_order    uuid;
  v_invoice  uuid;
  v_payment  uuid;
  v_request  uuid;
  v_res      jsonb;
  v_amount   numeric;
  v_price    numeric;
  r          record;
begin
  select id into strict v_verdu  from catalog.suppliers where group_id = v_group and tax_id = '30500000119' and deleted_at is null;
  select id into strict v_frigo  from catalog.suppliers where group_id = v_group and tax_id = '30500000127' and deleted_at is null;
  select id into strict v_distri from catalog.suppliers where group_id = v_group and tax_id = '30500000135' and deleted_at is null;
  -- Guardas, como la Fase 3 (que no corre si ya estaba cargada): las personas de prueba activas y con su rol, y el
  -- local del Grupo Demo con su razón social. Nunca se actúa en nombre de una cuenta dada de baja.
  select string_agg(x.who, ', ') into v_missing
    from (values (v_admin, 'superadmin', null::uuid, 'Superadministradora'), (v_buyer, 'purchasing', null, 'Compras'),
                 (v_ctrl, 'controller', null, 'Controller'),
                 (v_manager, 'restaurant_manager', v_centro, 'Gerente de Demo Pastas Centro'),
                 (v_cook, 'cook', v_centro, 'Cocinera de Demo Pastas Centro')) as x (id, role, place, who)
   where not exists (select 1 from core.user_role_assignments a join core.roles ro on ro.id = a.role_id
                      where a.user_id = x.id and ro.code = x.role and a.group_id = v_group
                        and a.restaurant_id is not distinct from x.place and a.deleted_at is null
                        and a.valid_from <= now() and (a.valid_until is null or a.valid_until > now()))
      or not exists (select 1 from core.user_profiles u
                      where u.id = x.id and u.status = 'active' and u.deleted_at is null
                        and (u.locked_until is null or u.locked_until <= now()));
  if v_missing is not null then
    raise exception 'Faltan personas de prueba activas y con su rol: %. No se cargó nada.', v_missing;
  end if;
  select legal_entity_id into v_le from org.restaurants
   where id = v_centro and group_id = v_group and status = 'active' and deleted_at is null;
  if v_le is null then
    raise exception 'Demo Pastas Centro tiene que estar activo, en el Grupo Demo y con razón social. No se cargó nada.';
  end if;
  if (select count(*) from catalog.purchase_products where group_id = v_group and code like 'PRU-%'
                                                       and deleted_at is null and is_active) <> 28 then
    raise exception 'Faltan productos de compra de la prueba de la Fase 2 (PRU-001 a PRU-028). No se cargó nada.';
  end if;
  -- Lo que alguien pudo haber cargado a mano en staging y haría fallar la carga: se avisa antes.
  select string_agg(format('%s %s', s.name, x.label), ', ') into v_missing
    from (values (v_frigo, 'invoice_a', 2, 10700, 'A 0002-00010700'), (v_frigo, 'invoice_a', 2, 10701, 'A 0002-00010701'),
                 (v_frigo, 'invoice_a', 2, 10702, 'A 0002-00010702'), (v_verdu, 'non_fiscal', 4, 3361, 'X 0004-00003361'),
                 (v_verdu, 'handwritten_note', null, 3362, 'nota 3362'), (v_distri, 'invoice_a', 3, 22015, 'A 0003-00022015'))
         as x (supplier, class, pos, number, label)
    join catalog.suppliers s on s.id = x.supplier
   where exists (select 1 from purchasing.invoices i
                  where i.supplier_id = x.supplier and i.invoice_class::text = x.class
                    and coalesce(i.point_of_sale, 0) = coalesce(x.pos, 0) and i.number = x.number
                    and i.status <> 'cancelled' and i.deleted_at is null);
  if v_missing is not null then
    raise exception 'Ya hay facturas cargadas con los números de la prueba: %. No se cargó nada.', v_missing;
  end if;
  select string_agg(name, ', ') into v_missing from catalog.suppliers s
    join purchasing.supplier_terms t on t.supplier_id = s.id
   where s.id in (v_verdu, v_frigo, v_distri) and t.requires_po_approval and t.deleted_at is null;
  if v_missing is not null then
    raise exception 'Estos proveedores de la prueba ya requieren aprobación de OC (alguien lo cambió a mano): %. No se cargó nada.', v_missing;
  end if;
  if exists (select 1 from workflow.approval_requests ar join workflow.approval_workflows w on w.id = ar.workflow_id
              where w.code = 'purchasing.lower_po_approval' and ar.status = 'pending' and ar.deleted_at is null
                and ar.entity_id = v_distri) then
    raise exception 'Ya hay un pedido pendiente para que la Distribuidora deje de requerir aprobación. No se cargó nada.';
  end if;
  if exists (select 1 from workflow.approval_requests ar join workflow.approval_workflows w on w.id = ar.workflow_id
              where w.code in ('costing.approve_price', 'costing.approve_price_direction') and ar.status = 'pending'
                and ar.deleted_at is null and ar.entity_id in (pg_temp.product(15), pg_temp.product(20)))
     or exists (select 1 from costing.price_records p
                 where p.purchase_product_id in (pg_temp.product(15), pg_temp.product(20)) and p.deleted_at is null
                   and p.valid_from > v_today) then
    raise exception 'El aceite o la harina de la prueba ya tienen un precio pendiente o con fecha futura. No se cargó nada.';
  end if;

  -- 0. Preparación.
  --    La razón social suma una tarjeta (los pagos con tarjeta salen de una tarjeta propia). La Superadministradora,
  --    como en la Fase 3. Las cuentas que ya tenía no se tocan.
  --    La caja y la cuenta de la Fase 3 también, si faltan (la Fase 3 no las carga si la razón social ya tenía otras):
  --    la orden de pago usa solo las de la prueba, nunca una cargada a mano.
  perform pg_temp.as_user(v_admin);
  select jsonb_agg(x.item) into v_res
    from (values
      ('card', 'Tarjeta de prueba', '{"kind": "card", "name": "Tarjeta de prueba", "card_last4": "0000"}'::jsonb),
      ('cash', 'Caja de prueba', '{"kind": "cash", "name": "Caja de prueba"}'),
      ('bank', 'Cuenta de prueba', '{"kind": "bank", "name": "Cuenta de prueba", "bank": "Banco de Prueba",
                                     "cbu": "0000003100099999999999", "alias": "PRUEBA.CUENTA.OP"}'))
      as x (kind, name, item)
   where not exists (select 1 from org.legal_entity_accounts a
                      where a.legal_entity_id = v_le and a.kind::text = x.kind and a.name = x.name and a.is_active
                        and a.deleted_at is null);
  if v_res is not null then
    perform pg_temp.ok(org.save_legal_entity_accounts(v_le, v_res, pg_temp.why('cuentas de prueba para las órdenes de pago')),
                       'cargar las cuentas de prueba');
  end if;
  select id into strict v_bank from org.legal_entity_accounts
   where legal_entity_id = v_le and kind = 'bank' and name = 'Cuenta de prueba' and is_active and deleted_at is null
   order by created_at limit 1;
  select id into strict v_cash from org.legal_entity_accounts
   where legal_entity_id = v_le and kind = 'cash' and name = 'Caja de prueba' and is_active and deleted_at is null
   order by created_at limit 1;
  select id into strict v_card from org.legal_entity_accounts
   where legal_entity_id = v_le and kind = 'card' and name = 'Tarjeta de prueba' and is_active and deleted_at is null
   order by created_at limit 1;

  --    Compras: la Verdulería también da comprobante X y nota a mano; el Frigorífico suma un pago con código
  --    (PagoMisCuentas). La Distribuidora pasa a requerir aprobación más abajo, después de su orden del mes.
  perform pg_temp.as_user(v_buyer);
  perform pg_temp.a1_supplier(v_verdu, jsonb_build_object('billing_modes',
            (select jsonb_agg(distinct m) from (select unnest(t.billing_modes)::text as m from purchasing.supplier_terms t
                                                 where t.supplier_id = v_verdu and t.deleted_at is null
                                                union select unnest(array['non_fiscal', 'handwritten_note'])) x)),
            null, 'la Verdulería también da comprobante X y nota a mano');
  perform pg_temp.a1_supplier(v_frigo, null,
            '[{"method": "electronic_code", "electronic_code": "PMC-0000-PRUEBA", "holder_name": "Frigorífico El Corral (ficticio)"}]',
            'pago con código del Frigorífico');

  -- 1. Órdenes de compra. Las pide la cocinera.
  perform pg_temp.as_user(v_cook);
  for r in select * from (values
             ('borrador', v_verdu, array[[3, 2], [8, 1]], false, 'Verdura para el jueves (sin mandar)'),
             ('distri', v_distri, array[[14, 1], [17, 2]], true, 'Almacén del mes (pastas secas y tomate)'),
             ('novedad', v_frigo, array[[10, 2], [13, 1]], true, 'Carne para el martes'),
             ('cancelada', v_frigo, array[[11, 1]], true, 'Carne de más (se cancela)'),
             ('cargada', v_frigo, array[[12, 2]], true, 'Carne para el miércoles'),
             ('anulada', v_frigo, array[[10, 1]], true, 'Carne para el jueves'),
             ('observada', v_frigo, array[[13, 2]], true, 'Carne para el viernes'),
             ('x', v_verdu, array[[1, 2], [6, 1]], true, 'Verdura con comprobante X'),
             ('nota', v_verdu, array[[2, 2], [9, 1]], true, 'Verdura con nota a mano'))
             as x (n, supplier, items, submit, notes) loop
    v_order := (pg_temp.ok(purchasing.save_order_draft(null, v_centro, r.supplier, pg_temp.lines(r.items), null, null,
                                                       pg_temp.why(r.notes)), 'armar una orden de compra')
                ->> 'purchase_order_id')::uuid;
    if r.submit then
      perform pg_temp.ok(purchasing.submit_order(v_order, pg_temp.why(r.notes)), 'mandar una orden de compra');
    end if;
    insert into a1_ids values ('order', r.n, v_order);
  end loop;
  --    La Distribuidora pasa a requerir aprobación (subirla no pide aprobación; bajarla, sí: ver el punto 4), y la
  --    cocinera le pide aceite y harina: la orden queda esperando que la apruebe Compras.
  perform pg_temp.as_user(v_buyer);
  perform pg_temp.a1_supplier(v_distri, jsonb_build_object('requires_po_approval', true), null,
            'las órdenes de la Distribuidora pasan a requerir aprobación');
  perform pg_temp.as_user(v_cook);
  v_order := (pg_temp.ok(purchasing.save_order_draft(null, v_centro, v_distri, pg_temp.lines(array[[15, 2], [20, 1]]),
                                                     null, null, pg_temp.why('Almacén: aceite y harina')),
                         'armar una orden de compra') ->> 'purchase_order_id')::uuid;
  perform pg_temp.ok(purchasing.submit_order(v_order, pg_temp.why('Almacén: aceite y harina')), 'mandar una orden de compra');
  insert into a1_ids values ('order', 'aprobacion', v_order);
  --    La cancelada, por quien la pidió.
  perform pg_temp.ok(purchasing.cancel_order((select id from a1_ids where kind = 'order' and n = 'cancelada'),
                                             pg_temp.why('se pidió dos veces')), 'cancelar una orden de compra');
  --    La novedad la registra el Gerente: el Frigorífico avisa que le falta un corte.
  perform pg_temp.as_user(v_manager);
  perform pg_temp.ok(purchasing.record_order_news((select id from a1_ids where kind = 'order' and n = 'novedad'),
                                                  'shortage', pg_temp.why('el Frigorífico avisa que no tiene peceto hasta el jueves')),
                     'registrar una novedad');
  --    Las 6 que se facturan, recibidas por el Gerente.
  for r in select id, n from a1_ids where kind = 'order' and n in ('cargada', 'anulada', 'observada', 'x', 'nota', 'distri') loop
    perform pg_temp.receive(r.id, false, case when r.n in ('x', 'nota') then 'remito' else 'invoice_remito' end
                                         ::purchasing.paper_kind, null, null);
  end loop;

  -- 2. Facturas (Compras).
  perform pg_temp.as_user(v_buyer);
  insert into a1_ids
  select 'invoice', x.n,
         pg_temp.a1_invoice(x.supplier, (select id from a1_ids where kind = 'order' and n = x.n), x.class, x.pos, x.number, x.cae, v_today - x.days, x.extra, x.checked, x.reason)
    from (values
      ('cargada', v_frigo, 'invoice_a', 2, 10700, '76000000000121', 1, 0, false, 'Factura A del Frigorífico (recién cargada, sin controlar)'),
      ('anulada', v_frigo, 'invoice_a', 2, 10701, '76000000000122', 2, 0, true, 'Factura A del Frigorífico (se cargó dos veces: se cancela)'),
      ('observada', v_frigo, 'invoice_a', 2, 10702, '76000000000123', 2, 120, true, 'Factura A del Frigorífico (cobra de más: la revisa la Controller)'),
      ('x', v_verdu, 'non_fiscal', 4, 3361, null, 2, 0, true, 'Comprobante X de la Verdulería'),
      ('nota', v_verdu, 'handwritten_note', null, 3362, null, 1, 0, true, 'Nota a mano de la Verdulería'),
      ('distri', v_distri, 'invoice_a', 3, 22015, '76000000000124', 4, 0, true, 'Factura A de la Distribuidora (el almacén del mes)'))
      as x (n, supplier, class, pos, number, cae, days, extra, checked, reason);
  perform pg_temp.ok(purchasing.cancel_invoice((select id from a1_ids where kind = 'invoice' and n = 'anulada'),
                                               pg_temp.why('se cargó dos veces la misma factura')), 'cancelar una factura');

  --    La Controller da por conformes las que pasan por su firma (la lista la aceptó Compras). La observada que cobra
  --    de más queda para ella, en «Para dar conforme».
  perform pg_temp.as_user(v_ctrl);
  for r in select id, n from a1_ids where kind = 'invoice' and n in ('x', 'nota', 'distri') loop
    if (select status from purchasing.invoices where id = r.id) = 'observed' then
      v_res := purchasing.approve_invoice(r.id, pg_temp.why('revisada contra la recepción y la lista'));
      if coalesce(v_res ->> 'result', '') not in ('applied', 'approved', 'released') then
        raise exception 'La Controller no pudo dar por conforme la factura %: %', r.n, coalesce(v_res ->> 'message', v_res::text);
      end if;
    end if;
  end loop;

  -- 3. Pagos (Compras).
  perform pg_temp.as_user(v_buyer);
  --    La orden de pago de la Distribuidora, con 3 medios: la mitad por transferencia, un cheque propio y el resto en
  --    efectivo. Para que Soy pruebe la impresión.
  select id into v_invoice from a1_ids where kind = 'invoice' and n = 'distri';
  v_amount := purchasing.invoice_balance(v_invoice);
  v_res := pg_temp.ok(purchasing.register_payment_order(v_centro, v_distri, v_today, null,
             jsonb_build_array(
               jsonb_build_object('method', 'transfer', 'company_account_id', v_bank, 'amount', round(v_amount / 2, 2),
                                  'supplier_account_id', (select id from purchasing.supplier_payment_accounts
                                                           where supplier_id = v_distri and method = 'transfer'
                                                             and alias = 'trattoria.prueba' and deleted_at is null),
                                  'reference', 'TRF-PRUEBA-0002'),
               jsonb_build_object('method', 'check', 'company_account_id', v_bank, 'amount', round(v_amount * 0.3, 2),
                                  'check_number', '00012345', 'check_bank', 'Banco de Prueba',
                                  'check_due_on', v_today + 30),
               jsonb_build_object('method', 'cash', 'company_account_id', v_cash,
                                  'amount', v_amount - round(v_amount / 2, 2) - round(v_amount * 0.3, 2))),
             jsonb_build_array(jsonb_build_object('invoice_id', v_invoice, 'amount', v_amount)),
             'Prueba de Compras completa para Soy (A1)', pg_temp.why('orden de pago del almacén del mes')),
           'registrar la orden de pago');
  insert into a1_ids values ('payment_order', 'distri', (v_res ->> 'payment_order_id')::uuid);

  --    Al Frigorífico, a cuenta de la factura con nota de crédito: un e-cheq, una tarjeta y un pago con código. Se
  --    aplica hasta su saldo (en staging alguien pudo haberla pagado a mano); lo que sobra queda a cuenta.
  select id into v_invoice from purchasing.invoices
   where supplier_id = v_frigo and point_of_sale = 2 and number = 10590 and status in ('approved', 'released')
     and deleted_at is null;
  for r in select * from (values
             ('echeq', 'echeq'::purchasing.payment_method, v_bank, null::uuid, 12000, 'ECHEQ-PRUEBA-0001'),
             ('tarjeta', 'card', v_card, null, 5000, 'TARJ-PRUEBA-0001'),
             ('codigo', 'electronic_code', v_bank,
              (select id from purchasing.supplier_payment_accounts where supplier_id = v_frigo
                  and method = 'electronic_code' and electronic_code = 'PMC-0000-PRUEBA' and deleted_at is null), 8000,
              'PMC-PRUEBA-0001'))
             as x (n, method, account, supplier_account, amount, ref) loop
    v_res := pg_temp.ok(purchasing.register_payment_order(v_centro, v_frigo, v_today - 1, null,
               jsonb_build_array(jsonb_strip_nulls(jsonb_build_object(
                 'method', r.method, 'company_account_id', r.account, 'supplier_account_id', r.supplier_account,
                 'amount', r.amount, 'reference', r.ref,
                 'check_number', case when r.method = 'echeq' then '00067890' end,
                 'check_bank', case when r.method = 'echeq' then 'Banco de Prueba' end,
                 'check_due_on', case when r.method = 'echeq' then v_today + 15 end))),
               case when v_invoice is not null and purchasing.invoice_balance(v_invoice) > 0
                    then jsonb_build_array(jsonb_build_object('invoice_id', v_invoice,
                                                              'amount', least(r.amount, purchasing.invoice_balance(v_invoice))))
                    else '[]'::jsonb end,
               null, pg_temp.why('una parte de la factura del Frigorífico')), 'registrar un pago al Frigorífico');
    insert into a1_ids values ('payment_order', r.n, (v_res ->> 'payment_order_id')::uuid);
  end loop;

  --    Un pago suelto en efectivo a la Verdulería, cargado por error y anulado.
  v_payment := (pg_temp.ok(purchasing.register_payment(v_centro, v_verdu, v_today, 'cash', null, 1500, null,
                  jsonb_build_array(jsonb_build_object('invoice_id', (select id from a1_ids where kind = 'invoice' and n = 'x'),
                                                       'amount', 1500)),
                  pg_temp.why('pago del comprobante X')), 'registrar un pago') ->> 'payment_id')::uuid;
  perform pg_temp.ok(purchasing.void_payment(v_payment, pg_temp.why('se cargó dos veces')), 'anular un pago');
  insert into a1_ids values ('payment', 'anulado', v_payment);

  -- 4. Aprobaciones pendientes de otras personas.
  --    Compras pide que la Distribuidora deje de requerir aprobación de órdenes: lo aprueba Dirección (Soy).
  perform pg_temp.ok(purchasing.request_lower_po_approval(v_distri,
                       pg_temp.why('la Distribuidora entrega siempre bien: sus órdenes no necesitan aprobación')),
                     'pedir que la Distribuidora no requiera aprobación');
  --    Dos precios nuevos de Demo Pastas Centro: el aceite, un 30 % más caro (variación grande: después de la
  --    Controller lo aprueba Dirección), y la harina, un 4 % (lo aprueba la Controller).
  for r in select * from (values ('grande', 15, 1.30), ('normal', 20, 1.04)) as x (n, product, factor) loop
    select coalesce(
             (select gross_package_price from costing.price_records p
               where p.purchase_product_id = pg_temp.product(r.product) and p.scope_type = 'restaurant'
                 and p.restaurant_id = v_centro and p.deleted_at is null and p.valid_from <= v_today
               order by p.valid_from desc limit 1),
             (select gross_package_price from costing.price_records p
               where p.purchase_product_id = pg_temp.product(r.product) and p.scope_type = 'group'
                 and p.deleted_at is null and p.valid_from <= v_today
               order by p.valid_from desc limit 1)) into strict v_price;
    v_request := costing.propose_price(pg_temp.product(r.product), 'restaurant', null, v_centro, v_today,
                                       round(v_price * r.factor, 2), 'invoice', 21, true, 0, v_distri, 'test_value',
                                       'Precio inventado para la prueba de Compras (A1)',
                                       pg_temp.why('la Distribuidora avisó un aumento'));
    insert into a1_ids values ('price_request', r.n, v_request);
  end loop;
  perform pg_temp.as_user(v_ctrl);
  v_res := workflow.decide_approval((select id from a1_ids where kind = 'price_request' and n = 'grande'), 'approved',
                                    pg_temp.why('aumento revisado con la Distribuidora'));
  if coalesce(v_res ->> 'result', '') not in ('approved', 'applied', 'pending') then
    raise exception 'La Controller no pudo aprobar el precio con variación grande: %', coalesce(v_res ->> 'message', v_res::text);
  end if;

  perform set_config('request.jwt.claims', '', true);
end
$$;

-- Verificar, no suponer: si algo no quedó como se espera, se deshace todo.
do $$
declare
  v_bad text;
begin
  select string_agg(format('orden %s: %s (se esperaba %s)', i.n, coalesce(o.status::text, 'sin orden'), i.expected), '; ')
    into v_bad
    from (values ('borrador', 'draft'), ('aprobacion', 'pending_approval'), ('novedad', 'with_news'),
                 ('cancelada', 'cancelled')) as i (n, expected)
    left join a1_ids a on a.kind = 'order' and a.n = i.n
    left join purchasing.purchase_orders o on o.id = a.id
   where o.status::text is distinct from i.expected;
  if v_bad is not null then
    raise exception 'Las órdenes no quedaron como se esperaba: %. No se cargó nada.', v_bad;
  end if;
  select string_agg(format('factura %s: %s (se esperaba %s)', i.n, coalesce(v.status::text, 'sin factura'), i.expected), '; ')
    into v_bad
    from (values ('cargada', 'loaded'), ('anulada', 'cancelled'), ('observada', 'observed'), ('x', 'released'),
                 ('nota', 'released'), ('distri', 'paid')) as i (n, expected)
    left join a1_ids a on a.kind = 'invoice' and a.n = i.n
    left join purchasing.invoices v on v.id = a.id
   where v.status::text is distinct from i.expected;
  if v_bad is not null then
    raise exception 'Las facturas no quedaron como se esperaba: %. No se cargó nada.', v_bad;
  end if;
  -- Los medios de pago: efectivo, transferencia y cheque (orden de pago), e-cheq, tarjeta y código; y el anulado.
  if (select count(distinct p.method) from purchasing.payments p
       where p.payment_order_id in (select id from a1_ids where kind = 'payment_order') and p.deleted_at is null) <> 6
     or (select status::text from purchasing.payments where id = (select id from a1_ids where kind = 'payment' and n = 'anulado'))
        <> 'voided' then
    raise exception 'Faltan medios de pago o el pago anulado. No se cargó nada.';
  end if;
  -- Las aprobaciones pendientes: dos de Dirección (precio con variación grande y proveedor sin aprobación), una de la
  -- Controller (precio normal) y una de Compras (la orden de la Distribuidora).
  select string_agg(format('%s: %s (se esperaban %s)', i.code, coalesce(c.n, 0), i.expected), '; ') into v_bad
    from (values ('costing.approve_price_direction', 1), ('purchasing.lower_po_approval', 1),
                 ('costing.approve_price', 1), ('purchasing.approve_order', 1)) as i (code, expected)
    left join (select w.code, count(*)::int as n
                 from workflow.approval_requests r join workflow.approval_workflows w on w.id = r.workflow_id
                where r.status = 'pending' and r.deleted_at is null
                  and starts_with(r.reason, current_setting('pru.reason'))
                group by w.code) c on c.code = i.code
   where coalesce(c.n, 0) <> i.expected;
  if v_bad is not null then
    raise exception 'Las aprobaciones pendientes no quedaron como se esperaba: %. No se cargó nada.', v_bad;
  end if;
  -- Las 18 fotos: 2 por cada una de las 6 recepciones y una por cada una de las 6 facturas.
  if (select count(*) from purchasing.attachments a
       where a.storage_path in (select path from pru_files except select path from a1_files_before)) <> 18 then
    raise exception 'Faltan fotos adjuntas de Compras completa (se esperaban 18). No se cargó nada.';
  end if;
  if not exists (select 1 from purchasing.supplier_terms t join catalog.suppliers s on s.id = t.supplier_id
                  where s.group_id = '00000000-0000-4000-8000-000000000001' and s.tax_id = '30500000135'
                    and t.requires_po_approval and t.deleted_at is null) then
    raise exception 'La Distribuidora no quedó requiriendo aprobación de OC. No se cargó nada.';
  end if;
end
$$;

-- Control: lo que quedó cargado.
select a.kind as que, a.n, coalesce(o.status::text, i.status::text, p.status::text) as estado
  from a1_ids a
  left join purchasing.purchase_orders o on a.kind = 'order' and o.id = a.id
  left join purchasing.invoices i on a.kind = 'invoice' and i.id = a.id
  left join purchasing.payments p on a.kind = 'payment' and p.id = a.id
 where a.kind in ('order', 'invoice', 'payment') order by a.kind, a.n;
select po.number as orden_de_pago, s.name as proveedor, po.total_amount as total,
       string_agg(p.method::text, ', ' order by p.method) as medios
  from purchasing.payment_orders po join catalog.suppliers s on s.id = po.supplier_id
  join purchasing.payments p on p.payment_order_id = po.id and p.deleted_at is null
 where po.id in (select id from a1_ids where kind = 'payment_order')
 group by po.number, s.name, po.total_amount order by po.number;
select w.name as aprobacion_pendiente, w.approver_role_codes as la_aprueba, r.reason as motivo
  from workflow.approval_requests r join workflow.approval_workflows w on w.id = r.workflow_id
 where r.status = 'pending' and r.deleted_at is null and starts_with(r.reason, current_setting('pru.reason'))
 order by w.name;

\if :{?dry_run}
  rollback;
  \echo 'Ensayo (DRY_RUN) de Compras completa (A1): se hizo todo y se deshizo.'
  -- El rollback ya borró a1_files_before: en un ensayo, la lista de fotos queda vacía, como en la Fase 3.
  truncate pru_files;
\else
  commit;
  \echo 'Compras completa (A1) cargada: estados de órdenes y facturas, medios de pago y aprobaciones pendientes.'
\endif

\else
  \echo 'Falta la prueba de la Fase 3 (o se ensayó y se deshizo): Compras completa (A1) no se carga.'
\endif
