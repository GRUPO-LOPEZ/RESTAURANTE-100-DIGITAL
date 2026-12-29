-- Completar la factura con lo que leyó la IA (ADR-0105). Personas del seed: ...0408 Compras (la que lee), ...0401
-- superadmin. Los datos leídos son inventados. Se arma sobre la primera factura del seed, como borrador recién cargado.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(20);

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
create temporary table t as
  select id as inv, supplier_id, restaurant_id, group_id, gen_random_uuid() as run, gen_random_uuid() as prop
    from purchasing.invoices where deleted_at is null and invoice_class = 'invoice_a' order by created_at, id limit 1;
grant select on t to authenticated;

-- Un producto del proveedor, para el renglón que sí se reconoce (viene en cajas y se factura por envase).
create temporary table prod as
  select p.id, p.description, p.billed_by_weight from catalog.purchase_products p, t
   where p.supplier_id = t.supplier_id and p.deleted_at is null and p.is_active and not p.billed_by_weight
   order by p.created_at, p.id limit 1;

set local session_replication_role = replica;
update purchasing.invoices i
   set created_by = pg_temp.u(408), status = 'loaded', edited_by = '{}', cancelled_reason = null, approved_by = null,
       approved_at = null, due_on = i.issued_on, due_on_source = 'terms', net_amount = 0, exempt_amount = 0,
       vat_amount = 0, internal_tax_amount = 0, perception_amount = 0, discount_amount = 0, rounding_amount = 0,
       total_amount = 0, receiver_tax_id = null, remito_refs = null
  from t where i.id = t.inv;
insert into ai.agent_runs (id, group_id, restaurant_id, agent, status, model, duration_ms, created_by)
select run, group_id, restaurant_id, 'invoice_reader', 'ok', 'm', 1, pg_temp.u(408) from t;
insert into ai.agent_proposals (id, group_id, restaurant_id, run_id, requested_by, kind, status, invoice_id, proposal)
select t.prop, t.group_id, t.restaurant_id, t.run, pg_temp.u(408), 'invoice', 'draft_created', t.inv,
       jsonb_build_object(
         'items', jsonb_build_array(
           jsonb_build_object('descripcion', prod.description, 'cantidad', 2, 'unidad', 'kg', 'precio_unitario', 100,
                              'subtotal', 180, 'bonificacion_pct', 10, 'alicuota', 21, 'clase', 'mercaderia'),
           jsonb_build_object('descripcion', 'Artículo inventado que no existe', 'codigo', 'ZZ-9', 'cantidad', 1,
                              'precio_unitario', 800, 'subtotal', 800, 'alicuota', 21, 'clase', 'mercaderia'),
           jsonb_build_object('descripcion', 'Flete', 'cantidad', 1, 'precio_unitario', 20, 'subtotal', 20,
                              'alicuota', 21, 'clase', 'flete'),
           jsonb_build_object('descripcion', 'Renglón sin cantidad', 'cantidad', 0, 'precio_unitario', 5,
                              'clase', 'mercaderia')),
         'lineas', jsonb_build_array(jsonb_build_object('alicuota', 21, 'neto', 1000, 'iva', 210)),
         'percepciones', jsonb_build_array(jsonb_build_object('tipo', 'iibb', 'jurisdiccion', 'CABA', 'importe', 30)),
         'remitos', jsonb_build_array('0001-00000123'),
         'receptor_cuit', '30999999995',
         'vencimiento', (recipes.today() + 15)::text,
         'total', 1240)
  from t, prod;
set local session_replication_role = origin;

create function pg_temp.fill(p_user int) returns jsonb language sql as $$
  select pg_temp.q(pg_temp.u(p_user), format('select purchasing.ai_fill_invoice(%L, %L)::text', t.prop, t.inv))::jsonb from t
$$;

select is(pg_temp.fill(401) ->> 'result', 'denied', 'otra persona no completa con una lectura ajena');
create temporary table res as select pg_temp.fill(408) as r;
select is((select r - 'new_unmapped' from res), '{"result": "applied", "lines": 3, "skipped": 1, "taxes": 1}'::jsonb,
          'carga 3 renglones, informa el que no pudo y la percepción');
select is((select (r ->> 'new_unmapped')::int from res), 1, 'el artículo desconocido va a la cola de mapeo');
select is((select l.purchase_product_id from purchasing.invoice_lines l, t
            where l.invoice_id = t.inv and l.deleted_at is null and l.line_order = 1),
          (select id from prod), 'el artículo conocido queda reconocido');
select is((select billed_quantity::numeric(10,2) || ' ' || unit_price::numeric(10,2) || ' ' || line_amount::numeric(10,2)
                  || ' ' || bonus1_pct || ' ' || list_price::numeric(10,2)
             from purchasing.invoice_lines l, t where l.invoice_id = t.inv and l.deleted_at is null and l.line_order = 1),
          '2.00 90.00 180.00 10.00 100.00', 'con bonificación: precio neto, importe, bonificación y precio de lista');
select is((select line_class::text from purchasing.invoice_lines l, t
            where l.invoice_id = t.inv and l.deleted_at is null and l.line_order = 3), 'freight',
          'el flete entra como flete y no va a la cola');
select is((select tax_kind::text || ' ' || jurisdiction || ' ' || tax_amount::numeric(10,2)
             from purchasing.invoice_taxes x, t where x.invoice_id = t.inv and x.deleted_at is null),
          'iibb CABA 30.00', 'la percepción queda cargada');
select is((select net_amount::numeric(10,2) || ' ' || vat_amount::numeric(10,2) || ' ' || perception_amount::numeric(10,2)
                  || ' ' || total_amount::numeric(10,2) from purchasing.invoices i, t where i.id = t.inv),
          '1000.00 210.00 30.00 1240.00', 'los importes quedan cargados porque dan el total');
select is((select due_on_source::text || ' ' || (due_on = recipes.today() + 15)::text || ' ' || remito_refs
             from purchasing.invoices i, t where i.id = t.inv),
          'printed true 0001-00000123', 'el vencimiento impreso y el remito');
select ok((select review::text from ai.agent_proposals p, t where p.id = t.prop)
          ~ 'viene en «kg».*' and (select review::text from ai.agent_proposals p, t where p.id = t.prop) ~ 'otro CUIT',
          'queda para revisar la unidad que no coincide y el CUIT de otro receptor');
select is((select status::text from purchasing.invoices i, t where i.id = t.inv), 'loaded',
          'la factura sigue cargada: controlar y dar conforme es de la persona');
select is(pg_temp.fill(408) ->> 'result', 'denied', 'se completa una sola vez');
select ok(exists (select 1 from audit.audit_events a, t where a.table_name = 'agent_proposals' and a.record_id = t.prop
                   and a.reason = 'Factura completada con la lectura de la IA'), 'queda auditado');
select ok(not has_function_privilege('anon', 'purchasing.ai_fill_invoice(uuid, uuid)', 'execute'),
          'anónimo no puede completar');

select ok((select review::text from ai.agent_proposals p, t where p.id = t.prop) ~ 'Renglón 3: «Flete» no es mercadería',
          'un cargo que no es mercadería queda para revisar');
-- ...0401 puede dar el conforme: ve los avisos, sin el id de la propuesta. ...0409 (cocina) no ve nada.
select is((select pg_temp.q(pg_temp.u(401), format('select purchasing.ai_invoice_reading(%L)::text', t.inv))::jsonb
                  ?& array['review'] from t), true, 'quien da el conforme ve qué había que revisar');
select is((select pg_temp.q(pg_temp.u(409), format('select purchasing.ai_invoice_reading(%L)::text', t.inv))::jsonb ->> 'result' from t),
          'none', 'sin permiso de cargar ni de conforme no se ve la lectura');

-- Si los importes no dan el total, no se cargan.
set local session_replication_role = replica;
update ai.agent_proposals p set filled_at = null, proposal = p.proposal || '{"total": 5000}' from t where p.id = t.prop;
update purchasing.invoices i set total_amount = 0, net_amount = 0, vat_amount = 0, perception_amount = 0,
       edited_by = '{}' from t where i.id = t.inv;
set local session_replication_role = origin;
select is((pg_temp.fill(408) ->> 'result') || ' '
          || (select total_amount::numeric(10,0)::text from purchasing.invoices i, t where i.id = t.inv),
          'applied 0', 'si los importes no dan el total, quedan para cargar a mano');

-- Una A con la alícuota solo al pie, el neto ya bonificado y «otros impuestos».
set local session_replication_role = replica;
update ai.agent_proposals p set filled_at = null, proposal = p.proposal || jsonb_build_object(
         'items', jsonb_build_array(jsonb_build_object('descripcion', 'Flete', 'cantidad', 1, 'precio_unitario', 1000,
                                    'subtotal', 1000, 'alicuota', 0, 'clase', 'flete')),
         'lineas', jsonb_build_array(jsonb_build_object('alicuota', 21, 'neto', 900, 'iva', 189)),
         'descuento', 100, 'otros_impuestos', 11, 'percepciones', '[]'::jsonb, 'total', 1100)
  from t where p.id = t.prop;
update purchasing.invoices i set edited_by = '{}' from t where i.id = t.inv;
set local session_replication_role = origin;
create temporary table res2 as select pg_temp.fill(408) as r;
select is((select r ->> 'result' from res2) || ' ' || (select vat_rate::numeric(5,1)::text
             from purchasing.invoice_lines l, t where l.invoice_id = t.inv and l.deleted_at is null),
          'applied 21.0', 'sin alícuota en el renglón, toma la única del pie');
select is((select net_amount::numeric(10,0) || ' ' || discount_amount::numeric(10,0) || ' ' || perception_amount::numeric(10,0)
             || ' ' || total_amount::numeric(10,0) from purchasing.invoices i, t where i.id = t.inv),
          '1000 100 11 1100', 'el neto queda antes de la bonificación y «otros impuestos» con las percepciones');

select * from finish();
rollback;
