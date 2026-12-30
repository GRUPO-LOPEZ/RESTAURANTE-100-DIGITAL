-- Cocina y Producción, etapa C2 (A): checklists, temperaturas y alertas (ADR-0100 y 0106).
-- Todo se escribe por funciones; la app solo lee. Las respuestas, las lecturas y los eventos son de solo inserción:
-- una corrección es un registro nuevo que apunta al que corrige.

create type production.checklist_kind as enum ('opening_general', 'opening_station', 'closing');
comment on type production.checklist_kind is 'Apertura general, apertura de una partida o cierre.';
create type production.answer_result as enum ('ok', 'fail', 'na');
comment on type production.answer_result is 'Respuesta de un punto: bien, mal o no aplica.';
create type production.reading_kind as enum ('cooking', 'hot_holding', 'fridge', 'freezer', 'reheating');
comment on type production.reading_kind is 'Qué se midió.';
create type production.reading_state as enum ('ok', 'warn', 'critical', 'no_limit');
comment on type production.reading_state is 'Estado de una lectura contra las temperaturas del local. no_limit: no hay mínimo para ese alimento (nunca es «bien»).';
create type production.alert_kind as enum ('temperature', 'checklist_fail');
comment on type production.alert_kind is 'Por qué se abrió la alerta.';

-- ---------------------------------------------------------------------------
-- 1. Plantillas de checklist (del grupo, con versiones)
-- ---------------------------------------------------------------------------
create table production.checklist_templates (
  id          uuid primary key default gen_random_uuid(),
  group_id    uuid not null references org.groups (id) on delete restrict,
  kind        production.checklist_kind not null,
  station_id  uuid,
  version     integer not null check (version > 0),
  is_current  boolean not null default true,
  created_at  timestamptz not null default now(),
  created_by  uuid references core.actors (id) on delete restrict,
  updated_at  timestamptz not null default now(),
  updated_by  uuid references core.actors (id) on delete restrict,
  deleted_at  timestamptz,
  deleted_by  uuid references core.actors (id) on delete restrict,
  unique (id, group_id),
  foreign key (station_id, group_id) references catalog.kitchen_stations (id, group_id) on delete restrict,
  constraint checklist_templates_station_check check ((kind = 'opening_station') = (station_id is not null))
);
create unique index checklist_templates_current_key on production.checklist_templates
  (group_id, kind, coalesce(station_id, '00000000-0000-0000-0000-000000000000'::uuid))
  where is_current and deleted_at is null;
create index checklist_templates_station_idx on production.checklist_templates (station_id);
create index checklist_templates_group_idx on production.checklist_templates (group_id);
comment on table production.checklist_templates is 'Plantillas de checklist del grupo. Editarlas crea una versión nueva.';

create table production.checklist_template_items (
  id          uuid primary key default gen_random_uuid(),
  group_id    uuid not null references org.groups (id) on delete restrict,
  template_id uuid not null,
  item_key    uuid not null default gen_random_uuid(),
  position    integer not null check (position > 0),
  label       text not null check (length(btrim(label)) between 3 and 200 and label !~ '[<>]'),
  parameter   production.parameter references production.safety_defaults (parameter) on delete restrict,
  asks_value  boolean not null default false,
  created_at  timestamptz not null default now(),
  created_by  uuid references core.actors (id) on delete restrict,
  updated_at  timestamptz not null default now(),
  updated_by  uuid references core.actors (id) on delete restrict,
  deleted_at  timestamptz,
  deleted_by  uuid references core.actors (id) on delete restrict,
  unique (id, group_id),
  unique (template_id, position),
  unique (template_id, item_key),
  foreign key (template_id, group_id) references production.checklist_templates (id, group_id) on delete restrict,
  constraint checklist_template_items_value_check check (parameter is null or asks_value)
);
create index checklist_template_items_group_idx on production.checklist_template_items (group_id);
create index checklist_template_items_parameter_idx on production.checklist_template_items (parameter);
comment on table production.checklist_template_items is 'Puntos de una plantilla. Todos son críticos: un «mal» pide decir qué se hizo.';

create table production.restaurant_checklist_items (
  id            uuid primary key default gen_random_uuid(),
  group_id      uuid not null references org.groups (id) on delete restrict,
  restaurant_id uuid not null,
  item_key      uuid not null,
  is_enabled    boolean not null,
  created_at    timestamptz not null default now(),
  created_by    uuid references core.actors (id) on delete restrict,
  updated_at    timestamptz not null default now(),
  updated_by    uuid references core.actors (id) on delete restrict,
  deleted_at    timestamptz,
  deleted_by    uuid references core.actors (id) on delete restrict,
  foreign key (restaurant_id, group_id) references org.restaurants (id, group_id) on delete restrict
);
create unique index restaurant_checklist_items_key on production.restaurant_checklist_items (restaurant_id, item_key)
  where deleted_at is null;
create index restaurant_checklist_items_group_idx on production.restaurant_checklist_items (group_id);
comment on table production.restaurant_checklist_items is 'Puntos que un local apaga (o vuelve a prender). Sin fila: prendido.';

-- ---------------------------------------------------------------------------
-- 2. Lo que se completa
-- ---------------------------------------------------------------------------
create table production.checklist_runs (
  id            uuid primary key default gen_random_uuid(),
  group_id      uuid not null references org.groups (id) on delete restrict,
  restaurant_id uuid not null,
  template_id   uuid not null,
  kind          production.checklist_kind not null,
  station_id    uuid,
  shift_id      uuid not null references production.restaurant_shifts (id) on delete restrict,
  kitchen_day   date not null,
  closed_at     timestamptz,
  closed_by     uuid references core.actors (id) on delete restrict,
  constraint checklist_runs_station_check check ((kind = 'opening_station') = (station_id is not null)),
  created_at    timestamptz not null default now(),
  created_by    uuid references core.actors (id) on delete restrict,
  updated_at    timestamptz not null default now(),
  updated_by    uuid references core.actors (id) on delete restrict,
  deleted_at    timestamptz,
  deleted_by    uuid references core.actors (id) on delete restrict,
  unique (id, group_id),
  foreign key (restaurant_id, group_id) references org.restaurants (id, group_id) on delete restrict,
  foreign key (template_id, group_id) references production.checklist_templates (id, group_id) on delete restrict,
  foreign key (station_id, group_id) references catalog.kitchen_stations (id, group_id) on delete restrict
);
create unique index checklist_runs_key on production.checklist_runs
  (restaurant_id, kitchen_day, shift_id, kind, coalesce(station_id, '00000000-0000-0000-0000-000000000000'::uuid))
  where deleted_at is null;
create index checklist_runs_template_idx on production.checklist_runs (template_id);
create index checklist_runs_shift_idx on production.checklist_runs (shift_id);
create index checklist_runs_station_idx on production.checklist_runs (station_id);
create index checklist_runs_group_idx on production.checklist_runs (group_id);
comment on table production.checklist_runs is 'Un checklist de un local, para un turno y un día de cocina.';

create table production.checklist_answers (
  id            uuid primary key default gen_random_uuid(),
  group_id      uuid not null references org.groups (id) on delete restrict,
  restaurant_id uuid not null,
  run_id        uuid not null,
  item_id       uuid not null,
  result        production.answer_result not null,
  value         numeric(6, 2) check (value between -60 and 300),
  note          text check (length(note) <= 500),
  measured_at   timestamptz not null default clock_timestamp(),
  late_entry    boolean not null default false,
  late_reason   text check (length(late_reason) <= 500),
  supersedes_id uuid references production.checklist_answers (id) on delete restrict,
  correction_reason text check (length(correction_reason) <= 500),
  state         production.reading_state,
  limit_value   numeric(6, 2),
  warn_value    numeric(6, 2),
  request_id    uuid not null,
  created_at    timestamptz not null default now(),
  created_by    uuid references core.actors (id) on delete restrict,
  updated_at    timestamptz not null default now(),
  updated_by    uuid references core.actors (id) on delete restrict,
  deleted_at    timestamptz,
  deleted_by    uuid references core.actors (id) on delete restrict,
  foreign key (restaurant_id, group_id) references org.restaurants (id, group_id) on delete restrict,
  foreign key (run_id, group_id) references production.checklist_runs (id, group_id) on delete restrict,
  foreign key (item_id, group_id) references production.checklist_template_items (id, group_id) on delete restrict,
  constraint checklist_answers_late_check check (late_entry = (late_reason is not null)),
  constraint checklist_answers_note_required_check check (result = 'ok' or note is not null),
  constraint checklist_answers_na_check check (result <> 'na' or value is null),
  constraint checklist_answers_correction_check check ((supersedes_id is null) = (correction_reason is null))
);
-- Cada respuesta se corrige una sola vez: la corrección de la corrección apunta a la última.
create unique index checklist_answers_request_key on production.checklist_answers (restaurant_id, request_id);
create unique index checklist_answers_supersedes_key on production.checklist_answers (supersedes_id);
create unique index checklist_answers_first_key on production.checklist_answers (run_id, item_id) where supersedes_id is null;
create index checklist_answers_item_idx on production.checklist_answers (item_id);
create index checklist_answers_restaurant_idx on production.checklist_answers (restaurant_id, created_at desc);
create index checklist_answers_group_idx on production.checklist_answers (group_id);
comment on table production.checklist_answers is 'Respuestas de un checklist. Solo se agregan: corregir es responder de nuevo.';

create table production.temperature_readings (
  id                uuid primary key default gen_random_uuid(),
  group_id          uuid not null references org.groups (id) on delete restrict,
  restaurant_id     uuid not null,
  station_id        uuid not null,
  kind              production.reading_kind not null,
  food_category     text check (food_category in ('poultry', 'ground_meat', 'pork', 'fish', 'egg', 'filling', 'vegetable', 'other')),
  subject           text not null check (length(btrim(subject)) between 2 and 120 and subject !~ '[<>]'),
  value             numeric(6, 2) not null check (value between -60 and 300),
  state             production.reading_state not null,
  limit_value       numeric(6, 2),
  warn_value        numeric(6, 2),
  corrective_action text check (length(corrective_action) <= 500),
  kitchen_day       date not null,
  measured_at       timestamptz not null default clock_timestamp(),
  late_entry        boolean not null default false,
  late_reason       text check (length(late_reason) <= 500),
  supersedes_id     uuid references production.temperature_readings (id) on delete restrict,
  correction_reason text check (length(correction_reason) <= 500),
  request_id        uuid not null,
  created_at        timestamptz not null default now(),
  created_by        uuid references core.actors (id) on delete restrict,
  updated_at        timestamptz not null default now(),
  updated_by        uuid references core.actors (id) on delete restrict,
  deleted_at        timestamptz,
  deleted_by        uuid references core.actors (id) on delete restrict,
  unique (id, group_id),
  foreign key (restaurant_id, group_id) references org.restaurants (id, group_id) on delete restrict,
  foreign key (station_id, group_id) references catalog.kitchen_stations (id, group_id) on delete restrict,
  constraint temperature_readings_action_check check (state <> 'critical' or corrective_action is not null),
  constraint temperature_readings_late_check check (late_entry = (late_reason is not null)),
  constraint temperature_readings_category_check check (kind <> 'cooking' or food_category is not null),
  constraint temperature_readings_correction_check check ((supersedes_id is null) = (correction_reason is null))
);
create unique index temperature_readings_request_key on production.temperature_readings (restaurant_id, request_id);
create unique index temperature_readings_supersedes_key on production.temperature_readings (supersedes_id);
create index temperature_readings_day_idx on production.temperature_readings (restaurant_id, kitchen_day desc, measured_at desc);
create index temperature_readings_station_idx on production.temperature_readings (station_id);
create index temperature_readings_group_idx on production.temperature_readings (group_id);
comment on table production.temperature_readings is
  'Lecturas de temperatura. Solo se agregan. El estado lo calcula la base con las temperaturas vigentes y queda guardado.';

-- ---------------------------------------------------------------------------
-- 3. Alertas
-- ---------------------------------------------------------------------------
create table production.alerts (
  id            uuid primary key default gen_random_uuid(),
  group_id      uuid not null references org.groups (id) on delete restrict,
  restaurant_id uuid not null,
  station_id    uuid,
  kind          production.alert_kind not null,
  title         text not null check (length(title) between 1 and 200),
  detail        text check (length(detail) <= 500),
  kitchen_day   date not null,
  reading_id    uuid,
  run_id        uuid,
  item_id       uuid,
  resolved_at   timestamptz,
  resolved_by   uuid references core.actors (id) on delete restrict,
  resolution    text check (length(resolution) <= 500),
  created_at    timestamptz not null default now(),
  created_by    uuid references core.actors (id) on delete restrict,
  updated_at    timestamptz not null default now(),
  updated_by    uuid references core.actors (id) on delete restrict,
  deleted_at    timestamptz,
  deleted_by    uuid references core.actors (id) on delete restrict,
  unique (id, group_id),
  foreign key (restaurant_id, group_id) references org.restaurants (id, group_id) on delete restrict,
  foreign key (station_id, group_id) references catalog.kitchen_stations (id, group_id) on delete restrict,
  foreign key (reading_id, group_id) references production.temperature_readings (id, group_id) on delete restrict,
  foreign key (run_id, group_id) references production.checklist_runs (id, group_id) on delete restrict,
  foreign key (item_id, group_id) references production.checklist_template_items (id, group_id) on delete restrict,
  constraint alerts_resolved_check check ((resolved_at is null) = (resolution is null))
);
create index alerts_open_idx on production.alerts (restaurant_id, created_at desc) where resolved_at is null and deleted_at is null;
create index alerts_day_idx on production.alerts (restaurant_id, kitchen_day desc);
create index alerts_station_idx on production.alerts (station_id);
create index alerts_reading_idx on production.alerts (reading_id);
create index alerts_run_idx on production.alerts (run_id);
create index alerts_item_idx on production.alerts (item_id);
create index alerts_group_idx on production.alerts (group_id);
comment on table production.alerts is 'Alertas de cocina de cada local. Se resuelven diciendo qué se hizo.';

create table production.alert_events (
  id            uuid primary key default gen_random_uuid(),
  group_id      uuid not null references org.groups (id) on delete restrict,
  restaurant_id uuid not null,
  alert_id      uuid not null,
  event         text not null check (event in ('opened', 'corrected', 'resolved')),
  note          text check (length(note) <= 500),
  created_at    timestamptz not null default now(),
  created_by    uuid references core.actors (id) on delete restrict,
  updated_at    timestamptz not null default now(),
  updated_by    uuid references core.actors (id) on delete restrict,
  deleted_at    timestamptz,
  deleted_by    uuid references core.actors (id) on delete restrict,
  foreign key (restaurant_id, group_id) references org.restaurants (id, group_id) on delete restrict,
  foreign key (alert_id, group_id) references production.alerts (id, group_id) on delete restrict
);
create index alert_events_alert_idx on production.alert_events (alert_id);
create index alert_events_restaurant_idx on production.alert_events (restaurant_id);
create index alert_events_group_idx on production.alert_events (group_id);
comment on table production.alert_events is 'Historia de cada alerta. Solo se agrega.';

-- ---------------------------------------------------------------------------
-- 4. Comentarios, triggers, solo inserción, RLS
-- ---------------------------------------------------------------------------
comment on column production.checklist_templates.kind is 'Apertura general, de partida o cierre.';
comment on column production.checklist_templates.station_id is 'Partida (solo en la apertura de partida).';
comment on column production.checklist_templates.version is 'Número de versión.';
comment on column production.checklist_templates.is_current is 'Si es la versión que se usa.';
comment on column production.checklist_template_items.template_id is 'Plantilla.';
comment on column production.checklist_template_items.item_key is 'Identifica el punto entre versiones.';
comment on column production.checklist_template_items.position is 'Orden.';
comment on column production.checklist_template_items.label is 'Qué hay que controlar.';
comment on column production.checklist_template_items.parameter is 'Temperatura contra la que se controla el valor.';
comment on column production.checklist_template_items.asks_value is 'Si pide anotar un valor.';
comment on column production.restaurant_checklist_items.item_key is 'Punto.';
comment on column production.restaurant_checklist_items.is_enabled is 'Si el local lo controla.';
comment on column production.checklist_runs.template_id is 'Versión de la plantilla con la que se completó.';
comment on column production.checklist_runs.kind is 'Apertura general, de partida o cierre.';
comment on column production.checklist_runs.station_id is 'Partida (solo en la apertura de partida).';
comment on column production.checklist_runs.shift_id is 'Turno.';
comment on column production.checklist_runs.kitchen_day is 'Día de cocina.';
comment on column production.checklist_runs.closed_at is 'Cuándo se cerró.';
comment on column production.checklist_runs.closed_by is 'Quién lo cerró.';
comment on column production.checklist_answers.run_id is 'Checklist.';
comment on column production.checklist_answers.item_id is 'Punto.';
comment on column production.checklist_answers.result is 'Bien, mal o no aplica.';
comment on column production.checklist_answers.value is 'Valor anotado, en °C.';
comment on column production.checklist_answers.note is 'Qué se hizo (mal) o por qué no aplica.';
comment on column production.checklist_answers.measured_at is 'Cuándo se controló: la hora de la base, o la del papel en una carga tardía.';
comment on column production.checklist_answers.late_entry is 'Carga tardía.';
comment on column production.checklist_answers.late_reason is 'Por qué se cargó tarde.';
comment on column production.checklist_answers.supersedes_id is 'Respuesta que corrige.';
comment on column production.checklist_answers.correction_reason is 'Por qué se corrige.';
comment on column production.checklist_answers.state is 'Estado del valor contra el límite de ese momento.';
comment on column production.checklist_answers.limit_value is 'Límite con el que se controló.';
comment on column production.checklist_answers.warn_value is '«Atención desde» con el que se controló.';
comment on column production.checklist_answers.request_id is 'Identificador del envío de la tablet: un reintento no duplica.';
comment on column production.temperature_readings.correction_reason is 'Por qué se corrige.';
comment on column production.temperature_readings.request_id is 'Identificador del envío de la tablet: un reintento no duplica.';
comment on column production.temperature_readings.station_id is 'Partida donde se midió.';
comment on column production.temperature_readings.kind is 'Qué se midió.';
comment on column production.temperature_readings.food_category is 'Tipo de alimento (cocción).';
comment on column production.temperature_readings.subject is 'Preparación o equipo.';
comment on column production.temperature_readings.value is 'Temperatura en °C.';
comment on column production.temperature_readings.state is 'Estado calculado al cargar.';
comment on column production.temperature_readings.limit_value is 'Límite vigente al cargar.';
comment on column production.temperature_readings.warn_value is '«Atención desde» vigente al cargar.';
comment on column production.temperature_readings.corrective_action is 'Qué se hizo si salió mal.';
comment on column production.temperature_readings.kitchen_day is 'Día de cocina de la medición.';
comment on column production.temperature_readings.measured_at is 'Cuándo se midió: la hora de la base, o la del papel en una carga tardía.';
comment on column production.temperature_readings.late_entry is 'Carga tardía.';
comment on column production.temperature_readings.late_reason is 'Por qué se cargó tarde.';
comment on column production.temperature_readings.supersedes_id is 'Lectura que corrige.';
comment on column production.alerts.station_id is 'Partida.';
comment on column production.alerts.kind is 'Por qué se abrió.';
comment on column production.alerts.title is 'Qué pasó.';
comment on column production.alerts.detail is 'Detalle y qué se hizo en el momento.';
comment on column production.alerts.kitchen_day is 'Día de cocina.';
comment on column production.alerts.reading_id is 'Lectura que la abrió.';
comment on column production.alerts.run_id is 'Checklist que la abrió.';
comment on column production.alerts.item_id is 'Punto del checklist que la abrió.';
comment on column production.alerts.resolved_at is 'Cuándo se resolvió.';
comment on column production.alerts.resolved_by is 'Quién la resolvió.';
comment on column production.alerts.resolution is 'Qué se hizo para resolverla.';
comment on column production.alert_events.alert_id is 'Alerta.';
comment on column production.alert_events.event is 'opened, corrected o resolved.';
comment on column production.alert_events.note is 'Detalle.';

create function production.reject_change()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  raise exception 'Los registros de cocina no se cambian ni se borran: se corrige con uno nuevo.' using errcode = '42501';
end
$$;
comment on function production.reject_change() is 'Trigger de las tablas de solo inserción.';
revoke execute on function production.reject_change() from public;

do $$
declare
  v_table text;
begin
  foreach v_table in array array['checklist_templates', 'checklist_template_items', 'restaurant_checklist_items',
                                 'checklist_runs', 'checklist_answers', 'temperature_readings', 'alerts', 'alert_events'] loop
    execute format('comment on column production.%I.id is %L', v_table, 'Identificador.');
    execute format('comment on column production.%I.group_id is %L', v_table, 'Grupo.');
    execute format('comment on column production.%I.created_at is %L', v_table, 'Cuándo se creó (lo pone la base).');
    execute format('comment on column production.%I.created_by is %L', v_table, 'Quién lo creó.');
    execute format('comment on column production.%I.updated_at is %L', v_table, 'Cuándo cambió por última vez.');
    execute format('comment on column production.%I.updated_by is %L', v_table, 'Quién lo cambió por última vez.');
    execute format('comment on column production.%I.deleted_at is %L', v_table, 'Baja lógica: cuándo.');
    execute format('comment on column production.%I.deleted_by is %L', v_table, 'Baja lógica: quién.');
    execute format('create trigger set_control_columns before insert or update on production.%I for each row execute function core.set_control_columns()', v_table);
    execute format('create trigger log_change after insert or update or delete on production.%I for each row execute function audit.log_change()', v_table);
    execute format('create trigger reject_truncate before truncate on production.%I for each statement execute function core.reject_truncate()', v_table);
    execute format('alter table production.%I enable row level security', v_table);
    execute format('revoke all on production.%I from public, anon, authenticated, service_role', v_table);
    execute format('grant select on production.%I to authenticated', v_table);
  end loop;

  foreach v_table in array array['checklist_answers', 'temperature_readings', 'alert_events'] loop
    execute format('create trigger reject_change before update or delete on production.%I for each row execute function production.reject_change()', v_table);
  end loop;

  foreach v_table in array array['restaurant_checklist_items', 'checklist_runs', 'checklist_answers',
                                 'temperature_readings', 'alerts', 'alert_events'] loop
    execute format('comment on column production.%I.restaurant_id is %L', v_table, 'Local.');
    execute format($p$create policy %I on production.%I for select to authenticated using (
        deleted_at is null and restaurant_id in (select core.permitted_restaurant_ids('production.view')))$p$,
      v_table || '_select', v_table);
  end loop;

  -- Las plantillas son del grupo: las ve quien ve la cocina de algún local suyo.
  foreach v_table in array array['checklist_templates', 'checklist_template_items'] loop
    execute format($p$create policy %I on production.%I for select to authenticated using (
        deleted_at is null and group_id in (
          select r.group_id from org.restaurants r
           where r.id in (select core.permitted_restaurant_ids('production.view'))))$p$,
      v_table || '_select', v_table);
  end loop;
end
$$;
