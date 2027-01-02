-- Cocina, seguridad (etapa C2 A): temperaturas, checklists y alertas. Personas del seed: ...0404 Gerente (Centro),
-- ...0406 Jefe de cocina (Centro), ...0409 Cocinera (Centro). Local ...0201. La tablet llama a
-- production.kitchen_record como la función de servidor: sin sesión de persona.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(48);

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
create function pg_temp.h(p_text text) returns text language sql as $$
  select encode(extensions.digest(p_text, 'sha256'), 'hex')
$$;
create function pg_temp.station() returns uuid language sql as $$
  select s.station_id from production.restaurant_stations s
    join catalog.kitchen_stations k on k.id = s.station_id and k.name = 'Caliente'
   where s.restaurant_id = pg_temp.u(201) and s.deleted_at is null
$$;
-- Devuelve el resultado de la tablet, o «ERROR código» si la base lo rechaza.
create function pg_temp.rec(p_session text, p_action text, p_args jsonb) returns jsonb language plpgsql as $$
declare
  v jsonb;
begin
  begin
    v := production.kitchen_record(pg_temp.h('tablet'), pg_temp.h(p_session), p_action, p_args);
  exception when others then
    v := jsonb_build_object('result', 'ERROR ' || sqlstate);
  end;
  perform set_config('request.jwt.claims', '', true);
  return v;
end
$$;
create function pg_temp.temp(p_value numeric, p_more jsonb default '{}') returns text language sql as $$
  select pg_temp.rec('cook', 'temperature',
    jsonb_build_object('kind', 'cooking', 'food_category', 'poultry', 'subject', 'Pollo al horno', 'value', p_value,
      'request_id', gen_random_uuid()) || p_more
  ) ->> 'result'
$$;
create function pg_temp.item(p_run uuid, p_label text) returns uuid language sql as $$
  select i.id from production.checklist_runs r
    join production.checklist_template_items i on i.template_id = r.template_id
   where r.id = p_run and i.label like p_label || '%'
$$;
create function pg_temp.answer(p_session text, p_run uuid, p_item uuid, p_result text, p_more jsonb default '{}')
returns text language sql as $$
  select pg_temp.rec(p_session, 'answer',
    jsonb_build_object('run_id', p_run, 'item_id', p_item, 'result', p_result, 'request_id', gen_random_uuid()) || p_more) ->> 'result'
$$;

-- Las plantillas: 26 puntos en 7 listas.
select is((select count(*)::int from production.checklist_templates t
            where t.group_id = (select group_id from org.restaurants where id = pg_temp.u(201))), 7,
          'el grupo tiene las 7 listas');
select is((select count(*)::int from production.checklist_template_items i
            where i.group_id = (select group_id from org.restaurants where id = pg_temp.u(201))), 26, 'con los 26 puntos');

select ok(not has_function_privilege('authenticated', 'production.kitchen_record(text,text,text,jsonb)', 'execute'),
          'una persona no llama la carga de la tablet');
select ok(not has_table_privilege('authenticated', 'production.temperature_readings', 'insert'), 'ni inserta lecturas');
select ok(not has_table_privilege('service_role', 'production.temperature_readings', 'insert'), 'ni la clave de servidor');

select is((select string_agg(p.proname, ',' order by p.proname) from pg_proc p
            where p.pronamespace = 'production'::regnamespace and has_function_privilege('service_role', p.oid, 'execute')),
          'kitchen_gate,kitchen_record,kitchen_view', 'en la cocina, la clave de servidor solo llama la puerta y la carga');

-- Tablet, PIN y dos sesiones.
select pg_temp.q(pg_temp.u(409), format('select production.set_my_pin(%L)::text', pg_temp.h('1234')));
select pg_temp.q(pg_temp.u(406), format('select production.register_device(%L, %L, %L, %L)::text',
  pg_temp.u(201), pg_temp.station(), 'Tablet', pg_temp.h('tablet')));
select production.kitchen_gate('open', pg_temp.h('tablet'), jsonb_build_object(
  'user_id', pg_temp.u(409), 'pin_hash', pg_temp.h('1234'), 'session_hash', pg_temp.h('cook')));
select set_config('request.jwt.claims', '', true);

-- Temperaturas.
select is(pg_temp.temp(72), 'ERROR 22023', 'pollo a 72 °C sin decir qué se hizo no se guarda');
select is((select count(*)::int from production.temperature_readings), 0, 'no quedó nada');
select is(pg_temp.temp(72, '{"corrective_action": "Volvió al horno diez minutos"}'), 'ok', 'con la acción se guarda');
select is((select state::text from production.temperature_readings), 'critical', 'como crítica');
select is((select count(*)::int from production.alerts where kind = 'temperature'), 1, 'y abre la alerta');
select is(pg_temp.temp(80), 'ok', 'a 80 °C se guarda sin acción');
select is((select count(*)::int from production.alerts where kind = 'temperature'), 1, 'sin alerta nueva');
select is(pg_temp.temp(80, jsonb_build_object('measured_at', clock_timestamp() + interval '1 hour',
            'late_reason', 'Se anotó en papel')), 'ERROR 22023', 'carga tardía futura no');
select is(pg_temp.temp(80, jsonb_build_object('measured_at', clock_timestamp() - interval '4 days',
            'late_reason', 'Se anotó en papel')), 'ERROR 22023', 'ni de hace cuatro días');
select is(pg_temp.temp(80, jsonb_build_object('measured_at', clock_timestamp() - interval '1 minute')), 'ERROR 22023',
          'ni sin motivo');
select is(pg_temp.temp(80, jsonb_build_object('measured_at', clock_timestamp() - interval '1 minute',
            'late_reason', 'Se anotó en papel')), 'ok', 'con motivo sí');
select ok(exists (select 1 from production.temperature_readings where late_entry and created_at > measured_at),
          'queda marcada y con las dos horas');
select throws_ok('update production.temperature_readings set value = 90', '42501', null, 'una lectura no se cambia');
select throws_ok('delete from production.temperature_readings', '42501', null, 'ni se borra');
select ok(exists (select 1 from audit.audit_events where table_name = 'temperature_readings'
                    and actor_user_id = pg_temp.u(409)), 'la auditoría dice quién cargó');

-- Checklist de la partida.
create temp table t_run as
  select (pg_temp.rec('cook', 'start_checklist', jsonb_build_object('kind', 'opening_station',
    'shift_id', (select id from production.restaurant_shifts
                  where restaurant_id = pg_temp.u(201) and is_active and deleted_at is null limit 1))) ->> 'run_id')::uuid as id;
select ok((select id from t_run) is not null, 'la cocinera abre el checklist de su partida');
select is(pg_temp.rec('cook', 'start_checklist', jsonb_build_object('kind', 'closing',
    'shift_id', (select id from production.restaurant_shifts
                  where restaurant_id = pg_temp.u(201) and is_active and deleted_at is null limit 1))) ->> 'result',
  'denied', 'el cierre es del jefe de cocina');
select is(pg_temp.rec('cook', 'close_checklist', jsonb_build_object('run_id', (select id from t_run))) ->> 'result',
          'incomplete', 'con puntos sin responder no cierra');
select is(pg_temp.answer('cook', (select id from t_run), pg_temp.item((select id from t_run), 'Baño'), 'fail',
            '{"value": 50}'), 'ERROR 22023', '«mal» sin acción no');
select is(pg_temp.answer('cook', (select id from t_run), pg_temp.item((select id from t_run), 'Baño'), 'na'),
          'ERROR 22023', '«no aplica» sin motivo no');
select is(pg_temp.answer('cook', (select id from t_run), pg_temp.item((select id from t_run), 'Baño'), 'ok',
            '{"value": 50}'), 'ERROR 22023', 'fuera de rango no puede ser «bien»');
select is(pg_temp.answer('cook', (select id from t_run), pg_temp.item((select id from t_run), 'Baño'), 'fail',
            '{"value": 50, "note": "Se volvió a calentar el agua"}'), 'ok', 'con la acción sí');
select is(pg_temp.rec('cook', 'close_checklist', jsonb_build_object('run_id', (select id from t_run))) ->> 'result',
          'ok', 'y el checklist cierra');

-- Cerrado no se cambia.
select is(pg_temp.answer('cook', (select id from t_run), pg_temp.item((select id from t_run), 'Baño'), 'ok',
            '{"value": 70}'), 'ERROR 23514', 'un checklist cerrado no se cambia');
select ok(exists (select 1 from audit.authentication_security_events where operation = 'production.start_checklist'
                    and user_id = pg_temp.u(409)) or exists (select 1 from audit.audit_events a
                    where a.actor_user_id = pg_temp.u(409) and a.table_name = 'checklist_runs'),
          'queda rastro de lo que intentó la cocinera');

-- Correcciones de temperatura.
create temp table t_crit as select id from production.temperature_readings where state = 'critical';
select is(pg_temp.temp(80, jsonb_build_object('supersedes_id', (select id from t_crit))), 'ERROR 22023',
          'corregir pide el motivo');
select is(pg_temp.temp(80, jsonb_build_object('supersedes_id', (select id from t_crit), 'subject', 'Heladera',
            'correction_reason', 'Me equivoqué al escribir')), 'ERROR 22023', 'no se corrige con otra medición');
select is(pg_temp.temp(78, jsonb_build_object('supersedes_id', (select id from t_crit),
            'correction_reason', 'Me equivoqué al escribir')), 'ok', 'con motivo sí');
select ok((select n.measured_at = o.measured_at and n.kitchen_day = o.kitchen_day
             from production.temperature_readings n join production.temperature_readings o on o.id = n.supersedes_id),
          'la corrección conserva la hora y el día');
select is((select count(*)::int from production.alert_events where event = 'corrected'), 1,
          'la alerta abierta anota la corrección');
select is(pg_temp.temp(80, '{"request_id": "00000000-0000-4000-9000-000000000001"}') ||
          pg_temp.temp(80, '{"request_id": "00000000-0000-4000-9000-000000000001"}'), 'okok', 'un reintento responde igual');
select is((select count(*)::int from production.temperature_readings
            where request_id = '00000000-0000-4000-9000-000000000001'), 1, 'y no duplica');

-- Otro checklist abierto: «no aplica» no esconde un valor y la pantalla vieja no pisa.
select pg_temp.q(pg_temp.u(406), format('select production.set_my_pin(%L)::text', pg_temp.h('5678')));
select production.kitchen_gate('open', pg_temp.h('tablet'), jsonb_build_object(
  'user_id', pg_temp.u(406), 'pin_hash', pg_temp.h('5678'), 'session_hash', pg_temp.h('chief')));
select set_config('request.jwt.claims', '', true);
create temp table t_close as
  select (pg_temp.rec('chief', 'start_checklist', jsonb_build_object('kind', 'closing',
    'shift_id', (select id from production.restaurant_shifts
                  where restaurant_id = pg_temp.u(201) and is_active and deleted_at is null limit 1))) ->> 'run_id')::uuid as id;
select is(pg_temp.answer('chief', (select id from t_close), pg_temp.item((select id from t_close), 'Cámaras'), 'na',
            '{"value": 12, "note": "Heladera de bebidas"}'), 'ERROR 22023', '«no aplica» no lleva valor');
select is(pg_temp.answer('chief', (select id from t_close), pg_temp.item((select id from t_close), 'Gas'), 'ok'),
          'ok', 'el jefe responde el cierre');
select is(pg_temp.answer('chief', (select id from t_close), pg_temp.item((select id from t_close), 'Gas'), 'fail',
            '{"note": "Quedó una llave abierta"}'), 'changed', 'sin decir cuál corrige no pisa');
select is(pg_temp.q(pg_temp.u(401), format('select production.save_checklist_template(%L, null, %L) ->> %L',
            (select id from production.checklist_templates where kind = 'closing' and is_current limit 1),
            'Prueba de plantilla vacía', 'result')) like 'ERROR 22023%', true, 'no se publica una plantilla vacía');

-- Alertas: las resuelve el jefe, con motivo.
select is(pg_temp.q(pg_temp.u(409), format('select production.resolve_alert(%L, %L) ->> %L',
            (select id from production.alerts where kind = 'temperature'), 'Se descartó el pollo', 'result')),
          'denied', 'la cocinera no resuelve alertas');
select is(pg_temp.q(pg_temp.u(406), format('select production.resolve_alert(%L, %L) ->> %L',
            (select id from production.alerts where kind = 'temperature'), '...', 'result')) like 'ERROR 22023%', true,
          'sin decir qué se hizo tampoco');
select is(pg_temp.q(pg_temp.u(406), format('select production.resolve_alert(%L, %L) ->> %L',
            (select id from production.alerts where kind = 'temperature'), 'Se descartó el pollo', 'result')),
          'applied', 'el jefe de cocina la resuelve');
select is((select count(*)::int from production.alert_events where event = 'resolved'), 1, 'queda en la historia');

-- Apagar un punto en el local.
select is(pg_temp.q(pg_temp.u(409), format('select production.set_checklist_item(%L, %L, false, %L) ->> %L',
            pg_temp.u(201), (select item_key from production.checklist_template_items limit 1), 'No hay gas acá', 'result')),
          'denied', 'la cocinera no apaga puntos');
select is(pg_temp.q(pg_temp.u(406), format('select production.set_checklist_item(%L, %L, false, %L) ->> %L',
            pg_temp.u(201), (select item_key from production.checklist_template_items limit 1), 'No hay gas acá', 'result')),
          'applied', 'el jefe de cocina sí');

select * from finish();
rollback;
