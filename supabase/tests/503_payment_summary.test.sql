-- Los 4 indicadores de Pagos (regla 3 de Soy). Con el seed: Demo Parrilla Centro (...203). Personas: ...0408 compras,
-- ...0410 auditor (solo lee), ...0409 cocinero (no ve pagos).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(7);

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
create function pg_temp.s(p_user int, p_key text) returns text language sql as $$
  select pg_temp.q(pg_temp.u(p_user), format('select purchasing.payment_summary(%L) ->> %L', pg_temp.u(203), p_key))
$$;

select is(pg_temp.s(408, 'overdue_amount')::numeric,
          (select coalesce(sum(balance_amount), 0) from reporting.v_payment_schedule
            where restaurant_id = pg_temp.u(203) and due_state = 'bad'),
          'vencidas: el saldo de las liberadas vencidas');
select ok(pg_temp.s(408, 'overdue_count')::int > 0, 'el seed tiene vencidas (el indicador no prueba en vacío)');
select is(pg_temp.s(408, 'due_week_amount')::numeric,
          (select coalesce(sum(balance_amount), 0) from reporting.v_payment_schedule
            where restaurant_id = pg_temp.u(203) and due_state = 'warn'),
          'vencen esta semana: el saldo de las que vencen en 7 días');
select is(pg_temp.s(408, 'cash_amount')::numeric,
          (select coalesce(sum(payment_amount), 0) from purchasing.payments
            where restaurant_id = pg_temp.u(203) and status = 'to_confirm' and deleted_at is null),
          'efectivo para confirmar: lo pagado al recibir que falta confirmar');
select is(pg_temp.s(408, 'month_amount')::numeric,
          (select coalesce(sum(payment_amount), 0) from purchasing.payments
            where restaurant_id = pg_temp.u(203) and status = 'registered' and deleted_at is null
              and paid_on >= date_trunc('month', recipes.today())::date),
          'pagado este mes: los pagos registrados desde el día 1');
select is(pg_temp.s(410, 'overdue_amount'), pg_temp.s(408, 'overdue_amount'), 'el auditor, que solo lee, ve lo mismo');
select is(pg_temp.s(409, 'overdue_amount'), null, 'el cocinero no ve pagos: sin indicadores');

select * from finish();
rollback;
