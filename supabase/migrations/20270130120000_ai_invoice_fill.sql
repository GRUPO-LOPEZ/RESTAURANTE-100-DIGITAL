-- Lector de facturas con IA, segunda parte (ADR-0105): lo que leyó la IA completa la factura que la persona acaba de
-- crear. Renglones, percepciones y el resto de la cabecera salen de la propuesta GUARDADA (el navegador no la toca) y
-- entran por las mismas funciones que la carga a mano. La persona sigue controlando y dando el conforme.

-- Una factura larga no entra en 64 KB.
alter table ai.agent_proposals drop constraint agent_proposals_proposal_check;
alter table ai.agent_proposals add constraint agent_proposals_proposal_check
  check (jsonb_typeof(proposal) = 'object' and pg_column_size(proposal) < 262144);

comment on column ai.agent_proposals.proposal is 'Lo que leyó el agente, como lo devolvió la función de servidor. Hasta 256 KB.';

alter table ai.agent_proposals add column filled_at timestamptz;
comment on column ai.agent_proposals.filled_at is
  'Cuándo se completó la factura con lo leído. Se hace una sola vez; vacío si todavía no.';

create function purchasing.ai_fill_invoice(p_proposal_id uuid, p_invoice_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_p        ai.agent_proposals;
  v_inv      purchasing.invoices;
  v_new_inv  purchasing.invoices;
  v_data     jsonb;
  v_review   jsonb := '[]'::jsonb;
  v_rows     integer[] := '{}';
  v_cuit     text;
  v_rate     numeric;
  v_other    numeric;
  v_header   jsonb := '{}'::jsonb;
  v_lines    jsonb := '[]'::jsonb;
  v_units    text[] := '{}';
  v_taxes    jsonb;
  v_item     jsonb;
  v_i        integer := 0;
  v_skipped  integer := 0;
  v_new      integer := 0;
  v_loaded   integer := 0;
  v_perc     integer := 0;
  v_name     text;
  v_class    text;
  v_qty      numeric;
  v_price    numeric;
  v_sub      numeric;
  v_bonus    numeric;
  v_unit     numeric;
  v_vat      numeric;
  v_is_a     boolean;
  v_net      numeric;
  v_exempt   numeric;
  v_vatsum   numeric;
  v_internal numeric;
  v_percsum  numeric;
  v_discount numeric;
  v_total    numeric;
  v_diff     numeric;
  v_text     text;
  r          record;
begin
  select * into v_p from ai.agent_proposals where id = p_proposal_id and deleted_at is null for update;
  select * into v_inv from purchasing.invoices where id = p_invoice_id and deleted_at is null for update;
  if v_p.id is null or v_p.requested_by is distinct from core.current_actor_id() or v_p.status <> 'draft_created'
     or v_p.filled_at is not null or v_inv.id is null or v_p.invoice_id is distinct from v_inv.id
     or v_inv.status <> 'loaded' or cardinality(v_inv.edited_by) > 0
     or not purchasing.can_in_restaurant('purchasing.manage_invoices', v_p.restaurant_id) then
    return core.deny('purchasing.ai_fill_invoice', 'No podés completar esa factura con esa lectura.', null,
                     jsonb_build_object('proposal_id', p_proposal_id, 'invoice_id', p_invoice_id),
                     v_p.group_id, null, v_p.restaurant_id);
  end if;
  v_data := v_p.proposal;
  v_is_a := purchasing.invoice_is_a(v_inv.invoice_class);
  perform core.set_change_context('Factura completada con la lectura de la IA', 'agent');

  -- 1. Los renglones. Si algo falla, quedan los que ya tenía (los de la orden) y se avisa.
  begin
    if jsonb_array_length(coalesce(v_data -> 'items', '[]'::jsonb)) > 600 then
      raise exception 'Demasiados renglones.';
    end if;
    if v_is_a and coalesce((v_data ->> 'exento')::numeric, 0) = 0 and coalesce((v_data ->> 'no_gravado')::numeric, 0) = 0 then
      select case when count(distinct (x ->> 'alicuota')::numeric) = 1 then max((x ->> 'alicuota')::numeric) end
        into v_rate from jsonb_array_elements(coalesce(v_data -> 'lineas', '[]'::jsonb)) x
       where (x ->> 'iva')::numeric > 0;
    end if;
    for v_item in select value from jsonb_array_elements(coalesce(v_data -> 'items', '[]'::jsonb)) loop
      v_i := v_i + 1;
      v_name := left(btrim(coalesce(v_item ->> 'descripcion', '')), 200);
      v_qty := round((v_item ->> 'cantidad')::numeric, 6);
      v_price := (v_item ->> 'precio_unitario')::numeric;
      v_sub := (v_item ->> 'subtotal')::numeric;
      v_bonus := least(greatest(coalesce((v_item ->> 'bonificacion_pct')::numeric, 0), 0), 100);
      v_class := case v_item ->> 'clase'
                   when 'flete' then 'freight' when 'servicio' then 'service' when 'envase' then 'deposit'
                   when 'redondeo' then 'rounding' when 'regalo' then 'free_of_charge' else 'product' end;
      v_bonus := round(v_bonus, 2);
      if v_name !~ '[[:alnum:]]' or v_qty is null or v_qty <= 0 or coalesce(v_price, 0) < 0 or coalesce(v_sub, 0) < 0 then
        v_skipped := v_skipped + 1;
        v_review := v_review || jsonb_build_object('campo', 'renglones',
          'motivo', format('Renglón %s: no se pudo cargar (revisá la cantidad y el precio).', v_i));
        continue;
      end if;
      if v_class = 'free_of_charge' then
        v_bonus := 100;
      elsif v_bonus >= 99 then
        if v_class = 'product' then
          v_class := 'free_of_charge';
        else
          v_bonus := 0;
        end if;
      end if;
      v_unit := case
                  when v_class = 'free_of_charge' then 0
                  -- El precio impreso, si con la cantidad da el importe (así coincide con la lista); si no, el que sale del importe.
                  when coalesce(v_sub, 0) > 0
                       and abs(v_qty * round(coalesce(v_price, 0) * (1 - v_bonus / 100), 4) - v_sub) > 0.01
                    then round(v_sub / v_qty, 4)
                  else round(coalesce(v_price, 0) * (1 - v_bonus / 100), 4)
                end;
      v_vat := (v_item ->> 'alicuota')::numeric;
      if v_is_a and coalesce(v_vat, 0) = 0
         and exists (select 1 from jsonb_array_elements(coalesce(v_data -> 'lineas', '[]'::jsonb)) x
                      where (x ->> 'iva')::numeric > 0) then
        v_vat := v_rate;
      end if;
      if v_class <> 'free_of_charge' and v_unit <= 0 then
        v_review := v_review || jsonb_build_object('campo', 'renglones',
          'motivo', format('Renglón %s: no se leyó el precio. Completalo.', v_i));
      end if;
      v_lines := v_lines || jsonb_strip_nulls(jsonb_build_object(
        'line_class', v_class, 'raw_name', v_name,
        'supplier_sku', nullif(left(btrim(coalesce(v_item ->> 'codigo', '')), 40), ''),
        'billed_quantity', v_qty,
        'list_price', case when v_bonus > 0 then round(v_price, 4) end,
        'bonus1_pct', v_bonus, 'unit_price', v_unit,
        'vat_rate', case when v_vat in (2.5, 5, 10.5, 21, 27) or (v_is_a and v_vat = 0) then v_vat end,
        'line_amount', case when v_class <> 'free_of_charge' and abs(v_qty * v_unit - v_sub) <= 0.01 then round(v_sub, 2)
                            else round(v_qty * v_unit, 2) end));
      v_units := v_units || lower(btrim(coalesce(v_item ->> 'unidad', '')));
      v_rows := v_rows || v_i;
      -- Un cargo que no es mercadería no se compara con la orden ni con la lista: lo mira una persona.
      if v_class in ('freight', 'service', 'deposit') then
        v_review := v_review || jsonb_build_object('campo', 'renglones',
          'motivo', format('Renglón %s: «%s» no es mercadería ($ %s). Confirmá que corresponde.',
                           v_i, left(v_name, 80), round(v_qty * v_unit, 2)));
      end if;
    end loop;
    v_loaded := jsonb_array_length(v_lines);
    if v_loaded > 0 then
      v_new := purchasing.write_invoice_lines(v_inv, v_lines);
    end if;
  exception when others then
    v_loaded := 0;
    v_new := 0;
    -- Los avisos propios de la base ya vienen en español y dicen la línea.
    v_review := jsonb_build_array(jsonb_build_object('campo', 'renglones',
      'motivo', 'No pudimos cargar los renglones leídos: cargalos a mano. ' ||
                case when sqlstate = '22023' then sqlerrm else '(código ' || sqlstate || ')' end)) || v_review;
  end;

  if v_loaded > 0 then
    -- El peso o las unidades que venían de la recepción no se pierden al reemplazar los renglones de la orden.
    update purchasing.invoice_lines n
       set units = o.units
      from purchasing.invoice_lines o
     where n.invoice_id = v_inv.id and n.deleted_at is null and n.units is null
       and o.invoice_id = v_inv.id and o.deleted_at is not null and o.units is not null
       and o.purchase_order_line_id = n.purchase_order_line_id;
    -- Sin alícuota leída, la de la lista de precios del proveedor; si tampoco hay, se avisa.
    if v_is_a then
      update purchasing.invoice_lines l
         set vat_rate = e.vat_rate
        from purchasing.invoice_lines l2
        cross join lateral purchasing.expected_invoice_price(
          purchasing.price_list_at(v_inv.supplier_id, v_inv.issued_on), l2.purchase_product_id, true) e
       where l.id = l2.id and l2.invoice_id = v_inv.id and l2.deleted_at is null and l2.vat_rate is null
         and l2.purchase_product_id is not null and e.vat_rate is not null;
      if exists (select 1 from purchasing.invoice_lines l
                  where l.invoice_id = v_inv.id and l.deleted_at is null and l.vat_rate is null) then
        v_review := v_review || jsonb_build_object('campo', 'renglones',
          'motivo', 'Hay renglones sin alícuota de IVA: elegila antes de controlar.');
      end if;
    end if;
  end if;

  -- La unidad leída contra cómo factura el proveedor ese producto: si no coincide, el precio puede estar mal.
  if v_loaded > 0 then
    for r in select l.line_order, pp.billed_by_weight
               from purchasing.invoice_lines l
               join catalog.purchase_products pp on pp.id = l.purchase_product_id
              where l.invoice_id = v_inv.id and l.deleted_at is null and l.line_class = 'product'
              order by l.line_order loop
      if v_units[r.line_order] <> ''
         and r.billed_by_weight <> (v_units[r.line_order] in ('kg', 'kgs', 'kg.', 'kilo', 'kilos')) then
        v_review := v_review || jsonb_build_object('campo', 'renglones',
          'motivo', format('Renglón %s: viene en «%s» y el producto se factura por %s. Revisá cantidad y precio.',
                           v_rows[r.line_order], left(v_units[r.line_order], 10),
                           case when r.billed_by_weight then 'peso' else 'envase' end));
      end if;
    end loop;
  end if;

  -- El emisor y el número del papel contra los de la factura que se completa.
  select core.normalize_cuit(x.tax_id) into v_cuit from catalog.suppliers x where x.id = v_inv.supplier_id;
  if coalesce(v_data ->> 'cuit', '') <> '' and v_data ->> 'cuit' is distinct from v_cuit then
    v_review := v_review || jsonb_build_object('campo', 'general',
      'motivo', 'El CUIT del papel no es el del proveedor elegido. Revisá que sea la factura y el proveedor correctos.');
  end if;
  if (v_data ->> 'numero') is distinct from v_inv.number::text and coalesce(v_data ->> 'numero', '') <> ''
     or (v_data ->> 'punto_venta') is distinct from v_inv.point_of_sale::text
        and coalesce(v_data ->> 'punto_venta', '') <> '' and v_inv.point_of_sale is not null then
    v_review := v_review || jsonb_build_object('campo', 'numero',
      'motivo', 'El punto de venta o el número cargados no son los del papel.');
  end if;

  -- 2. Las percepciones.
  begin
    select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
             'tax_kind', case when x ->> 'tipo' in ('iibb', 'vat_perception', 'municipal') then x ->> 'tipo'
                              else 'other' end,
             'jurisdiction', nullif(left(btrim(coalesce(x ->> 'jurisdiccion', '')), 60), ''),
             'tax_amount', round((x ->> 'importe')::numeric, 2)))), '[]'::jsonb)
      into v_taxes
      from jsonb_array_elements(coalesce(v_data -> 'percepciones', '[]'::jsonb)) x
     where (x ->> 'importe')::numeric > 0;
    v_other := round(coalesce((v_data ->> 'otros_impuestos')::numeric, 0), 2);
    if v_other > 0 then
      v_taxes := v_taxes || jsonb_build_object('tax_kind', 'other', 'tax_amount', v_other);
    end if;
    if jsonb_array_length(v_taxes) > 0 then
      perform purchasing.write_invoice_taxes(v_inv, v_taxes);
      v_perc := jsonb_array_length(v_taxes);
    end if;
  exception when others then
    v_taxes := '[]'::jsonb;
    v_review := v_review || jsonb_build_object('campo', 'general',
      'motivo', 'No pudimos cargar las percepciones: cargalas a mano.');
  end;

  -- 3. La cabecera: solo lo que la persona no escribió en el alta. Cada dato entra por separado, así uno mal leído no
  -- se lleva a los demás.
  v_text := v_data ->> 'receptor_cuit';
  if v_text ~ '^[0-9]{11}$' then
    v_header := v_header || jsonb_build_object('receiver_tax_id', v_text);
    if v_text <> v_inv.legal_entity_tax_id then
      v_review := v_review || jsonb_build_object('campo', 'general',
        'motivo', 'La factura está a nombre de otro CUIT, no del de la razón social del local.');
    end if;
  end if;
  v_text := nullif(left(btrim(coalesce(v_data ->> 'numero_pedido', '')), 60), '');
  if v_text is not null then
    v_header := v_header || jsonb_build_object('supplier_order_ref', v_text);
  end if;
  if jsonb_typeof(v_data -> 'remitos') = 'array' then
    select nullif(left(string_agg(btrim(x), ', '), 200), '') into v_text
      from jsonb_array_elements_text(v_data -> 'remitos') x where btrim(x) <> '';
    if v_text is not null then
      v_header := v_header || jsonb_build_object('remito_refs', v_text);
    end if;
  end if;
  for r in select * from (values ('vencimiento', 'due_on', 'el vencimiento'),
                                 ('cae_vencimiento', 'authorization_expires_on', 'el vencimiento del CAE')) t(src, col, what)
  loop
    if nullif(v_data ->> r.src, '') is not null
       and (r.col = 'due_on' or v_inv.authorization_code is not null) then
      begin
        v_new_inv := purchasing.apply_invoice_header(v_inv, jsonb_build_object(r.col, (v_data ->> r.src)::date));
        v_header := v_header || jsonb_build_object(r.col, v_data ->> r.src);
      exception when others then
        v_review := v_review || jsonb_build_object('campo', 'general',
          'motivo', format('No pudimos cargar %s: revisalo.', r.what));
      end;
    end if;
  end loop;

  -- Los importes, solo si las partes dan el total (hasta $1 va a redondeo).
  begin
    v_total := round((v_data ->> 'total')::numeric, 2);
    if v_total > 0 then
      if v_is_a then
        select coalesce(sum((x ->> 'neto')::numeric), 0), coalesce(sum((x ->> 'iva')::numeric), 0)
          into v_net, v_vatsum from jsonb_array_elements(coalesce(v_data -> 'lineas', '[]'::jsonb)) x;
        v_exempt := coalesce((v_data ->> 'exento')::numeric, 0) + coalesce((v_data ->> 'no_gravado')::numeric, 0);
      else
        v_net := coalesce((v_data ->> 'no_gravado')::numeric, 0);
        v_vatsum := 0;
        v_exempt := coalesce((v_data ->> 'exento')::numeric, 0);
      end if;
      v_internal := coalesce((v_data ->> 'impuestos_internos')::numeric, 0);
      if v_internal > 0 then
        v_review := v_review || jsonb_build_object('campo', 'total',
          'motivo', 'Tiene impuestos internos: repartilos en los renglones que correspondan.');
      end if;
      select coalesce(sum((x ->> 'tax_amount')::numeric), 0) into v_percsum
        from jsonb_array_elements(coalesce(v_taxes, '[]'::jsonb)) x;
      v_discount := coalesce((v_data ->> 'descuento')::numeric, 0);
      v_diff := v_total - round(v_net + v_exempt + v_vatsum + v_internal + v_percsum - v_discount, 2);
      -- El neto impreso puede venir ya con la bonificación descontada: acá va antes de descontarla.
      if abs(v_diff) > 1 and v_discount > 0 and abs(v_diff - v_discount) <= 1 then
        v_net := v_net + v_discount;
        v_diff := v_diff - v_discount;
      end if;
      if abs(v_diff) <= 1 then
        v_header := v_header || jsonb_build_object(
          'net_amount', round(v_net, 2), 'exempt_amount', round(v_exempt, 2), 'vat_amount', round(v_vatsum, 2),
          'internal_tax_amount', round(v_internal, 2), 'perception_amount', round(v_percsum, 2),
          'discount_amount', round(v_discount, 2), 'rounding_amount', v_diff, 'total_amount', v_total);
      else
        v_review := v_review || jsonb_build_object('campo', 'total',
          'motivo', 'Los importes leídos no dan el total: cargalos a mano.');
      end if;
    end if;
  exception when others then
    v_review := v_review || jsonb_build_object('campo', 'total',
      'motivo', 'No pudimos leer los importes: cargalos a mano.');
  end;

  if v_header <> '{}'::jsonb then
    begin
      v_new_inv := purchasing.apply_invoice_header(v_inv, v_header);
      update purchasing.invoices i
         set authorization_expires_on = v_new_inv.authorization_expires_on,
             receiver_tax_id = v_new_inv.receiver_tax_id, due_on = v_new_inv.due_on,
             due_on_source = v_new_inv.due_on_source, net_amount = v_new_inv.net_amount,
             exempt_amount = v_new_inv.exempt_amount, vat_amount = v_new_inv.vat_amount,
             internal_tax_amount = v_new_inv.internal_tax_amount, perception_amount = v_new_inv.perception_amount,
             discount_amount = v_new_inv.discount_amount, rounding_amount = v_new_inv.rounding_amount,
             total_amount = v_new_inv.total_amount, remito_refs = v_new_inv.remito_refs,
             supplier_order_ref = v_new_inv.supplier_order_ref
       where i.id = v_inv.id;
    exception when others then
      v_review := v_review || jsonb_build_object('campo', 'general',
        'motivo', 'No pudimos completar los datos de la cabecera: revisalos.');
    end;
  end if;

  -- La lista de «Revisar» tiene tope de tamaño: primero los avisos de acá, hasta 40, y se dice cuántos no entran.
  v_review := v_review || v_p.review;
  v_i := jsonb_array_length(v_review);
  select coalesce(jsonb_agg(jsonb_build_object('campo', left(value ->> 'campo', 40),
                                               'motivo', left(value ->> 'motivo', 200)) order by n), '[]'::jsonb)
    into v_review from jsonb_array_elements(v_review) with ordinality t(value, n) where n <= 40;
  if v_i > 40 then
    v_review := v_review || jsonb_build_object('campo', 'general',
      'motivo', format('Y %s avisos más: revisá la factura entera contra el papel.', v_i - 40));
  end if;
  update ai.agent_proposals set filled_at = now(), review = v_review where id = v_p.id;
  perform purchasing.notify_unmapped_invoice(v_inv, v_new);
  return jsonb_build_object('result', 'applied', 'lines', v_loaded, 'skipped', v_skipped, 'taxes', v_perc,
                            'new_unmapped', v_new);
end
$$;
comment on function purchasing.ai_fill_invoice(uuid, uuid) is
  'Completa una factura recién creada con lo que leyó la IA: renglones (reconocidos, a la cola de mapeo y asociados a la orden), percepciones y datos de cabecera que la persona no escribió. Lee la propuesta guardada. Solo quien pidió la lectura, con purchasing.manage_invoices en el local, sobre la factura unida a esa propuesta, sin cambios y una sola vez. Lo que no puede cargar queda en «Revisar».';
revoke execute on function purchasing.ai_fill_invoice(uuid, uuid) from public;
grant execute on function purchasing.ai_fill_invoice(uuid, uuid) to authenticated;

-- Quien da el conforme también tiene que ver que la cargó la IA y qué había que revisar. El id de la propuesta, que
-- sirve para confirmarla, solo lo recibe quien la pidió.
create or replace function purchasing.ai_invoice_reading(p_invoice_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_p    ai.agent_proposals;
  v_own  boolean;
begin
  select * into v_p from ai.agent_proposals where invoice_id = p_invoice_id and deleted_at is null;
  v_own := v_p.requested_by is not distinct from core.current_actor_id()
           and purchasing.can_in_restaurant('purchasing.manage_invoices', v_p.restaurant_id);
  if v_p.id is null or not (v_own or v_p.filled_at is not null
                             and purchasing.can_in_restaurant('purchasing.approve_invoices', v_p.restaurant_id)) then
    return jsonb_build_object('result', 'none');
  end if;
  return jsonb_strip_nulls(jsonb_build_object('result', 'ok', 'proposal_id', case when v_own then v_p.id end,
    'status', v_p.status, 'review', v_p.review, 'corrected_fields', v_p.corrected_fields));
end
$$;
comment on function purchasing.ai_invoice_reading(uuid) is
  'Si la factura salió de una lectura con IA: su estado y lo que había que revisar, para quien la pidió y, si completó la factura, para quien puede dar el conforme en el local. Si no, {result: none}.';
