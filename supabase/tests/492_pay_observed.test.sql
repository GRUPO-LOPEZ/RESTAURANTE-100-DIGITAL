-- Pagar una factura observada solo con purchasing.pay_observed (decisión 2 de Soy, ADR-0088). Con el seed: en Demo
-- Parrilla Centro (...203) la Verdulería (...901) tiene una factura liberada con saldo y dos observadas; la caja de su
-- razón social es ...1601. Personas: ...0402 Dirección General, ...0403 Dirección de marca, ...0407 controller,
-- ...0408 compras (paga, sin el permiso), ...0409 cocinero, ...0410 auditor (solo lee).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(23);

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
    v := 'ERROR ' || sqlstate || ' ' || sqlerrm;
  end;
  reset role;
  perform set_config('request.jwt.claims', '', true);
  return v;
end
$$;
create function pg_temp.u(p_n int) returns uuid language sql as $$
  select format('00000000-0000-4000-8000-%s', lpad(p_n::text, 12, '0'))::uuid
$$;
create temp table k (name text primary key, id uuid);
grant all on k to authenticated;
create function pg_temp.k(p_name text) returns uuid language sql as $$ select id from k where name = p_name $$;

insert into k
select 'released', b.invoice_id from reporting.v_invoice_balances b
 where b.restaurant_id = pg_temp.u(203) and b.supplier_id = pg_temp.u(901) and b.status = 'released'
 limit 1;
insert into k
select 'observed', i.id from purchasing.invoices i
 where i.restaurant_id = pg_temp.u(203) and i.supplier_id = pg_temp.u(901) and i.status = 'observed'
   and i.deleted_at is null
 order by i.total_amount limit 1;

-- Una orden de pago en efectivo, de la caja ...1601, con la sesión de una persona.
create function pg_temp.op(p_user int, p_alloc jsonb, p_key text default 'result')
returns text language sql as $$
  select pg_temp.q(pg_temp.u(p_user), format(
    'select purchasing.register_payment_order(%L, %L, %L, null, %L::jsonb, %L::jsonb, null, %L) ->> %L',
    pg_temp.u(203), pg_temp.u(901), recipes.today(),
    jsonb_build_array(jsonb_build_object('method', 'cash', 'company_account_id', pg_temp.u(1601), 'amount', 200)),
    p_alloc, 'Pago de la verdura con diferencia de precio', p_key))
$$;
create function pg_temp.alloc(p_name text, p_amount numeric) returns jsonb language sql as $$
  select jsonb_build_object('invoice_id', pg_temp.k(p_name), 'amount', p_amount)
$$;

-- 1. El permiso y a quién se asigna
select ok(exists (select 1 from core.permissions where code = 'purchasing.pay_observed' and deleted_at is null),
          'existe el permiso purchasing.pay_observed');
select set_eq($$select r.code from core.role_permissions rp join core.roles r on r.id = rp.role_id
                 join core.permissions p on p.id = rp.permission_id
                where p.code = 'purchasing.pay_observed' and rp.deleted_at is null$$,
              array['general_management', 'brand_director', 'controller', 'superadmin'],
              'lo tienen Dirección General, Dirección de marca, Controller y el Superadministrador (no Compras)');
select set_eq($$select r.code from core.role_permissions rp join core.roles r on r.id = rp.role_id
                 join core.permissions p on p.id = rp.permission_id
                where p.code = 'purchasing.pay' and rp.deleted_at is null$$,
              array['purchasing', 'general_management', 'brand_director', 'controller', 'superadmin'],
              'pagan Compras, los niveles 1 y 2, Controller y el Superadministrador');
select isnt(pg_temp.k('observed'), null, 'el seed tiene una observada de la Verdulería en Demo Parrilla Centro');

-- 2. «Registrar pago» muestra las observadas y dice quién las puede pagar
select ok(pg_temp.q(pg_temp.u(408), format(
            'select jsonb_array_length(purchasing.payable_invoices(%L, %L) -> %L)', pg_temp.u(203), pg_temp.u(901),
            'observed'))::int >= 1,
          'Compras ve las observadas con saldo');
select is(pg_temp.q(pg_temp.u(408), format(
            'select purchasing.payable_invoices(%L, %L) ->> %L', pg_temp.u(203), pg_temp.u(901), 'can_pay_observed')),
          'false', 'pero no las puede pagar');
select is(pg_temp.q(pg_temp.u(402), format(
            'select purchasing.payable_invoices(%L, %L) ->> %L', pg_temp.u(203), pg_temp.u(901), 'can_pay_observed')),
          'true', 'Dirección General, sí');
select ok(pg_temp.q(pg_temp.u(408), format(
            $s$select jsonb_path_query_first(purchasing.payable_invoices(%L, %L), '$.observed[0].observed_reason') #>> '{}'$s$,
            pg_temp.u(203), pg_temp.u(901))) like 'Observada:%',
          'cada observada dice por qué');

-- 3. Sin el permiso, la base la rechaza y lo registra
select is(pg_temp.op(408, jsonb_build_array(pg_temp.alloc('observed', 100))), 'denied',
          'Compras no paga una observada');
select ok(exists (select 1 from audit.authentication_security_events e
                   where e.operation = 'purchasing.register_payment_order' and e.actor_id = pg_temp.u(408)
                     and e.reason like 'Esa factura está observada%'),
          'el rechazo queda en el registro de seguridad');
select is(pg_temp.op(408, jsonb_build_array(pg_temp.alloc('released', 100), pg_temp.alloc('observed', 100))),
          'denied', 'tampoco mezclándola con una liberada en la misma orden');
select is(pg_temp.op(410, jsonb_build_array(pg_temp.alloc('released', 100))), 'denied',
          'el auditor solo lee: no paga');
select is(pg_temp.op(409, jsonb_build_array(pg_temp.alloc('observed', 100))), 'denied',
          'el cocinero tampoco');
select is(pg_temp.op(408, jsonb_build_array(pg_temp.alloc('released', 100))), 'applied',
          'Compras sigue pagando las liberadas');

-- 4. Con el permiso: una orden con la observada y la liberada, en una sola transacción
select is(pg_temp.op(407, jsonb_build_array(pg_temp.alloc('released', 50), pg_temp.alloc('observed', 100))),
          'applied', 'Controller paga la observada junto con una liberada en una sola orden');
select is((select status::text from purchasing.invoices where id = pg_temp.k('observed')), 'observed',
          'la observada pagada sigue observada (no se esconde lo que no cerraba)');
select ok(exists (select 1 from audit.audit_events e
                   where e.table_name = 'payment_allocations' and e.action = 'insert'
                     and e.reason like 'Pago de factura observada: %'),
          'el pago queda en la auditoría con la marca y el motivo');
select is((select status::text from reporting.v_invoice_balances where invoice_id = pg_temp.k('observed')), 'observed',
          'la observada con pagos entra en los informes (saldo del proveedor y lo pagado)');

-- 5. Nadie imputa a una observada por otro camino: el control de la aplicación vuelve a pedir el permiso
do $$
begin
  perform set_config('request.jwt.claims',
                     json_build_object('sub', pg_temp.u(408), 'role', 'authenticated', 'aal', 'aal2')::text, true);
end
$$;
select throws_ok(format(
  $s$insert into purchasing.payment_allocations (group_id, payment_id, invoice_id, allocated_amount)
     select p.group_id, p.id, %L, 1 from purchasing.payments p
      where p.restaurant_id = %L and p.supplier_id = %L and p.status in ('registered', 'receipt_queued')
      limit 1$s$,
  pg_temp.k('observed'), pg_temp.u(203), pg_temp.u(901)),
  '42501', 'Esa factura está observada: la paga solo quien tiene permiso para pagar observadas.',
  'una aplicación directa a una observada, sin el permiso, se rechaza');

-- 6. Fuera de la orden de pago, una observada no se paga (ni con el permiso): así el motivo siempre lleva la marca
select ok(pg_temp.q(pg_temp.u(407), format(
            'select purchasing.register_payment(%L, %L, %L, %L, null, 10, null, %L::jsonb, %L) ->> %L',
            pg_temp.u(203), pg_temp.u(901), recipes.today(), 'cash',
            jsonb_build_array(pg_temp.alloc('observed', 10)), 'Pago suelto de prueba', 'result')) like '%observada%',
          'un pago suelto a una observada se rechaza: va por la orden de pago');

-- 7. Pagada entera mientras estaba observada y aprobada después: queda pagada (no liberada con saldo 0)
select is(pg_temp.q(pg_temp.u(407), format(
            'select purchasing.register_payment_order(%L, %L, %L, null, %L::jsonb, %L::jsonb, null, %L) ->> %L',
            pg_temp.u(203), pg_temp.u(901), recipes.today(),
            jsonb_build_array(jsonb_build_object('method', 'cash', 'company_account_id', pg_temp.u(1601),
              'amount', purchasing.invoice_balance(pg_temp.k('observed')))),
            jsonb_build_array(pg_temp.alloc('observed', purchasing.invoice_balance(pg_temp.k('observed')))),
            'Saldo completo de la verdura observada', 'result')),
          'applied', 'Controller paga entera la observada');
select is(pg_temp.q(pg_temp.u(401), format('select purchasing.approve_invoice(%L, %L) ->> %L', pg_temp.k('observed'),
            'Diferencia aceptada con el proveedor', 'result')),
          'applied', 'el Superadministrador la aprueba después');
select is((select status::text from purchasing.invoices where id = pg_temp.k('observed')), 'paid',
          'y queda pagada, no liberada con saldo 0');

select * from finish();
rollback;
