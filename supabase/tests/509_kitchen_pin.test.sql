-- Cocina, PIN y tablet (ADR-0101). Personas del seed: ...0404 Gerente (Centro), ...0406 Jefe de cocina (Centro),
-- ...0407 Control (doble verificación), ...0409 Cocinera (Centro), ...0414 Usuario de carga (Centro). Local ...0201.
-- La puerta (kitchen_gate) se llama como la llama la función de servidor: sin sesión de persona.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(30);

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
create function pg_temp.gate(p_action text, p_args jsonb default '{}', p_device text default 'tablet') returns text language plpgsql as $$
declare
  v jsonb;
begin
  v := production.kitchen_gate(p_action, pg_temp.h(p_device), p_args);
  perform set_config('request.jwt.claims', '', true);
  return v ->> 'result';
end
$$;
create function pg_temp.open(p_user int, p_pin text, p_session text) returns text language sql as $$
  select pg_temp.gate('open', jsonb_build_object('user_id', pg_temp.u(p_user), 'pin_hash', pg_temp.h(p_pin),
                                                 'session_hash', pg_temp.h(p_session)))
$$;
create function pg_temp.set_pin(p_user int, p_pin text) returns text language sql as $$
  select pg_temp.q(pg_temp.u(p_user), format('select production.set_my_pin(%L) ->> %L', pg_temp.h(p_pin), 'result'))
$$;

-- Nadie llama la puerta desde la app.
select ok(not has_function_privilege('authenticated', 'production.kitchen_gate(text,text,jsonb)', 'execute'), 'una persona no llama la puerta');
select ok(not has_function_privilege('anon', 'production.kitchen_gate(text,text,jsonb)', 'execute'), 'anónimo tampoco');
select ok(has_function_privilege('service_role', 'production.kitchen_gate(text,text,jsonb)', 'execute'), 'la función de servidor sí');
select ok(not has_table_privilege('authenticated', 'production.user_pins', 'select'), 'los PIN no se leen');
select ok(not has_table_privilege('service_role', 'production.user_pins', 'select'), 'ni con la clave de servidor');

-- Quién puede tener PIN.
select is(pg_temp.set_pin(414, '1234'), 'applied', 'el Usuario de carga elige su PIN');
select is(pg_temp.set_pin(409, '1234'), 'applied', 'la Cocinera también');
select is(pg_temp.set_pin(407, '1234'), 'denied', 'quien usa doble verificación no tiene PIN');
select ok(not exists (select 1 from audit.audit_events where table_name = 'user_pins'
                        and new_values::text like '%' || pg_temp.h('1234') || '%'), 'la auditoría no guarda la huella del PIN');

-- Registrar la tablet.
select is(pg_temp.q(pg_temp.u(414), format('select production.register_device(%L, %L, %L, %L) ->> %L',
            pg_temp.u(201), pg_temp.station(), 'Tablet', pg_temp.h('tablet'), 'result')), 'denied', 'quien carga no registra tablets');
select is(pg_temp.q(pg_temp.u(406), format('select production.register_device(%L, %L, %L, %L) ->> %L',
            pg_temp.u(201), pg_temp.station(), 'Tablet caliente', pg_temp.h('tablet'), 'result')), 'applied', 'el Jefe de cocina sí');

-- La puerta.
select is(pg_temp.gate('people', '{}', 'otra'), 'unknown_device', 'una tablet no registrada no ve nada');
select is(jsonb_array_length(production.kitchen_gate('people', pg_temp.h('tablet')) -> 'people'), 2, 'se ofrecen las dos con PIN');
select is(pg_temp.open(414, '9999', 's1'), 'wrong_pin', 'PIN mal');
select is(pg_temp.open(414, '1234', 's1'), 'ok', 'PIN bien');
select is(pg_temp.gate('touch', jsonb_build_object('session_hash', pg_temp.h('s1'))), 'ok', 'la sesión sigue');
select is(pg_temp.open(409, '1234', 's2'), 'ok', 'entra otra persona');
select is(pg_temp.gate('touch', jsonb_build_object('session_hash', pg_temp.h('s1'))), 'expired', 'y la anterior queda cerrada');
update production.device_sessions set last_used_at = now() - interval '16 minutes' where token_hash = pg_temp.h('s2');
select is(pg_temp.gate('touch', jsonb_build_object('session_hash', pg_temp.h('s2'))), 'expired', 'a los 15 minutos sin uso se cierra');

-- Cinco PIN mal bloquean, y después ni el bueno entra.
select is(pg_temp.open(414, '0000', 's3'), 'wrong_pin', 'uno');
select pg_temp.open(414, '0000', 's3'), pg_temp.open(414, '0000', 's3'), pg_temp.open(414, '0000', 's3');
select is(pg_temp.open(414, '0000', 's3'), 'locked', 'al quinto se bloquea');
select is(pg_temp.open(414, '1234', 's3'), 'locked', 'bloqueado, ni el PIN bueno');
select ok(exists (select 1 from audit.authentication_security_events where event_type = 'kitchen_pin_locked' and user_id = pg_temp.u(414)),
          'el bloqueo queda en el registro de seguridad');

-- En el contexto de cocina no hay ningún permiso general.
select set_config('request.jwt.claims', jsonb_build_object('sub', pg_temp.u(409), 'role', 'kitchen', 'kitchen', true)::text, true);
select ok(not core.has_permission('production.record', pg_temp.u(201)), 'con la marca de cocina, has_permission dice que no');
select set_config('request.jwt.claims', '', true);

-- Borrar el PIN y dar de baja la tablet.
select is(pg_temp.q(pg_temp.u(404), format('select production.clear_pin(%L, %L, %L) ->> %L', pg_temp.u(409), pg_temp.u(201), 'Se olvidó el PIN', 'result')),
          'applied', 'el Gerente borra un PIN');
select is(pg_temp.open(409, '1234', 's4'), 'not_allowed', 'con el PIN borrado no entra');
update production.user_pins set locked_until = null, failed_attempts = 0 where user_id = pg_temp.u(414);
select is(pg_temp.open(414, '1234', 's5'), 'ok', 'pasado el bloqueo, entra');
update core.user_profiles set status = 'deactivated', deactivated_at = now(), deactivation_reason = 'Prueba' where id = pg_temp.u(414);
select is(pg_temp.gate('touch', jsonb_build_object('session_hash', pg_temp.h('s5'))), 'expired', 'una cuenta desactivada pierde la sesión');
select is(pg_temp.q(pg_temp.u(404), format('select production.revoke_device((select id from (select (production.kitchen_access(%L) -> %L -> 0 ->> %L)::uuid as id) x), %L) ->> %L',
            pg_temp.u(201), 'devices', 'id', 'Se rompió la tablet', 'result')), 'applied', 'se da de baja la tablet');
select is(pg_temp.gate('people'), 'unknown_device', 'y deja de servir');

select * from finish();
rollback;
