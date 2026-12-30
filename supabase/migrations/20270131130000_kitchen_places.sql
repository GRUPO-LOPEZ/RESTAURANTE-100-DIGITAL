-- Cocina y Producción, etapa C1 (ADR-0100): cómo está armada la cocina de cada local.
--   1. Partidas habilitadas por local (la lista de partidas sigue siendo una sola, del grupo).
--   2. Turnos del local; la noche puede cruzar la medianoche.
--   3. Temperaturas de control: valores de referencia y lo que cambia cada local, con historia.
-- Todo se escribe por funciones (motivo y auditoría); la app solo lee.
-- No se crean filas solas para cada local: un local vacío se tiene que poder borrar (ADR-0099).

grant usage on schema production to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 1. Partidas habilitadas por local
-- ---------------------------------------------------------------------------
create table production.restaurant_stations (
  id            uuid primary key default gen_random_uuid(),
  group_id      uuid not null references org.groups (id) on delete restrict,
  restaurant_id uuid not null,
  station_id    uuid not null,
  is_enabled    boolean not null default true,
  created_at    timestamptz not null default now(),
  created_by    uuid references core.actors (id) on delete restrict,
  updated_at    timestamptz not null default now(),
  updated_by    uuid references core.actors (id) on delete restrict,
  deleted_at    timestamptz,
  deleted_by    uuid references core.actors (id) on delete restrict,
  foreign key (restaurant_id, group_id) references org.restaurants (id, group_id) on delete restrict,
  foreign key (station_id, group_id) references catalog.kitchen_stations (id, group_id) on delete restrict
);
create unique index restaurant_stations_key on production.restaurant_stations (restaurant_id, station_id)
  where deleted_at is null;
create index restaurant_stations_station_idx on production.restaurant_stations (station_id);
create index restaurant_stations_group_idx on production.restaurant_stations (group_id);
comment on table production.restaurant_stations is
  'Qué partidas tiene habilitadas cada local. La partida es la del catálogo del grupo: no se crean partidas por local.';

-- ---------------------------------------------------------------------------
-- 2. Turnos
-- ---------------------------------------------------------------------------
create table production.restaurant_shifts (
  id            uuid primary key default gen_random_uuid(),
  group_id      uuid not null references org.groups (id) on delete restrict,
  restaurant_id uuid not null,
  name          text not null check (length(btrim(name)) between 1 and 40 and name !~ '[<>]'),
  starts_at     time not null,
  ends_at       time not null,
  is_active     boolean not null default true,
  created_at    timestamptz not null default now(),
  created_by    uuid references core.actors (id) on delete restrict,
  updated_at    timestamptz not null default now(),
  updated_by    uuid references core.actors (id) on delete restrict,
  deleted_at    timestamptz,
  deleted_by    uuid references core.actors (id) on delete restrict,
  foreign key (restaurant_id, group_id) references org.restaurants (id, group_id) on delete restrict,
  constraint restaurant_shifts_hours_check check (starts_at <> ends_at)
);
create unique index restaurant_shifts_name_key on production.restaurant_shifts (restaurant_id, lower(btrim(name)))
  where deleted_at is null;
create index restaurant_shifts_restaurant_idx on production.restaurant_shifts (restaurant_id);
create index restaurant_shifts_group_idx on production.restaurant_shifts (group_id);
comment on table production.restaurant_shifts is
  'Turnos del local (mediodía, noche), en su hora local. Si termina antes de empezar, cruza la medianoche.';

-- ---------------------------------------------------------------------------
-- 3. Temperaturas de control
-- ---------------------------------------------------------------------------
create type production.parameter as enum (
  'poultry_core', 'ground_meat_core', 'pork_core', 'fish_core', 'egg_core', 'filling_core',
  'hot_holding', 'fridge', 'freezer', 'reheating',
  'cooling_start', 'cooling_stage1', 'cooling_stage2', 'cooling_stage1_hours', 'cooling_stage2_hours',
  'cooling_reminder');
comment on type production.parameter is 'Qué límite de seguridad de la cocina es: temperaturas, horas de enfriado y recordatorio.';
create type production.limit_direction as enum ('min', 'max', 'exact');
comment on type production.limit_direction is 'min: el valor tiene que llegar al límite; max: no lo puede pasar; exact: es un plazo.';

create table production.safety_defaults (
  parameter   production.parameter primary key,
  direction   production.limit_direction not null,
  unit        text not null check (unit in ('°C', 'horas', 'minutos')),
  limit_value numeric(6, 2) not null
);
comment on table production.safety_defaults is
  'Valores de referencia (Anexo 1 del pedido de Soy), a validar por un bromatólogo. Rigen en un local hasta que se cargan los suyos. Se cambian solo por migración.';

insert into production.safety_defaults (parameter, direction, unit, limit_value) values
  ('poultry_core', 'min', '°C', 74), ('ground_meat_core', 'min', '°C', 71), ('pork_core', 'min', '°C', 71),
  ('fish_core', 'min', '°C', 63), ('egg_core', 'min', '°C', 74), ('filling_core', 'min', '°C', 74),
  ('hot_holding', 'min', '°C', 65), ('fridge', 'max', '°C', 5), ('freezer', 'max', '°C', -18),
  ('reheating', 'min', '°C', 74),
  ('cooling_start', 'min', '°C', 60), ('cooling_stage1', 'max', '°C', 21), ('cooling_stage2', 'max', '°C', 5),
  ('cooling_stage1_hours', 'exact', 'horas', 2), ('cooling_stage2_hours', 'exact', 'horas', 6),
  ('cooling_reminder', 'exact', 'minutos', 90);

create table production.safety_settings (
  id                 uuid primary key default gen_random_uuid(),
  group_id           uuid not null references org.groups (id) on delete restrict,
  restaurant_id      uuid not null,
  parameter          production.parameter not null references production.safety_defaults (parameter) on delete restrict,
  limit_value        numeric(6, 2) not null check (limit_value between -60 and 300),
  warn_value         numeric(6, 2) check (warn_value between -60 and 300),
  pending_validation boolean not null default true,
  valid_from         timestamptz not null default clock_timestamp(),
  created_at         timestamptz not null default now(),
  created_by         uuid references core.actors (id) on delete restrict,
  updated_at         timestamptz not null default now(),
  updated_by         uuid references core.actors (id) on delete restrict,
  deleted_at         timestamptz,
  deleted_by         uuid references core.actors (id) on delete restrict,
  foreign key (restaurant_id, group_id) references org.restaurants (id, group_id) on delete restrict
);
create index safety_settings_current_idx on production.safety_settings (restaurant_id, parameter, valid_from desc)
  where deleted_at is null;
create index safety_settings_group_idx on production.safety_settings (group_id);
create index safety_settings_parameter_idx on production.safety_settings (parameter);
comment on table production.safety_settings is
  'Temperaturas de control de cada local, con historia: cada cambio es una fila nueva y rige la última.';

-- ---------------------------------------------------------------------------
-- Comentarios de columnas, triggers, RLS y lectura
-- ---------------------------------------------------------------------------
comment on column production.restaurant_stations.is_enabled is 'Si el local trabaja con esa partida.';
comment on column production.restaurant_stations.station_id is 'Partida del catálogo del grupo.';
comment on column production.restaurant_shifts.name is 'Nombre del turno.';
comment on column production.restaurant_shifts.starts_at is 'Hora local en que empieza.';
comment on column production.restaurant_shifts.ends_at is 'Hora local en que termina; si es menor que la de inicio, es del día siguiente.';
comment on column production.restaurant_shifts.is_active is 'Si el turno se usa.';
comment on column production.safety_defaults.parameter is 'Qué límite es.';
comment on column production.safety_defaults.direction is 'Cómo se compara.';
comment on column production.safety_defaults.unit is 'En qué se mide.';
comment on column production.safety_defaults.limit_value is 'Valor de referencia.';
comment on column production.safety_settings.parameter is 'Qué límite es.';
comment on column production.safety_settings.limit_value is 'Límite: fuera de él es crítico.';
comment on column production.safety_settings.warn_value is '«Atención desde», en la misma unidad. Vacío: sin amarillo.';
comment on column production.safety_settings.pending_validation is 'Si todavía no lo confirmó un bromatólogo («a validar»).';
comment on column production.safety_settings.valid_from is 'Desde cuándo rige.';

do $$
declare
  v_table text;
begin
  comment on column production.safety_defaults.parameter is 'Qué límite es.';
  foreach v_table in array array['restaurant_stations', 'restaurant_shifts', 'safety_settings'] loop
    execute format('comment on column production.%I.id is %L', v_table, 'Identificador.');
    execute format('comment on column production.%I.group_id is %L', v_table, 'Grupo del local.');
    execute format('comment on column production.%I.restaurant_id is %L', v_table, 'Local.');
    execute format('comment on column production.%I.created_at is %L', v_table, 'Cuándo se creó.');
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
    execute format($p$create policy %I on production.%I for select to authenticated using (
        deleted_at is null and (
          restaurant_id in (select core.permitted_restaurant_ids('production.view'))
          or restaurant_id in (select core.permitted_restaurant_ids('production.manage_kitchen'))
          or restaurant_id in (select core.permitted_restaurant_ids('production.manage_settings'))))$p$,
      v_table || '_select', v_table);
    execute format('grant select on production.%I to authenticated', v_table);
  end loop;
end
$$;

alter table production.safety_defaults enable row level security;
revoke all on production.safety_defaults from public, anon, authenticated, service_role;
create trigger reject_truncate before truncate on production.safety_defaults
  for each statement execute function core.reject_truncate();
create policy safety_defaults_select on production.safety_defaults for select to authenticated
  using ((select core.current_session_ok()));
grant select on production.safety_defaults to authenticated;

-- ---------------------------------------------------------------------------
-- 4. El día de cocina
-- ---------------------------------------------------------------------------
-- El «día» de un local no termina a la medianoche si tiene un turno que la cruza: termina una hora después de que
-- cierra (la ventana para completar el cierre). Con la noche de 19 a 02, lo de las 02:30 del 5 es del día 4.
create function production.kitchen_day(p_restaurant_id uuid, p_at timestamptz default now())
returns date
language sql
stable
security definer
set search_path = ''
as $$
  with here as (
    select (p_at at time zone r.time_zone) as local_at from org.restaurants r where r.id = p_restaurant_id
  ), cut as (
    select max(s.ends_at) + interval '1 hour' as ends
      from production.restaurant_shifts s
     where s.restaurant_id = p_restaurant_id and s.deleted_at is null and s.is_active and s.ends_at < s.starts_at
  )
  select case when cut.ends is not null and here.local_at::time < cut.ends
              then here.local_at::date - 1
              else here.local_at::date end
    from here, cut
$$;
comment on function production.kitchen_day(uuid, timestamptz) is
  'El día de cocina de un momento en un local, con su zona horaria: con turno nocturno, termina una hora después de que cierra.';
revoke execute on function production.kitchen_day(uuid, timestamptz) from public;

-- ---------------------------------------------------------------------------
-- 5. Temperaturas vigentes de un local
-- ---------------------------------------------------------------------------
create function production.thresholds_internal(p_restaurant_id uuid)
returns table (parameter production.parameter, direction production.limit_direction, unit text,
               limit_value numeric, warn_value numeric, pending_validation boolean, is_default boolean,
               changed_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select d.parameter, d.direction, d.unit,
         coalesce(s.limit_value, d.limit_value), s.warn_value,
         coalesce(s.pending_validation, true), s.id is null, s.valid_from
    from production.safety_defaults d
    left join lateral (
      select x.* from production.safety_settings x
       where x.restaurant_id = p_restaurant_id and x.parameter = d.parameter and x.deleted_at is null
       order by x.valid_from desc limit 1) s on true
   order by d.parameter
$$;
comment on function production.thresholds_internal(uuid) is
  'Interna: las temperaturas que rigen en un local (las suyas o las de referencia).';
revoke execute on function production.thresholds_internal(uuid) from public;

create function production.thresholds(p_restaurant_id uuid)
returns table (parameter production.parameter, direction production.limit_direction, unit text,
               limit_value numeric, warn_value numeric, pending_validation boolean, is_default boolean,
               changed_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select t.* from production.thresholds_internal(p_restaurant_id) t
   where core.has_permission('production.view', p_restaurant_id)
      or core.has_permission('production.manage_settings', p_restaurant_id)
$$;
comment on function production.thresholds(uuid) is
  'Las temperaturas de control de un local, para quien ve la cocina o las cambia. Sin permiso no devuelve nada.';
revoke execute on function production.thresholds(uuid) from public;
grant execute on function production.thresholds(uuid) to authenticated;

-- Guarda un lote de cambios: todo o nada, con motivo. Cada cambio es una fila nueva.
create function production.save_thresholds(p_restaurant_id uuid, p_changes jsonb, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_rest    org.restaurants;
  v_change  jsonb;
  v_default production.safety_defaults;
  v_limit   numeric;
  v_warn    numeric;
  v_count   integer := 0;
begin
  select * into v_rest from org.restaurants where id = p_restaurant_id and deleted_at is null for share;
  if v_rest.id is null or not core.has_permission('production.manage_settings', p_restaurant_id) then
    return core.deny('production.save_thresholds', 'No tenés permiso para cambiar las temperaturas de ese local.', null,
                     jsonb_build_object('restaurant_id', p_restaurant_id), v_rest.group_id, v_rest.brand_id, v_rest.id);
  end if;
  if not core.is_meaningful_text(p_reason) then
    raise exception 'Escribí el motivo del cambio.' using errcode = '22023';
  end if;
  if jsonb_typeof(p_changes) is distinct from 'array' or jsonb_array_length(p_changes) not between 1 and 32 then
    raise exception 'No hay cambios para guardar.' using errcode = '22023';
  end if;
  perform core.set_change_context(p_reason, 'manual');
  for v_change in select * from jsonb_array_elements(p_changes) loop
    perform org.check_keys(v_change, array['parameter', 'limit_value', 'warn_value', 'validated']);
    select * into v_default from production.safety_defaults d where d.parameter::text = v_change ->> 'parameter';
    if v_default.parameter is null then
      raise exception 'Uno de los límites no existe.' using errcode = '22023';
    end if;
    v_limit := nullif(v_change ->> 'limit_value', '')::numeric;
    v_warn := nullif(v_change ->> 'warn_value', '')::numeric;
    if v_limit is null or v_limit = 'NaN' or v_warn = 'NaN' then
      raise exception 'Cada límite necesita un número.' using errcode = '22023';
    end if;
    if v_default.unit <> '°C' and v_limit <= 0 then
      raise exception 'Un plazo tiene que ser mayor que cero.' using errcode = '23514';
    end if;
    -- «Atención desde» queda del lado permitido del límite.
    if v_warn is not null and ((v_default.direction = 'min' and v_warn <= v_limit)
                               or (v_default.direction = 'max' and v_warn >= v_limit)
                               or v_default.direction = 'exact') then
      raise exception '«Atención desde» tiene que quedar dentro de lo permitido, antes del límite.' using errcode = '23514';
    end if;
    insert into production.safety_settings (group_id, restaurant_id, parameter, limit_value, warn_value, pending_validation)
    values (v_rest.group_id, v_rest.id, v_default.parameter, v_limit, v_warn,
            not coalesce((v_change ->> 'validated')::boolean, false));
    v_count := v_count + 1;
  end loop;
  return jsonb_build_object('result', 'applied', 'message',
                            case v_count when 1 then 'Se guardó 1 cambio.' else format('Se guardaron %s cambios.', v_count) end);
exception when invalid_text_representation or numeric_value_out_of_range then
  raise exception 'Algún número no es válido.' using errcode = '22023';
end
$$;
comment on function production.save_thresholds(uuid, jsonb, text) is
  'Cambia las temperaturas de un local ([{parameter, limit_value, warn_value, validated}]) en una transacción, con motivo. Pide production.manage_settings.';
revoke execute on function production.save_thresholds(uuid, jsonb, text) from public;
grant execute on function production.save_thresholds(uuid, jsonb, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 6. Partidas y turnos: guardar todo junto
-- ---------------------------------------------------------------------------
create function production.save_kitchen(p_restaurant_id uuid, p_stations jsonb, p_shifts jsonb, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_rest    org.restaurants;
  v_item    jsonb;
  v_station uuid;
  v_enabled boolean;
  v_id      uuid;
begin
  -- La fila del local queda trabada: dos guardados a la vez no se pisan.
  select * into v_rest from org.restaurants where id = p_restaurant_id and deleted_at is null for no key update;
  if v_rest.id is null or not core.has_permission('production.manage_kitchen', p_restaurant_id) then
    return core.deny('production.save_kitchen', 'No tenés permiso para armar la cocina de ese local.', null,
                     jsonb_build_object('restaurant_id', p_restaurant_id), v_rest.group_id, v_rest.brand_id, v_rest.id);
  end if;
  if not core.is_meaningful_text(p_reason) then
    raise exception 'Escribí el motivo del cambio.' using errcode = '22023';
  end if;
  if jsonb_typeof(coalesce(p_stations, '[]')) <> 'array' or jsonb_typeof(coalesce(p_shifts, '[]')) <> 'array'
     or jsonb_array_length(coalesce(p_stations, '[]')) > 100 or jsonb_array_length(coalesce(p_shifts, '[]')) > 20 then
    raise exception 'Los cambios no son válidos.' using errcode = '22023';
  end if;
  perform core.set_change_context(p_reason, 'manual');

  for v_item in select * from jsonb_array_elements(coalesce(p_stations, '[]')) loop
    perform org.check_keys(v_item, array['station_id', 'enabled']);
    v_station := (v_item ->> 'station_id')::uuid;
    v_enabled := (v_item ->> 'enabled')::boolean;
    if v_enabled is null or not exists (select 1 from catalog.kitchen_stations s
                                         where s.id = v_station and s.group_id = v_rest.group_id and s.deleted_at is null) then
      raise exception 'Elegí una partida del grupo.' using errcode = '22023';
    end if;
    update production.restaurant_stations set is_enabled = v_enabled
     where restaurant_id = v_rest.id and station_id = v_station and deleted_at is null;
    if not found then
      insert into production.restaurant_stations (group_id, restaurant_id, station_id, is_enabled)
      values (v_rest.group_id, v_rest.id, v_station, v_enabled);
    end if;
  end loop;

  for v_item in select * from jsonb_array_elements(coalesce(p_shifts, '[]')) loop
    perform org.check_keys(v_item, array['id', 'name', 'starts_at', 'ends_at', 'active', 'remove']);
    v_id := nullif(v_item ->> 'id', '')::uuid;
    if v_id is not null and not exists (select 1 from production.restaurant_shifts s
                                         where s.id = v_id and s.restaurant_id = v_rest.id and s.deleted_at is null) then
      raise exception 'Ese turno no es de este local.' using errcode = '22023';
    end if;
    if coalesce((v_item ->> 'remove')::boolean, false) then
      update production.restaurant_shifts set deleted_at = now() where id = v_id;
    elsif v_id is null then
      insert into production.restaurant_shifts (group_id, restaurant_id, name, starts_at, ends_at, is_active)
      values (v_rest.group_id, v_rest.id, btrim(v_item ->> 'name'), (v_item ->> 'starts_at')::time,
              (v_item ->> 'ends_at')::time, coalesce((v_item ->> 'active')::boolean, true));
    else
      update production.restaurant_shifts
         set name = btrim(v_item ->> 'name'), starts_at = (v_item ->> 'starts_at')::time,
             ends_at = (v_item ->> 'ends_at')::time, is_active = coalesce((v_item ->> 'active')::boolean, true)
       where id = v_id;
    end if;
  end loop;
  return jsonb_build_object('result', 'applied', 'message', 'Cocina guardada.');
exception
  when unique_violation then
    raise exception 'Ya hay un turno con ese nombre en el local.' using errcode = '23505';
  when not_null_violation or check_violation then
    raise exception 'Cada turno necesita nombre, hora de inicio y hora de fin distintas.' using errcode = '23514';
  when invalid_text_representation or invalid_datetime_format or datetime_field_overflow then
    raise exception 'Algún dato del turno no es válido.' using errcode = '22023';
end
$$;
comment on function production.save_kitchen(uuid, jsonb, jsonb, text) is
  'Guarda las partidas habilitadas y los turnos de un local en una transacción, con motivo. Pide production.manage_kitchen.';
revoke execute on function production.save_kitchen(uuid, jsonb, jsonb, text) from public;
grant execute on function production.save_kitchen(uuid, jsonb, jsonb, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 7. Las partidas que faltan en la lista del grupo (Anexo 2). Las que ya hay no se tocan.
-- ---------------------------------------------------------------------------
create function catalog.install_kitchen_stations(p_group_id uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into catalog.kitchen_stations (group_id, name)
  select p_group_id, n
    from unnest(array['Fría', 'Caliente', 'Parrilla', 'Pastas', 'Pastelería', 'Plonge', 'Depósito']) n
   where not exists (select 1 from catalog.kitchen_stations s where s.group_id = p_group_id and s.deleted_at is null
                        and catalog.list_key(s.name) = catalog.list_key(n))
$$;
comment on function catalog.install_kitchen_stations(uuid) is
  'Interna: suma a un grupo las partidas de una cocina que le falten. Se puede repetir.';
revoke execute on function catalog.install_kitchen_stations(uuid) from public;

-- Un grupo nuevo también nace con ellas (copia de la definición de 20261214120000, con la última línea).
create or replace function catalog.install_default_lists(p_group_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into catalog.kitchen_sectors (group_id, name)
  select p_group_id, n from unnest(array['Cocina caliente', 'Cocina fría', 'Pastelería']) n
   where not exists (select 1 from catalog.kitchen_sectors s where s.group_id = p_group_id and s.deleted_at is null
                        and catalog.list_key(s.name) = catalog.list_key(n));
  insert into catalog.kitchen_stations (group_id, name)
  select p_group_id, n from unnest(array['Pastas', 'Salsas', 'Parrilla']) n
   where not exists (select 1 from catalog.kitchen_stations s where s.group_id = p_group_id and s.deleted_at is null
                        and catalog.list_key(s.name) = catalog.list_key(n));
  insert into catalog.kitchen_equipment (group_id, name, capacity, capacity_label)
  select p_group_id, v.name, v.capacity, v.label
    from (values ('Pastera', 6, 'canastos'), ('Horno combi', 10, 'bandejas GN 1/1')) v (name, capacity, label)
   where not exists (select 1 from catalog.kitchen_equipment e where e.group_id = p_group_id and e.deleted_at is null
                        and catalog.list_key(e.name) = catalog.list_key(v.name));
  insert into catalog.practical_measures (group_id, name, content, content_unit_id)
  select p_group_id, v.name, v.content, u.id
    from (values ('Cucharón', 120, 'ml'), ('Taza', 240, 'ml'), ('Cucharada', 15, 'ml'), ('Cucharadita', 5, 'ml'),
                 ('Nido de pasta', 120, 'g')) v (name, content, unit)
    join catalog.units u on u.code = v.unit and u.deleted_at is null
   where not exists (select 1 from catalog.practical_measures m where m.group_id = p_group_id and m.deleted_at is null
                        and catalog.list_key(m.name) = catalog.list_key(v.name));
  -- Las partidas de la cocina (ADR-0100).
  perform catalog.install_kitchen_stations(p_group_id);
end
$$;

do $$
begin
  perform core.set_change_context('Partidas de la cocina (ADR-0100)', 'maintenance');
  perform catalog.install_kitchen_stations(id) from org.groups where deleted_at is null;
end
$$;
