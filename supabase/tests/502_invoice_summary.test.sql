-- Los 4 indicadores de Facturas (regla 3 de Soy). Con el seed: Demo Parrilla Centro (...203) tiene facturas cargadas,
-- observadas y liberadas. Personas: ...0408 compras, ...0410 auditor (solo lee), ...0409 cocinero (no ve facturas).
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
  select pg_temp.q(pg_temp.u(p_user), format('select purchasing.invoice_summary(%L) ->> %L', pg_temp.u(203), p_key))
$$;

select is(pg_temp.s(408, 'to_review'),
          (select count(*)::text from purchasing.invoices
            where restaurant_id = pg_temp.u(203) and status = 'loaded' and deleted_at is null),
          'para revisar: las cargadas del local');
select is(pg_temp.s(408, 'observed'),
          (select count(*)::text from purchasing.invoices
            where restaurant_id = pg_temp.u(203) and status = 'observed' and deleted_at is null),
          'observadas: las del local');
select ok(pg_temp.s(408, 'observed')::int > 0, 'el seed tiene observadas en el local (el indicador no prueba en vacío)');
select is(pg_temp.s(408, 'overdue_amount')::numeric,
          (select coalesce(sum(balance_amount), 0) from reporting.v_payment_schedule
            where restaurant_id = pg_temp.u(203) and due_state = 'bad'),
          'vencidas: el saldo de las liberadas vencidas');
select is(pg_temp.s(408, 'due_week_amount')::numeric,
          (select coalesce(sum(balance_amount), 0) from reporting.v_payment_schedule
            where restaurant_id = pg_temp.u(203) and due_state = 'warn'),
          'vencen esta semana: el saldo de las que vencen en 7 días');
select is(pg_temp.s(410, 'observed'), pg_temp.s(408, 'observed'), 'el auditor, que solo lee, ve lo mismo');
select is(pg_temp.s(409, 'observed'), null, 'el cocinero no ve facturas: sin indicadores');

select * from finish();
rollback;
