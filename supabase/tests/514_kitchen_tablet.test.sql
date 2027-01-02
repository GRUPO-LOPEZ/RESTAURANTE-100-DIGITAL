-- Cocina 3A: la lectura de la tablet y los días por turno. Personas: ...0406 Jefe de cocina, ...0409 Cocinera (Centro).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(17);

create function pg_temp.q(p_user uuid, p_sql text) returns text language plpgsql as $$
declare v text;
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_user, 'role', 'authenticated', 'aal', 'aal2')::text, true);
  set local role authenticated;
  begin execute p_sql into v; exception when others then v := 'ERROR ' || sqlstate; end;
  reset role;
  perform set_config('request.jwt.claims', '', true);
  return v;
end
$$;
create function pg_temp.u(p_n int) returns uuid language sql as $$
  select format('00000000-0000-4000-8000-%s', lpad(p_n::text, 12, '0'))::uuid
$$;
create function pg_temp.h(p_text text) returns text language sql as $$
  select encode(extensions.digest(p_text, 'sha256'), 'hex')
$$;
create function pg_temp.station() returns uuid language sql as $$
  select s.station_id from production.restaurant_stations s
    join catalog.kitchen_stations k on k.id = s.station_id and k.name = 'Caliente'
   where s.restaurant_id = pg_temp.u(201) and s.deleted_at is null
$$;
create function pg_temp.view(p_session text, p_view text, p_args jsonb default '{}') returns jsonb language plpgsql as $$
declare v jsonb;
begin
  v := production.kitchen_view(pg_temp.h('tablet'), pg_temp.h(p_session), p_view, p_args);
  perform set_config('request.jwt.claims', '', true);
  return v;
end
$$;
create function pg_temp.login(p_user int, p_pin text, p_session text) returns int language plpgsql as $$
begin
  perform pg_temp.q(pg_temp.u(p_user), format('select production.set_my_pin(%L)::text', pg_temp.h(p_pin)));
  perform production.kitchen_gate('open', pg_temp.h('tablet'), jsonb_build_object(
    'user_id', pg_temp.u(p_user), 'pin_hash', pg_temp.h(p_pin), 'session_hash', pg_temp.h(p_session)));
  perform set_config('request.jwt.claims', '', true);
  return 1;
end
$$;

select ok(not has_function_privilege('authenticated', 'production.kitchen_view(text,text,text,jsonb)', 'execute'),
          'una persona no llama la lectura de la tablet');
select length(pg_temp.q(pg_temp.u(406), format('select production.register_device(%L, %L, %L, %L)::text',
  pg_temp.u(201), pg_temp.station(), 'Tablet', pg_temp.h('tablet'))));
select pg_temp.login(409, '1234', 'cook');

select is(pg_temp.view('nadie', 'home') ->> 'result', 'expired', 'sin sesión no se ve nada');
select is(pg_temp.view('cook', 'home') ->> 'result', 'ok', 'la cocinera ve su inicio');
select is((pg_temp.view('cook', 'home') ->> 'chief')::boolean, false, 'no es jefa');
select ok(not exists (select 1 from jsonb_array_elements(pg_temp.view('cook', 'home') -> 'shifts') s,
            jsonb_array_elements(s -> 'checklists') c where c ->> 'kind' <> 'opening_station'),
          'solo el checklist de su partida');
select ok(jsonb_array_length(pg_temp.view('cook', 'batches') -> 'recipes') > 0, 'hay preparaciones para elegir');
select ok(pg_temp.view('cook', 'batches')::text !~* '"(cost|price|costo|precio)', 'sin costos ni precios');
select is(pg_temp.view('cook', 'checklist', jsonb_build_object('run_id', gen_random_uuid())) ->> 'result', 'denied',
          'un checklist que no es suyo no se ve');

select pg_temp.login(406, '5678', 'chief');
select ok(exists (select 1 from jsonb_array_elements(pg_temp.view('chief', 'home') -> 'shifts') s,
            jsonb_array_elements(s -> 'checklists') c where c ->> 'kind' = 'closing'), 'el jefe ve el cierre');

-- Días por turno.
create temp table t_shift as select id, name, starts_at, ends_at from production.restaurant_shifts
  where restaurant_id = pg_temp.u(201) and is_active and deleted_at is null order by starts_at limit 1;
create function pg_temp.days(p_days jsonb) returns text language sql as $$
  select pg_temp.q(pg_temp.u(404), format('select production.save_kitchen(%L, %L, %L, %L) ->> %L', pg_temp.u(201), '[]',
    (select jsonb_build_array(jsonb_build_object('id', id, 'name', name, 'starts_at', starts_at, 'ends_at', ends_at,
       'active', true, 'remove', false, 'days', p_days)) from t_shift), 'Cambian los días del turno', 'result'))
$$;
select is(pg_temp.days('[]'), 'ERROR 23514', 'un turno sin días no se guarda');
select is(pg_temp.days('[8]'), 'ERROR 23514', 'ni con un día que no existe');
select is(pg_temp.days('[1,2,3]'), 'applied', 'el gerente elige los días');
select is((select weekdays from production.restaurant_shifts where id = (select id from t_shift)),
          '{1,2,3}'::smallint[], 'quedan guardados');
update production.restaurant_shifts set weekdays = array[((extract(isodow from production.kitchen_day(pg_temp.u(201)))::int % 7) + 1)::smallint]
 where restaurant_id = pg_temp.u(201) and deleted_at is null;
select is(jsonb_array_length(pg_temp.view('chief', 'home') -> 'shifts'), 0, 'un día que no se trabaja no hay turnos');

-- Pendientes: un día que no se trabaja no avisa, y agregarlo después no avisa lo que ya había vencido.
create function pg_temp.late_alerts() returns bigint language plpgsql as $$
begin
  perform production.check_pending(((production.kitchen_day(pg_temp.u(201)) + 1) + time '04:00')
                                   at time zone 'America/Argentina/Buenos_Aires');
  perform set_config('request.jwt.claims', '', true);
  return (select count(*) from production.alerts
           where restaurant_id = pg_temp.u(201) and kind = 'incomplete_checklist');
end
$$;
-- Turnos creados hace una semana, como en un local que ya venía cargando.
set session_replication_role = replica;
update production.restaurant_shifts set created_at = now() - interval '7 days', schedule_changed_at = null
 where restaurant_id = pg_temp.u(201) and deleted_at is null;
update production.devices set created_at = now() - interval '7 days' where restaurant_id = pg_temp.u(201);
set session_replication_role = origin;
select is(pg_temp.late_alerts(), 0::bigint, 'un día que no se trabaja no avisa');
update production.restaurant_shifts set weekdays = '{1,2,3,4,5,6,7}'
 where restaurant_id = pg_temp.u(201) and deleted_at is null;
select ok((select bool_and(schedule_changed_at is not null) from production.restaurant_shifts
            where restaurant_id = pg_temp.u(201) and deleted_at is null), 'queda anotado el cambio de días');
set session_replication_role = replica;
update production.restaurant_shifts set schedule_changed_at = null where restaurant_id = pg_temp.u(201) and deleted_at is null;
set session_replication_role = origin;
select cmp_ok(pg_temp.late_alerts(), '>', 0::bigint, 'un día que sí se trabaja avisa');

select * from finish();
rollback;
