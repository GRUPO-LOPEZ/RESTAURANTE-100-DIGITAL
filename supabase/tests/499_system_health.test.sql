-- Prompt 5.2 de las mejoras del sistema (ADR-0093): «Salud del sistema». Personas del seed: ...0401 superadmin y ...0402
-- y ...0412 Dirección (ven la salud), ...0404 gerente, ...0407 controller, ...0408 compras, ...0409 cocinero,
-- ...0410 auditor (no la ven).
begin;
create extension if not exists pgtap with schema extensions;

select plan(39);

create function pg_temp.q(p_user uuid, p_sql text)
returns text
language plpgsql
as $$
declare
  v text;
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', p_user, 'role', 'authenticated', 'aal', 'aal2')::text, true);
  set local role authenticated;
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

-- ---------------------------------------------------------------------------
-- 1. La regla del estado (una sola): ciclo de 1 hora y tolerancia de 30 minutos, a las 12:00.
-- ---------------------------------------------------------------------------
create function pg_temp.st(p_ok text, p_failed text, p_backlog text) returns text language sql as $$
  select ops.task_state(p_ok::timestamptz, p_failed::timestamptz, 3600, 1800, p_backlog::timestamptz,
                        '2027-01-20 12:00+00'::timestamptz)
$$;
select is(pg_temp.st(null, null, null), 'none', 'nunca corrió: sin datos');
select is(pg_temp.st(null, null, '2027-01-20 06:00+00'), 'none', 'sin corridas y con pendientes: igual sin datos, nunca al día');
select is(pg_temp.st('2027-01-20 11:30+00', null, null), 'ok', 'corrió hace media hora: al día');
select is(pg_temp.st('2027-01-20 10:30+00', null, null), 'ok', 'justo en el ciclo más la tolerancia: al día');
select is(pg_temp.st('2027-01-20 10:29+00', null, null), 'warn', 'un minuto más: atención (se atrasó un ciclo)');
select is(pg_temp.st('2027-01-20 09:30+00', null, null), 'warn', 'dos ciclos menos la tolerancia: todavía atención');
select is(pg_temp.st('2027-01-20 08:59+00', null, null), 'bad', 'se atrasaron dos ciclos: crítico');
select is(pg_temp.st(null, '2027-01-20 11:00+00', null), 'bad', 'falló y nunca anduvo: crítico');
select is(pg_temp.st('2027-01-20 10:00+00', '2027-01-20 11:00+00', null), 'bad', 'la última corrida falló: crítico');
select is(pg_temp.st('2027-01-20 11:30+00', '2027-01-20 11:00+00', null), 'ok', 'falló pero después anduvo bien: al día');
select is(pg_temp.st('2027-01-20 11:30+00', null, '2027-01-20 11:00+00'), 'ok', 'mails que esperan hace poco: al día');
select is(pg_temp.st('2027-01-20 11:30+00', null, '2027-01-20 10:00+00'), 'warn', 'mails que esperan más que un ciclo: atención');
select is(pg_temp.st('2027-01-20 11:30+00', null, '2027-01-20 08:00+00'), 'bad', 'mails que esperan más de dos ciclos: crítico');

-- ---------------------------------------------------------------------------
-- 2. Ninguna tarea de pg_cron queda sin anotar (y ninguna anotada apunta a un trabajo que no existe)
-- ---------------------------------------------------------------------------
select is(
  (select array_agg(j.jobname order by j.jobname) from cron.job j
    where not exists (select 1 from ops.scheduled_tasks s where s.cron_jobname = j.jobname)),
  null, 'todo trabajo de pg_cron está anotado en ops.scheduled_tasks (una tarea nueva se anota ahí)');
select is(
  (select array_agg(s.code order by s.code) from ops.scheduled_tasks s
    where s.cron_jobname like 'grupo-lf-%' and not exists (select 1 from cron.job j where j.jobname = s.cron_jobname)),
  null, 'toda tarea anotada apunta a un trabajo que existe');
select is((select count(*)::int from ops.scheduled_tasks where source = 'sales_sync'), 1,
          'las ventas se miden por sus consultas: una tarea sin trabajo de cron');

-- ---------------------------------------------------------------------------
-- 3. Quién la ve
-- ---------------------------------------------------------------------------
select ok(pg_temp.q(pg_temp.u(401), 'select count(*)::text from core.system_health()')::int >= 21,
          'el superadministrador ve todas las tareas');
select ok(pg_temp.q(pg_temp.u(402), 'select count(*)::text from core.system_health()')::int >= 21,
          'Dirección ve todas las tareas');
select is(pg_temp.q(pg_temp.u(404), 'select count(*)::text from core.system_health()'), 'ERROR 42501', 'el gerente no la ve');
select is(pg_temp.q(pg_temp.u(407), 'select count(*)::text from core.system_health()'), 'ERROR 42501', 'el controller no la ve');
select is(pg_temp.q(pg_temp.u(408), 'select count(*)::text from core.system_health()'), 'ERROR 42501', 'Compras no la ve');
select is(pg_temp.q(pg_temp.u(409), 'select count(*)::text from core.system_health()'), 'ERROR 42501', 'el cocinero no la ve');
select is(pg_temp.q(pg_temp.u(410), 'select count(*)::text from core.system_health()'), 'ERROR 42501', 'el auditor no la ve');
select is(pg_temp.q(pg_temp.u(401), 'select count(*)::text from ops.task_health'), 'ERROR 42501',
          'la tabla no se lee directo, ni siquiera el superadministrador');
select is(pg_temp.q(pg_temp.u(402), 'select count(*)::text from ops.scheduled_tasks'), 'ERROR 42501',
          'el registro tampoco se lee directo');
select is(pg_temp.q(pg_temp.u(401), $$update ops.task_health set last_ok_at = now()$$), 'ERROR 42501',
          'nadie escribe desde la app');
select is(pg_temp.q(pg_temp.u(401), 'select ops.refresh_task_health()::text'), 'ERROR 42501',
          'la revisión no se llama desde la app');

-- Una sin sesión (anon) tampoco.
set local role anon;
select throws_ok($$select * from core.system_health()$$, '42501', null, 'sin sesión no se llama');
reset role;

-- Un trabajo de cron que nadie anotó se ve, en gris y sin plazo.
select cron.schedule('prueba-sin-anotar', '0 0 * * *', 'select 1');
select is(pg_temp.q(pg_temp.u(401), $$select (select h.state || '/' || h.registered from core.system_health() h where h.code = 'prueba-sin-anotar')$$),
          'none/false', 'un trabajo sin anotar aparece como sin datos y no registrado');
select cron.unschedule('prueba-sin-anotar');

-- ---------------------------------------------------------------------------
-- 4. Lo guardado no se pierde cuando el cron borra sus corridas viejas
-- ---------------------------------------------------------------------------
update ops.task_health set last_ok_at = now() - interval '20 days'
 where task_id = (select id from ops.scheduled_tasks where code = 'carta-informe-mensual');
insert into ops.task_health (task_id, last_ok_at)
select id, now() - interval '20 days' from ops.scheduled_tasks where code = 'carta-informe-mensual'
on conflict do nothing;
delete from cron.job_run_details;
select ops.refresh_task_health();
select ok((select last_ok_at from ops.task_health where task_id = (select id from ops.scheduled_tasks where code = 'carta-informe-mensual'))
          < now() - interval '19 days',
          'el informe mensual sigue con su última corrida aunque el cron ya no tenga la historia');

-- ---------------------------------------------------------------------------
-- 5. El aviso de «crítico» sale una sola vez
-- ---------------------------------------------------------------------------
delete from core.notifications where kind = 'system_task_critical';
delete from purchasing.outbound_messages where source_table = 'system_health_notices';
insert into ops.task_health (task_id, last_ok_at)
select id, now() - interval '3 days' from ops.scheduled_tasks where code = 'costos-diario'
on conflict (task_id) do update set last_ok_at = excluded.last_ok_at, critical_notified_at = null;

select ok(ops.refresh_task_health() >= 1, 'la revisión avisa de la tarea atrasada');
select is((select count(*)::int from core.notifications where kind = 'system_task_critical' and title like '%Costos al día%'),
          3, 'campana: el superadministrador y las dos personas de Dirección, una vez cada una');
select is((select count(*)::int from purchasing.outbound_messages
            where source_table = 'system_health_notices' and subject like '%Costos al día%' and channel = 'email'),
          3, 'mail: los mismos tres, uno cada uno');
select is((select count(*)::int from core.notifications where kind = 'system_task_critical' and title like '%Costos al día%'
             and recipient_user_id in (pg_temp.u(404), pg_temp.u(407), pg_temp.u(408), pg_temp.u(409), pg_temp.u(410))),
          0, 'a quien no ve la pantalla no le llega');
select ops.refresh_task_health();
select is((select count(*)::int from core.notifications where kind = 'system_task_critical' and title like '%Costos al día%'),
          3, 'una segunda revisión no repite el aviso');

-- Se recupera y vuelve a atrasarse: avisa otra vez.
update ops.task_health set last_ok_at = now()
 where task_id = (select id from ops.scheduled_tasks where code = 'costos-diario');
select ops.refresh_task_health();
select is((select critical_notified_at from ops.task_health where task_id = (select id from ops.scheduled_tasks where code = 'costos-diario')),
          null, 'al recuperarse se limpia la marca del aviso');
update ops.task_health set last_ok_at = now() - interval '3 days'
 where task_id = (select id from ops.scheduled_tasks where code = 'costos-diario');
select ops.refresh_task_health();
select is((select count(*)::int from core.notifications where kind = 'system_task_critical' and title like '%Costos al día%'),
          6, 'si vuelve a atrasarse después de recuperarse, avisa de nuevo');

-- ---------------------------------------------------------------------------
-- 6. Los mails que no salen
-- ---------------------------------------------------------------------------
insert into ops.task_health (task_id, last_ok_at)
select id, now() from ops.scheduled_tasks where code = 'despachar-mensajes'
on conflict (task_id) do update set last_ok_at = excluded.last_ok_at, critical_notified_at = null;
insert into purchasing.outbound_messages (group_id, channel, target, subject, body, source_table, source_id, next_attempt_at)
values (pg_temp.u(1), 'email', 'prueba@ejemplo.test', 'Mail de prueba', 'Cuerpo', 'sales_notices', pg_temp.u(1),
        now() - interval '45 minutes');
-- Los que esperan justo antes de revisar (la revisión misma suma los avisos de crítico de esta tarea).
create temporary table waiting_before on commit drop as
  select count(*)::text as n from purchasing.outbound_messages m
   where m.status = 'queued' and m.deleted_at is null and m.next_attempt_at <= now()
     and purchasing.dispatchable(m.source_table, m.channel);
select ops.refresh_task_health();
select is(pg_temp.q(pg_temp.u(401), $$select (select h.state from core.system_health() h where h.code = 'despachar-mensajes')$$), 'bad',
          'un mail listo que espera más de 30 minutos deja el envío en crítico');
-- Cuenta todos los listos que esperan: el de prueba y los avisos de «crítico» de arriba, que también son mails en cola.
select is(pg_temp.q(pg_temp.u(401), $$select (select h.backlog_count from core.system_health() h where h.code = 'despachar-mensajes')$$),
          (select n from waiting_before), 'cuenta los mails que esperan');

select * from finish();
rollback;
