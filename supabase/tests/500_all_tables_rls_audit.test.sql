-- Prompt 6 de las mejoras del sistema: ninguna tabla nueva queda sin RLS ni sin auditoría por olvido.
-- La A9 de la 060 mira una lista fija de esquemas. Esta recorre TODOS los esquemas del proyecto (todo lo que no es
-- de Postgres ni de Supabase), así un esquema nuevo queda cubierto sin tocar nada.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(4);

-- Esquemas que no son nuestros: los crean Postgres, Supabase o sus extensiones.
create function pg_temp.project_tables() returns table (full_name text, oid oid, has_rls boolean, has_audit boolean)
language sql as $$
  select n.nspname || '.' || c.relname, c.oid, c.relrowsecurity,
         exists (select 1 from pg_trigger t
                  where t.tgrelid = c.oid and not t.tgisinternal and t.tgfoid = 'audit.log_change'::regproc)
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
   where c.relkind in ('r', 'p') and not c.relispartition
     and n.nspname not in ('pg_catalog', 'information_schema', 'pg_toast', 'auth', 'storage', 'realtime', '_realtime',
                           'cron', 'net', 'vault', 'supabase_functions', 'supabase_migrations', 'extensions',
                           'graphql', 'graphql_public', 'pgbouncer', '_analytics', '_supavisor', 'pgsodium',
                           'pgsodium_masks')
     and n.nspname not like 'pg_temp%' and n.nspname not like 'pg_toast_temp%'
$$;

select ok((select count(*) from pg_temp.project_tables()) > 100,
  'el recorrido ve las tablas del proyecto (si da poco, la lista de esquemas excluidos está mal)');

select is(
  (select array_agg(full_name order by full_name) from pg_temp.project_tables() where not has_rls),
  null, 'toda tabla de todo esquema del proyecto tiene RLS activo');

-- Las que NO llevan el trigger de auditoría fila por fila, cada una con su motivo. Una tabla nueva que no audite
-- tiene que sumarse acá, explicando por qué (el motivo se revisa en el PR). Las que ya no existan no molestan.
create function pg_temp.audit_exempt() returns text[] language sql as $$
  select array[
    -- La auditoría misma y sus sellos: no se audita lo que ya es el registro.
    'audit.audit_events', 'audit.audit_seals', 'audit.authentication_security_event_seals',
    'audit.authentication_security_events',
    -- Contadores técnicos del inicio de sesión.
    'core.actors', 'core.login_throttles',
    -- Costos: resultados calculados y su cola (se recalculan desde recetas y precios, que sí se auditan).
    'costing.cost_recalc_queue', 'costing.recipe_cost_current', 'costing.recipe_cost_snapshot_lines',
    'costing.recipe_cost_snapshots',
    -- Colas y resultados derivados.
    'integration.integration_outbox', 'menu.alert_queue', 'menu.menu_engineering_results', 'menu.menu_engineering_runs',
    -- Salud del sistema: las escribe el motor cada 5 minutos (ADR-0093).
    'ops.scheduled_tasks', 'ops.task_health',
    -- Listas fijas del país.
    'org.provinces', 'org.time_zones',
    -- Ventas del POS: copia de lo que dice el POS, con su propia traza de pedidos (ADR de ventas).
    'sales.pos_fiscal_docs', 'sales.pos_products', 'sales.pos_raw_payloads', 'sales.pos_request_log',
    'sales.pos_shifts', 'sales.pos_sync_requests', 'sales.pos_ticket_lines', 'sales.pos_tickets', 'sales.sync_clocks',
    -- Contador técnico del tope diario de lecturas de la IA (ADR-0087): sin acceso desde la app; cada lectura queda en
    -- ai.agent_runs, que sí se audita.
    'ai.daily_usage',
    -- Cocina: la sesión de la tablet es un dato técnico (la apertura queda en el registro de seguridad, ADR-0101) y los
    -- valores de referencia de temperaturas solo cambian por migración (ADR-0100).
    'production.device_sessions', 'production.safety_defaults'
  ]
$$;

select is(
  (select array_agg(full_name order by full_name) from pg_temp.project_tables()
    where not has_audit and not (full_name = any (pg_temp.audit_exempt()))),
  null, 'toda tabla de negocio nueva audita sus cambios (o está en la lista de excepciones con su motivo)');

-- Y la lista de excepciones no se llena de tablas que ya auditan.
select is(
  (select array_agg(full_name order by full_name) from pg_temp.project_tables()
    where has_audit and full_name = any (pg_temp.audit_exempt())),
  null, 'ninguna tabla de la lista de excepciones audita (si audita, sacarla de la lista)');

select * from finish();
rollback;
