-- Lector de facturas con IA, parte de la base (ADR-0087): permisos, corridas, propuestas, tope fijo, cierre solo del
-- servidor y auditoría. Personas del seed: ...0401 superadmin, ...0404 gerente (sin cargar facturas), ...0408 Compras
-- (la que pide las lecturas), ...0409 cocinero, ...0407 controller. La factura de prueba es la primera que trae el seed.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(46);

-- Corre una consulta como una persona de la aplicación, o como la función de servidor, y devuelve el resultado como
-- texto, o «ERROR <código>» si falla. Siempre vuelve a postgres.
create function pg_temp.q(p_user uuid, p_sql text, p_role text default 'authenticated')
returns text
language plpgsql
as $$
declare
  v text;
begin
  perform set_config('request.jwt.claims',
    case when p_role = 'service_role' then '{"role": "service_role"}'
         else json_build_object('sub', p_user, 'role', 'authenticated', 'aal', 'aal2')::text end, true);
  execute format('set local role %I', p_role);
  begin
    execute p_sql into v;
  exception when others then
    v := 'ERROR ' || sqlstate;
  end;
  reset role;
  perform set_config('request.jwt.claims', '', true);
  return v;
end
$$;
create function pg_temp.u(p_n int) returns uuid language sql as $$
  select format('00000000-0000-4000-8000-%s', lpad(p_n::text, 12, '0'))::uuid
$$;
create function pg_temp.inv() returns uuid language sql as $$
  select id from purchasing.invoices where deleted_at is null order by created_at, id limit 1
$$;
create function pg_temp.rest() returns uuid language sql as $$
  select restaurant_id from purchasing.invoices where id = pg_temp.inv()
$$;
-- Empieza una lectura como una persona y devuelve la respuesta (jsonb).
create function pg_temp.start(p_user int) returns jsonb language sql as $$
  select pg_temp.q(pg_temp.u(p_user), format('select purchasing.ai_start_invoice_reading(%L)::text', pg_temp.rest()))::jsonb
$$;
-- La lectura en curso de Compras.
create function pg_temp.run408() returns uuid language sql as $$
  select id from ai.agent_runs where created_by = pg_temp.u(408) and status = 'running' order by id limit 1
$$;
-- Cierra una lectura como la función de servidor.
create function pg_temp.finish(p_run uuid, p_actor uuid, p_args text) returns text language sql as $$
  select pg_temp.q(null, format('select purchasing.ai_finish_invoice_reading(%L, %L, %s)::text', p_run, p_actor, p_args), 'service_role')
$$;
create function pg_temp.prop() returns uuid language sql as $$ select id from ai.agent_proposals order by id limit 1 $$;

-- 1 a 9. Estructura, permiso y quién puede llamar qué.
select has_table('ai', 'agent_runs', 'existe ai.agent_runs');
select has_table('ai', 'agent_proposals', 'existe ai.agent_proposals');
select has_table('ai', 'daily_usage', 'existe ai.daily_usage');
select is((select count(*)::int from pg_class c join pg_namespace n on n.oid = c.relnamespace
            where n.nspname = 'ai' and c.relname in ('agent_runs', 'agent_proposals', 'daily_usage') and c.relrowsecurity),
          3, 'las tres tablas tienen RLS');
select is((select count(*)::int from core.permissions where code = 'purchasing.read_invoice_with_ai' and is_sensitive), 1,
          'el permiso nuevo existe y es sensible (el archivo sale del país)');
select ok(not has_function_privilege('anon', 'purchasing.ai_start_invoice_reading(uuid)', 'execute'),
          'anónimo no puede empezar una lectura');
select ok(not has_function_privilege('authenticated',
          'purchasing.ai_finish_invoice_reading(uuid, uuid, text, text, integer, integer, integer, numeric, integer, text, jsonb, jsonb)', 'execute'),
          'ninguna persona de la aplicación puede cerrar una lectura: solo el servidor');
select ok(has_function_privilege('service_role',
          'purchasing.ai_finish_invoice_reading(uuid, uuid, text, text, integer, integer, integer, numeric, integer, text, jsonb, jsonb)', 'execute'),
          'la función de servidor sí puede cerrarla');
select ok(not has_schema_privilege('authenticated', 'ai', 'usage') and not has_table_privilege('authenticated', 'ai.agent_runs', 'select'),
          'la aplicación no entra al esquema ai ni lee sus tablas');

-- 10 a 13. Quién puede empezar una lectura.
select is(pg_temp.start(408) ->> 'result', 'ok', 'Compras empieza una lectura en su local');
select is((select status::text from ai.agent_runs where created_by = pg_temp.u(408)), 'running', 'la corrida queda en curso');
select is(pg_temp.start(404) ->> 'result', 'denied', 'el gerente (sin cargar facturas) no puede leer con IA');
select is(pg_temp.start(409) ->> 'result', 'denied', 'el cocinero no puede leer con IA');

-- 14 a 17. Dos a la vez como máximo; las que se cortaron vencen solas.
select is(pg_temp.start(408) ->> 'result', 'ok', 'una segunda lectura en curso entra');
select is(pg_temp.start(408) ->> 'result', 'busy', 'la tercera a la vez no: hay dos en curso');
alter table ai.agent_runs disable trigger set_control_columns;
update ai.agent_runs set created_at = now() - interval '11 minutes' where created_by = pg_temp.u(408);
alter table ai.agent_runs enable trigger set_control_columns;
select is(pg_temp.start(408) ->> 'result', 'ok', 'pasados 10 minutos las lecturas colgadas se cortan y deja pedir otra');
select is((select count(*)::int from ai.agent_runs where created_by = pg_temp.u(408) and status = 'timeout'), 2,
          'las dos colgadas quedaron como cortadas, con su motivo');

-- 18 a 20. El tope es fijo: por persona y en total. Quien llama no lo cambia.
update ai.daily_usage set uses = 40 where actor_id = pg_temp.u(408);
select is((pg_temp.start(408) ->> 'result') || ' ' || (pg_temp.start(408) ->> 'scope'), 'daily_limit person',
          'con 40 lecturas en el día, la persona llega a su tope');
update ai.daily_usage set uses = 1 where actor_id = pg_temp.u(408);
insert into ai.daily_usage (usage_date, agent, actor_id, uses)
values ((now() at time zone 'America/Argentina/Buenos_Aires')::date, 'invoice_reader', pg_temp.u(407), 199);
select is((pg_temp.start(408) ->> 'result') || ' ' || (pg_temp.start(408) ->> 'scope'), 'daily_limit total',
          'con 200 lecturas entre todos, nadie más lee ese día');
delete from ai.daily_usage;
select ok(not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                       where n.nspname = 'purchasing' and p.proname = 'ai_start_invoice_reading' and p.pronargs <> 1),
          'la función de empezar no recibe el tope: lo decide la base');

-- 21 a 29. Cerrar una lectura: solo el servidor, con lo que respondió el modelo.
select is(pg_temp.q(pg_temp.u(408), format($f$select purchasing.ai_finish_invoice_reading(%L, %L, 'ok', 'm', 1, 1, 1, 0.01, 10, null, '{}'::jsonb, '[]'::jsonb)::text$f$,
  pg_temp.run408(), pg_temp.u(408))), 'ERROR 42501', 'Compras no puede cerrar su propia lectura por la API');
select is(pg_temp.finish(pg_temp.run408(), pg_temp.u(401), $a$'ok', 'm', 1, 1, 1, 0.01, 10, null, '{}'::jsonb, '[]'::jsonb$a$), 'ERROR 22023',
          'el servidor no cierra la lectura de otra persona');
select is(pg_temp.finish(pg_temp.run408(), pg_temp.u(408), $a$'ok', 'claude-sonnet-5-5', 1, 1200, 300, 0.02, 4100, null,
  '{"emisor_cuit":"30-11111111-8","total":1210}'::jsonb, '[{"campo":"total","motivo":"No cierra"}]'::jsonb$a$)::jsonb ->> 'result', 'ok',
          'el servidor cierra la lectura y deja la propuesta');
select is((select status::text || ' ' || model || ' ' || cost_usd::text from ai.agent_runs
            where created_by = pg_temp.u(408) and status = 'ok'), 'ok claude-sonnet-5-5 0.020000', 'la corrida guarda modelo y costo');
select is(pg_temp.finish((select id from ai.agent_runs where status = 'ok'), pg_temp.u(408), $a$'error', 'm', 1, 1, 1, 0.01, 10, 'otra vez', null, null$a$),
          'ERROR 22023', 'una lectura ya cerrada no se cierra de nuevo');
select is((select requested_by::text || ' ' || coalesce(created_by::text, '-') from ai.agent_proposals), pg_temp.u(408)::text || ' -',
          'la propuesta sabe quién la pidió, aunque la dejó el servidor');
select is(pg_temp.start(408) ->> 'result', 'ok', 'Compras pide otra lectura');
select is(pg_temp.finish(pg_temp.run408(), pg_temp.u(408), $a$'ok', 'm', 1, 1, 1, 0.01, 10, null, null, null$a$), 'ERROR 22023',
          'una lectura que salió bien sin propuesta se rechaza');
select is(pg_temp.finish(pg_temp.run408(), pg_temp.u(408), $a$'ok', 'm', 1, 1, 1, 0.01, 10, null, '{}'::jsonb, '{"a":1}'::jsonb$a$), 'ERROR 22023',
          'la lista de dudas tiene que ser una lista');
select is(pg_temp.finish(pg_temp.run408(), pg_temp.u(408), format($a$'error', 'claude-sonnet-5-5', 1, 0, 0, 0, 900, %L, null, null$a$, repeat('x', 400)))::jsonb ->> 'result',
          'ok', 'una lectura que falló se cierra con su error');

-- 30 a 33. Unir la propuesta con el borrador de factura.
select is(pg_temp.q(pg_temp.u(401), format('select purchasing.ai_link_invoice(%L, %L)::text', pg_temp.prop(), pg_temp.inv()))::jsonb ->> 'result',
  'denied', 'otra persona no puede unir una propuesta ajena');
select is(pg_temp.q(pg_temp.u(408), format('select purchasing.ai_link_invoice(%L, %L)::text', pg_temp.prop(), pg_temp.inv()))::jsonb ->> 'result',
  'denied', 'no se une con una factura vieja que no cargó la misma persona');
-- La factura de prueba pasa a ser un borrador de Compras (se saltean los disparadores solo para armar la situación).
set local session_replication_role = replica;
update purchasing.invoices set created_by = pg_temp.u(408), status = 'loaded', cancelled_reason = null,
       approved_by = null, approved_at = null where id = pg_temp.inv();
set local session_replication_role = origin;
select is(pg_temp.q(pg_temp.u(408), format('select purchasing.ai_link_invoice(%L, %L)::text', pg_temp.prop(), pg_temp.inv()))::jsonb ->> 'result',
  'ok', 'la propuesta se une con el borrador recién cargado por la misma persona');
select is(pg_temp.q(pg_temp.u(408), format('select purchasing.ai_link_invoice(%L, %L)::text', pg_temp.prop(), pg_temp.inv()))::jsonb ->> 'result',
  'denied', 'una propuesta ya unida no se une otra vez');

-- 34 a 37. Confirmar: queda anotado qué corrigió la persona.
select is(pg_temp.q(pg_temp.u(401), format($f$select purchasing.ai_confirm_invoice(%L, '["total"]'::jsonb)::text$f$, pg_temp.prop()))::jsonb ->> 'result',
  'denied', 'otra persona no confirma la propuesta ajena');
select is(pg_temp.q(pg_temp.u(408), format($f$select purchasing.ai_confirm_invoice(%L, '{"a":1}'::jsonb)::text$f$, pg_temp.prop())), 'ERROR 22023',
  'los campos corregidos tienen que ser una lista de nombres');
select is(pg_temp.q(pg_temp.u(408), format($f$select purchasing.ai_confirm_invoice(%L, '["total","fecha_vencimiento"]'::jsonb)::text$f$, pg_temp.prop()))::jsonb ->> 'result',
  'ok', 'al confirmar queda anotado qué corrigió la persona');
select is((select status::text || ' ' || jsonb_array_length(corrected_fields) from ai.agent_proposals where id = pg_temp.prop()), 'confirmed 2',
  'la propuesta quedó confirmada con sus dos correcciones');

-- 38 a 39. Auditoría: queda quién y por qué, sin copiar la factura leída.
select ok(exists (select 1 from audit.audit_events where table_name = 'agent_proposals' and record_id = pg_temp.prop()
                   and reason = 'Factura confirmada después de una lectura con IA')
          and not exists (select 1 from audit.audit_events where table_name = 'agent_proposals' and record_id = pg_temp.prop()
                           and (coalesce(new_values::text, '') || coalesce(old_values::text, '')) like '%30-11111111-8%'),
          'la confirmación queda auditada, y la auditoría no copia el CUIT ni los importes leídos');
select ok(exists (select 1 from audit.audit_events where table_name = 'agent_runs' and reason = 'Lectura de una factura con IA'),
          'cada corrida queda auditada con su motivo');

-- 40 a 42. La aplicación no toca el esquema ai, ni siquiera quien pidió la lectura.
select is(pg_temp.q(pg_temp.u(408), 'select count(*)::text from ai.agent_proposals'), 'ERROR 42501', 'las propuestas no se leen directo');
select is(pg_temp.q(pg_temp.u(401), 'select count(*)::text from ai.daily_usage'), 'ERROR 42501', 'el contador del tope no se lee desde la app');
select is(pg_temp.q(pg_temp.u(401), 'update ai.daily_usage set uses = 0'), 'ERROR 42501', 'ni se reinicia desde la app');

-- 43 a 45. La ficha lee qué leyó la IA: solo quien la pidió; sin lectura, nada.
select is(pg_temp.q(pg_temp.u(408), format('select purchasing.ai_invoice_reading(%L)::text', pg_temp.inv()))::jsonb ->> 'status',
  'confirmed', 'quien pidió la lectura ve su estado y qué había que revisar');
select is(pg_temp.q(pg_temp.u(401), format('select purchasing.ai_invoice_reading(%L)::text', pg_temp.inv()))::jsonb ->> 'result',
  'none', 'otra persona no ve la lectura ajena');
select is(pg_temp.q(pg_temp.u(408), format('select purchasing.ai_invoice_reading(%L)::text', gen_random_uuid()))::jsonb ->> 'result',
  'none', 'una factura sin lectura no devuelve nada');

select * from finish();
rollback;
