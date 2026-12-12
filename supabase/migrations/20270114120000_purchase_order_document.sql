-- C4 (revisión de staging de Soy, e07): la orden de compra completa, para imprimir o guardar en PDF.
-- Decisiones de Joaco (2026-12-12): el precio sale de la lista aceptada del proveedor y se congela al enviar; lo ven
-- solo quienes ven listas de precios; en lugar de versión, el estado y la fecha de envío (las OC no se corrigen).
-- El precio de la línea ya estaba protegido por columna (20261204120000): solo se lee por order_document.

-- Enviar: igual que antes, y antes de marcarla enviada congela el neto de la lista aceptada en cada línea.
create or replace function purchasing.send_order_internal(p_order_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_o    purchasing.purchase_orders;
  v_t    purchasing.supplier_terms;
  v_list uuid;
begin
  select * into v_o from purchasing.purchase_orders where id = p_order_id for update;
  select * into v_t from purchasing.supplier_terms where supplier_id = v_o.supplier_id and deleted_at is null;
  if v_t.po_channel is null or v_t.po_channel_target is null then
    raise exception 'El proveedor no tiene canal para recibir órdenes de compra: cargalo en su ficha.'
      using errcode = '22023';
  end if;
  -- La lista vigente del proveedor (aceptada y ya en vigencia). Un artículo de proveedor es un envase: si la lista lo
  -- repite, vale su primer renglón, igual que en la variación de listas (v_price_list_changes); sin lista, las líneas quedan sin precio (la hoja lo avisa).
  select l.id into v_list from purchasing.price_lists l
   where l.supplier_id = v_o.supplier_id and l.status = 'accepted' and l.deleted_at is null
     and l.valid_from <= recipes.today()
   order by l.valid_from desc, l.created_at desc limit 1;
  if v_list is not null then
    update purchasing.purchase_order_lines ol
       set unit_price = x.net, price_list_item_id = x.item_id
      from (select distinct on (i.purchase_product_id) i.purchase_product_id, i.id as item_id,
                   purchasing.net_list_price(i.list_price, i.bonus1_pct, i.bonus2_pct, i.bonus_per_unit_amount) as net
              from purchasing.price_list_items i
             where i.price_list_id = v_list and i.deleted_at is null and i.purchase_product_id is not null
             order by i.purchase_product_id, i.line_order) x
     where ol.purchase_order_id = v_o.id and ol.deleted_at is null and ol.purchase_product_id = x.purchase_product_id
       and x.net >= 0;
  end if;
  insert into purchasing.outbound_messages (group_id, channel, target, subject, body, source_table, source_id)
  values (v_o.group_id, v_t.po_channel, v_t.po_channel_target,
          format('Orden de compra %s', v_o.number), purchasing.order_message(v_o.id), 'purchase_orders', v_o.id);
  update purchasing.purchase_orders set status = 'sent', sent_at = now(), sent_channel = v_t.po_channel
   where id = v_o.id;
end
$$;
comment on function purchasing.send_order_internal(uuid) is
  'Interna: congela en cada línea el neto de la lista aceptada del proveedor, pone el mensaje de la OC en la cola de envío (por el canal de la ficha) y la marca enviada.';
revoke execute on function purchasing.send_order_internal(uuid) from public;

-- La OC completa para la hoja: encabezado, local, proveedor, condición de pago, líneas, quién emitió y quién aprobó.
-- Precios, subtotales y total solo con purchasing.view_price_lists en el grupo. Null si la sesión no ve la OC.
create function purchasing.order_document(p_order_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_o      purchasing.purchase_orders;
  v_r      org.restaurants;
  v_le     org.legal_entities;
  v_s      catalog.suppliers;
  v_t      purchasing.supplier_terms;
  v_pay    purchasing.supplier_payment_terms;
  v_prices boolean;
  v_lines  jsonb;
  v_total  numeric;
  v_miss   integer;
  v_ar     workflow.approval_requests;
begin
  select * into v_o from purchasing.purchase_orders where id = p_order_id and deleted_at is null;
  if v_o.id is null or not purchasing.can_in_restaurant('purchasing.view_orders', v_o.restaurant_id) then
    return null;
  end if;
  v_prices := core.has_permission_in_group('purchasing.view_price_lists', v_o.group_id);
  select * into v_r from org.restaurants where id = v_o.restaurant_id;
  select * into v_le from org.legal_entities where id = v_r.legal_entity_id and deleted_at is null;
  select * into v_s from catalog.suppliers where id = v_o.supplier_id;
  select * into v_t from purchasing.supplier_terms where supplier_id = v_o.supplier_id and deleted_at is null;
  select * into v_pay from purchasing.supplier_payment_terms where supplier_id = v_o.supplier_id and deleted_at is null;
  select * into v_ar from workflow.approval_requests where id = v_o.approval_request_id and status = 'approved';

  select jsonb_agg(jsonb_build_object(
           'line_order', x.line_order, 'sku', x.supplier_sku, 'name', x.name,
           'quantity', x.quantity, 'unit', coalesce(x.package_name, x.unit_name), 'note', x.line_note)
         || case when v_prices then jsonb_build_object(
              'unit_price', ol.unit_price, 'subtotal', round(ol.unit_price * x.quantity, 2)) else '{}'::jsonb end
         order by x.line_order),
         sum(round(ol.unit_price * x.quantity, 2)),
         count(*) filter (where ol.unit_price is null)
    into v_lines, v_total, v_miss
    from purchasing.order_lines(v_o.id) x
    join purchasing.purchase_order_lines ol
      on ol.purchase_order_id = v_o.id and ol.line_order = x.line_order and ol.deleted_at is null;

  return jsonb_build_object(
    'number', v_o.number, 'status', v_o.status, 'created_at', v_o.created_at, 'sent_at', v_o.sent_at,
    'expected_on', v_o.expected_delivery_on, 'notes', v_o.notes,
    'restaurant', jsonb_build_object(
      'name', v_r.name,
      'legal_name', coalesce(v_le.name, v_r.legal_name),
      'tax_id', coalesce(v_le.tax_id, v_r.tax_id),
      'address', v_r.address, 'locality', v_r.locality, 'phone', v_r.phone,
      'receiving_from', to_char(v_t.receiving_from::time, 'HH24:MI'),
      'receiving_to', to_char(v_t.receiving_to::time, 'HH24:MI'),
      'customer_number', (select c.customer_number from purchasing.supplier_customer_numbers c
                           where c.supplier_id = v_o.supplier_id and c.restaurant_id = v_o.restaurant_id
                             and c.deleted_at is null limit 1)),
    'supplier', jsonb_build_object('name', v_s.name, 'trade_name', v_s.trade_name, 'tax_id', v_s.tax_id),
    'payment', case when v_pay.id is null then null
               else jsonb_build_object('terms', v_pay.payment_terms, 'days', v_pay.payment_days) end,
    'issued_by', core.display_name(v_o.requested_by),
    'approved_by', case when v_ar.id is not null then core.display_name(v_ar.resolved_by) end,
    'approved_at', v_ar.resolved_at,
    'prices', v_prices,
    'lines', coalesce(v_lines, '[]'::jsonb),
    'total', case when v_prices then v_total end,
    'missing_prices', case when v_prices then v_miss end);
end
$$;
comment on function purchasing.order_document(uuid) is
  'La orden de compra completa para imprimir: local (razón social, CUIT, dirección, horario de recepción), proveedor, condición de pago, líneas, quién la emitió y quién la aprobó. Precios y total solo para quien ve listas de precios. Vacío si la sesión no ve la OC.';
revoke execute on function purchasing.order_document(uuid) from public, anon;
grant execute on function purchasing.order_document(uuid) to authenticated;

comment on column purchasing.purchase_order_lines.unit_price is
  'Precio neto por envase, en pesos, congelado al enviar la OC desde la lista aceptada y vigente del proveedor (C4). Vacío si no había lista o el artículo no estaba. Solo se lee por purchasing.order_document.';
