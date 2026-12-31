-- Cocina 2B: lotes, enfriado, etiquetas, avisos y tarea programada. Personas del seed: ...0406 Jefe de cocina
-- (Centro), ...0409 Cocinera (Centro). Local ...0201.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(39);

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

create function pg_temp.send(p_action text, p_args jsonb) returns jsonb language sql as $$
  select pg_temp.rec('cook', p_action, jsonb_build_object('request_id', gen_random_uuid()) || p_args)
$$;
create temp table t (name text primary key, id uuid);
create function pg_temp.b(p_name text) returns uuid language sql as $$ select id from t where name = p_name $$;
create function pg_temp.cool(p_batch uuid, p_stage text, p_value numeric, p_more jsonb default '{}') returns text language sql as $$
  select pg_temp.send('cooling', jsonb_build_object('batch_id', p_batch, 'stage', p_stage, 'value', p_value) || p_more) ->> 'result'
$$;
create function pg_temp.cook(p_batch uuid, p_value numeric) returns text language sql as $$
  select pg_temp.send('temperature', jsonb_build_object('batch_id', p_batch, 'kind', 'cooking', 'food_category', 'other',
    'subject', 'x1', 'value', p_value, 'corrective_action', 'Volvió al fuego')) ->> 'result'
$$;
create function pg_temp.label(p_batch uuid) returns jsonb language sql as $$
  select pg_temp.send('label', jsonb_build_object('batch_id', p_batch))
$$;
create function pg_temp.decide(p_user int, p_batch uuid, p_what text) returns text language sql as $$
  select pg_temp.q(pg_temp.u(p_user), format('select production.decide_batch(%L, %L, %L) ->> %L', p_batch, p_what,
    'Lo decidió el jefe', 'result'))
$$;

-- Una preparación publicada del grupo, de ave y con 72 h de vida útil.
insert into t select 'recipe', r.id from recipes.recipes r
  join recipes.recipe_versions v on v.recipe_id = r.id and v.status = 'published'
  join org.restaurants x on x.id = pg_temp.u(201)
 where r.group_id = x.group_id and r.recipe_type <> 'dish' and r.is_active and r.deleted_at is null
   and (r.scope_type = 'group' or (r.scope_type = 'brand' and r.brand_id = x.brand_id) or r.restaurant_id = x.id)
 order by r.code limit 1;
set local session_replication_role = replica;
update recipes.recipe_versions set food_safety_category = 'poultry', shelf_life_hours = 72
 where recipe_id = pg_temp.b('recipe') and status = 'published';
set local session_replication_role = origin;

select pg_temp.q(pg_temp.u(409), format('select production.set_my_pin(%L)::text', pg_temp.h('1234')));
select pg_temp.q(pg_temp.u(406), format('select production.register_device(%L, %L, %L, %L)::text',
  pg_temp.u(201), pg_temp.station(), 'Tablet', pg_temp.h('tablet')));
select production.kitchen_gate('open', pg_temp.h('tablet'), jsonb_build_object(
  'user_id', pg_temp.u(409), 'pin_hash', pg_temp.h('1234'), 'session_hash', pg_temp.h('cook')));
select set_config('request.jwt.claims', '', true);

create function pg_temp.new_batch(p_name text) returns text language plpgsql as $$
declare v jsonb;
begin
  v := pg_temp.send('start_batch', jsonb_build_object('recipe_id', pg_temp.b('recipe'), 'quantity', 12));
  insert into t values (p_name, (v ->> 'batch_id')::uuid);
  return v ->> 'lot_number';
end
$$;

select is(pg_temp.new_batch('a'), 'L-000001', 'el primer lote del local');
select is(pg_temp.new_batch('b'), 'L-000002', 'correlativo');
select is(pg_temp.label(pg_temp.b('a')) ->> 'result', 'missing', 'sin registros no hay etiqueta');
select is(pg_temp.cool(pg_temp.b('a'), 'start', 70), 'ERROR 23514', 'no se enfría sin cocción');
select is(pg_temp.cook(pg_temp.b('a'), 72), 'ok', 'cocción baja, con lo que se hizo');
select is(pg_temp.cool(pg_temp.b('a'), 'start', 70), 'ERROR 23514', 'una cocción crítica no cuenta, aunque la tablet diga otra categoría');
select is(pg_temp.cook(pg_temp.b('a'), 82), 'ok', 'cocción buena');
select is(pg_temp.cool(pg_temp.b('a'), 'stage1', 18), 'ERROR 23514', 'primero el inicio');
select is(pg_temp.cool(pg_temp.b('a'), 'start', 62), 'ok', 'inicio del enfriado');
select is(pg_temp.cool(pg_temp.b('a'), 'stage1', 18), 'ok', 'a las 2 h');
select is(pg_temp.label(pg_temp.b('a')) -> 'missing', '["cooling_stage2"]'::jsonb, 'falta la de las 6 h');
select is(pg_temp.cool(pg_temp.b('a'), 'stage2', 4), 'ok', 'a las 6 h');
select is((select status::text from production.batches where id = pg_temp.b('a')), 'complete', 'completo');
select is(pg_temp.label(pg_temp.b('a')) ->> 'result', 'ok', 'con todo, sale la etiqueta');
select is((select expires_at - made_at from production.labels where batch_id = pg_temp.b('a')), interval '72 hours', 'vence según la receta');
select is(pg_temp.label(pg_temp.b('a')) ->> 'copy', '2', 'se puede reimprimir');

-- Fuera de rango: decide el jefe.
select length(concat(pg_temp.cook(pg_temp.b('b'), 82), pg_temp.cool(pg_temp.b('b'), 'start', 65)));
select is(pg_temp.cool(pg_temp.b('b'), 'stage1', 30), 'ERROR 22023', 'fuera de rango pide qué se hizo');
select is(pg_temp.cool(pg_temp.b('b'), 'stage1', 30, '{"note": "Se pasó al abatidor"}'), 'ok', 'con la nota se guarda');
select is(pg_temp.cool(pg_temp.b('b'), 'stage2', 4), 'ERROR 23514', 'y queda esperando la decisión');
select is(pg_temp.decide(409, pg_temp.b('b'), 'use'), 'denied', 'la cocinera no decide');
select is(pg_temp.decide(406, pg_temp.b('b'), 'cool_again'), 'applied', 'el jefe manda a enfriar de nuevo');
select is((select cooling_attempt from production.batches where id = pg_temp.b('b')), 2, 'segundo enfriado');

-- Tarea programada: recordatorio y vencimiento, sin repetir.
select length(concat(pg_temp.cool(pg_temp.b('b'), 'start', 65)));
select production.check_pending(now() + interval '95 minutes');
select production.check_pending(now() + interval '96 minutes');
select is((select count(*)::int from core.notifications where recipient_user_id = pg_temp.u(406) and title like 'Falta medir%'), 1,
          'un recordatorio a los 90 minutos');
select production.check_pending(now() + interval '125 minutes');
select production.check_pending(now() + interval '130 minutes');
select is((select count(*)::int from production.alerts where kind = 'overdue_reading'), 1, 'una sola alerta de lectura vencida');
select ok(exists (select 1 from core.notifications where recipient_user_id = pg_temp.u(406) and kind = 'kitchen_alert'), 'al jefe le llega a la campana');
select ok(exists (select 1 from purchasing.outbound_messages where source_table = 'kitchen_notices'), 'y el mail queda en la cola');
select ok(not exists (select 1 from core.notifications n where n.kind = 'kitchen_alert' and n.recipient_user_id = pg_temp.u(409)),
          'a la cocinera no');

-- Descartar termina el lote.
select is(pg_temp.send('discard', jsonb_build_object('batch_id', pg_temp.b('b'), 'reason', 'other')) ->> 'result',
          'ERROR 22023', '«otro» pide detalle');
select is(pg_temp.send('discard', jsonb_build_object('batch_id', pg_temp.b('b'), 'reason', 'cooling')) ->> 'result', 'ok',
          'descartado');
select is(pg_temp.label(pg_temp.b('b')) ->> 'result', 'ERROR 22023', 'un descartado no se etiqueta');
select throws_ok('delete from production.cooling_logs', '42501', null, 'un enfriado no se borra');

-- Volver a cocinar invalida el enfriado anterior.
select length(concat(pg_temp.new_batch('c'), pg_temp.cook(pg_temp.b('c'), 82), pg_temp.cool(pg_temp.b('c'), 'start', 65),
  pg_temp.cool(pg_temp.b('c'), 'stage1', 18), pg_temp.cool(pg_temp.b('c'), 'stage2', 4)));
select is(pg_temp.cook(pg_temp.b('c'), 80), 'ok', 'se vuelve a cocinar');
select is(pg_temp.label(pg_temp.b('c')) -> 'missing', '["cooling_start","cooling_stage1","cooling_stage2"]'::jsonb,
          'y hay que enfriar de nuevo');

-- La lectura de las 2 h tarde, aunque dé bien, la decide el jefe.
select length(concat(pg_temp.cool(pg_temp.b('c'), 'start', 65)));
set local session_replication_role = replica;
update production.cooling_logs set measured_at = measured_at - interval '3 hours'
 where batch_id = pg_temp.b('c') and attempt = 2;
set local session_replication_role = origin;
select is(pg_temp.cool(pg_temp.b('c'), 'stage1', 18), 'ok', 'la de las 2 h, tarde');
select ok((select deviation_pending from production.batches where id = pg_temp.b('c')), 'queda esperando al jefe');
select is(pg_temp.decide(406, pg_temp.b('c'), 'discard'), 'applied', 'el jefe lo descarta');
select ok(exists (select 1 from production.alerts where batch_id = pg_temp.b('c') and kind = 'batch_discarded'),
          'y avisa como cualquier descarte');

-- Sin tipo de alimento en la receta, la tablet no puede elegir un mínimo más bajo.
set local session_replication_role = replica;
update recipes.recipe_versions set food_safety_category = null where recipe_id = pg_temp.b('recipe') and status = 'published';
set local session_replication_role = origin;
select length(concat(pg_temp.new_batch('d'), pg_temp.cook(pg_temp.b('d'), 20)));
select ok('cooking' = any (production.batch_missing(pg_temp.b('d'))), 'sin tipo, 20 °C no es una cocción');
select is(pg_temp.q(pg_temp.u(406), format('select production.save_push_subscription(%L, %L, %L) ->> %L',
            'https://10.0.0.5/x', repeat('a', 40), repeat('b', 16), 'result')) like 'ERROR 23514%', true,
          'un aviso al celular solo va a un servicio conocido');

select * from finish();
rollback;
