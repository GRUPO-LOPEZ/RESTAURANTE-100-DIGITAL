-- Revisión de staging de Soy, punto 1 del 2/12: «Vencen esta semana» del tablero de Compras no cuenta las vencidas.
-- Persona del seed: ...0408 compras. Local ...0203 (Demo Parrilla Centro).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(3);

create function pg_temp.board(p_key text) returns text language plpgsql as $$
declare
  v text;
begin
  perform set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-4000-8000-000000000408',
                     'role', 'authenticated', 'aal', 'aal2')::text, true);
  set local role authenticated;
  select purchasing.purchasing_dashboard('00000000-0000-4000-8000-000000000203'::uuid) ->> p_key into v;
  reset role;
  perform set_config('request.jwt.claims', '', true);
  return v;
end
$$;

-- Con el seed hay una vencida y una que vence en 3 días: solo la segunda cuenta.
select is(pg_temp.board('due_week')::int,
          (select count(*)::int from reporting.v_payment_schedule d
            where d.restaurant_id = '00000000-0000-4000-8000-000000000203'
              and d.due_on between recipes.today() and recipes.today() + 7),
          'vencen esta semana: solo de hoy a 7 días');
select ok((select count(*) from reporting.v_payment_schedule d
            where d.restaurant_id = '00000000-0000-4000-8000-000000000203' and d.due_on < recipes.today()) >= 1,
          'el seed tiene al menos una factura vencida (y no se cuenta)');
select is(pg_temp.board('due_week_amount')::numeric,
          (select coalesce(sum(d.balance_amount), 0) from reporting.v_payment_schedule d
            where d.restaurant_id = '00000000-0000-4000-8000-000000000203'
              and d.due_on between recipes.today() and recipes.today() + 7),
          'y su importe, igual');

select * from finish();
rollback;
