-- Fase 4, Prompt 5A (ADR-0077): ventas de TapTapChef, sin la estructura de todas las tablas.
--   Las tiendas (el ID de tienda de cada local), la cola única del grupo que respeta el límite de consultas de la
--   credencial, lo crudo tal cual llega (de todas las tablas), los tickets normalizados, las equivalencias de canal y
--   el aviso de «dato vencido». La Edge Function sync-sales hace las consultas; esta base decide qué y cuándo.
--   5B normaliza turnos, ventas, fiscales y productosweb desde lo crudo guardado, sin volver a pedir.
--
-- Decisiones de Joaco (2026-12-03):
--   - Lo importado (lo crudo y los tickets) no lleva el trigger de auditoría fila por fila: serían miles de filas por
--     noche. La traza es lo crudo inalterable y la consulta que lo trajo; cada ticket apunta a su crudo. La
--     configuración (tiendas, equivalencias, ajustes) sí se audita.
--   - Se piden todas las tablas desde ahora y se guardan crudas: 5B tiene historia para reprocesar.
--   - «Dato vencido» es un aviso (campana y mail) y un estado en la pestaña Ventas; las alarmas sin plato llegan en 5B.

-- ---------------------------------------------------------------------------
-- 1. Esquema y permiso
-- ---------------------------------------------------------------------------
create schema if not exists sales;
comment on schema sales is
  'Ventas (Fase 4, ADR-0077): lo que llega del POS (TapTapChef). Lo crudo no se lee desde la app; los tickets y la configuración se leen con RLS.';
grant usage on schema sales to authenticated, service_role;

do $$
begin
  perform core.set_change_context('Permisos de Ventas (Fase 4, ADR-0077)', 'maintenance');
  insert into core.permission_modules (code, name, sort_order) values ('sales', 'Ventas', 190);
  insert into core.permissions (code, module, action, name, sort_order, description, is_sensitive) values
    ('sales.view', 'sales', 'view', 'Ver las ventas', 10,
     'Ver las ventas que llegan del POS (tickets, canales, comensales) y cómo va la sincronización de cada local.', false),
    -- Decisión de Joaco (2026-12-03): la credencial del POS es una para todo el grupo, así que el ID de otro local trae
    -- sus ventas. Lo carga solo Dirección, para todo el grupo.
    ('sales.manage_stores', 'sales', 'manage_stores', 'Cargar el ID de tienda', 20,
     'Cargar, cambiar o sacar el ID de tienda del POS de cada local. Con el ID de un local se traen sus ventas: solo Dirección, para todo el grupo.', true);
  insert into core.role_permissions (role_id, permission_id)
  select r.id, p.id
    from (values ('general_management', 'sales.view'), ('brand_director', 'sales.view'),
                 ('restaurant_manager', 'sales.view'), ('executive_chef', 'sales.view'),
                 ('controller', 'sales.view'), ('auditor', 'sales.view'),
                 -- Regla G2: el superadmin administra al Gerente y al Auditor, que tienen sales.view.
                 ('superadmin', 'sales.view'),
                 ('general_management', 'sales.manage_stores'), ('superadmin', 'sales.manage_stores'))
         as v (role_code, permission_code)
    join core.roles r on r.code = v.role_code and r.deleted_at is null
    join core.permissions p on p.code = v.permission_code and p.deleted_at is null;
end
$$;

-- ---------------------------------------------------------------------------
-- 2. Tipos
-- ---------------------------------------------------------------------------
create type sales.pos_source as enum ('taptapchef', 'file');
comment on type sales.pos_source is
  'De dónde salen las ventas de una tienda: taptapchef (la API, solo en producción, con la clave en los secretos de la función) o file (archivos JSON inventados, para las pruebas y staging).';
create type sales.pos_table as enum ('turnos', 'tickets', 'ventas', 'fiscales', 'cobros', 'productosweb');
comment on type sales.pos_table is
  'Las tablas de TapTapChef que se piden (con su nombre en la API): turnos, tickets, ventas, fiscales y cobros son historiales (por fecha de llegada o por turno); productosweb es el maestro de la carta digital.';
create type sales.sync_status as enum ('queued', 'running', 'done', 'failed');
comment on type sales.sync_status is
  'Estado de una consulta de la cola: queued (en cola), running (pedida, esperando el resultado), done (llegó y se guardó) y failed (no se pudo: queda con el error).';

-- ---------------------------------------------------------------------------
-- 3. Tablas
-- ---------------------------------------------------------------------------
-- La configuración de la sincronización, una por grupo (la credencial es una por integrador).
create table sales.sync_settings (
  id                 uuid primary key default gen_random_uuid(),
  group_id           uuid not null references org.groups (id) on delete restrict,
  interval_seconds   integer not null default 60 check (interval_seconds in (10, 60)),
  day_every_hours    integer not null default 4 check (day_every_hours in (0, 2, 4, 6)),
  stale_after_hours  integer not null default 24 check (stale_after_hours between 6 and 168),
  created_at         timestamptz not null default now(),
  created_by         uuid references core.actors (id) on delete restrict,
  updated_at         timestamptz not null default now(),
  updated_by         uuid references core.actors (id) on delete restrict,
  deleted_at         timestamptz,
  deleted_by         uuid references core.actors (id) on delete restrict
);
create unique index sync_settings_group_key on sales.sync_settings (group_id) where deleted_at is null;
comment on table sales.sync_settings is
  'Cómo se sincronizan las ventas del grupo: el intervalo mínimo entre consultas de la credencial (lo informa TapTapChef: 10 o 60 s), cada cuántas horas se piden las ventas del día (0 = solo de noche) y desde cuántas horas sin ventas un local se da por vencido.';
comment on column sales.sync_settings.group_id is 'Grupo.';
comment on column sales.sync_settings.interval_seconds is 'Segundos mínimos entre dos consultas de la credencial (10 o 60). Un rechazo por límite reinicia la espera.';
comment on column sales.sync_settings.day_every_hours is 'Cada cuántas horas se piden durante el día los tickets y las ventas de hoy (2, 4 o 6); 0 = solo la corrida de la noche.';
comment on column sales.sync_settings.stale_after_hours is 'Horas sin tickets sincronizados desde las que un local se da por vencido y se avisa.';

-- El reloj del límite de consultas, uno por credencial: el límite es de la credencial del integrador, no del grupo ni
-- del local (punto 3 de la API), y hay una sola por POS. Las tiendas «archivo» llevan su propio reloj, así no gastan el
-- turno de la credencial real. Aparte de la configuración: cambia en cada consulta y no se audita.
create table sales.sync_clocks (
  source           sales.pos_source primary key,
  last_request_at  timestamptz
);
comment on table sales.sync_clocks is
  'Técnica: cuándo salió la última consulta de cada credencial (una por POS). La siguiente espera el intervalo desde acá, haya sido aceptada o rechazada (punto 3 de la API). No se lee desde la app ni se audita.';
comment on column sales.sync_clocks.source is 'POS de la credencial.';
comment on column sales.sync_clocks.last_request_at is 'Cuándo salió la última consulta.';
insert into sales.sync_clocks (source) values ('taptapchef'), ('file');

-- La tienda de cada local en el POS.
create table sales.pos_stores (
  id                 uuid primary key default gen_random_uuid(),
  group_id           uuid not null references org.groups (id) on delete restrict,
  restaurant_id      uuid not null,
  source             sales.pos_source not null default 'taptapchef',
  store_code         text not null check (store_code ~ '^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$'),
  is_active          boolean not null default true,
  stale_notified_at  timestamptz,
  created_at         timestamptz not null default now(),
  created_by         uuid references core.actors (id) on delete restrict,
  updated_at         timestamptz not null default now(),
  updated_by         uuid references core.actors (id) on delete restrict,
  deleted_at         timestamptz,
  deleted_by         uuid references core.actors (id) on delete restrict,
  constraint pos_stores_id_group_key unique (id, group_id),
  constraint pos_stores_restaurant_fkey foreign key (restaurant_id, group_id)
    references org.restaurants (id, group_id) on delete restrict
);
create unique index pos_stores_restaurant_key on sales.pos_stores (restaurant_id) where deleted_at is null;
create unique index pos_stores_code_key on sales.pos_stores (source, store_code) where deleted_at is null;
create index pos_stores_group_idx on sales.pos_stores (group_id);
comment on table sales.pos_stores is
  'El ID de tienda de cada local en el POS (lo da TapTapChef). Sin tienda, el local no sincroniza y la pestaña Ventas lo dice. Lo carga quien administra el local (org.manage).';
comment on column sales.pos_stores.group_id is 'Grupo.';
comment on column sales.pos_stores.restaurant_id is 'Local.';
comment on column sales.pos_stores.source is 'De dónde salen sus ventas: taptapchef o file (archivos inventados, pruebas y staging).';
comment on column sales.pos_stores.store_code is 'ID de tienda en el POS (parámetro «tienda» de la API). No es secreto.';
comment on column sales.pos_stores.is_active is 'Si se sincroniza.';
comment on column sales.pos_stores.stale_notified_at is 'Cuándo se avisó que el local quedó sin ventas sincronizadas. Se borra cuando vuelven, para avisar de nuevo si se vence otra vez.';

-- La cola única del grupo.
create table sales.pos_sync_requests (
  id               uuid primary key default gen_random_uuid(),
  group_id         uuid not null references org.groups (id) on delete restrict,
  restaurant_id    uuid not null,
  store_id         uuid not null,
  table_name       sales.pos_table not null,
  requested_date   date,
  shift_ref        text check (shift_ref is null or shift_ref ~ '^[A-Za-z0-9_-]{1,40}$'),
  status           sales.sync_status not null default 'queued',
  attempts         integer not null default 0 check (attempts between 0 and 10),
  next_attempt_at  timestamptz not null default now(),
  started_at       timestamptz,
  finished_at      timestamptz,
  http_status      integer,
  error_message    text check (error_message is null or length(error_message) <= 300),
  row_count        integer check (row_count >= 0),
  skipped_count    integer check (skipped_count >= 0),
  created_at       timestamptz not null default now(),
  constraint pos_sync_requests_one_filter_check check (
    (table_name = 'productosweb' and requested_date is null and shift_ref is null)
    or (table_name <> 'productosweb' and (requested_date is null) <> (shift_ref is null))),
  constraint pos_sync_requests_store_fkey foreign key (store_id, group_id)
    references sales.pos_stores (id, group_id) on delete restrict,
  constraint pos_sync_requests_restaurant_fkey foreign key (restaurant_id, group_id)
    references org.restaurants (id, group_id) on delete restrict
);
create unique index pos_sync_requests_pending_key on sales.pos_sync_requests (
  store_id, table_name, coalesce(requested_date, '-infinity'::date), coalesce(shift_ref, ''))
  where status in ('queued', 'running');
create index pos_sync_requests_ready_idx on sales.pos_sync_requests (group_id, next_attempt_at, created_at)
  where status = 'queued';
create index pos_sync_requests_store_idx on sales.pos_sync_requests (store_id, table_name, finished_at desc);
create index pos_sync_requests_restaurant_idx on sales.pos_sync_requests (restaurant_id, group_id);
comment on table sales.pos_sync_requests is
  'La cola única del grupo (punto 3 de la API): cada consulta al POS y cómo terminó. Manda de a una y respeta el intervalo de la credencial. Técnica: la llenan los trabajos programados y la función de sincronización, no la gente; no se audita fila por fila (ADR-0077).';
comment on column sales.pos_sync_requests.group_id is 'Grupo.';
comment on column sales.pos_sync_requests.restaurant_id is 'Local de la tienda (para los permisos).';
comment on column sales.pos_sync_requests.store_id is 'Tienda.';
comment on column sales.pos_sync_requests.table_name is 'Tabla del POS.';
comment on column sales.pos_sync_requests.requested_date is 'Fecha de llegada a la nube que se pide (no la de la venta). Vacía si se pide por turno o es el maestro.';
comment on column sales.pos_sync_requests.shift_ref is 'Turno que se pide (turnoid), en lugar de la fecha.';
comment on column sales.pos_sync_requests.status is 'Estado.';
comment on column sales.pos_sync_requests.attempts is 'Intentos fallidos (un rechazo por límite no cuenta).';
comment on column sales.pos_sync_requests.next_attempt_at is 'Desde cuándo se puede pedir.';
comment on column sales.pos_sync_requests.started_at is 'Cuándo salió la última vez.';
comment on column sales.pos_sync_requests.finished_at is 'Cuándo terminó.';
comment on column sales.pos_sync_requests.http_status is 'Respuesta HTTP del POS.';
comment on column sales.pos_sync_requests.error_message is 'El error, corto y sin la clave.';
comment on column sales.pos_sync_requests.row_count is 'Cuántos registros trajo.';
comment on column sales.pos_sync_requests.skipped_count is 'Cuántos registros no se pudieron normalizar (les faltaba el id o la fecha). Quedan en lo crudo.';
comment on column sales.pos_sync_requests.created_at is 'Cuándo se encoló (lo pone la base).';

-- Lo crudo: la respuesta tal cual.
create table sales.pos_raw_payloads (
  id               uuid primary key default gen_random_uuid(),
  group_id         uuid not null references org.groups (id) on delete restrict,
  sync_request_id  uuid not null references sales.pos_sync_requests (id) on delete restrict,
  store_id         uuid not null,
  table_name       sales.pos_table not null,
  requested_date   date,
  shift_ref        text,
  payload          jsonb not null,
  row_count        integer not null check (row_count >= 0),
  received_at      timestamptz not null default now(),
  constraint pos_raw_payloads_store_fkey foreign key (store_id, group_id)
    references sales.pos_stores (id, group_id) on delete restrict
);
create index pos_raw_payloads_request_idx on sales.pos_raw_payloads (sync_request_id);
create index pos_raw_payloads_store_idx on sales.pos_raw_payloads (store_id, table_name, received_at desc);
create index pos_raw_payloads_group_idx on sales.pos_raw_payloads (group_id);
comment on table sales.pos_raw_payloads is
  'Cada respuesta del POS tal cual llegó (punto 6 de la API). Solo de inserción y sin acceso desde la app: se normaliza desde acá y se puede reprocesar sin volver a pedir. Es la traza de todo lo importado (ADR-0077).';
comment on column sales.pos_raw_payloads.group_id is 'Grupo.';
comment on column sales.pos_raw_payloads.sync_request_id is 'La consulta que la trajo.';
comment on column sales.pos_raw_payloads.store_id is 'Tienda.';
comment on column sales.pos_raw_payloads.table_name is 'Tabla del POS.';
comment on column sales.pos_raw_payloads.requested_date is 'Fecha de llegada pedida.';
comment on column sales.pos_raw_payloads.shift_ref is 'Turno pedido.';
comment on column sales.pos_raw_payloads.payload is 'La respuesta completa, sin cambios.';
comment on column sales.pos_raw_payloads.row_count is 'Cuántos registros trae.';
comment on column sales.pos_raw_payloads.received_at is 'Cuándo llegó (lo pone la base).';

-- Las equivalencias tipo de venta del POS → canal.
create table sales.pos_channel_map (
  id             uuid primary key default gen_random_uuid(),
  group_id       uuid not null references org.groups (id) on delete restrict,
  source         sales.pos_source not null,
  type_name       text not null check (length(btrim(type_name)) between 1 and 60),
  channel_id     uuid,
  created_at     timestamptz not null default now(),
  created_by     uuid references core.actors (id) on delete restrict,
  updated_at     timestamptz not null default now(),
  updated_by     uuid references core.actors (id) on delete restrict,
  deleted_at     timestamptz,
  deleted_by     uuid references core.actors (id) on delete restrict,
  constraint pos_channel_map_channel_fkey foreign key (channel_id, group_id)
    references menu.sales_channels (id, group_id) on delete restrict
);
create unique index pos_channel_map_key on sales.pos_channel_map (group_id, source, lower(btrim(type_name)))
  where deleted_at is null;
create index pos_channel_map_channel_idx on sales.pos_channel_map (channel_id, group_id);
comment on table sales.pos_channel_map is
  'A qué canal de la carta corresponde cada tipo de venta del POS («Salon», «Delivery»…). Un tipo nuevo entra sin canal y avisa: nunca crea un canal (punto 7 de la API).';
comment on column sales.pos_channel_map.group_id is 'Grupo.';
comment on column sales.pos_channel_map.source is 'POS.';
comment on column sales.pos_channel_map.type_name is 'Tipo de venta tal como lo manda el POS (campo tiponame de la API).';
comment on column sales.pos_channel_map.channel_id is 'Canal de la carta. Vacío: todavía sin asignar.';

-- Los tickets normalizados.
create table sales.pos_tickets (
  id              uuid primary key default gen_random_uuid(),
  group_id        uuid not null references org.groups (id) on delete restrict,
  restaurant_id   uuid not null,
  store_id        uuid not null,
  external_id     text not null check (length(external_id) between 1 and 64),
  ticket_at       timestamptz not null,
  uploaded_at     timestamptz,
  type_name       text check (type_name is null or length(type_name) <= 60),
  channel_id      uuid,
  table_label     text check (table_label is null or length(table_label) <= 60),
  covers          integer check (covers is null or covers between 0 and 1000),
  total_amount    numeric(14,4),
  currency        text not null default 'ARS' check (currency = 'ARS'),
  invoice_ref     text check (invoice_ref is null or length(invoice_ref) <= 60),
  raw_payload_id  uuid not null references sales.pos_raw_payloads (id) on delete restrict,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  constraint pos_tickets_store_fkey foreign key (store_id, group_id)
    references sales.pos_stores (id, group_id) on delete restrict,
  constraint pos_tickets_restaurant_fkey foreign key (restaurant_id, group_id)
    references org.restaurants (id, group_id) on delete restrict,
  constraint pos_tickets_channel_fkey foreign key (channel_id, group_id)
    references menu.sales_channels (id, group_id) on delete restrict
);
create unique index pos_tickets_external_key on sales.pos_tickets (store_id, external_id);
create index pos_tickets_restaurant_at_idx on sales.pos_tickets (restaurant_id, ticket_at desc);
create index pos_tickets_raw_idx on sales.pos_tickets (raw_payload_id);
create index pos_tickets_channel_idx on sales.pos_tickets (channel_id, group_id);
create index pos_tickets_group_idx on sales.pos_tickets (group_id);
-- Cuándo llegó el último ticket nuevo de cada tienda (dato vencido y la pestaña).
create index pos_tickets_store_arrival_idx on sales.pos_tickets (store_id, created_at desc);
comment on table sales.pos_tickets is
  'Los tickets del POS (tabla tickets), uno por tienda e id externo: pedir dos veces la misma fecha no duplica (caso 16). Los tableros usan ticket_at (la venta); la sincronización, uploaded_at (la llegada). Importados: la traza es su crudo, sin auditoría fila por fila (ADR-0077).';
comment on column sales.pos_tickets.group_id is 'Grupo.';
comment on column sales.pos_tickets.restaurant_id is 'Local.';
comment on column sales.pos_tickets.store_id is 'Tienda.';
comment on column sales.pos_tickets.external_id is 'Id del ticket en el POS (ticketid).';
comment on column sales.pos_tickets.ticket_at is 'Cuándo fue la venta (ticketdate).';
comment on column sales.pos_tickets.uploaded_at is 'Cuándo llegó a la nube del POS (uploaddate).';
comment on column sales.pos_tickets.type_name is 'Tipo de venta tal como lo manda el POS.';
comment on column sales.pos_tickets.channel_id is 'Canal de la carta, por la equivalencia. Vacío si el tipo todavía no tiene canal.';
comment on column sales.pos_tickets.table_label is 'Mesa (mesaname).';
comment on column sales.pos_tickets.covers is 'Comensales.';
comment on column sales.pos_tickets.total_amount is 'Total del ticket, como lo manda el POS.';
comment on column sales.pos_tickets.currency is 'Moneda del total (por ahora, solo pesos).';
comment on column sales.pos_tickets.invoice_ref is 'Factura asociada, si la hay.';
comment on column sales.pos_tickets.raw_payload_id is 'De qué respuesta salió la última versión.';
comment on column sales.pos_tickets.created_at is 'Cuándo llegó por primera vez (lo pone la base). «Dato vencido» se mide con esto: horas sin tickets nuevos.';
comment on column sales.pos_tickets.updated_at is 'Cuándo cambió por última vez (lo pone la base).';

-- ---------------------------------------------------------------------------
-- 4. Control, auditoría y RLS
-- ---------------------------------------------------------------------------
-- La configuración: control, auditoría y lectura.
do $$
declare
  t text;
begin
  foreach t in array array['sync_settings', 'pos_stores', 'pos_channel_map'] loop
    execute format('alter table sales.%I enable row level security', t);
    execute format('revoke all on sales.%I from public, anon, authenticated, service_role', t);
    execute format('grant select on sales.%I to authenticated', t);
    execute format(
      'create trigger set_control_columns before insert or update on sales.%I
         for each row execute function core.set_control_columns()', t);
    execute format(
      'create trigger log_change after insert or update or delete on sales.%I
         for each row execute function audit.log_change()', t);
    execute format(
      'create trigger reject_truncate before truncate on sales.%I
         for each statement execute function core.reject_truncate()', t);
    execute format('comment on column sales.%I.id is %L', t, 'Identificador.');
    execute format('comment on column sales.%I.created_at is %L', t, 'Cuándo se creó (lo pone la base).');
    execute format('comment on column sales.%I.created_by is %L', t, 'Quién lo creó (lo pone la base).');
    execute format('comment on column sales.%I.updated_at is %L', t, 'Cuándo se cambió por última vez (lo pone la base).');
    execute format('comment on column sales.%I.updated_by is %L', t, 'Quién lo cambió por última vez (lo pone la base).');
    execute format('comment on column sales.%I.deleted_at is %L', t, 'Cuándo se borró (borrado lógico). Vacío si está vigente.');
    execute format('comment on column sales.%I.deleted_by is %L', t, 'Quién lo borró (lo pone la base).');
  end loop;
  -- Lo técnico y lo importado: RLS siempre; la cola y los tickets se leen, lo crudo y el reloj no.
  foreach t in array array['sync_clocks', 'pos_sync_requests', 'pos_raw_payloads', 'pos_tickets'] loop
    execute format('alter table sales.%I enable row level security', t);
    execute format('revoke all on sales.%I from public, anon, authenticated, service_role', t);
    execute format(
      'create trigger reject_truncate before truncate on sales.%I
         for each statement execute function core.reject_truncate()', t);
  end loop;
  grant select on sales.pos_sync_requests, sales.pos_tickets to authenticated;
end
$$;
comment on column sales.pos_sync_requests.id is 'Identificador.';
comment on column sales.pos_raw_payloads.id is 'Identificador.';
comment on column sales.pos_tickets.id is 'Identificador.';

-- Lo crudo no se cambia ni se borra: es la traza.
create function sales.reject_change()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  raise exception 'Lo que llegó del POS no se cambia ni se borra: es la traza de lo importado.' using errcode = '42501';
end
$$;
comment on function sales.reject_change() is 'Interna: rechaza cambios y borrados en lo crudo del POS.';
revoke execute on function sales.reject_change() from public;
create trigger reject_change before update or delete on sales.pos_raw_payloads
  for each row execute function sales.reject_change();

-- El updated_at de los tickets (no llevan quién: los escribe la sincronización).
create function sales.touch_ticket()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  new.created_at := old.created_at;
  return new;
end
$$;
comment on function sales.touch_ticket() is 'Interna: al actualizar un ticket, conserva cuándo llegó y marca cuándo cambió.';
revoke execute on function sales.touch_ticket() from public;
create trigger touch_ticket before update on sales.pos_tickets for each row execute function sales.touch_ticket();

create policy sync_settings_select on sales.sync_settings for select to authenticated
  using (deleted_at is null and group_id in (select core.visible_group_ids('sales.view')));
create policy pos_stores_select on sales.pos_stores for select to authenticated
  using (deleted_at is null and restaurant_id in (select core.permitted_restaurant_ids('sales.view')));
create policy pos_channel_map_select on sales.pos_channel_map for select to authenticated
  using (deleted_at is null and group_id in (select core.visible_group_ids('sales.view')));
create policy pos_sync_requests_select on sales.pos_sync_requests for select to authenticated
  using (restaurant_id in (select core.permitted_restaurant_ids('sales.view')));
create policy pos_tickets_select on sales.pos_tickets for select to authenticated
  using (restaurant_id in (select core.permitted_restaurant_ids('sales.view')));
-- sync_clocks y pos_raw_payloads: sin política para authenticated (no se leen desde la app).

-- Cada grupo tiene su configuración desde que existe.
create function sales.create_group_settings()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into sales.sync_settings (group_id) values (new.id);
  return new;
end
$$;
comment on function sales.create_group_settings() is
  'Interna: un grupo nuevo nace con la configuración de ventas por defecto (60 s, cada 4 horas de día, vencido a las 24 horas).';
revoke execute on function sales.create_group_settings() from public;
create trigger create_sales_settings after insert on org.groups
  for each row execute function sales.create_group_settings();

do $$
begin
  perform core.set_change_context('Configuración de ventas por defecto (ADR-0077)', 'maintenance');
  insert into sales.sync_settings (group_id) select g.id from org.groups g where g.deleted_at is null;
end
$$;

-- ---------------------------------------------------------------------------
-- 5. Ayudas internas
-- ---------------------------------------------------------------------------
-- Hoy en la Argentina (la fecha de llegada que se pide es la del POS, en -03:00).
create function sales.today()
returns date
language sql
stable
set search_path = ''
as $$
  select (now() at time zone 'America/Argentina/Buenos_Aires')::date
$$;
comment on function sales.today() is 'Interna: la fecha de hoy en la Argentina (la del POS).';
revoke execute on function sales.today() from public;

-- Quiénes reciben los avisos de ventas de un local: Dirección (Dirección General y el Director de Marca) y el
-- Controller con alcance sobre el local, que además ven ventas ahí.
create function sales.recipients(p_restaurant_id uuid)
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select distinct a.user_id
    from org.restaurants r
    join core.user_role_assignments a on a.group_id = r.group_id and a.deleted_at is null
                                     and a.valid_from <= now() and (a.valid_until is null or a.valid_until > now())
                                     and (a.scope_type = 'group'
                                          or (a.scope_type = 'brand' and a.brand_id = r.brand_id)
                                          or (a.scope_type = 'restaurant' and a.restaurant_id = r.id))
    join core.roles ro on ro.id = a.role_id and ro.deleted_at is null
                      and ro.code in ('general_management', 'brand_director', 'controller')
    join core.user_profiles p on p.id = a.user_id and p.status = 'active' and p.deleted_at is null
   where r.id = p_restaurant_id
     and core.user_has_permission_for_scope(a.user_id, 'sales.view', 'restaurant', r.group_id, r.brand_id, r.id)
$$;
comment on function sales.recipients(uuid) is
  'Interna: quiénes reciben los avisos de ventas de un local (Dirección General, Director de Marca y Controller con alcance sobre él y que ven ventas ahí; cuenta activa).';
revoke execute on function sales.recipients(uuid) from public;

-- Un aviso por persona (campana) y, si p_mail, también por mail (despacho de ADR-0072).
create function sales.notify(p_restaurant_id uuid, p_kind core.notification_kind, p_title text, p_body text,
                             p_mail boolean, p_source_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_group uuid;
  v_n     integer := 0;
  u       record;
begin
  select r.group_id into v_group from org.restaurants r where r.id = p_restaurant_id;
  for u in
    select p.id, p.email from sales.recipients(p_restaurant_id) x(user_id)
      join core.user_profiles p on p.id = x.user_id
  loop
    insert into core.notifications (recipient_user_id, group_id, kind, title, body, link)
    values (u.id, v_group, p_kind, left(p_title, 200), left(p_body, 500),
            format('/precios-y-carta/ventas?local=%s', p_restaurant_id));
    if p_mail then
      insert into purchasing.outbound_messages (group_id, channel, target, subject, body, source_table, source_id)
      values (v_group, 'email', u.email, left(p_title, 200),
              p_title || E'.\n\n' || p_body || E'\n\nEl detalle está en Precios y Carta → Ventas.',
              'sales_notices', p_source_id);
    end if;
    v_n := v_n + 1;
  end loop;
  return v_n;
end
$$;
comment on function sales.notify(uuid, core.notification_kind, text, text, boolean, uuid) is
  'Interna: avisa a quienes reciben los avisos de ventas del local (campana y, si se pide, mail), con el enlace a la pestaña Ventas.';
revoke execute on function sales.notify(uuid, core.notification_kind, text, text, boolean, uuid) from public;
-- Para no repetir el aviso de falla del mismo local en 20 horas.
create index notifications_sales_failed_idx on core.notifications (link, created_at) where kind = 'sales_sync_failed';

-- ---------------------------------------------------------------------------
-- 6. La cola
-- ---------------------------------------------------------------------------
-- Encola lo que toca. De noche, para cada tienda activa: turnos, tickets, ventas y fiscales de hoy y de ayer, y el
-- maestro productosweb (9 por local). De día, cada day_every_hours: tickets y ventas de hoy. No repite lo pendiente.
create function sales.enqueue_sync(p_kind text, p_group_id uuid default null)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_today date := sales.today();
  v_hour  integer := extract(hour from now() at time zone 'America/Argentina/Buenos_Aires')::integer;
  v_n     integer;
begin
  if p_kind not in ('night', 'day') then
    raise exception 'Corrida desconocida: %', p_kind using errcode = '22023';
  end if;
  perform core.set_change_context('Sincronización de ventas', 'maintenance');
  insert into sales.pos_sync_requests (group_id, restaurant_id, store_id, table_name, requested_date)
  select s.group_id, s.restaurant_id, s.id, x.t, x.d
    from sales.pos_stores s
    join org.restaurants r on r.id = s.restaurant_id and r.deleted_at is null and r.status = 'active'
    join sales.sync_settings st on st.group_id = s.group_id and st.deleted_at is null
   cross join lateral (
     select t::sales.pos_table, d
       from unnest(case when p_kind = 'night' then array['turnos', 'tickets', 'ventas', 'fiscales']
                        else array['tickets', 'ventas'] end) t
      cross join unnest(case when p_kind = 'night' then array[v_today, v_today - 1] else array[v_today] end) d
     union all
     select 'productosweb'::sales.pos_table, null::date where p_kind = 'night') x
   where s.deleted_at is null and s.is_active
     and (p_group_id is null or s.group_id = p_group_id)
     -- De día, solo cada day_every_hours (0 = solo de noche) y fuera de la ventana de la noche (2 a 7).
     and (p_kind = 'night'
          or (st.day_every_hours > 0 and v_hour % st.day_every_hours = 0 and v_hour not between 2 and 7))
  on conflict do nothing;
  get diagnostics v_n = row_count;
  return v_n;
end
$$;
comment on function sales.enqueue_sync(text, uuid) is
  'Interna (trabajos programados): encola las consultas que tocan. night: turnos, tickets, ventas y fiscales de hoy y de ayer, y productosweb (9 por local). day: tickets y ventas de hoy, cada day_every_hours horas. No repite lo pendiente.';
revoke execute on function sales.enqueue_sync(text, uuid) from public;

-- Ordena la cola antes de tomar de ella (cada minuto, desde el disparador, y en cada pedido de la función):
--   - lo que quedó «pedido» más de 10 minutos (la función se cortó) vuelve a la cola;
--   - lo pendiente de una tienda dada de baja o pausada, o de un local cerrado, no sale: queda fallado con el motivo
--     (con el ID viejo, TapTapChef podría devolver otro local o rechazarlo y avisar de más).
create function sales.tidy_queue()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_n integer;
  v_m integer;
begin
  perform core.set_change_context('Sincronización de ventas', 'maintenance');
  update sales.pos_sync_requests set status = 'queued', next_attempt_at = now()
   where status = 'running' and started_at < now() - interval '10 minutes';
  get diagnostics v_n = row_count;
  update sales.pos_sync_requests q
     set status = 'failed', finished_at = now(),
         error_message = 'No se pidió: la tienda se dio de baja o se pausó, o el local cerró'
    from sales.pos_stores s
    join org.restaurants r on r.id = s.restaurant_id
   where q.status = 'queued' and s.id = q.store_id
     and (s.deleted_at is not null or not s.is_active or r.deleted_at is not null or r.status <> 'active');
  get diagnostics v_m = row_count;
  return v_n + v_m;
end
$$;
comment on function sales.tidy_queue() is
  'Interna: devuelve a la cola lo que quedó pedido más de 10 minutos sin respuesta y da por fallado lo pendiente de una tienda dada de baja o pausada o de un local cerrado. Devuelve cuántas consultas tocó.';
revoke execute on function sales.tidy_queue() from public;

-- La siguiente consulta, si el reloj de su credencial lo permite. Hay un reloj por POS (una credencial por
-- integrador): se toma con for update, así dos funciones a la vez no mandan dos consultas dentro del intervalo. Marca el
-- reloj ANTES de devolverla (con la hora real, no la del comienzo de la transacción): un rechazo por límite también
-- reinicia la espera (punto 3 de la API). El intervalo es el de la configuración (el mayor, si hubiera varios grupos).
create function sales.next_sync_request()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_source   sales.pos_source;
  v_req      sales.pos_sync_requests;
  v_last     timestamptz;
  v_interval integer;
  v_wait     numeric;
  v_min      numeric;
  v_store    sales.pos_stores;
begin
  perform sales.tidy_queue();
  perform core.set_change_context('Sincronización de ventas', 'edge_function');
  for v_source in
    select distinct s.source from sales.pos_sync_requests q
      join sales.pos_stores s on s.id = q.store_id
     where q.status = 'queued' and q.next_attempt_at <= now()
     order by s.source
  loop
    select c.last_request_at into v_last from sales.sync_clocks c where c.source = v_source for update;
    if not found then
      raise exception 'Falta el reloj de la credencial %.', v_source using errcode = '55000';
    end if;
    select coalesce(max(st.interval_seconds), 60) into v_interval
      from sales.sync_settings st
     where st.deleted_at is null
       and st.group_id in (select q.group_id from sales.pos_sync_requests q
                             join sales.pos_stores s on s.id = q.store_id
                            where q.status = 'queued' and s.source = v_source);
    v_wait := greatest(0, extract(epoch from (v_last + make_interval(secs => v_interval) - clock_timestamp())));
    if v_last is not null and v_wait > 0 then
      v_min := least(coalesce(v_min, v_wait), v_wait);
      continue;
    end if;
    select q.* into v_req from sales.pos_sync_requests q
      join sales.pos_stores s on s.id = q.store_id
     where s.source = v_source and q.status = 'queued' and q.next_attempt_at <= now()
     order by q.next_attempt_at, q.created_at
     limit 1
     for update of q skip locked;
    continue when v_req.id is null;
    update sales.pos_sync_requests set status = 'running', started_at = clock_timestamp() where id = v_req.id;
    update sales.sync_clocks set last_request_at = clock_timestamp() where source = v_source;
    select * into v_store from sales.pos_stores where id = v_req.store_id;
    return jsonb_build_object('id', v_req.id, 'source', v_store.source, 'store', v_store.store_code,
                              'table', v_req.table_name, 'date', v_req.requested_date, 'shift', v_req.shift_ref);
  end loop;
  if v_min is not null then
    return jsonb_build_object('wait_seconds', ceil(v_min));
  end if;
  return jsonb_build_object('empty', true);
end
$$;
comment on function sales.next_sync_request() is
  'Para la función de sincronización (clave de servicio): la próxima consulta lista, si pasó el intervalo de su credencial desde la última; la marca «pedida» y pone el reloj en ahora antes de devolverla. Si hay que esperar, devuelve wait_seconds; si no hay nada, empty. Antes ordena la cola (sales.tidy_queue).';
revoke execute on function sales.next_sync_request() from public, anon, authenticated;
grant execute on function sales.next_sync_request() to service_role;

-- Normaliza un crudo de tickets: uno por tienda e id externo (caso 16), con el canal por la equivalencia. Un tipo de
-- venta nuevo entra sin canal y avisa una vez. Devuelve cuántos no se pudieron leer (sin id o sin fecha). Una fecha
-- sin zona se toma en la hora de la Argentina (la del POS), no en la del servidor.
create function sales.normalize_tickets(p_raw_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
set timezone = 'America/Argentina/Buenos_Aires'
as $$
declare
  v_raw      sales.pos_raw_payloads;
  v_store    sales.pos_stores;
  v_skipped  integer := 0;
  v_new      text;
  t          jsonb;
begin
  select * into v_raw from sales.pos_raw_payloads where id = p_raw_id;
  if v_raw.id is null or v_raw.table_name <> 'tickets' then
    return 0;
  end if;
  select * into v_store from sales.pos_stores where id = v_raw.store_id;
  -- Los tipos de venta nuevos: entran sin canal y avisan una vez a quienes reciben los avisos del local.
  for v_new in
    insert into sales.pos_channel_map (group_id, source, type_name)
    select distinct on (lower(btrim(x ->> 'tiponame'))) v_raw.group_id, v_store.source, left(btrim(x ->> 'tiponame'), 60)
      from jsonb_array_elements(case when jsonb_typeof(v_raw.payload -> 'tickets') = 'array'
                                     then v_raw.payload -> 'tickets' else '[]'::jsonb end) x
     where nullif(btrim(x ->> 'tiponame'), '') is not null
       and not exists (select 1 from sales.pos_channel_map m
                        where m.group_id = v_raw.group_id and m.source = v_store.source and m.deleted_at is null
                          and lower(btrim(m.type_name)) = lower(btrim(x ->> 'tiponame')))
    on conflict do nothing
    returning type_name
  loop
    perform sales.notify(v_store.restaurant_id, 'sales_unknown_channel',
                         format('Llegó un tipo de venta sin canal: «%s»', v_new),
                         'Asignale el canal de la carta en Precios y Carta → Ventas. Mientras tanto, esas ventas quedan sin canal.',
                         false, v_raw.id);
  end loop;

  for t in
    select x from jsonb_array_elements(case when jsonb_typeof(v_raw.payload -> 'tickets') = 'array'
                                            then v_raw.payload -> 'tickets' else '[]'::jsonb end) x
  loop
    begin
      if nullif(btrim(t ->> 'ticketid'), '') is null or nullif(btrim(t ->> 'ticketdate'), '') is null then
        v_skipped := v_skipped + 1;
        continue;
      end if;
      insert into sales.pos_tickets as k (group_id, restaurant_id, store_id, external_id, ticket_at, uploaded_at, type_name,
                                     channel_id, table_label, covers, total_amount, invoice_ref, raw_payload_id)
      values (v_raw.group_id, v_store.restaurant_id, v_store.id, left(btrim(t ->> 'ticketid'), 64),
              (t ->> 'ticketdate')::timestamptz, nullif(t ->> 'uploaddate', '')::timestamptz,
              nullif(left(btrim(t ->> 'tiponame'), 60), ''),
              (select m.channel_id from sales.pos_channel_map m
                where m.group_id = v_raw.group_id and m.source = v_store.source and m.deleted_at is null
                  and lower(btrim(m.type_name)) = lower(btrim(t ->> 'tiponame'))),
              nullif(left(btrim(t ->> 'mesaname'), 60), ''), nullif(t ->> 'comensales', '')::integer,
              nullif(t ->> 'total', '')::numeric, nullif(left(btrim(t ->> 'factura'), 60), ''), v_raw.id)
      on conflict (store_id, external_id) do update
         set ticket_at = excluded.ticket_at, uploaded_at = excluded.uploaded_at, type_name = excluded.type_name,
             channel_id = excluded.channel_id, table_label = excluded.table_label, covers = excluded.covers,
             total_amount = excluded.total_amount, invoice_ref = excluded.invoice_ref,
             raw_payload_id = excluded.raw_payload_id
       -- Una respuesta vieja (un reintento de ayer, un reproceso) no pisa lo que llegó después.
       where (excluded.uploaded_at is null or k.uploaded_at is null or excluded.uploaded_at >= k.uploaded_at)
         and (k.ticket_at, k.uploaded_at, k.type_name, k.channel_id, k.table_label, k.covers, k.total_amount,
              k.invoice_ref)
             is distinct from (excluded.ticket_at, excluded.uploaded_at, excluded.type_name, excluded.channel_id,
                               excluded.table_label, excluded.covers, excluded.total_amount, excluded.invoice_ref);
    exception when invalid_text_representation or invalid_datetime_format or datetime_field_overflow
                   or numeric_value_out_of_range or check_violation or string_data_right_truncation then
      v_skipped := v_skipped + 1;
    end;
  end loop;
  return v_skipped;
end
$$;
comment on function sales.normalize_tickets(uuid) is
  'Interna: pasa un crudo de tickets a sales.pos_tickets, uno por tienda e id externo (la misma fecha dos veces no duplica; si un ticket cambió, se actualiza). El canal sale de la equivalencia; un tipo de venta nuevo entra sin canal y avisa una vez. Devuelve cuántos registros no se pudieron leer.';
revoke execute on function sales.normalize_tickets(uuid) from public;

-- Vuelve a normalizar desde lo guardado, sin pedir de nuevo (la base de 5B).
create function sales.reprocess_raw(p_raw_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform core.set_change_context('Reproceso de ventas desde lo guardado', 'maintenance');
  return sales.normalize_tickets(p_raw_id);
end
$$;
comment on function sales.reprocess_raw(uuid) is
  'Mantenimiento (clave de servicio): vuelve a normalizar una respuesta guardada, sin volver a pedirla al POS. Hoy, tickets; en 5B, también turnos, ventas, fiscales y productosweb.';
revoke execute on function sales.reprocess_raw(uuid) from public, anon, authenticated;
grant execute on function sales.reprocess_raw(uuid) to service_role;

-- Cómo terminó una consulta. p_result: ok, rate_limited, unauthorized, no_credential o error.
create function sales.record_sync_result(p_id uuid, p_result text, p_http_status integer default null,
                                         p_payload jsonb default null, p_error text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_req      sales.pos_sync_requests;
  v_store    sales.pos_stores;
  v_raw      uuid;
  v_rows     integer;
  v_skipped  integer := 0;
  v_error    text := left(nullif(btrim(regexp_replace(coalesce(p_error, ''), '\s+', ' ', 'g')), ''), 300);
  v_attempts integer;
begin
  select * into v_req from sales.pos_sync_requests where id = p_id for update;
  if v_req.id is null or v_req.status <> 'running' then
    return jsonb_build_object('result', 'ignored');
  end if;
  if p_result not in ('ok', 'rate_limited', 'unauthorized', 'no_credential', 'error') then
    raise exception 'Resultado desconocido: %', p_result using errcode = '22023';
  end if;
  perform core.set_change_context('Sincronización de ventas', 'edge_function');
  select * into v_store from sales.pos_stores where id = v_req.store_id;

  if p_result = 'ok' then
    if p_payload is null or jsonb_typeof(p_payload) <> 'object' then
      raise exception 'La respuesta del POS tiene que ser un objeto JSON.' using errcode = '22023';
    end if;
    v_rows := case when jsonb_typeof(p_payload -> v_req.table_name::text) = 'array'
                   then jsonb_array_length(p_payload -> v_req.table_name::text) else 0 end;
    insert into sales.pos_raw_payloads (group_id, sync_request_id, store_id, table_name, requested_date, shift_ref,
                                        payload, row_count)
    values (v_req.group_id, v_req.id, v_req.store_id, v_req.table_name, v_req.requested_date, v_req.shift_ref,
            p_payload, v_rows)
    returning id into v_raw;
    if v_req.table_name = 'tickets' then
      v_skipped := sales.normalize_tickets(v_raw);
      -- Llegaron tickets nuevos (decisión de Joaco: «vencido» es no recibir tickets nuevos, no que el POS no responda):
      -- si estaba avisado como vencido, se puede volver a avisar si se vence otra vez.
      if exists (select 1 from sales.pos_tickets k where k.raw_payload_id = v_raw and k.created_at = now()) then
        update sales.pos_stores set stale_notified_at = null where id = v_store.id and stale_notified_at is not null;
      end if;
    end if;
    update sales.pos_sync_requests
       set status = 'done', finished_at = now(), http_status = coalesce(p_http_status, 200), row_count = v_rows,
           skipped_count = v_skipped, error_message = null
     where id = v_req.id;
    return jsonb_build_object('result', 'applied', 'status', 'done', 'rows', v_rows, 'skipped', v_skipped);
  end if;

  if p_result = 'rate_limited' then
    -- No cuenta como falla: vuelve a la cola. El reloj ya quedó en la hora de la consulta (la espera se reinicia).
    update sales.pos_sync_requests
       set status = 'queued', http_status = p_http_status, error_message = v_error, next_attempt_at = now()
     where id = v_req.id;
    return jsonb_build_object('result', 'applied', 'status', 'queued');
  end if;

  if p_result in ('unauthorized', 'no_credential') then
    -- La credencial o el local no autorizado no se arreglan reintentando: falla y avisa (una vez por tienda y día).
    update sales.pos_sync_requests
       set status = 'failed', finished_at = now(), http_status = p_http_status,
           error_message = coalesce(v_error, case p_result when 'no_credential' then 'Sin credencial del POS cargada'
                                                         else 'No autorizado' end)
     where id = v_req.id;
    if not exists (select 1 from core.notifications n
                    where n.kind = 'sales_sync_failed' and n.created_at > now() - interval '20 hours'
                      and n.link = format('/precios-y-carta/ventas?local=%s', v_store.restaurant_id)) then
      perform sales.notify(v_store.restaurant_id, 'sales_sync_failed',
                           format('No se pueden traer las ventas de %s',
                                  (select r.name from org.restaurants r where r.id = v_store.restaurant_id)),
                           case p_result when 'no_credential'
                                then 'Falta cargar la clave de TapTapChef en el servidor. Pedíselo a Joaco.'
                                else format('TapTapChef respondió: %s. Revisá el ID de tienda o pedile a TapTapChef que autorice el local.',
                                            coalesce(v_error, 'No autorizado')) end,
                           true, v_store.id);
    end if;
    return jsonb_build_object('result', 'applied', 'status', 'failed');
  end if;

  -- Otro error: reintenta a los 5 minutos, 30 minutos y 2 horas; al cuarto, falla y avisa.
  v_attempts := v_req.attempts + 1;
  if v_attempts >= 4 then
    update sales.pos_sync_requests
       set status = 'failed', finished_at = now(), attempts = v_attempts, http_status = p_http_status,
           error_message = coalesce(v_error, 'Error del POS')
     where id = v_req.id;
    if not exists (select 1 from core.notifications n
                    where n.kind = 'sales_sync_failed' and n.created_at > now() - interval '20 hours'
                      and n.link = format('/precios-y-carta/ventas?local=%s', v_store.restaurant_id)) then
      perform sales.notify(v_store.restaurant_id, 'sales_sync_failed',
                           format('No se pueden traer las ventas de %s',
                                  (select r.name from org.restaurants r where r.id = v_store.restaurant_id)),
                           format('Después de 4 intentos, la consulta de %s sigue fallando: %s', v_req.table_name,
                                  coalesce(v_error, 'Error del POS')),
                           true, v_store.id);
    end if;
    return jsonb_build_object('result', 'applied', 'status', 'failed');
  end if;
  update sales.pos_sync_requests
     set status = 'queued', attempts = v_attempts, http_status = p_http_status, error_message = coalesce(v_error, 'Error del POS'),
         next_attempt_at = now() + case v_attempts when 1 then interval '5 minutes' when 2 then interval '30 minutes'
                                                   else interval '2 hours' end
   where id = v_req.id;
  return jsonb_build_object('result', 'applied', 'status', 'queued');
end
$$;
comment on function sales.record_sync_result(uuid, text, integer, jsonb, text) is
  'Para la función de sincronización (clave de servicio): cómo terminó una consulta. ok: guarda lo crudo y normaliza los tickets. rate_limited: vuelve a la cola sin contar como falla. unauthorized o no_credential: falla sin reintento y avisa a Dirección y al Controller. Otro error: reintenta a los 5 min, 30 min y 2 h, y al cuarto falla y avisa. El error se guarda corto y sin la clave.';
revoke execute on function sales.record_sync_result(uuid, text, integer, jsonb, text) from public, anon, authenticated;
grant execute on function sales.record_sync_result(uuid, text, integer, jsonb, text) to service_role;

-- «Dato vencido» (decisión de Joaco, 2026-12-03): un local con tienda activa que no recibe tickets NUEVOS en
-- stale_after_hours, aunque el POS responda bien (si dejó de subir ventas, responde vacío). Se mide desde el último ticket
-- nuevo o, si no llegó ninguno, desde que se cargó la tienda. Avisa una vez (campana y mail) y vuelve a avisar si se
-- vence otra vez después de recuperarse.
create function sales.check_stale()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  s    record;
  v_n  integer := 0;
begin
  perform core.set_change_context('Control de ventas vencidas', 'maintenance');
  for s in
    select st.id, st.restaurant_id, r.name, set_.stale_after_hours,
           st.created_at as store_since,
           (select max(k.created_at) from sales.pos_tickets k where k.store_id = st.id) as last_ok
      from sales.pos_stores st
      join org.restaurants r on r.id = st.restaurant_id and r.deleted_at is null and r.status = 'active'
      join sales.sync_settings set_ on set_.group_id = st.group_id and set_.deleted_at is null
     where st.deleted_at is null and st.is_active and st.stale_notified_at is null
  loop
    continue when greatest(s.last_ok, s.store_since) > now() - make_interval(hours => s.stale_after_hours);
    update sales.pos_stores set stale_notified_at = now() where id = s.id;
    perform sales.notify(s.restaurant_id, 'sales_stale',
                         format('%s lleva más de %s horas sin ventas nuevas', s.name, s.stale_after_hours),
                         case when s.last_ok is null then 'Todavía no llegó ninguna venta de este local.'
                              else format('El último ticket nuevo llegó el %s.',
                                          to_char(s.last_ok at time zone 'America/Argentina/Buenos_Aires',
                                                  'DD/MM/YYYY "a las" HH24:MI')) end
                           || ' Revisá en Precios y Carta → Ventas si hay errores o si el local cerró el turno.',
                         true, s.id);
    v_n := v_n + 1;
  end loop;
  return v_n;
end
$$;
comment on function sales.check_stale() is
  'Interna (cada hora): avisa una vez a Dirección y al Controller (campana y mail) cuando un local con tienda activa lleva más de stale_after_hours sin tickets nuevos (aunque el POS responda bien). Cuando vuelven, se puede avisar de nuevo.';
revoke execute on function sales.check_stale() from public;

-- El disparador: si hay algo en cola y el ambiente tiene en Vault la dirección y la clave, llama a la función.
create function sales.trigger_sync()
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_url    text;
  v_secret text;
begin
  -- Cada minuto: lo trabado vuelve a la cola y lo de una tienda dada de baja no sale.
  perform sales.tidy_queue();
  if not exists (select 1 from sales.pos_sync_requests q where q.status = 'queued' and q.next_attempt_at <= now()) then
    return false;
  end if;
  select decrypted_secret into v_url from vault.decrypted_secrets where name = 'sales_sync_url';
  select decrypted_secret into v_secret from vault.decrypted_secrets where name = 'sales_sync_secret';
  if v_url is null or v_secret is null then
    return false;
  end if;
  perform net.http_post(url := v_url, body := '{}'::jsonb,
                        headers := jsonb_build_object('content-type', 'application/json', 'x-sync-secret', v_secret),
                        timeout_milliseconds := 60000);
  return true;
end
$$;
comment on function sales.trigger_sync() is
  'Trabajo cada minuto: ordena la cola (sales.tidy_queue) y, si hay consultas y el ambiente tiene en Vault sales_sync_url y sales_sync_secret, llama a la función sync-sales. Si no, no hace nada.';
revoke execute on function sales.trigger_sync() from public, anon, authenticated;

select cron.schedule('grupo-lf-ventas-noche', '0 6 * * *', $$select sales.enqueue_sync('night')$$);
select cron.schedule('grupo-lf-ventas-dia', '5 * * * *', $$select sales.enqueue_sync('day'); select sales.check_stale()$$);
select cron.schedule('grupo-lf-ventas-disparar', '* * * * *', $$select sales.trigger_sync()$$);

-- ---------------------------------------------------------------------------
-- 7. El mail de los avisos de ventas, por el despacho de ADR-0072
-- ---------------------------------------------------------------------------
alter table purchasing.outbound_messages drop constraint outbound_messages_source_table_check;
alter table purchasing.outbound_messages add constraint outbound_messages_source_table_check check (
  source_table in ('purchase_orders', 'payments', 'payment_orders', 'price_lists', 'menu_alert_digests',
                   'menu_weekly_reports', 'menu_invoice_drift_notices', 'sales_notices'));
comment on column purchasing.outbound_messages.source_table is
  'Tabla del registro que lo originó: purchase_orders, payments, payment_orders, price_lists (el pedido de la lista nueva), menu_alert_digests (el mail de alarmas de la carta), menu_weekly_reports (el informe semanal), menu_invoice_drift_notices (el aviso de la factura) o sales_notices (los avisos de ventas: falla de la sincronización y dato vencido, ADR-0077).';
comment on table purchasing.outbound_messages is
  'Mensajes que el sistema manda desde la cuenta de la empresa: el pedido de la lista nueva a los proveedores (ADR-0072), los mails de la carta a las personas del grupo (alarmas, informe semanal y aviso de factura, ADR-0076) y los avisos de ventas (ADR-0077). Las órdenes de compra y de pago quedan en cola (decisión de Joaco). Nunca se mandan desde el usuario de quien pidió.';

create or replace function purchasing.dispatchable(p_source_table text, p_channel purchasing.channel)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p_channel = 'email'
         and p_source_table in ('price_lists', 'menu_alert_digests', 'menu_weekly_reports', 'menu_invoice_drift_notices',
                                'sales_notices')
$$;
comment on function purchasing.dispatchable(text, purchasing.channel) is
  'Interna: si el despacho manda ese tipo de mensaje (los pedidos de lista, los mails de la carta y los avisos de ventas, por correo).';

drop index purchasing.outbound_messages_ready_idx;
create index outbound_messages_ready_idx on purchasing.outbound_messages (next_attempt_at)
  where status = 'queued' and deleted_at is null and channel = 'email'
    and source_table in ('price_lists', 'menu_alert_digests', 'menu_weekly_reports', 'menu_invoice_drift_notices',
                         'sales_notices');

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
                                           'menu_invoice_drift_notices', 'sales_notices')) then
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
  'Trabajo cada 10 minutos: si hay mails para mandar (pedidos de lista, mails de la carta o avisos de ventas) y el ambiente tiene en Vault dispatch_url y dispatch_secret, llama a la función de envío (dispatch-messages). Si no, no hace nada.';

create or replace function purchasing.next_messages_to_send(p_limit integer default 20)
returns table (id uuid, target text, subject text, body text)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id    uuid;
  v_limit integer;
  v_taken integer;
begin
  -- Un cambio con la clave de servidor declara su motivo y su origen (la función de envío).
  perform core.set_change_context('Envío del pedido de lista', 'edge_function');

  -- a) Lo que ya no corresponde se cancela. Pedido de lista: la lista se reemplazó o se anuló, o el proveedor se dio
  --    de baja, se desactivó o ya no tiene correo. Mail de la carta o aviso de ventas: la cuenta ya no está activa.
  update purchasing.outbound_messages m
     set status = 'cancelled'
    from purchasing.price_lists l
    join catalog.suppliers s on s.id = l.supplier_id
   where m.source_table = 'price_lists' and m.channel = 'email' and m.status = 'queued' and m.deleted_at is null
     and l.id = m.source_id
     and (l.status <> 'accepted' or l.deleted_at is not null or s.deleted_at is not null or not s.is_active
          or purchasing.price_list_request_email(s.id) is null);
  perform core.set_change_context('Envío de mails de la carta', 'edge_function');
  update purchasing.outbound_messages m
     set status = 'cancelled'
   where m.source_table in ('menu_alert_digests', 'menu_weekly_reports', 'menu_invoice_drift_notices', 'sales_notices')
     and m.channel = 'email' and m.status = 'queued' and m.deleted_at is null
     -- Son resúmenes y avisos del día o de la semana: con más de 48 horas no sirven, y la persona pudo dejar de ver ese
     -- local (por ejemplo, si los mails esperaron en la cola a que se configure el Gmail). Lo de hoy está en la pantalla.
     and (m.created_at < now() - interval '48 hours'
          or not exists (select 1 from core.user_profiles p
                          where lower(p.email) = lower(m.target) and p.status = 'active' and p.deleted_at is null));

  -- b) Si el proveedor cambió el correo, el pedido va al actual.
  perform core.set_change_context('Envío del pedido de lista', 'edge_function');
  update purchasing.outbound_messages m
     set target = purchasing.price_list_request_email(l.supplier_id)
    from purchasing.price_lists l
   where m.source_table = 'price_lists' and m.channel = 'email' and m.status = 'queued' and m.deleted_at is null
     and l.id = m.source_id
     and m.target is distinct from purchasing.price_list_request_email(l.supplier_id);

  -- c) Trabado al quinto intento (la función se cortó antes de marcarlo y venció la reserva): «falló» y, si es un
  --    pedido de lista, aviso a Compras.
  for v_id in
    update purchasing.outbound_messages m
       set status = 'failed', last_error = coalesce(m.last_error, 'El envío se cortó sin respuesta')
     where purchasing.dispatchable(m.source_table, m.channel) and m.status = 'queued' and m.deleted_at is null
       and m.attempts >= 5 and m.next_attempt_at <= now()
    returning m.id
  loop
    if (select o.source_table from purchasing.outbound_messages o where o.id = v_id) = 'price_lists' then
      perform purchasing.notify_request_failed(v_id);
    end if;
  end loop;

  -- d) Toma hasta p_limit y los reserva 10 minutos, sumando el intento: dos corridas no mandan lo mismo. Primero los
  --    pedidos de lista y después los mails de la carta y de ventas, cada uno con su motivo en la auditoría.
  v_limit := least(greatest(coalesce(p_limit, 20), 1), 50);
  perform core.set_change_context('Envío del pedido de lista', 'edge_function');
  return query
  with picked as (
    select m.id from purchasing.outbound_messages m
     where m.status = 'queued' and m.deleted_at is null and m.next_attempt_at <= now()
       and m.source_table = 'price_lists' and m.channel = 'email' and m.attempts < 5
     order by m.next_attempt_at, m.created_at
     limit v_limit
     for update skip locked)
  update purchasing.outbound_messages m
     set attempts = m.attempts + 1, next_attempt_at = now() + interval '10 minutes'
    from picked
   where m.id = picked.id
  returning m.id, m.target, m.subject, m.body;
  get diagnostics v_taken = row_count;
  if v_taken >= v_limit then
    return;
  end if;
  perform core.set_change_context('Envío de mails de la carta', 'edge_function');
  return query
  with picked as (
    select m.id from purchasing.outbound_messages m
     where m.status = 'queued' and m.deleted_at is null and m.next_attempt_at <= now()
       and m.channel = 'email'
       and m.source_table in ('menu_alert_digests', 'menu_weekly_reports', 'menu_invoice_drift_notices', 'sales_notices')
       and m.attempts < 5
     order by m.next_attempt_at, m.created_at
     limit v_limit - v_taken
     for update skip locked)
  update purchasing.outbound_messages m
     set attempts = m.attempts + 1, next_attempt_at = now() + interval '10 minutes'
    from picked
   where m.id = picked.id
  returning m.id, m.target, m.subject, m.body;
end
$$;
comment on function purchasing.next_messages_to_send(integer) is
  'Para la función de envío (clave de servicio): cancela lo que ya no corresponde (pedidos de lista de una lista reemplazada o de un proveedor sin correo; mails de la carta y avisos de ventas a una cuenta que ya no está activa o con más de 48 horas), lleva los pedidos al correo actual del proveedor, pasa a «falló» lo trabado al quinto intento y toma hasta p_limit mails listos, sumando el intento y reservándolos 10 minutos. Las órdenes de compra y de pago no salen (decisión de Joaco).';

-- ---------------------------------------------------------------------------
-- 8. Para la pantalla: la pestaña Ventas
-- ---------------------------------------------------------------------------
create function sales.sync_overview(p_group_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_set    sales.sync_settings;
  v_stores boolean;
  v_out    jsonb;
begin
  if p_group_id is null or p_group_id not in (select core.visible_group_ids('sales.view')) then
    return null;
  end if;
  select * into v_set from sales.sync_settings where group_id = p_group_id and deleted_at is null;
  v_stores := core.has_permission_in_group('sales.manage_stores', p_group_id);
  select jsonb_build_object(
    'group_id', p_group_id,
    'settings', jsonb_build_object('interval_seconds', v_set.interval_seconds,
                                   'day_every_hours', v_set.day_every_hours,
                                   'stale_after_hours', v_set.stale_after_hours),
    'can_edit_settings', core.has_permission_in_group('menu.manage_policies', p_group_id),
    'can_edit_stores', v_stores,
    'last_request_at', (select max(c.last_request_at) from sales.sync_clocks c),
    'stores', coalesce((
      select jsonb_agg(x order by x ->> 'name' collate "C")
        from (
          select jsonb_build_object(
                   'restaurant_id', r.id, 'name', r.name, 'code', r.code,
                   'store_id', s.id, 'source', s.source, 'store_code', s.store_code,
                   'is_active', coalesce(s.is_active, false),
                   'can_edit', v_stores,
                   'last_sync_at', ls.last_ok,
                   'last_ticket_at', (select max(k.ticket_at) from sales.pos_tickets k where k.restaurant_id = r.id),
                   'last_arrival_at', la.last_arrival,
                   'queued', (select count(*) from sales.pos_sync_requests q
                               where q.store_id = s.id and q.status in ('queued', 'running')),
                   'failed', (select count(*) from sales.pos_sync_requests q
                               where q.store_id = s.id and q.status = 'failed'
                                 and q.finished_at > now() - interval '7 days'),
                   'last_error', (select q.error_message from sales.pos_sync_requests q
                                   where q.store_id = s.id and q.status = 'failed'
                                     and q.finished_at > now() - interval '7 days'
                                   order by q.finished_at desc limit 1),
                   'status', case when s.id is null then 'no_store'
                                  when not s.is_active then 'inactive'
                                  when s.stale_notified_at is not null then 'stale'
                                  when exists (select 1 from sales.pos_sync_requests q
                                                where q.store_id = s.id and q.status = 'failed'
                                                  and q.finished_at > coalesce(ls.last_ok, '-infinity')) then 'failing'
                                  when la.last_arrival is null then 'never'
                                  when la.last_arrival < now() - make_interval(hours => v_set.stale_after_hours)
                                    then 'stale'
                                  else 'ok' end) as x
            from org.restaurants r
            left join sales.pos_stores s on s.restaurant_id = r.id and s.deleted_at is null
            left join lateral (select max(q.finished_at) as last_ok from sales.pos_sync_requests q
                                where q.store_id = s.id and q.table_name = 'tickets' and q.status = 'done') ls on true
            left join lateral (select max(k.created_at) as last_arrival from sales.pos_tickets k
                                where k.store_id = s.id) la on true
           where r.group_id = p_group_id and r.deleted_at is null and r.status = 'active'
             and r.id in (select core.permitted_restaurant_ids('sales.view'))) y), '[]'::jsonb),
    'queued_total', (select count(*) from sales.pos_sync_requests q
                      where q.group_id = p_group_id and q.status in ('queued', 'running')
                        and q.restaurant_id in (select core.permitted_restaurant_ids('sales.view'))),
    'channel_map', coalesce((
      select jsonb_agg(jsonb_build_object('id', m.id, 'source', m.source, 'type_name', m.type_name,
                                          'channel_id', m.channel_id) order by m.channel_id is not null, m.type_name)
        from sales.pos_channel_map m where m.group_id = p_group_id and m.deleted_at is null), '[]'::jsonb),
    'channels', coalesce((
      select jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name) order by c.sort_order, c.name)
        from menu.sales_channels c where c.group_id = p_group_id and c.deleted_at is null), '[]'::jsonb))
    into v_out;
  return v_out;
end
$$;
comment on function sales.sync_overview(uuid) is
  'Para la pestaña Ventas: la configuración de la sincronización, cada local que la persona ve con su tienda y su estado (no_store sin ID de tienda, inactive pausada, stale vencido, failing con errores después del último éxito, never sin tickets todavía, ok), la última sincronización, el último ticket (venta) y el último ticket nuevo (llegada), lo pendiente y el último error de 7 días; las equivalencias de canal, los canales y qué puede cambiar. Pide sales.view.';
revoke execute on function sales.sync_overview(uuid) from public;
grant execute on function sales.sync_overview(uuid) to authenticated;

-- Guarda en un lote la configuración, las equivalencias y las tiendas, con un motivo. Una sola transacción: primero se
-- revisan todos los permisos (sin cambiar nada) y un dato inválido rechaza el lote entero.
-- p_changes: {settings: {interval_seconds, day_every_hours, stale_after_hours},
--             channel_map: [{id, channel_id}], stores: [{restaurant_id, store_code, is_active}]}
create function sales.save_sync_settings(p_group_id uuid, p_changes jsonb, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_set     jsonb := p_changes -> 'settings';
  v_map     jsonb := coalesce(p_changes -> 'channel_map', '[]'::jsonb);
  v_stores  jsonb := coalesce(p_changes -> 'stores', '[]'::jsonb);
  x         jsonb;
  v_rest    org.restaurants;
  v_store   sales.pos_stores;
  v_code    text;
  v_active  boolean;
  v_channel uuid;
  v_n       integer := 0;
begin
  if p_reason is null or length(btrim(p_reason)) < 3 or length(p_reason) > 500 then
    raise exception 'Escribí el motivo del cambio (de 3 a 500 caracteres).' using errcode = '22023';
  end if;
  if jsonb_typeof(v_map) <> 'array' or jsonb_typeof(v_stores) <> 'array'
     or (v_set is not null and jsonb_typeof(v_set) <> 'object')
     or jsonb_array_length(v_map) > 100 or jsonb_array_length(v_stores) > 200 then
    raise exception 'Los cambios no tienen la forma esperada.' using errcode = '22023';
  end if;

  -- Permisos, antes de cambiar nada. Cada parte pide el suyo, para todo el grupo.
  if p_group_id is null or not exists (select 1 from org.groups g where g.id = p_group_id and g.deleted_at is null) then
    return core.deny('sales.save_sync_settings', 'No encontramos el grupo.', null, null, p_group_id);
  end if;
  if ((v_set is not null and v_set <> '{}'::jsonb) or jsonb_array_length(v_map) > 0)
     and not core.has_permission_in_group('menu.manage_policies', p_group_id) then
    return core.deny('sales.save_sync_settings',
                     'No tenés permiso para cambiar la sincronización ni las equivalencias de canal.', null, null,
                     p_group_id);
  end if;
  -- El ID de tienda: con el de un local se traen sus ventas, así que lo carga solo Dirección (decisión de Joaco).
  if jsonb_array_length(v_stores) > 0 and not core.has_permission_in_group('sales.manage_stores', p_group_id) then
    return core.deny('sales.save_sync_settings', 'No tenés permiso para cambiar el ID de tienda de los locales.', null,
                     null, p_group_id);
  end if;
  perform core.set_change_context(btrim(p_reason), 'manual');

  if v_set is not null and v_set <> '{}'::jsonb then
    begin
      update sales.sync_settings
         set interval_seconds = coalesce((v_set ->> 'interval_seconds')::integer, interval_seconds),
             day_every_hours = coalesce((v_set ->> 'day_every_hours')::integer, day_every_hours),
             stale_after_hours = coalesce((v_set ->> 'stale_after_hours')::integer, stale_after_hours)
       where group_id = p_group_id and deleted_at is null;
    exception when check_violation or invalid_text_representation or numeric_value_out_of_range then
      raise exception 'Revisá la sincronización: 10 o 60 segundos, cada 2, 4 o 6 horas (o solo de noche) y entre 6 y 168 horas para darlo por vencido.'
        using errcode = '22023';
    end;
    v_n := v_n + 1;
  end if;

  for x in select * from jsonb_array_elements(v_map) loop
    v_channel := case when nullif(x ->> 'channel_id', '') ~* '^[0-9a-f-]{36}$' then (x ->> 'channel_id')::uuid end;
    if nullif(x ->> 'channel_id', '') is not null
       and not exists (select 1 from menu.sales_channels c
                        where c.id = v_channel and c.group_id = p_group_id and c.deleted_at is null) then
      raise exception 'Ese canal no es del grupo.' using errcode = '22023';
    end if;
    update sales.pos_channel_map
       set channel_id = v_channel
     where id = (case when x ->> 'id' ~* '^[0-9a-f-]{36}$' then (x ->> 'id')::uuid end)
       and group_id = p_group_id and deleted_at is null;
    if not found then
      raise exception 'No encontramos ese tipo de venta.' using errcode = '22023';
    end if;
    -- Los tickets ya llegados de ese tipo toman el canal nuevo.
    update sales.pos_tickets k
       set channel_id = v_channel
      from sales.pos_channel_map m
      join sales.pos_stores s on s.group_id = m.group_id and s.source = m.source
     where m.id = (x ->> 'id')::uuid and k.store_id = s.id
       and lower(btrim(k.type_name)) = lower(btrim(m.type_name))
       and k.channel_id is distinct from v_channel;
    v_n := v_n + 1;
  end loop;

  for x in select * from jsonb_array_elements(v_stores) loop
    select * into v_rest from org.restaurants
     where id = (case when x ->> 'restaurant_id' ~* '^[0-9a-f-]{36}$' then (x ->> 'restaurant_id')::uuid end)
       and group_id = p_group_id and deleted_at is null;
    if v_rest.id is null then
      raise exception 'Ese local no es del grupo.' using errcode = '22023';
    end if;
    if x ? 'is_active' and jsonb_typeof(x -> 'is_active') not in ('boolean', 'null') then
      raise exception 'Los cambios no tienen la forma esperada.' using errcode = '22023';
    end if;
    v_active := (x ->> 'is_active')::boolean;
    v_code := nullif(btrim(x ->> 'store_code'), '');
    select * into v_store from sales.pos_stores where restaurant_id = v_rest.id and deleted_at is null;
    if v_code is null then
      -- Sin ID: la tienda se da de baja (queda su historia; lo pendiente no sale, sales.tidy_queue).
      if v_store.id is not null then
        update sales.pos_stores set deleted_at = now() where id = v_store.id;
      end if;
    elsif v_code !~ '^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$' then
      raise exception 'El ID de tienda de % solo puede tener letras, números, guiones y puntos (hasta 64).', v_rest.name
        using errcode = '22023';
    elsif exists (select 1 from sales.pos_stores s
                   where s.store_code = v_code and s.source = coalesce(v_store.source, 'taptapchef')
                     and s.deleted_at is null and s.id is distinct from v_store.id) then
      raise exception 'El ID de tienda «%» ya es de otro local.', v_code using errcode = '23505';
    else
      begin
        if v_store.id is null then
          insert into sales.pos_stores (group_id, restaurant_id, store_code, is_active)
          values (p_group_id, v_rest.id, v_code, coalesce(v_active, true));
        else
          update sales.pos_stores
             set store_code = v_code, is_active = coalesce(v_active, is_active)
           where id = v_store.id
             and (store_code, is_active) is distinct from (v_code, coalesce(v_active, is_active));
        end if;
      exception when unique_violation then
        -- Otra persona guardó lo mismo a la vez.
        raise exception 'El ID de tienda «%» ya es de otro local, o alguien cambió este local recién. Volvé a cargar la pantalla.',
          v_code using errcode = '23505';
      end;
    end if;
    v_n := v_n + 1;
  end loop;
  if jsonb_array_length(v_stores) > 0 then
    perform sales.tidy_queue();
  end if;

  return jsonb_build_object('result', 'applied', 'changes', v_n);
end
$$;
comment on function sales.save_sync_settings(uuid, jsonb, text) is
  'Guarda en una transacción, con motivo: la sincronización y las equivalencias de canal (menu.manage_policies en todo el grupo) y el ID de tienda de cada local (sales.manage_stores en todo el grupo: con el ID de un local se traen sus ventas). Revisa todos los permisos antes de cambiar nada; un dato inválido rechaza el lote entero. Un ID vacío da de baja la tienda (lo pendiente no sale); un tipo de venta que toma canal se lo pasa a sus tickets ya llegados.';
revoke execute on function sales.save_sync_settings(uuid, jsonb, text) from public;
grant execute on function sales.save_sync_settings(uuid, jsonb, text) to authenticated;
