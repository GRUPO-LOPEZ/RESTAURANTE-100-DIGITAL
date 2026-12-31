-- Cocina 2B: lotes, enfriado, etiquetas y avisos al celular. Como en 2A, todo se escribe por funciones.

create type production.batch_status as enum ('in_progress', 'complete', 'labeled', 'discarded');
comment on type production.batch_status is 'En curso, con todos los registros, etiquetado o descartado.';
create type production.cooling_stage as enum ('start', 'stage1', 'stage2');
comment on type production.cooling_stage is 'Lectura de un enfriado: al inicio, a las 2 h y a las 6 h.';
create type production.discard_reason as enum ('temperature', 'cooling', 'expired', 'accident', 'quality', 'other');
comment on type production.discard_reason is 'Por qué se descartó un lote.';

create table production.batches (
  id                    uuid primary key default gen_random_uuid(),
  group_id              uuid not null references org.groups (id) on delete restrict,
  restaurant_id         uuid not null,
  station_id            uuid not null,
  recipe_id             uuid not null references recipes.recipes (id) on delete restrict,
  recipe_version_id     uuid not null references recipes.recipe_versions (id) on delete restrict,
  lot_number            text not null check (lot_number ~ '^L-[0-9]{6,}$'),
  product_name          text not null,
  quantity              numeric(14, 4) not null check (quantity > 0),
  unit_id               uuid not null references catalog.units (id) on delete restrict,
  food_category         text,
  shelf_life_hours      numeric,
  needs_cooking         boolean not null,
  cooling_waived_reason text check (length(cooling_waived_reason) <= 500),
  cooling_attempt       integer not null default 1,
  reminded_attempt      integer not null default 0,
  deviation_pending     boolean not null default false,
  released_with_deviation boolean not null default false,
  status                production.batch_status not null default 'in_progress',
  kitchen_day           date not null,
  discard_reason        production.discard_reason,
  discard_note          text check (length(discard_note) <= 500),
  closed_at             timestamptz,
  request_id            uuid not null,
  created_at            timestamptz not null default now(),
  created_by            uuid references core.actors (id) on delete restrict,
  updated_at            timestamptz not null default now(),
  updated_by            uuid references core.actors (id) on delete restrict,
  deleted_at            timestamptz,
  deleted_by            uuid references core.actors (id) on delete restrict,
  unique (id, group_id),
  unique (restaurant_id, lot_number),
  unique (restaurant_id, request_id),
  foreign key (restaurant_id, group_id) references org.restaurants (id, group_id) on delete restrict,
  foreign key (station_id, group_id) references catalog.kitchen_stations (id, group_id) on delete restrict,
  constraint batches_discard_check check ((status = 'discarded') = (discard_reason is not null))
);
create index batches_day_idx on production.batches (restaurant_id, kitchen_day desc);
create index batches_open_idx on production.batches (restaurant_id, station_id) where status in ('in_progress', 'complete');
create index batches_station_idx on production.batches (station_id);
create index batches_recipe_idx on production.batches (recipe_id);
create index batches_version_idx on production.batches (recipe_version_id);
create index batches_unit_idx on production.batches (unit_id);
create index batches_group_idx on production.batches (group_id);
comment on table production.batches is 'Lotes de preparaciones. Cada uno termina etiquetado o descartado.';

create table production.cooling_logs (
  id            uuid primary key default gen_random_uuid(),
  group_id      uuid not null references org.groups (id) on delete restrict,
  restaurant_id uuid not null,
  batch_id      uuid not null,
  attempt       integer not null,
  stage         production.cooling_stage not null,
  value         numeric(6, 2) not null check (value between -60 and 300),
  state         production.reading_state not null,
  limit_value   numeric(6, 2),
  due_at        timestamptz,
  overdue       boolean not null default false,
  note          text check (length(note) <= 500),
  measured_at   timestamptz not null,
  late_entry    boolean not null default false,
  late_reason   text check (length(late_reason) <= 500),
  request_id    uuid not null,
  created_at    timestamptz not null default now(),
  created_by    uuid references core.actors (id) on delete restrict,
  updated_at    timestamptz not null default now(),
  updated_by    uuid references core.actors (id) on delete restrict,
  deleted_at    timestamptz,
  deleted_by    uuid references core.actors (id) on delete restrict,
  unique (batch_id, attempt, stage),
  constraint cooling_logs_late_check check (late_entry = (late_reason is not null)),
  constraint cooling_logs_critical_note_check check (state <> 'critical' or note is not null),
  unique (restaurant_id, request_id),
  foreign key (restaurant_id, group_id) references org.restaurants (id, group_id) on delete restrict,
  foreign key (batch_id, group_id) references production.batches (id, group_id) on delete restrict
);
create index cooling_logs_group_idx on production.cooling_logs (group_id);
comment on table production.cooling_logs is 'Lecturas de cada enfriado. Solo se agregan.';

create table production.labels (
  id            uuid primary key default gen_random_uuid(),
  group_id      uuid not null references org.groups (id) on delete restrict,
  restaurant_id uuid not null,
  batch_id      uuid not null,
  copy_number   integer not null check (copy_number > 0),
  made_at       timestamptz not null,
  expires_at    timestamptz not null,
  made_by_name  text not null,
  request_id    uuid not null,
  created_at    timestamptz not null default now(),
  created_by    uuid references core.actors (id) on delete restrict,
  updated_at    timestamptz not null default now(),
  updated_by    uuid references core.actors (id) on delete restrict,
  deleted_at    timestamptz,
  deleted_by    uuid references core.actors (id) on delete restrict,
  unique (batch_id, copy_number),
  unique (restaurant_id, request_id),
  foreign key (restaurant_id, group_id) references org.restaurants (id, group_id) on delete restrict,
  foreign key (batch_id, group_id) references production.batches (id, group_id) on delete restrict
);
create index labels_restaurant_idx on production.labels (restaurant_id, created_at desc);
create index labels_group_idx on production.labels (group_id);
comment on table production.labels is 'Etiquetas impresas de cada lote. Solo se agregan.';

create table production.push_subscriptions (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references core.user_profiles (id) on delete restrict,
  endpoint   text not null check (length(endpoint) <= 1000 and endpoint ~
    '^https://(fcm\.googleapis\.com|updates\.push\.services\.mozilla\.com|web\.push\.apple\.com|[a-z0-9-]+\.notify\.windows\.com)/'),
  p256dh     text not null check (length(p256dh) between 20 and 200),
  auth_secret text not null check (length(auth_secret) between 8 and 100),
  created_at timestamptz not null default now(),
  created_by uuid references core.actors (id) on delete restrict,
  updated_at timestamptz not null default now(),
  updated_by uuid references core.actors (id) on delete restrict,
  deleted_at timestamptz,
  deleted_by uuid references core.actors (id) on delete restrict
);
create unique index push_subscriptions_endpoint_key on production.push_subscriptions (endpoint) where deleted_at is null;
create index push_subscriptions_user_idx on production.push_subscriptions (user_id) where deleted_at is null;
comment on table production.push_subscriptions is 'Celulares que pidieron avisos. No se lee desde la app.';

create table production.push_queue (
  id              uuid primary key default gen_random_uuid(),
  alert_id        uuid not null references production.alerts (id) on delete restrict,
  subscription_id uuid not null references production.push_subscriptions (id) on delete restrict,
  user_id         uuid not null references core.user_profiles (id) on delete restrict,
  sent_at         timestamptz,
  created_at      timestamptz not null default now(),
  created_by      uuid references core.actors (id) on delete restrict,
  updated_at      timestamptz not null default now(),
  updated_by      uuid references core.actors (id) on delete restrict,
  deleted_at      timestamptz,
  deleted_by      uuid references core.actors (id) on delete restrict,
  unique (alert_id, subscription_id)
);
create index push_queue_pending_idx on production.push_queue (created_at) where sent_at is null and deleted_at is null;
create index push_queue_user_idx on production.push_queue (user_id);
create index push_queue_subscription_idx on production.push_queue (subscription_id);
comment on table production.push_queue is 'Avisos al celular por mandar. El envío se construye con las pantallas (Prompt 3).';

alter table production.temperature_readings add column batch_id uuid;
alter table production.temperature_readings add constraint temperature_readings_batch_fkey
  foreign key (batch_id, group_id) references production.batches (id, group_id) on delete restrict;
create index temperature_readings_batch_idx on production.temperature_readings (batch_id);
alter table production.alerts add column batch_id uuid;
alter table production.alerts add constraint alerts_batch_fkey
  foreign key (batch_id, group_id) references production.batches (id, group_id) on delete restrict;
create index alerts_batch_idx on production.alerts (batch_id);
alter table production.alerts add column dedup_key text;
create unique index alerts_dedup_key on production.alerts (dedup_key);

comment on column production.temperature_readings.batch_id is 'Lote al que pertenece la lectura.';
comment on column production.alerts.batch_id is 'Lote.';
comment on column production.alerts.dedup_key is 'Para que la tarea programada no repita una alerta.';

do $$
declare
  v_row   record;
  v_table text;
begin
  -- Comentario de cada columna de las tablas nuevas.
  for v_row in select * from (values
    ('batches','restaurant_id','Local.'), ('batches','station_id','Partida.'), ('batches','recipe_id','Preparación.'),
    ('batches','recipe_version_id','Versión publicada con la que se hizo.'), ('batches','lot_number','Número de lote, por local. No cambia.'),
    ('batches','product_name','Nombre de la preparación al hacer el lote.'), ('batches','quantity','Cantidad hecha.'),
    ('batches','unit_id','Unidad de la cantidad.'), ('batches','food_category','Tipo de alimento de la receta.'),
    ('batches','shelf_life_hours','Vida útil de la receta al hacer el lote.'), ('batches','needs_cooking','Si exige cocción (y enfriado).'),
    ('batches','cooling_waived_reason','Por qué el jefe lo exceptuó del enfriado.'), ('batches','cooling_attempt','Número de enfriado.'),
    ('batches','reminded_attempt','Último enfriado con recordatorio enviado.'), ('batches','deviation_pending','Enfriado fuera de rango sin decisión.'),
    ('batches','released_with_deviation','El jefe decidió usarlo a pesar del desvío.'), ('batches','status','Estado.'),
    ('batches','kitchen_day','Día de cocina.'), ('batches','discard_reason','Por qué se descartó.'), ('batches','discard_note','Detalle del descarte.'),
    ('batches','closed_at','Cuándo se etiquetó o descartó.'), ('batches','request_id','Envío de la tablet.'),
    ('cooling_logs','restaurant_id','Local.'), ('cooling_logs','batch_id','Lote.'), ('cooling_logs','attempt','Número de enfriado.'),
    ('cooling_logs','stage','Inicio, 2 h o 6 h.'), ('cooling_logs','value','Temperatura en °C.'), ('cooling_logs','state','Estado contra el límite.'),
    ('cooling_logs','limit_value','Límite de ese momento.'), ('cooling_logs','due_at','Hasta cuándo había que medir.'),
    ('cooling_logs','overdue','Se midió después de la hora.'), ('cooling_logs','note','Qué se hizo.'), ('cooling_logs','measured_at','Cuándo se midió.'),
    ('cooling_logs','late_entry','Carga tardía.'), ('cooling_logs','late_reason','Por qué se cargó tarde.'), ('cooling_logs','request_id','Envío de la tablet.'),
    ('labels','restaurant_id','Local.'), ('labels','batch_id','Lote.'), ('labels','copy_number','Número de impresión.'),
    ('labels','made_at','Elaborado.'), ('labels','expires_at','Vence.'), ('labels','made_by_name','Quién lo hizo.'), ('labels','request_id','Envío de la tablet: un reintento no duplica.'),
    ('push_queue','user_id','Persona a la que iba.'),
    ('push_subscriptions','user_id','Persona.'), ('push_subscriptions','endpoint','Dirección del servicio de avisos del navegador.'),
    ('push_subscriptions','p256dh','Clave pública del navegador.'), ('push_subscriptions','auth_secret','Secreto del navegador.'),
    ('push_queue','alert_id','Alerta.'), ('push_queue','subscription_id','Celular.'), ('push_queue','sent_at','Cuándo se mandó.')
  ) as x (t, c, d) loop
    execute format('comment on column production.%I.%I is %L', v_row.t, v_row.c, v_row.d);
  end loop;

  foreach v_table in array array['batches', 'cooling_logs', 'labels', 'push_subscriptions', 'push_queue'] loop
    execute format('comment on column production.%I.id is %L', v_table, 'Identificador.');
    execute format('comment on column production.%I.created_at is %L', v_table, 'Cuándo se creó (lo pone la base).');
    execute format('comment on column production.%I.created_by is %L', v_table, 'Quién lo creó.');
    execute format('comment on column production.%I.updated_at is %L', v_table, 'Cuándo cambió por última vez.');
    execute format('comment on column production.%I.updated_by is %L', v_table, 'Quién lo cambió por última vez.');
    execute format('comment on column production.%I.deleted_at is %L', v_table, 'Baja lógica: cuándo.');
    execute format('comment on column production.%I.deleted_by is %L', v_table, 'Baja lógica: quién.');
    execute format('create trigger set_control_columns before insert or update on production.%I for each row execute function core.set_control_columns()', v_table);
    execute format('create trigger log_change after insert or update or delete on production.%I for each row execute function audit.log_change(%s)', v_table,
      case v_table when 'push_subscriptions' then $a$'endpoint', 'p256dh', 'auth_secret'$a$ else '' end);
    execute format('create trigger reject_truncate before truncate on production.%I for each statement execute function core.reject_truncate()', v_table);
    execute format('alter table production.%I enable row level security', v_table);
    execute format('revoke all on production.%I from public, anon, authenticated, service_role', v_table);
  end loop;

  foreach v_table in array array['batches', 'cooling_logs', 'labels'] loop
    execute format('comment on column production.%I.group_id is %L', v_table, 'Grupo.');
    execute format('grant select on production.%I to authenticated', v_table);
    execute format($p$create policy %I on production.%I for select to authenticated using (
        deleted_at is null and restaurant_id in (select core.permitted_restaurant_ids('production.view')))$p$,
      v_table || '_select', v_table);
  end loop;

  foreach v_table in array array['cooling_logs', 'labels'] loop
    execute format('create trigger reject_change before update or delete on production.%I for each row execute function production.reject_change()', v_table);
  end loop;
end
$$;
