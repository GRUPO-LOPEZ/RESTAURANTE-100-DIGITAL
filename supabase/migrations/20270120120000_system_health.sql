-- Prompt 5.2 de las mejoras del sistema (ADR-0093): «Salud del sistema».
--   Hoy, si una tarea automática deja de correr (las ventas, la matriz, la cola de costos, los informes, los mails),
--   nadie se entera hasta que alguien avisa. Esta migración guarda, por cada tarea, la última vez que anduvo bien y la
--   última vez que falló; decide su estado con una sola regla (ops.task_state) y avisa una sola vez cuando pasa a
--   «Crítico». La pantalla lee todo con core.system_health(), que pide el permiso nuevo ops.view_health
--   (Superadministrador y Dirección). Nunca lee cron.* directamente.
--
-- Decisiones:
--   - Las dos tablas de ops no llevan group_id ni auditoría fila por fila: son del motor (el cron es de toda la base,
--     no de un grupo) y se actualizan cada 5 minutos. El registro cambia solo con migraciones; el historial de corridas
--     es el del propio cron. Nadie las toca desde la app: sin permisos para authenticated, solo las lee la función.
--   - La función de lectura vive en core y no en reporting porque la API solo abre los esquemas de la lista de
--     config.toml (reporting no está).
--   - Lo guardado en task_health no se pierde: grupo-lf-limpiar-corridas borra cron.job_run_details a los 7 días y el
--     informe mensual quedaría en «Sin datos».

-- ---------------------------------------------------------------------------
-- 1. Esquema y permiso
-- ---------------------------------------------------------------------------
create schema if not exists ops;
comment on schema ops is
  'Operación del sistema (Prompt 5 de las mejoras): qué tareas automáticas hay, cada cuánto corren y cómo vienen. No se lee desde la app: la pantalla usa core.system_health().';

do $$
begin
  perform core.set_change_context('Permiso de Salud del sistema (Prompt 5.2, ADR-0093)', 'maintenance');
  insert into core.permission_modules (code, name, sort_order) values ('ops', 'Operación del sistema', 200);
  insert into core.permissions (code, module, action, name, sort_order, description, is_sensitive) values
    ('ops.view_health', 'ops', 'view_health', 'Ver la salud del sistema', 10,
     'Ver si las tareas automáticas (ventas, costos, informes, mails) corren a tiempo, y recibir el aviso cuando una queda en estado crítico.', true);
  insert into core.role_permissions (role_id, permission_id)
  select r.id, p.id
    from (values ('superadmin', 'ops.view_health'), ('general_management', 'ops.view_health'))
         as v (role_code, permission_code)
    join core.roles r on r.code = v.role_code and r.deleted_at is null
    join core.permissions p on p.code = v.permission_code and p.deleted_at is null;
end
$$;

-- ---------------------------------------------------------------------------
-- 2. Tablas
-- ---------------------------------------------------------------------------
create type ops.task_source as enum ('cron', 'sales_sync', 'messages');
comment on type ops.task_source is
  'De dónde sale cómo viene una tarea: cron (las corridas de pg_cron), sales_sync (las consultas al POS que terminaron bien o mal, porque el cron solo las dispara) o messages (el cron del despacho más los mails listos que no salen).';

create table ops.scheduled_tasks (
  id            uuid primary key default gen_random_uuid(),
  code          text not null unique check (code ~ '^[a-z][a-z0-9-]*$'),
  name          text not null check (length(btrim(name)) between 3 and 120),
  cron_jobname  text unique,
  every_seconds integer not null check (every_seconds > 0),
  grace_seconds integer not null check (grace_seconds >= 0),
  source        ops.task_source not null default 'cron',
  sort_order    integer not null default 100,
  created_at    timestamptz not null default now(),
  constraint scheduled_tasks_job_check check (source = 'sales_sync' or cron_jobname is not null)
);
comment on table ops.scheduled_tasks is
  'Las tareas automáticas del sistema, con cada cuánto tienen que correr. Se cargan con las migraciones: una tarea nueva de pg_cron se anota acá (una prueba de la base falla si falta).';
comment on column ops.scheduled_tasks.id is 'Identificador de la tarea.';
comment on column ops.scheduled_tasks.code is 'Código corto y fijo de la tarea.';
comment on column ops.scheduled_tasks.name is 'Nombre en español, como se ve en la pantalla.';
comment on column ops.scheduled_tasks.cron_jobname is 'Nombre del trabajo en pg_cron (cron.job.jobname). Vacío en la tarea que se mide solo por sus consultas.';
comment on column ops.scheduled_tasks.every_seconds is 'Cada cuántos segundos tiene que correr (el ciclo). Un día es 86400.';
comment on column ops.scheduled_tasks.grace_seconds is 'Tolerancia sobre el ciclo, en segundos. La pantalla se actualiza cada 5 minutos, así que las tareas de cada minuto llevan 10 minutos.';
comment on column ops.scheduled_tasks.source is 'De dónde sale cómo viene la tarea: cron, sales_sync o messages.';
comment on column ops.scheduled_tasks.sort_order is 'Orden en la pantalla.';
comment on column ops.scheduled_tasks.created_at is 'Cuándo se anotó.';

create table ops.task_health (
  task_id              uuid primary key references ops.scheduled_tasks (id) on delete restrict,
  last_ok_at           timestamptz,
  last_failed_at       timestamptz,
  last_message         text check (last_message is null or length(last_message) <= 300),
  backlog_count        integer not null default 0 check (backlog_count >= 0),
  backlog_since        timestamptz,
  critical_notified_at timestamptz,
  refreshed_at         timestamptz not null default now()
);
comment on table ops.task_health is
  'Cómo viene cada tarea: la última vez que anduvo bien, la última vez que falló y lo que quedó sin hacer. Lo actualiza ops.refresh_task_health() cada 5 minutos y no se pierde cuando el cron borra sus corridas viejas.';
comment on column ops.task_health.task_id is 'La tarea.';
comment on column ops.task_health.last_ok_at is 'Última vez que anduvo bien. Vacío: nunca anduvo.';
comment on column ops.task_health.last_failed_at is 'Última vez que falló.';
comment on column ops.task_health.last_message is 'Qué dijo la última falla (corto, sin claves).';
comment on column ops.task_health.backlog_count is 'Cuántos mails listos para salir están esperando (solo para el envío de mails).';
comment on column ops.task_health.backlog_since is 'Desde cuándo espera el más viejo de esos mails.';
comment on column ops.task_health.critical_notified_at is 'Cuándo se avisó que quedó crítica. Mientras siga crítica no se avisa de nuevo; al recuperarse se vacía.';
comment on column ops.task_health.refreshed_at is 'Última vez que se revisó.';

alter table ops.scheduled_tasks enable row level security;
alter table ops.task_health enable row level security;
-- Sin políticas ni permisos: la app no las lee ni las escribe. Las lee core.system_health() y las escribe el cron.
revoke all on ops.scheduled_tasks, ops.task_health from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 3. La regla del estado (una sola)
-- ---------------------------------------------------------------------------
-- none = sin datos (nunca anduvo bien ni falló: jamás «al día»). bad = falló la última, o pasaron más de dos ciclos más la
-- tolerancia. warn = pasó un ciclo más la tolerancia. ok = dentro de su plazo. Un mail listo que espera cuenta igual.
create function ops.task_state(p_last_ok timestamptz, p_last_failed timestamptz, p_every_seconds integer,
                               p_grace_seconds integer, p_backlog_since timestamptz, p_now timestamptz)
returns text
language sql
immutable
set search_path = ''
as $$
  select case
    when p_last_ok is null and p_last_failed is null then 'none'
    when p_last_failed is not null and (p_last_ok is null or p_last_failed > p_last_ok) then 'bad'
    when p_last_ok is not null
         and p_now - p_last_ok > make_interval(secs => 2 * p_every_seconds + p_grace_seconds) then 'bad'
    when p_backlog_since is not null
         and p_now - p_backlog_since > make_interval(secs => 2 * p_every_seconds + p_grace_seconds) then 'bad'
    when p_last_ok is not null
         and p_now - p_last_ok > make_interval(secs => p_every_seconds + p_grace_seconds) then 'warn'
    when p_backlog_since is not null
         and p_now - p_backlog_since > make_interval(secs => p_every_seconds + p_grace_seconds) then 'warn'
    else 'ok'
  end
$$;
comment on function ops.task_state(timestamptz, timestamptz, integer, integer, timestamptz, timestamptz) is
  'La regla del estado de una tarea: none (sin datos, nunca al día), ok (en su plazo), warn (se atrasó un ciclo) o bad (falló la última vez o se atrasaron dos ciclos). Es la única que decide el color.';

-- ---------------------------------------------------------------------------
-- 4. El mail de las notificaciones de salud
-- ---------------------------------------------------------------------------
alter table purchasing.outbound_messages drop constraint outbound_messages_source_table_check;
alter table purchasing.outbound_messages add constraint outbound_messages_source_table_check check (
  source_table in ('purchase_orders', 'payments', 'payment_orders', 'price_lists', 'menu_alert_digests',
                   'menu_weekly_reports', 'menu_invoice_drift_notices', 'sales_notices', 'menu_monthly_reports',
                   'menu_cover_notices', 'system_health_notices'));
comment on column purchasing.outbound_messages.source_table is
  'Tabla del registro que lo originó: purchase_orders, payments, payment_orders, price_lists (el pedido de la lista nueva), menu_alert_digests (el mail de alarmas de la carta), menu_weekly_reports (el informe semanal), menu_invoice_drift_notices (el aviso de la factura), sales_notices (los avisos de ventas, ADR-0077 y ADR-0079), menu_monthly_reports (el informe mensual de la matriz), menu_cover_notices (el aviso de la contribución por cubierto, ADR-0080) o system_health_notices (el aviso de una tarea crítica, ADR-0093).';

create or replace function purchasing.dispatchable(p_source_table text, p_channel purchasing.channel)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p_channel = 'email'
         and p_source_table in ('price_lists', 'menu_alert_digests', 'menu_weekly_reports', 'menu_invoice_drift_notices',
                                'sales_notices', 'menu_monthly_reports', 'menu_cover_notices', 'system_health_notices')
$$;
comment on function purchasing.dispatchable(text, purchasing.channel) is
  'Interna: si el despacho manda ese tipo de mensaje (los pedidos de lista, los mails de la carta, los avisos de ventas y los de salud del sistema, por correo).';

drop index purchasing.outbound_messages_ready_idx;
create index outbound_messages_ready_idx on purchasing.outbound_messages (next_attempt_at)
  where status = 'queued' and deleted_at is null and channel = 'email'
    and source_table in ('price_lists', 'menu_alert_digests', 'menu_weekly_reports', 'menu_invoice_drift_notices',
                         'sales_notices', 'menu_monthly_reports', 'menu_cover_notices', 'system_health_notices');

create or replace function purchasing.trigger_dispatch()
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_url    text;
  v_secret text;
begin
  if not exists (select 1 from purchasing.outbound_messages m
                  where m.status = 'queued' and m.deleted_at is null and m.next_attempt_at <= now()
                    -- La lista escrita (la misma que purchasing.dispatchable): así usa outbound_messages_ready_idx.
                    and m.channel = 'email'
                    and m.source_table in ('price_lists', 'menu_alert_digests', 'menu_weekly_reports',
                                           'menu_invoice_drift_notices', 'sales_notices', 'menu_monthly_reports',
                                           'menu_cover_notices', 'system_health_notices')) then
    return false;
  end if;
  select decrypted_secret into v_url from vault.decrypted_secrets where name = 'dispatch_url';
  select decrypted_secret into v_secret from vault.decrypted_secrets where name = 'dispatch_secret';
  if v_url is null or v_secret is null then
    return false;
  end if;
  perform net.http_post(url := v_url, body := '{}'::jsonb,
                        headers := jsonb_build_object('content-type', 'application/json',
                                                      'x-dispatch-secret', v_secret),
                        timeout_milliseconds := 30000);
  return true;
end
$$;
comment on function purchasing.trigger_dispatch() is
  'Trabajo cada 10 minutos: si hay mails para mandar (pedidos de lista, mails de la carta, avisos de ventas o de salud del sistema) y el ambiente tiene en Vault dispatch_url y dispatch_secret, llama a la función de envío (dispatch-messages). Si no, no hace nada.';

-- ---------------------------------------------------------------------------
-- 5. El aviso de una tarea crítica (una vez)
-- ---------------------------------------------------------------------------
-- Campana y mail a quienes ven la salud del sistema: personas activas con ops.view_health para todo su grupo.
create function ops.notify_critical(p_task_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_task  ops.scheduled_tasks;
  v_h     ops.task_health;
  v_title text;
  v_body  text;
  v_n     integer := 0;
  u       record;
begin
  select * into v_task from ops.scheduled_tasks where id = p_task_id;
  select * into v_h from ops.task_health where task_id = p_task_id;
  if v_task.id is null then
    return 0;
  end if;
  v_title := left(format('Salud del sistema: «%s» está crítica', v_task.name), 200);
  v_body := left(case
    when v_h.last_failed_at is not null and (v_h.last_ok_at is null or v_h.last_failed_at > v_h.last_ok_at)
      then 'Falló la última corrida. El motivo está en la pantalla.'
    when v_h.backlog_since is not null and v_h.backlog_count > 0
         and (v_h.last_ok_at is null or now() - v_h.last_ok_at <= make_interval(secs => 2 * v_task.every_seconds + v_task.grace_seconds))
      then format('Hay %s sin salir desde el %s.',
                  case v_h.backlog_count when 1 then '1 mail' else v_h.backlog_count || ' mails' end,
                  to_char(v_h.backlog_since at time zone 'America/Argentina/Buenos_Aires', 'DD/MM/YYYY "a las" HH24:MI'))
    else format('No corre como corresponde. Anduvo bien por última vez %s.',
                case when v_h.last_ok_at is null then 'nunca'
                     else 'el ' || to_char(v_h.last_ok_at at time zone 'America/Argentina/Buenos_Aires',
                                           'DD/MM/YYYY "a las" HH24:MI') end)
  end, 500);
  for u in
    select distinct on (a.user_id) a.user_id, a.group_id, p.email
      from core.user_role_assignments a
      join core.user_profiles p on p.id = a.user_id and p.status = 'active' and p.deleted_at is null
     where a.deleted_at is null and a.scope_type = 'group'
       and a.valid_from <= now() and (a.valid_until is null or a.valid_until > now())
       and core.user_has_permission_for_scope(a.user_id, 'ops.view_health', 'group', a.group_id)
     order by a.user_id, a.group_id
  loop
    insert into core.notifications (recipient_user_id, group_id, kind, title, body, link)
    values (u.user_id, u.group_id, 'system_task_critical', v_title, v_body, '/configuracion/salud');
    insert into purchasing.outbound_messages (group_id, channel, target, subject, body, source_table, source_id)
    values (u.group_id, 'email', u.email, v_title,
            v_title || E'.\n\n' || v_body || E'\n\nEl detalle está en el Panel de control → Salud del sistema.',
            'system_health_notices', p_task_id);
    v_n := v_n + 1;
  end loop;
  return v_n;
end
$$;
comment on function ops.notify_critical(uuid) is
  'Interna: avisa (campana y mail) a quienes ven la salud del sistema que una tarea quedó crítica. Devuelve a cuántas personas.';
revoke execute on function ops.notify_critical(uuid) from public;

-- ---------------------------------------------------------------------------
-- 6. La revisión de cada 5 minutos
-- ---------------------------------------------------------------------------
create function ops.refresh_task_health()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  t          record;
  h          ops.task_health;
  v_ok       timestamptz;
  v_fail     timestamptz;
  v_msg      text;
  v_bcount   integer;
  v_bsince   timestamptz;
  v_new_ok   timestamptz;
  v_new_fail timestamptz;
  v_new_msg  text;
  v_state    text;
  v_notify   boolean;
  v_n        integer := 0;
begin
  perform core.set_change_context('Revisión de la salud del sistema', 'maintenance');
  for t in select s.* from ops.scheduled_tasks s order by s.sort_order loop
    h := null;
    select * into h from ops.task_health x where x.task_id = t.id;
    v_ok := null; v_fail := null; v_msg := null; v_bcount := 0; v_bsince := null;

    if t.source in ('cron', 'messages') then
      -- Una tarea cuyo trabajo ya no existe en el cron (o que es de prueba) no se toca.
      continue when not exists (select 1 from cron.job j where j.jobname = t.cron_jobname);
      select max(d.end_time) filter (where d.status = 'succeeded'),
             max(d.end_time) filter (where d.status = 'failed')
        into v_ok, v_fail
        from cron.job_run_details d
        join cron.job j on j.jobid = d.jobid
       where j.jobname = t.cron_jobname and d.end_time is not null;
      if v_fail is not null then
        select left(d.return_message, 300) into v_msg
          from cron.job_run_details d
          join cron.job j on j.jobid = d.jobid
         where j.jobname = t.cron_jobname and d.status = 'failed' and d.end_time = v_fail
         limit 1;
      end if;
    end if;

    if t.source = 'messages' then
      -- El cron del despacho solo dispara la función: si los mails listos no salen, la función no anda.
      select count(*), min(m.next_attempt_at) into v_bcount, v_bsince
        from purchasing.outbound_messages m
       where m.status = 'queued' and m.deleted_at is null and m.next_attempt_at <= now()
         and purchasing.dispatchable(m.source_table, m.channel);
    elsif t.source = 'sales_sync' then
      -- El cron solo encola y dispara: lo que cuenta es si las consultas al POS terminaron bien o mal.
      select max(q.finished_at) filter (where q.status = 'done'),
             max(q.finished_at) filter (where q.status = 'failed')
        into v_ok, v_fail
        from sales.pos_sync_requests q
       where q.finished_at > now() - interval '30 days';
      if v_fail is not null then
        select left(q.error_message, 300) into v_msg
          from sales.pos_sync_requests q
         where q.status = 'failed' and q.finished_at = v_fail
         limit 1;
      end if;
    end if;

    -- Lo ya guardado no se pierde cuando el cron borra sus corridas viejas.
    v_new_ok := greatest(h.last_ok_at, v_ok);
    v_new_fail := greatest(h.last_failed_at, v_fail);
    v_new_msg := case when v_fail is not null and (h.last_failed_at is null or v_fail >= h.last_failed_at)
                      then v_msg else h.last_message end;
    v_state := ops.task_state(v_new_ok, v_new_fail, t.every_seconds, t.grace_seconds, v_bsince, now());
    v_notify := v_state = 'bad' and h.critical_notified_at is null;

    insert into ops.task_health as x (task_id, last_ok_at, last_failed_at, last_message, backlog_count, backlog_since,
                                      critical_notified_at, refreshed_at)
    values (t.id, v_new_ok, v_new_fail, v_new_msg, v_bcount, v_bsince,
            case when v_state <> 'bad' then null when v_notify then now() else h.critical_notified_at end, now())
    on conflict (task_id) do update
       set last_ok_at = excluded.last_ok_at, last_failed_at = excluded.last_failed_at,
           last_message = excluded.last_message, backlog_count = excluded.backlog_count,
           backlog_since = excluded.backlog_since, critical_notified_at = excluded.critical_notified_at,
           refreshed_at = excluded.refreshed_at;

    if v_notify then
      perform ops.notify_critical(t.id);
      v_n := v_n + 1;
    end if;
  end loop;
  return v_n;
end
$$;
comment on function ops.refresh_task_health() is
  'Interna (cada 5 minutos): pone al día cómo viene cada tarea (cron.job_run_details, las consultas de ventas y los mails que esperan) sin perder lo ya guardado, y avisa una sola vez cuando una pasa a crítica. Devuelve cuántas avisó.';
revoke execute on function ops.refresh_task_health() from public;

-- ---------------------------------------------------------------------------
-- 7. Lo que lee la pantalla
-- ---------------------------------------------------------------------------
create function core.system_health()
returns table (
  code          text,
  name          text,
  source        text,
  every_seconds integer,
  grace_seconds integer,
  last_ok_at    timestamptz,
  last_failed_at timestamptz,
  last_message  text,
  backlog_count integer,
  backlog_since timestamptz,
  state         text,
  registered    boolean,
  refreshed_at  timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not exists (select 1 from core.permitted_group_ids('ops.view_health')) then
    raise exception 'No tenés permiso para ver la salud del sistema.' using errcode = '42501';
  end if;
  return query
  select s.code, s.name, s.source::text, s.every_seconds, s.grace_seconds, h.last_ok_at, h.last_failed_at,
         h.last_message, coalesce(h.backlog_count, 0), h.backlog_since,
         ops.task_state(h.last_ok_at, h.last_failed_at, s.every_seconds, s.grace_seconds, h.backlog_since, now()),
         true, h.refreshed_at
    from ops.scheduled_tasks s
    left join ops.task_health h on h.task_id = s.id
  union all
  -- Un trabajo de pg_cron que nadie anotó: se ve, en gris, sin plazo.
  select j.jobname::text, j.jobname::text, 'cron', 0, 0, null::timestamptz, null::timestamptz, null::text, 0,
         null::timestamptz, 'none', false, null::timestamptz
    from cron.job j
   where not exists (select 1 from ops.scheduled_tasks s where s.cron_jobname = j.jobname);
end
$$;
comment on function core.system_health() is
  'Cómo viene cada tarea automática, con su estado (none, ok, warn o bad) según ops.task_state, más los trabajos de pg_cron que nadie anotó (registered = false, sin plazo). Pide el permiso ops.view_health en algún grupo entero; si no, error 42501.';
revoke all on function core.system_health() from public, anon;
grant execute on function core.system_health() to authenticated;

-- ---------------------------------------------------------------------------
-- 8. Las tareas de hoy
-- ---------------------------------------------------------------------------
-- Ciclo y tolerancia por tarea (segundos). Las de cada minuto llevan 10 minutos de tolerancia porque la pantalla se
-- actualiza cada 5. Las mensuales, 31 días. Las ventas se miden por sus consultas: la corrida de la noche es diaria.
insert into ops.scheduled_tasks (code, name, cron_jobname, every_seconds, grace_seconds, source, sort_order) values
  ('ventas-sync',            'Ventas de TapTapChef (sync-sales)',        null,                            86400, 10800, 'sales_sync', 10),
  ('ventas-dia',             'Ventas: pedido del día',                   'grupo-lf-ventas-dia',            3600,  1800, 'cron',       20),
  ('ventas-noche',           'Ventas: corrida de la noche',              'grupo-lf-ventas-noche',         86400, 10800, 'cron',       30),
  ('ventas-disparar',        'Ventas: disparador de consultas',          'grupo-lf-ventas-disparar',         60,   600, 'cron',       40),
  ('ventas-mapeo',           'Ventas: platos sin mapear',                'grupo-lf-ventas-mapeo',         86400, 10800, 'cron',       50),
  ('carta-matriz',           'Matriz de ingeniería de menú',             'grupo-lf-carta-matriz',         86400, 10800, 'cron',       60),
  ('carta-informe-semanal',  'Informe semanal de la carta',              'grupo-lf-carta-informe-semanal', 604800, 86400, 'cron',      70),
  ('carta-informe-mensual',  'Informe mensual de la matriz',             'grupo-lf-carta-informe-mensual', 2678400, 86400, 'cron',     80),
  ('carta-cubierto',         'Aviso de la contribución por cubierto',    'grupo-lf-carta-cubierto',       604800, 86400, 'cron',      90),
  ('carta-alarmas',          'Alarmas de la carta',                      'grupo-lf-carta-alarmas',         86400, 10800, 'cron',      100),
  ('carta-cola-alarmas',     'Cola de alarmas de la carta',              'grupo-lf-carta-cola-alarmas',      60,   600, 'cron',      110),
  ('carta-mail-alarmas',     'Mail de alarmas de la carta',              'grupo-lf-carta-mail-alarmas',   86400, 10800, 'cron',      120),
  ('recalcular-costos',      'Cola de recálculo de costos',              'grupo-lf-recalcular-costos',       60,   600, 'cron',      130),
  ('costos-diario',          'Costos al día',                            'grupo-lf-costos-diario',        86400, 10800, 'cron',      140),
  ('costos-fin-de-mes',      'Fotos de costos de fin de mes',            'grupo-lf-costos-fin-de-mes',   2678400, 86400, 'cron',     150),
  ('compras-diario',         'Avisos de compras (listas y pagos)',       'grupo-lf-compras-diario',       86400, 10800, 'cron',      160),
  ('despachar-mensajes',     'Envío de mails (dispatch-messages)',       'grupo-lf-despachar-mensajes',     600,   600, 'messages',  170),
  ('calidad-parecidos',      'Control de materias primas parecidas',     'grupo-lf-calidad-parecidos',    86400, 10800, 'cron',      180),
  ('sellar-auditoria',       'Sellado de la auditoría',                  'grupo-lf-sellar-auditoria',      3600,  1800, 'cron',      190),
  ('limpiar-corridas',       'Limpieza de corridas viejas',              'grupo-lf-limpiar-corridas',     86400, 10800, 'cron',      200),
  ('salud-del-sistema',      'Revisión de esta pantalla',                'grupo-lf-salud-del-sistema',      300,   600, 'cron',      210);

select cron.schedule('grupo-lf-salud-del-sistema', '*/5 * * * *', 'select ops.refresh_task_health()');
