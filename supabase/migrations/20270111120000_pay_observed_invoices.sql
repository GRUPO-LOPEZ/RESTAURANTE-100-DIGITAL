-- Pagar una factura observada, solo con un permiso mayor (decisión 2 de Soy, 2026-12-09; ADR-0088).
--
-- 1. Permiso nuevo purchasing.pay_observed: Dirección General, Dirección de marca, Controller y Superadministrador
--    (niveles 1 y 2 y Controller, decisión de Joaco del 2026-12-11). Compras no lo tiene. Los tres primeros reciben
--    además purchasing.pay y purchasing.view_payments (hasta ahora solo pagaban Compras y el Superadministrador).
-- 2. La orden de pago (purchasing.register_payment_order) puede cancelar una factura observada solo si la sesión tiene
--    el permiso en el local: si no, se rechaza y el rechazo queda registrado (core.deny). El motivo lleva la marca
--    «Pago de factura observada» en la auditoría.
-- 3. El control de cada aplicación (purchasing.guard_payment_allocation) vuelve a pedir el permiso: nadie imputa a una
--    observada por otro camino. Una observada pagada sigue observada (decisión de Joaco): no se esconde lo que no
--    cerraba; solo le baja el saldo.
-- 4. «Registrar pago» (purchasing.payable_invoices) muestra también las observadas con saldo, con su motivo, y dice si
--    la sesión las puede pagar.

do $$
begin
  perform core.set_change_context('Permiso para pagar facturas observadas (decisión 2 de Soy, ADR-0088)',
                                  'maintenance');
  insert into core.permissions (code, module, action, name, sort_order, description, is_sensitive) values
    ('purchasing.pay_observed', 'purchasing', 'pay_observed', 'Pagar facturas observadas', 95,
     'Pagar una factura que no pasó el control (observada). El pago queda auditado con su motivo y la factura sigue observada.',
     true);
  insert into core.role_permissions (role_id, permission_id)
  select r.id, p.id
    from (values ('general_management'), ('brand_director'), ('controller'), ('superadmin')) as v (role_code)
    join core.roles r on r.code = v.role_code and r.deleted_at is null
    join core.permissions p on p.code = 'purchasing.pay_observed' and p.deleted_at is null;
  -- Para pagar la observada tienen que poder pagar (decisión de Joaco del 2026-12-11): Dirección General, Dirección de
  -- marca y Controller reciben también purchasing.pay y purchasing.view_payments.
  insert into core.role_permissions (role_id, permission_id)
  select r.id, p.id
    from (values ('general_management'), ('brand_director'), ('controller')) as v (role_code)
    cross join (values ('purchasing.pay'), ('purchasing.view_payments')) as w (permission_code)
    join core.roles r on r.code = v.role_code and r.deleted_at is null
    join core.permissions p on p.code = w.permission_code and p.deleted_at is null
   where not exists (select 1 from core.role_permissions rp where rp.role_id = r.id and rp.permission_id = p.id
                        and rp.deleted_at is null);
end
$$;

-- ---------------------------------------------------------------------------
-- 2. La orden de pago
-- ---------------------------------------------------------------------------
create or replace function purchasing.register_payment_order(p_restaurant_id uuid, p_supplier_id uuid, p_paid_on date,
                                                  p_legal_entity_id uuid, p_lines jsonb, p_allocations jsonb,
                                                  p_notes text, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_r          org.restaurants;
  v_s          catalog.suppliers;
  v_le         org.legal_entities;
  v_t          purchasing.supplier_terms;
  v_order      purchasing.payment_orders;
  v_line       jsonb;
  v_method     purchasing.payment_method;
  v_account    org.legal_entity_accounts;
  v_amount     numeric;
  v_total      numeric := 0;
  v_applied    numeric := 0;
  v_payments   uuid[] := '{}';
  v_left       numeric[] := '{}';
  v_pid        uuid;
  v_item       jsonb;
  v_need       numeric;
  v_take       numeric;
  v_i          integer;
  v_reason     text := nullif(btrim(p_reason), '');
  v_constraint text;
  v_message    text;
  v_state      text;
  v_observed   boolean := false;
begin
  select * into v_r from org.restaurants where id = p_restaurant_id and deleted_at is null;
  if v_r.id is null or not purchasing.can_in_restaurant('purchasing.pay', v_r.id) then
    return core.deny('purchasing.register_payment_order', 'No tenés permiso para registrar pagos en este local.', null,
                     jsonb_build_object('restaurant_id', p_restaurant_id, 'supplier_id', p_supplier_id),
                     v_r.group_id, v_r.brand_id, v_r.id);
  end if;
  if v_reason is null or length(v_reason) < 3 then
    raise exception 'Escribí el motivo del pago.' using errcode = '22023';
  end if;
  select * into v_s from catalog.suppliers where id = p_supplier_id and group_id = v_r.group_id and deleted_at is null;
  if v_s.id is null then
    raise exception 'Elegí un proveedor de este grupo.' using errcode = '22023';
  end if;
  -- Paga la razón social del local, y solo ella: no se puede emitir una orden (ni gastar su número) a nombre de otra.
  select * into v_le from org.legal_entities
   where id = v_r.legal_entity_id and group_id = v_r.group_id and deleted_at is null;
  if v_le.id is null then
    raise exception 'El local no tiene razón social: cargala en el Panel de control para poder pagar.' using errcode = '22023';
  end if;
  if p_legal_entity_id is not null and p_legal_entity_id <> v_le.id then
    raise exception 'Se paga con la razón social del local (%).', v_le.name using errcode = '22023';
  end if;
  if p_paid_on is null or p_paid_on > recipes.today() then
    raise exception 'La fecha del pago no puede ser posterior a hoy.' using errcode = '22023';
  end if;
  if p_lines is null or jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) = 0 then
    raise exception 'Elegí cómo se paga (al menos un medio).' using errcode = '22023';
  end if;
  if jsonb_array_length(p_lines) > 5 then
    raise exception 'Una orden de pago va hasta con 5 medios.' using errcode = '22023';
  end if;
  perform purchasing.check_payment_lines(p_allocations);

  -- Una factura observada se paga solo con purchasing.pay_observed en el local (decisión 2 de Soy).
  v_observed := exists (select 1 from jsonb_array_elements(coalesce(p_allocations, '[]')) x
                          join purchasing.invoices i on i.id = (x ->> 'invoice_id')::uuid
                         where i.status = 'observed' and i.deleted_at is null);
  if v_observed and not purchasing.can_in_restaurant('purchasing.pay_observed', v_r.id) then
    return core.deny('purchasing.register_payment_order',
                     'Esa factura está observada: la paga solo quien tiene permiso para pagar observadas.', null,
                     jsonb_build_object('restaurant_id', p_restaurant_id, 'supplier_id', p_supplier_id,
                                        'observed', true),
                     v_r.group_id, v_r.brand_id, v_r.id);
  end if;
  perform set_config('purchasing.paying_observed', case when v_observed then 'on' else 'off' end, true);

  -- Los medios, antes de escribir nada: importe, caja o cuenta propia del tipo que corresponde y de esta razón social,
  -- cuenta del proveedor (la transferencia la pide).
  for v_line in select value from jsonb_array_elements(p_lines) loop
    if jsonb_typeof(v_line) <> 'object' then
      raise exception 'Uno de los medios de pago no se entiende.' using errcode = '22023';
    end if;
    perform org.check_keys(v_line, array['method', 'company_account_id', 'supplier_account_id', 'amount', 'reference',
                                         'check_number', 'check_bank', 'check_due_on', 'check_third_party',
                                         'check_drawer_name', 'check_drawer_tax_id']);
    v_method := (v_line ->> 'method')::purchasing.payment_method;
    if coalesce(jsonb_typeof(v_line -> 'amount'), '') <> 'number' or (v_line ->> 'amount')::numeric <= 0
       or (v_line ->> 'amount')::numeric >= 10000000000 then
      raise exception 'Escribí el importe de cada medio (mayor que cero).' using errcode = '22023';
    end if;
    v_total := v_total + round((v_line ->> 'amount')::numeric, 4);
    -- Un cheque de terceros no sale de una cuenta propia; todo lo demás, sí.
    if v_method = 'check' and coalesce((v_line ->> 'check_third_party')::boolean, false) then
      if nullif(v_line ->> 'company_account_id', '') is not null then
        raise exception 'Un cheque de terceros no sale de una caja ni de una cuenta propia.' using errcode = '22023';
      end if;
    else
      select * into v_account from org.legal_entity_accounts
       where id = nullif(v_line ->> 'company_account_id', '')::uuid and legal_entity_id = v_le.id
         and is_active and deleted_at is null;
      if v_account.id is null then
        raise exception 'Elegí de qué caja o cuenta de % sale el pago.', v_le.name using errcode = '22023';
      end if;
      if (v_method = 'cash' and v_account.kind <> 'cash')
         or (v_method in ('transfer', 'check', 'echeq', 'electronic_code') and v_account.kind <> 'bank')
         or (v_method = 'card' and v_account.kind <> 'card') then
        raise exception 'El efectivo sale de una caja; la transferencia, el cheque y el e-cheq, de una cuenta bancaria; la tarjeta, de una tarjeta.'
          using errcode = '22023';
      end if;
    end if;
    if v_method in ('transfer', 'electronic_code') and not exists (
         select 1 from purchasing.supplier_payment_accounts a
          where a.id = nullif(v_line ->> 'supplier_account_id', '')::uuid and a.supplier_id = v_s.id
            and a.method = v_method and a.is_active and a.deleted_at is null) then
      raise exception 'Elegí la cuenta del proveedor a la que va la transferencia.' using errcode = '22023';
    end if;
    if nullif(v_line ->> 'supplier_account_id', '') is not null and not exists (
         select 1 from purchasing.supplier_payment_accounts a
          where a.id = (v_line ->> 'supplier_account_id')::uuid and a.supplier_id = v_s.id and a.deleted_at is null) then
      raise exception 'Esa cuenta no es del proveedor.' using errcode = '22023';
    end if;
  end loop;
  if v_total >= 10000000000 then
    raise exception 'El importe es demasiado grande: revisalo.' using errcode = '22023';
  end if;
  if (select coalesce(sum((x ->> 'amount')::numeric), 0) from jsonb_array_elements(coalesce(p_allocations, '[]')) x)
     > v_total + 0.005 then
    raise exception 'Lo que se cancela de las facturas no puede pasar lo que se paga.' using errcode = '22023';
  end if;

  -- Mismo orden en todo pagos: primero las facturas (por id), después lo demás.
  perform 1 from purchasing.invoices
   where id in (select (x ->> 'invoice_id')::uuid from jsonb_array_elements(coalesce(p_allocations, '[]')) x)
     and restaurant_id = v_r.id and supplier_id = v_s.id
   order by id
     for update;
  perform core.set_change_context(left(case when v_observed then 'Pago de factura observada: ' || v_reason
                                            else v_reason end, 500), 'manual');
  begin
    insert into purchasing.payment_orders (group_id, brand_id, restaurant_id, supplier_id, legal_entity_id, number,
                                           paid_on, total_amount, notes)
    values (v_r.group_id, v_r.brand_id, v_r.id, v_s.id, v_le.id,
            purchasing.next_payment_order_number(v_r.group_id, v_le.id), p_paid_on, round(v_total, 4),
            nullif(btrim(p_notes), ''))
    returning * into v_order;

    for v_line in select value from jsonb_array_elements(p_lines) loop
      v_method := (v_line ->> 'method')::purchasing.payment_method;
      insert into purchasing.payments (group_id, brand_id, restaurant_id, supplier_id, paid_on, method,
                                       payment_account_id, reference, payment_amount, status, payment_order_id,
                                       company_account_id, check_number, check_bank, check_due_on, check_third_party,
                                       check_drawer_name, check_drawer_tax_id)
      values (v_r.group_id, v_r.brand_id, v_r.id, v_s.id, p_paid_on, v_method,
              case when v_method = 'cash' then null else nullif(v_line ->> 'supplier_account_id', '')::uuid end,
              nullif(btrim(v_line ->> 'reference'), ''), round((v_line ->> 'amount')::numeric, 4), 'registered',
              v_order.id, nullif(v_line ->> 'company_account_id', '')::uuid,
              nullif(btrim(v_line ->> 'check_number'), ''), nullif(btrim(v_line ->> 'check_bank'), ''),
              nullif(v_line ->> 'check_due_on', '')::date,
              coalesce((v_line ->> 'check_third_party')::boolean, false),
              nullif(btrim(v_line ->> 'check_drawer_name'), ''),
              nullif(regexp_replace(coalesce(v_line ->> 'check_drawer_tax_id', ''), '\D', '', 'g'), ''))
      returning id into v_pid;
      v_payments := v_payments || v_pid;
      v_left := v_left || round((v_line ->> 'amount')::numeric, 4);
    end loop;

    -- Lo que se cancela de cada factura se reparte entre los medios, en orden: cada medio se usa hasta su importe.
    for v_item in select value from jsonb_array_elements(coalesce(p_allocations, '[]')) loop
      v_need := round((v_item ->> 'amount')::numeric, 4);
      v_applied := v_applied + v_need;
      v_i := 1;
      while v_need > 0 and v_i <= cardinality(v_payments) loop
        v_take := least(v_need, v_left[v_i]);
        if v_take > 0 then
          perform purchasing.allocate_payment(v_payments[v_i], (v_item ->> 'invoice_id')::uuid, v_take);
          v_left[v_i] := v_left[v_i] - v_take;
          v_need := v_need - v_take;
        end if;
        v_i := v_i + 1;
      end loop;
    end loop;
  exception
    when check_violation or unique_violation or not_null_violation or foreign_key_violation
         or invalid_text_representation or invalid_datetime_format then
      get stacked diagnostics v_constraint = constraint_name, v_message = message_text, v_state = returned_sqlstate;
      if v_state in ('22P02', '22007', '22008') then
        raise exception 'Hay un dato que no se entiende (un medio, una fecha o un importe): revisá el pago.'
          using errcode = '22023';
      end if;
      if v_constraint = 'payments_check_data_check' then
        raise exception 'Un cheque lleva número, banco y fecha de cobro; uno de terceros, además, quién lo libró.'
          using errcode = '22023';
      end if;
      if v_constraint = 'payments_check_drawer_tax_id_check' then
        raise exception 'El CUIT de quien libró el cheque no es válido.' using errcode = '22023';
      end if;
      perform purchasing.raise_payment_error(v_state, v_constraint, v_message);
  end;

  -- Un aviso al proveedor por orden de pago, por el canal de su ficha (decisión 9 de Soy).
  select * into v_t from purchasing.supplier_terms where supplier_id = v_s.id and deleted_at is null;
  if v_t.po_channel is not null and v_t.po_channel_target is not null then
    insert into purchasing.outbound_messages (group_id, channel, target, subject, body, source_table, source_id)
    values (v_r.group_id, v_t.po_channel, v_t.po_channel_target,
            format('Orden de pago %s de %s', v_order.number, v_le.name),
            purchasing.payment_order_message(v_order.id), 'payment_orders', v_order.id);
    update purchasing.payments set status = 'receipt_queued' where payment_order_id = v_order.id;
  end if;
  -- La marca vale solo para esta orden: nada que venga después en la misma transacción la aprovecha.
  perform set_config('purchasing.paying_observed', 'off', true);
  return jsonb_build_object('result', 'applied', 'payment_order_id', v_order.id, 'number', v_order.number,
                            'unapplied', round(v_total - v_applied, 2), 'channel', v_t.po_channel);
end
$$;
comment on function purchasing.register_payment_order(uuid, uuid, date, uuid, jsonb, jsonb, text, text) is
  'Registra una orden de pago en una transacción: número correlativo de la razón social, de 1 a 5 medios (cada uno de su caja o cuenta propia; la transferencia, a una cuenta del proveedor; los cheques con sus datos), lo que cancela de cada factura repartido entre los medios y lo que sobra a cuenta. Encola un aviso al proveedor. Pide purchasing.pay en el local y motivo; para cancelar una factura observada, además purchasing.pay_observed (la factura sigue observada y el motivo lleva la marca «Pago de factura observada»).';
revoke execute on function purchasing.register_payment_order(uuid, uuid, date, uuid, jsonb, jsonb, text, text)
  from public, anon;
grant execute on function purchasing.register_payment_order(uuid, uuid, date, uuid, jsonb, jsonb, text, text)
  to authenticated;

-- ---------------------------------------------------------------------------
-- 3. El control de cada aplicación: una observada, solo con el permiso
-- ---------------------------------------------------------------------------
create or replace function purchasing.guard_payment_allocation()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_p purchasing.payments;
  v_i purchasing.invoices;
begin
  -- Solo el ajuste interno de una nota tardía (purchasing.release_overpayment) da de baja una aplicación.
  if tg_op = 'UPDATE' and current_setting('purchasing.adjusting', true) = 'on'
     and (to_jsonb(new) - array['deleted_at', 'deleted_by', 'updated_at', 'updated_by'])
         = (to_jsonb(old) - array['deleted_at', 'deleted_by', 'updated_at', 'updated_by'])
     and old.deleted_at is null and new.deleted_at is not null then
    return new;
  end if;
  if tg_op <> 'INSERT' then
    raise exception 'Una aplicación de un pago no se cambia ni se borra: se anula el pago.' using errcode = '42501';
  end if;
  -- Dos operaciones a la vez sobre el mismo pago o la misma factura: la segunda espera y ve lo que hizo la primera.
  select * into v_p from purchasing.payments where id = new.payment_id for update;
  select * into v_i from purchasing.invoices where id = new.invoice_id for update;
  if v_p.status not in ('registered', 'receipt_queued') then
    raise exception 'Solo se aplica un pago registrado.' using errcode = '23514';
  end if;
  if v_i.restaurant_id <> v_p.restaurant_id or v_i.supplier_id <> v_p.supplier_id then
    raise exception 'El pago y la factura tienen que ser del mismo local y proveedor.' using errcode = '23514';
  end if;
  if v_i.status = 'observed' then
    -- El ajuste interno de una nota tardía (purchasing.release_overpayment) solo achica lo aplicado: no pide permiso.
    -- Si no, una observada se paga solo desde la orden de pago (que marca el motivo) y con el permiso.
    if current_setting('purchasing.adjusting', true) is distinct from 'on'
       and (current_setting('purchasing.paying_observed', true) is distinct from 'on'
            or not purchasing.can_in_restaurant('purchasing.pay_observed', v_i.restaurant_id)) then
      raise exception 'Esa factura está observada: la paga solo quien tiene permiso para pagar observadas.'
        using errcode = '42501';
    end if;
  elsif v_i.status <> 'released'
        and not (v_i.status = 'paid' and current_setting('purchasing.adjusting', true) = 'on') then
    raise exception 'Solo se paga una factura liberada (u observada, con permiso).' using errcode = '23514';
  end if;
  if coalesce((select sum(a.allocated_amount) from purchasing.payment_allocations a
                where a.payment_id = new.payment_id and a.deleted_at is null), 0) + new.allocated_amount
       > v_p.payment_amount then
    raise exception 'Lo aplicado no puede superar el pago.' using errcode = '23514';
  end if;
  if purchasing.invoice_balance(new.invoice_id) - new.allocated_amount < 0 then
    raise exception 'No se puede aplicar más que el saldo de la factura.' using errcode = '23514';
  end if;
  return new;
end
$$;
comment on function purchasing.guard_payment_allocation() is
  'Interna: una aplicación es de un pago registrado y de una factura liberada (u observada, si la sesión tiene purchasing.pay_observed en el local) del mismo local y proveedor; bloquea el pago y la factura, y no supera el saldo de la factura ni lo que queda del pago (sin tolerancia). No se cambia ni se borra, salvo el ajuste interno de una nota tardía.';

-- ---------------------------------------------------------------------------
-- 4. «Registrar pago»: también las observadas, con su motivo
-- ---------------------------------------------------------------------------
create or replace function purchasing.payable_invoices(p_restaurant_id uuid, p_supplier_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case when purchasing.can_in_restaurant('purchasing.pay', p_restaurant_id)
                   and exists (select 1 from catalog.suppliers s join org.restaurants r on r.group_id = s.group_id
                                where s.id = p_supplier_id and r.id = p_restaurant_id) then jsonb_build_object(
    'invoice_count', (select count(*) from reporting.v_payment_schedule d
                       where d.restaurant_id = p_restaurant_id and d.supplier_id = p_supplier_id),
    'invoices', coalesce((
      select jsonb_agg(jsonb_build_object(
               'invoice_id', d.invoice_id,
               'label', purchasing.invoice_label(d.invoice_class, d.point_of_sale, d.number),
               'issued_on', d.issued_on, 'due_on', d.due_on, 'balance', d.balance_amount, 'due_state', d.due_state)
               order by d.due_on, d.issued_on)
        from (select * from reporting.v_payment_schedule d0
               where d0.restaurant_id = p_restaurant_id and d0.supplier_id = p_supplier_id
               order by d0.due_on, d0.issued_on limit 50) d), '[]'::jsonb),
    -- Las observadas con saldo: se muestran sin elegir, con su motivo; las paga solo quien tiene el permiso.
    'observed', coalesce((
      select jsonb_agg(jsonb_build_object(
               'invoice_id', o.id,
               'label', purchasing.invoice_label(o.invoice_class, o.point_of_sale, o.number),
               'issued_on', o.issued_on, 'due_on', o.due_on, 'balance', o.balance,
               'observed_reason', o.observed_reason)
               order by o.due_on, o.issued_on)
        from (select i.*, purchasing.invoice_balance(i.id) as balance from purchasing.invoices i
               where i.restaurant_id = p_restaurant_id and i.supplier_id = p_supplier_id
                 and i.status = 'observed' and i.deleted_at is null
                 and purchasing.invoice_balance(i.id) > 0.005
               order by i.due_on, i.issued_on limit 50) o), '[]'::jsonb),
    'can_pay_observed', purchasing.can_in_restaurant('purchasing.pay_observed', p_restaurant_id),
    'credits', coalesce((
      select jsonb_agg(jsonb_build_object('payment_id', p.id, 'paid_on', p.paid_on, 'reference', p.reference,
                                          'unapplied', purchasing.payment_unapplied(p.id)) order by p.paid_on)
        from purchasing.payments p
       where p.restaurant_id = p_restaurant_id and p.supplier_id = p_supplier_id and p.deleted_at is null
         and p.status in ('registered', 'receipt_queued') and purchasing.payment_unapplied(p.id) > 0.005), '[]'::jsonb),
    'accounts', coalesce((
      -- La cuenta completa (para transferir sin equivocarse, ADR-0070), solo de un proveedor que trabaja con este local
      -- (tiene facturas acá) o para quien ya ve la condición de pago. Si no, los últimos 4 números, como antes.
      select jsonb_agg(jsonb_build_object('id', a.id, 'method', a.method, 'bank', a.bank, 'alias', a.alias,
                                          'cbu', case when full_account.ok then a.cbu end,
                                          'cbu_end', right(a.cbu, 4), 'holder_name', a.holder_name,
                                          'holder_tax_id', case when full_account.ok then a.holder_tax_id end,
                                          'electronic_code', a.electronic_code)
                       order by a.method, a.created_at)
        from purchasing.supplier_payment_accounts a
        cross join lateral (select purchasing.can_see_payment(a.group_id)
                                   or exists (select 1 from purchasing.invoices i
                                               where i.restaurant_id = p_restaurant_id and i.supplier_id = p_supplier_id
                                                 and i.status <> 'cancelled' and i.deleted_at is null) as ok) full_account
       where a.supplier_id = p_supplier_id and a.is_active and a.deleted_at is null), '[]'::jsonb),
    'payer', (select jsonb_build_object('id', le.id, 'name', le.name, 'tax_id', le.tax_id)
                from org.restaurants r join org.legal_entities le on le.id = r.legal_entity_id
               where r.id = p_restaurant_id and le.deleted_at is null),
    'company_accounts', coalesce((
      select jsonb_agg(jsonb_build_object('id', a.id, 'kind', a.kind, 'name', a.name) order by a.kind, a.name)
        from org.restaurants r
        join org.legal_entity_accounts a on a.legal_entity_id = r.legal_entity_id
       where r.id = p_restaurant_id and a.is_active and a.deleted_at is null), '[]'::jsonb)) end
$$;
comment on function purchasing.payable_invoices(uuid, uuid) is
  'Para «Registrar pago»: las facturas con saldo de un proveedor en un local, lo que tiene a cuenta, sus cuentas (el CBU y el CUIT del titular completos solo si trabaja con ese local o la sesión ve la condición de pago; si no, los últimos 4 números), la razón social que paga y sus cajas y cuentas activas. También las observadas con saldo, con su motivo, y si la sesión las puede pagar (purchasing.pay_observed). Pide purchasing.pay en el local.';


-- ---------------------------------------------------------------------------
-- 5. Una observada pagada que después se aprueba o se libera
-- ---------------------------------------------------------------------------
-- Si al liberarse ya no tiene saldo (se pagó mientras estaba observada), queda pagada; si no, no aparecería ni en la
-- agenda ni en «Pagadas».
create or replace function purchasing.on_invoice_released()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_payment uuid;
begin
  if new.status = 'released' and old.status <> 'released' and old.status <> 'paid' then
    for v_payment in
      select p.id from purchasing.payments p
        join purchasing.receipts r on r.id = p.receipt_id
        join purchasing.invoice_orders io on io.purchase_order_id = r.purchase_order_id and io.deleted_at is null
       where io.invoice_id = new.id and p.deleted_at is null and p.status in ('registered', 'receipt_queued')
         and p.restaurant_id = new.restaurant_id and p.supplier_id = new.supplier_id
       order by p.paid_on
    loop
      perform purchasing.apply_receipt_cash(v_payment);
    end loop;
    if purchasing.invoice_balance(new.id) <= 0.005 then
      update purchasing.invoices set status = 'paid' where id = new.id and status = 'released';
    end if;
  end if;
  return new;
end
$$;
comment on function purchasing.on_invoice_released() is
  'Interna: cuando una factura queda liberada, le aplica el efectivo confirmado de la recepción de su OC, hasta su saldo (decisión de Joaco, 2026-11-18). Si queda sin saldo (por ejemplo, se pagó mientras estaba observada), pasa a pagada.';

-- Una nota tardía sobre una observada ya pagada: lo pagado de más vuelve a cuenta, sin cambiarle el estado.
create or replace function purchasing.on_note_added()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_inv     purchasing.invoices;
  v_balance numeric;
begin
  select * into v_inv from purchasing.invoices where id = new.invoice_id for update;
  if v_inv.status not in ('released', 'paid', 'observed') then
    return new;
  end if;
  if purchasing.invoice_balance(v_inv.id) < 0 then
    perform purchasing.release_overpayment(v_inv.id);
  end if;
  v_balance := purchasing.invoice_balance(v_inv.id);
  if v_balance < -0.005 then
    raise exception 'La nota deja la factura con saldo a favor y no hay pagos para devolver a cuenta: revisá el importe.'
      using errcode = '23514';
  end if;
  if v_inv.status = 'released' and v_balance <= 0.005 then
    update purchasing.invoices set status = 'paid' where id = v_inv.id;
  elsif v_inv.status = 'paid' and v_balance > 0.005 then
    update purchasing.invoices set status = 'released' where id = v_inv.id;
  end if;
  return new;
end
$$;
comment on function purchasing.on_note_added() is
  'Interna: una nota sobre una factura liberada, pagada u observada: si la deja pagada de más, lo de más vuelve a cuenta. Una liberada sin saldo pasa a pagada; si una nota de débito le suma saldo a una pagada, vuelve a liberada. Una nota que deja saldo a favor sin pagos para devolver se rechaza. A una observada no le cambia el estado.';

-- ---------------------------------------------------------------------------
-- 6. Los informes cuentan las observadas que ya tienen pagos (decisión de Joaco del 2026-12-11)
-- ---------------------------------------------------------------------------
create or replace view reporting.v_invoice_balances with (security_invoker = true) as
  select i.id as invoice_id, i.group_id, i.restaurant_id, i.supplier_id, i.status, i.invoice_class, i.point_of_sale,
         i.number, i.issued_on, i.due_on, i.total_amount, i.supplier_balance_amount,
         coalesce(n.credit_amount, 0) as credit_amount, coalesce(n.debit_amount, 0) as debit_amount,
         coalesce(p.paid_amount, 0) as paid_amount,
         round(i.total_amount - coalesce(n.credit_amount, 0) + coalesce(n.debit_amount, 0)
               - coalesce(p.paid_amount, 0), 4) as balance_amount
    from purchasing.invoices i
    left join lateral (
      select sum(x.total_amount) filter (where x.note_kind in ('credit', 'discount')) as credit_amount,
             sum(x.total_amount) filter (where x.note_kind = 'debit') as debit_amount
        from purchasing.credit_debit_notes x where x.invoice_id = i.id and x.deleted_at is null) n on true
    left join lateral (
      select sum(a.allocated_amount) as paid_amount
        from purchasing.payment_allocations a join purchasing.payments y on y.id = a.payment_id
       where a.invoice_id = i.id and a.deleted_at is null and y.deleted_at is null and y.status <> 'voided') p on true
   where i.deleted_at is null and (i.status in ('approved', 'released', 'paid')
              or (i.status = 'observed' and exists (
                    select 1 from purchasing.payment_allocations oa join purchasing.payments op on op.id = oa.payment_id
                     where oa.invoice_id = i.id and oa.deleted_at is null and op.deleted_at is null
                       and op.status <> 'voided')));
create or replace view reporting.v_supplier_account_movements with (security_invoker = true) as
  with moves as (
    select i.group_id, i.restaurant_id, i.supplier_id, i.issued_on as moved_on, i.created_at, 'invoice'::text as kind,
           i.id as source_id, purchasing.invoice_label(i.invoice_class, i.point_of_sale, i.number) as label,
           i.total_amount as amount
      from purchasing.invoices i
     where i.deleted_at is null and (i.status in ('approved', 'released', 'paid')
              or (i.status = 'observed' and exists (
                    select 1 from purchasing.payment_allocations oa join purchasing.payments op on op.id = oa.payment_id
                     where oa.invoice_id = i.id and oa.deleted_at is null and op.deleted_at is null
                       and op.status <> 'voided')))
    union all
    select i.group_id, i.restaurant_id, i.supplier_id, n.issued_on, n.created_at,
           case n.note_kind when 'debit' then 'debit_note' when 'discount' then 'discount' else 'credit_note' end,
           n.id, coalesce(n.number, '') || ' · ' || purchasing.invoice_label(i.invoice_class, i.point_of_sale, i.number),
           case when n.note_kind = 'debit' then n.total_amount else -n.total_amount end
      from purchasing.credit_debit_notes n join purchasing.invoices i on i.id = n.invoice_id
     where n.deleted_at is null and i.deleted_at is null and (i.status in ('approved', 'released', 'paid')
              or (i.status = 'observed' and exists (
                    select 1 from purchasing.payment_allocations oa join purchasing.payments op on op.id = oa.payment_id
                     where oa.invoice_id = i.id and oa.deleted_at is null and op.deleted_at is null
                       and op.status <> 'voided')))
    union all
    select p.group_id, p.restaurant_id, p.supplier_id, p.paid_on, p.created_at, 'payment', p.id,
           coalesce(p.reference, ''), -p.payment_amount
      from purchasing.payments p
     where p.deleted_at is null and p.status in ('registered', 'receipt_queued'))
  select m.*, sum(m.amount) over (partition by m.supplier_id, m.restaurant_id
                                  order by m.moved_on, purchasing.movement_rank(m.kind), m.created_at, m.source_id)
           as balance_amount
    from moves m;
revoke all on reporting.v_supplier_account_movements from public, anon, authenticated, service_role;
comment on view reporting.v_invoice_balances is
  'Facturas conformes, liberadas o pagadas (y las observadas que ya tienen pagos: decisión de Joaco del 2026-12-11) con sus notas, sus pagos aplicados y su saldo (total − crédito y descuentos + débito − pagos). La leen funciones de purchasing.';
