-- Cocina y Producción, etapa C2 (A): las reglas. La tablet escribe por production.kitchen_record (solo la función de
-- servidor); el Jefe y el Chef resuelven alertas y apagan puntos con su sesión.

-- ---------------------------------------------------------------------------
-- 1. Plantillas iniciales: los 26 puntos de las planillas en papel
-- ---------------------------------------------------------------------------
create function production.install_checklists(p_group_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_list     record;
  v_item     jsonb;
  v_station  uuid;
  v_template uuid;
  v_pos      integer;
begin
  for v_list in select * from (values
    ('opening_general', null, '[
      {"l": "Personal: uniforme limpio, pelo recogido, sin joyas, uñas cortas, heridas cubiertas"},
      {"l": "Nadie trabaja con síntomas (vómitos, diarrea, fiebre); si hay, se avisa al chef"},
      {"l": "Lavamanos operativo: agua caliente, jabón y papel descartable"},
      {"l": "Gas: sin olor, llaves de paso abiertas según protocolo"},
      {"l": "Cámaras y heladeras a la temperatura indicada", "p": "fridge"},
      {"l": "Freezers a la temperatura indicada", "p": "freezer"},
      {"l": "Termómetros de sonda limpios y verificados en agua con hielo (0 °C ± 1)", "v": true},
      {"l": "Sanitizante a la concentración correcta (tirilla) en baldes y rociadores"},
      {"l": "Mise en place de ayer etiquetada (producto, elaboración, vencimiento, responsable) y en fecha"},
      {"l": "FIFO: sin producto vencido ni sin etiqueta"},
      {"l": "Alérgenos y sin TACC: separados, identificados y con utensilios propios"},
      {"l": "Productos de limpieza en su lugar, separados de los alimentos"},
      {"l": "Matafuegos con carga vigente y a mano; botiquín completo"}]'::jsonb),
    ('opening_station', 'Fría', '[
      {"l": "Heladera de la estación a la temperatura indicada", "p": "fridge"},
      {"l": "Verduras lavadas y desinfectadas"}]'::jsonb),
    ('opening_station', 'Caliente', '[
      {"l": "Baño María a la temperatura indicada antes de cargar", "p": "hot_holding"}]'::jsonb),
    ('opening_station', 'Parrilla', '[
      {"l": "Matafuego a mano junto a la parrilla"}]'::jsonb),
    ('opening_station', 'Pastas', '[
      {"l": "Cámara de pastas frescas a la temperatura indicada", "p": "fridge"}]'::jsonb),
    ('opening_station', 'Pastelería', '[
      {"l": "Cámara de postres y lácteos a la temperatura indicada", "p": "fridge"},
      {"l": "Huevo pasteurizado para lo que no se cocina"}]'::jsonb),
    ('closing', null, '[
      {"l": "Sobrantes etiquetados (fecha, hora, responsable) y guardados en frío, o descartados"},
      {"l": "Enfriados en curso: con sus lecturas anotadas, o pasados a un responsable con nombre"},
      {"l": "Cámaras y heladeras ordenadas, tapadas, sin cajas en el piso", "p": "fridge"},
      {"l": "Gas: llaves de paso cerradas"},
      {"l": "Parrilla y plancha: cenizas en recipiente metálico y brasas apagadas"},
      {"l": "Lotes del día: todos etiquetados o descartados con motivo (ninguno a medias)"}]'::jsonb)
  ) as x (kind, station, items) loop
    v_station := null;
    if v_list.station is not null then
      select id into v_station from catalog.kitchen_stations
       where group_id = p_group_id and catalog.list_key(name) = catalog.list_key(v_list.station) and deleted_at is null
       order by is_active desc, created_at limit 1;
      continue when v_station is null;
    end if;
    continue when exists (select 1 from production.checklist_templates t
                           where t.group_id = p_group_id and t.kind = v_list.kind::production.checklist_kind
                             and t.station_id is not distinct from v_station and t.deleted_at is null);
    insert into production.checklist_templates (group_id, kind, station_id, version)
    values (p_group_id, v_list.kind::production.checklist_kind, v_station, 1)
    returning id into v_template;
    v_pos := 0;
    for v_item in select * from jsonb_array_elements(v_list.items) loop
      v_pos := v_pos + 1;
      insert into production.checklist_template_items (group_id, template_id, position, label, parameter, asks_value)
      values (p_group_id, v_template, v_pos, v_item ->> 'l', (v_item ->> 'p')::production.parameter,
              v_item ? 'p' or coalesce((v_item ->> 'v')::boolean, false));
    end loop;
  end loop;
end
$$;
comment on function production.install_checklists(uuid) is 'Interna: las plantillas iniciales de un grupo.';
revoke execute on function production.install_checklists(uuid) from public;

-- Los grupos nuevos las reciben junto con sus listas del catálogo.
create function production.install_checklists_for_group()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform core.set_change_context('Checklists iniciales de cocina', 'maintenance');
  perform production.install_checklists(new.group_id);
  return null;
end
$$;
comment on function production.install_checklists_for_group() is 'Trigger: cuando un grupo recibe partidas, carga los checklists que le falten.';
revoke execute on function production.install_checklists_for_group() from public;
-- Al final de la transacción: para entonces están todas las partidas del grupo.
create constraint trigger install_checklists after insert on catalog.kitchen_stations
  deferrable initially deferred for each row
  execute function production.install_checklists_for_group();

select core.set_change_context('Checklists iniciales de cocina', 'maintenance');
select production.install_checklists(g.id) from org.groups g where g.deleted_at is null;

-- ---------------------------------------------------------------------------
-- 2. Cálculos
-- ---------------------------------------------------------------------------
create function production.reading_state(p_restaurant_id uuid, p_parameter production.parameter, p_value numeric)
returns table (state production.reading_state, limit_value numeric, warn_value numeric)
language sql
stable
security definer
set search_path = ''
as $$
  select case
           when t.parameter is null or t.direction not in ('min', 'max') then 'no_limit'
           when (t.direction = 'min' and p_value < t.limit_value)
             or (t.direction = 'max' and p_value > t.limit_value) then 'critical'
           when t.warn_value is not null and ((t.direction = 'min' and p_value <= t.warn_value)
             or (t.direction = 'max' and p_value >= t.warn_value)) then 'warn'
           else 'ok'
         end::production.reading_state,
         t.limit_value, t.warn_value
    from (select 1) one
    left join production.thresholds_internal(p_restaurant_id) t on t.parameter = p_parameter
$$;
comment on function production.reading_state(uuid, production.parameter, numeric) is
  'Interna: cómo da un valor contra las temperaturas del local. Sin parámetro: sin límite.';
revoke execute on function production.reading_state(uuid, production.parameter, numeric) from public;

-- La hora de un registro la pone la base. Única excepción: la carga tardía (se anotó en papel), con motivo, ni futura
-- ni de antes del día de cocina anterior.
create function production.measured_moment(p_restaurant_id uuid, p_args jsonb,
                                           out measured_at timestamptz, out late_reason text)
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_args ->> 'measured_at' is null then
    if nullif(btrim(coalesce(p_args ->> 'late_reason', '')), '') is not null then
      raise exception 'Falta la hora del papel.' using errcode = '22023';
    end if;
    measured_at := clock_timestamp();
    return;
  end if;
  measured_at := (p_args ->> 'measured_at')::timestamptz;
  late_reason := btrim(coalesce(p_args ->> 'late_reason', ''));
  if not core.is_meaningful_text(late_reason) then
    raise exception 'Contá por qué se carga tarde.' using errcode = '22023';
  end if;
  if measured_at > clock_timestamp() then
    raise exception 'La hora del papel no puede ser futura.' using errcode = '22023';
  end if;
  if production.kitchen_day(p_restaurant_id, measured_at) < production.kitchen_day(p_restaurant_id) - 1 then
    raise exception 'Solo se carga tarde lo de hoy o lo de ayer.' using errcode = '22023';
  end if;
end
$$;
comment on function production.measured_moment(uuid, jsonb) is 'Interna: la hora de un registro y, si es carga tardía, su motivo.';
revoke execute on function production.measured_moment(uuid, jsonb) from public;

create function production.open_alert(p_restaurant_id uuid, p_station_id uuid, p_kind production.alert_kind,
                                      p_title text, p_detail text, p_day date, p_reading_id uuid, p_run_id uuid,
                                      p_item_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id    uuid;
  v_group uuid;
begin
  select group_id into v_group from org.restaurants where id = p_restaurant_id;
  insert into production.alerts (group_id, restaurant_id, station_id, kind, title, detail, kitchen_day, reading_id, run_id, item_id)
  values (v_group, p_restaurant_id, p_station_id, p_kind, left(p_title, 200), left(p_detail, 500), p_day,
          p_reading_id, p_run_id, p_item_id)
  returning id into v_id;
  insert into production.alert_events (group_id, restaurant_id, alert_id, event, note)
  values (v_group, p_restaurant_id, v_id, 'opened', left(p_detail, 500));
end
$$;
comment on function production.open_alert(uuid, uuid, production.alert_kind, text, text, date, uuid, uuid, uuid) is
  'Interna: abre una alerta y su primer evento, en el día del registro que la origina.';
revoke execute on function production.open_alert(uuid, uuid, production.alert_kind, text, text, date, uuid, uuid, uuid) from public;

-- ---------------------------------------------------------------------------
-- 3. Lo que carga la tablet
-- ---------------------------------------------------------------------------
create function production.record_temperature(p_restaurant_id uuid, p_station_id uuid, p_args jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_group      uuid;
  v_kind       production.reading_kind := (p_args ->> 'kind')::production.reading_kind;
  v_category   text := nullif(p_args ->> 'food_category', '');
  v_value      numeric := round((p_args ->> 'value')::numeric, 2);
  v_action     text := nullif(btrim(coalesce(p_args ->> 'corrective_action', '')), '');
  v_subject    text := btrim(coalesce(p_args ->> 'subject', ''));
  v_supersedes uuid := nullif(p_args ->> 'supersedes_id', '')::uuid;
  v_why        text := nullif(btrim(coalesce(p_args ->> 'correction_reason', '')), '');
  v_request    uuid := nullif(p_args ->> 'request_id', '')::uuid;
  v_parameter  production.parameter;
  v_old        production.temperature_readings;
  v_state      record;
  v_at         timestamptz;
  v_late       text;
  v_day        date;
  v_alert      uuid;
  v_id         uuid;
  v_prior      production.reading_state;
begin
  if v_kind is null or v_value is null or length(v_subject) < 2 or v_request is null then
    raise exception 'Faltan datos de la lectura.' using errcode = '22023';
  end if;
  -- Un reintento (doble toque o red cortada) devuelve lo ya guardado.
  select id, state into v_id, v_prior from production.temperature_readings
   where restaurant_id = p_restaurant_id and request_id = v_request;
  if v_id is not null then
    return jsonb_build_object('result', 'ok', 'id', v_id, 'state', v_prior);
  end if;
  if v_kind <> 'cooking' then
    v_category := null;
  elsif v_category is null then
    raise exception 'Elegí el tipo de alimento.' using errcode = '22023';
  end if;
  v_parameter := case v_kind
    when 'cooking' then case v_category
      when 'poultry' then 'poultry_core' when 'ground_meat' then 'ground_meat_core' when 'pork' then 'pork_core'
      when 'fish' then 'fish_core' when 'egg' then 'egg_core' when 'filling' then 'filling_core' end
    else v_kind::text end::production.parameter;
  select * into v_state from production.reading_state(p_restaurant_id, v_parameter, v_value);
  if v_state.state = 'critical' and not core.is_meaningful_text(v_action) then
    raise exception 'La temperatura está fuera de rango: contá qué hiciste.' using errcode = '22023';
  end if;

  if v_supersedes is null then
    v_why := null;
    select m.measured_at, m.late_reason into v_at, v_late from production.measured_moment(p_restaurant_id, p_args) m;
    v_day := production.kitchen_day(p_restaurant_id, v_at);
  else
    -- Corregir no puede cambiar de qué medición se habla, ni de día.
    select * into v_old from production.temperature_readings
     where id = v_supersedes and restaurant_id = p_restaurant_id and station_id = p_station_id for update;
    if v_old.id is null or v_old.kind <> v_kind or v_old.food_category is distinct from v_category
       or v_old.subject <> v_subject then
      raise exception 'La corrección tiene que ser de la misma medición.' using errcode = '22023';
    end if;
    if exists (select 1 from production.temperature_readings r where r.supersedes_id = v_old.id) then
      return jsonb_build_object('result', 'changed');
    end if;
    if v_old.kitchen_day < production.kitchen_day(p_restaurant_id) - 1 then
      raise exception 'Solo se corrige lo de hoy o lo de ayer.' using errcode = '22023';
    end if;
    if not core.is_meaningful_text(v_why) then
      raise exception 'Contá por qué se corrige.' using errcode = '22023';
    end if;
    v_at := v_old.measured_at;
    v_late := v_old.late_reason;
    v_day := v_old.kitchen_day;
  end if;
  select group_id into v_group from org.restaurants where id = p_restaurant_id;

  insert into production.temperature_readings
    (group_id, restaurant_id, station_id, kind, food_category, subject, value, state, limit_value, warn_value,
     corrective_action, kitchen_day, measured_at, late_entry, late_reason, supersedes_id, correction_reason, request_id)
  values
    (v_group, p_restaurant_id, p_station_id, v_kind, v_category, v_subject, v_value, v_state.state,
     v_state.limit_value, v_state.warn_value, v_action, v_day, v_at, v_late is not null, v_late, v_supersedes,
     v_why, v_request)
  returning id into v_id;

  if v_supersedes is not null then
    select id into v_alert from production.alerts
     where reading_id = v_supersedes and resolved_at is null and deleted_at is null for update;
  end if;
  if v_alert is not null then
    -- La alerta sigue abierta (la cierra el jefe) y queda anotado que se corrigió.
    update production.alerts set reading_id = v_id where id = v_alert;
    insert into production.alert_events (group_id, restaurant_id, alert_id, event, note)
    values (v_group, p_restaurant_id, v_alert, 'corrected',
            left('Lectura corregida a ' || replace(v_value::text, '.', ',') || ' °C: ' || v_why, 500));
  elsif v_state.state = 'critical' then
    perform production.open_alert(p_restaurant_id, p_station_id, 'temperature',
      'Temperatura fuera de rango: ' || v_subject || ' a ' || replace(v_value::text, '.', ',') || ' °C',
      'Se hizo: ' || v_action, v_day, v_id, null, null);
  end if;
  return jsonb_build_object('result', 'ok', 'id', v_id, 'state', v_state.state);
end
$$;
comment on function production.record_temperature(uuid, uuid, jsonb) is
  'Interna: guarda o corrige una lectura. Una crítica sin acción correctiva no se guarda; con ella, abre la alerta.';
revoke execute on function production.record_temperature(uuid, uuid, jsonb) from public;

-- Abre (o devuelve) el checklist de un turno, de hoy o de ayer (lo que quedó en papel).
-- Los generales son del Jefe de cocina (quien resuelve alertas).
create function production.start_checklist(p_user_id uuid, p_restaurant_id uuid, p_station_id uuid, p_args jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_rest     org.restaurants;
  v_kind     production.checklist_kind := (p_args ->> 'kind')::production.checklist_kind;
  v_shift    uuid := (p_args ->> 'shift_id')::uuid;
  v_today    date := production.kitchen_day(p_restaurant_id);
  v_day      date := coalesce((p_args ->> 'kitchen_day')::date, production.kitchen_day(p_restaurant_id));
  v_station  uuid;
  v_template uuid;
  v_run      uuid;
begin
  select * into v_rest from org.restaurants where id = p_restaurant_id;
  v_station := case when v_kind = 'opening_station' then p_station_id end;
  if v_kind <> 'opening_station' and not core.user_has_permission_for_scope(
       p_user_id, 'production.resolve_alerts', 'restaurant', v_rest.group_id, v_rest.brand_id, v_rest.id) then
    return core.deny('production.start_checklist', 'Ese checklist lo completa el jefe de cocina.', p_user_id,
                     jsonb_build_object('kind', v_kind), v_rest.group_id, v_rest.brand_id, v_rest.id);
  end if;
  if not exists (select 1 from production.restaurant_shifts s
                  where s.id = v_shift and s.restaurant_id = p_restaurant_id and s.is_active and s.deleted_at is null) then
    raise exception 'Elegí el turno.' using errcode = '22023';
  end if;
  if v_day not in (v_today, v_today - 1) then
    raise exception 'Solo se carga lo de hoy o lo de ayer.' using errcode = '22023';
  end if;
  select id into v_template from production.checklist_templates
   where group_id = v_rest.group_id and kind = v_kind and station_id is not distinct from v_station
     and is_current and deleted_at is null;
  if v_template is null then
    raise exception 'Esa partida no tiene checklist.' using errcode = '22023';
  end if;
  -- Si otra tablet lo abrió recién, no se duplica.
  insert into production.checklist_runs (group_id, restaurant_id, template_id, kind, station_id, shift_id, kitchen_day)
  values (v_rest.group_id, p_restaurant_id, v_template, v_kind, v_station, v_shift, v_day)
  on conflict do nothing
  returning id into v_run;
  if v_run is null then
    select id into v_run from production.checklist_runs
     where restaurant_id = p_restaurant_id and kitchen_day = v_day and shift_id = v_shift and kind = v_kind
       and station_id is not distinct from v_station and deleted_at is null;
  end if;
  return jsonb_build_object('result', 'ok', 'run_id', v_run);
end
$$;
comment on function production.start_checklist(uuid, uuid, uuid, jsonb) is 'Interna: abre el checklist de un turno.';
revoke execute on function production.start_checklist(uuid, uuid, uuid, jsonb) from public;

-- El checklist sobre el que se puede escribir desde esa tablet (vacío si no puede).
create function production.writable_run(p_user_id uuid, p_restaurant_id uuid, p_station_id uuid, p_run_id uuid)
returns production.checklist_runs
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_run  production.checklist_runs;
  v_rest org.restaurants;
begin
  select * into v_run from production.checklist_runs
   where id = p_run_id and restaurant_id = p_restaurant_id and deleted_at is null for update;
  select * into v_rest from org.restaurants where id = p_restaurant_id;
  if v_run.id is null
     or (v_run.kind = 'opening_station' and v_run.station_id is distinct from p_station_id)
     or (v_run.kind <> 'opening_station' and not core.user_has_permission_for_scope(
           p_user_id, 'production.resolve_alerts', 'restaurant', v_rest.group_id, v_rest.brand_id, v_rest.id)) then
    return null;
  end if;
  return v_run;
end
$$;
comment on function production.writable_run(uuid, uuid, uuid, uuid) is 'Interna: valida que la tablet y la persona escriban en ese checklist.';
revoke execute on function production.writable_run(uuid, uuid, uuid, uuid) from public;

create function production.item_enabled(p_restaurant_id uuid, p_item_key uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select x.is_enabled from production.restaurant_checklist_items x
                    where x.restaurant_id = p_restaurant_id and x.item_key = p_item_key and x.deleted_at is null), true)
$$;
comment on function production.item_enabled(uuid, uuid) is 'Interna: si el local controla ese punto.';
revoke execute on function production.item_enabled(uuid, uuid) from public;

create function production.answer_checklist(p_user_id uuid, p_restaurant_id uuid, p_station_id uuid, p_args jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_run      production.checklist_runs;
  v_item     production.checklist_template_items;
  v_result   production.answer_result := (p_args ->> 'result')::production.answer_result;
  v_value    numeric := round(nullif(p_args ->> 'value', '')::numeric, 2);
  v_note     text := nullif(btrim(coalesce(p_args ->> 'note', '')), '');
  v_why      text := nullif(btrim(coalesce(p_args ->> 'correction_reason', '')), '');
  v_request  uuid := nullif(p_args ->> 'request_id', '')::uuid;
  v_expected uuid := nullif(p_args ->> 'supersedes_id', '')::uuid;
  v_today    date := production.kitchen_day(p_restaurant_id);
  v_prev     uuid;
  v_state    production.reading_state;
  v_limit    numeric;
  v_warn     numeric;
  v_at       timestamptz;
  v_late     text;
  v_alert    uuid;
  v_id       uuid;
begin
  v_run := production.writable_run(p_user_id, p_restaurant_id, p_station_id, (p_args ->> 'run_id')::uuid);
  if v_run.id is null then
    return core.deny('production.answer_checklist', 'No podés completar ese checklist desde acá.', p_user_id,
                     jsonb_build_object('run_id', p_args ->> 'run_id'), null, null, p_restaurant_id);
  end if;
  if v_request is null then
    raise exception 'Faltan datos de la respuesta.' using errcode = '22023';
  end if;
  select id into v_id from production.checklist_answers
   where restaurant_id = p_restaurant_id and request_id = v_request;
  if v_id is not null then
    return jsonb_build_object('result', 'ok', 'id', v_id);
  end if;
  if v_run.closed_at is not null then
    raise exception 'El checklist ya está cerrado y no se cambia.' using errcode = '23514';
  end if;
  if v_run.kitchen_day < v_today - 1 then
    raise exception 'Solo se carga lo de hoy o lo de ayer.' using errcode = '22023';
  end if;
  select * into v_item from production.checklist_template_items
   where id = (p_args ->> 'item_id')::uuid and template_id = v_run.template_id and deleted_at is null;
  if v_item.id is null or v_result is null or not production.item_enabled(p_restaurant_id, v_item.item_key) then
    raise exception 'Ese punto no está en este checklist.' using errcode = '22023';
  end if;
  if v_result <> 'ok' and not core.is_meaningful_text(v_note) then
    raise exception '%', case when v_result = 'fail' then 'Contá qué hiciste.' else 'Contá por qué no aplica.' end
      using errcode = '22023';
  end if;
  if v_result = 'na' and v_value is not null then
    raise exception 'Si anotás un valor, el punto aplica: marcá bien o mal.' using errcode = '22023';
  end if;
  if v_item.asks_value and v_result <> 'na' and v_value is null then
    raise exception 'Anotá el valor.' using errcode = '22023';
  end if;
  if v_item.parameter is not null and v_value is not null then
    select s.state, s.limit_value, s.warn_value into v_state, v_limit, v_warn
      from production.reading_state(p_restaurant_id, v_item.parameter, v_value) s;
    if v_state = 'critical' and v_result = 'ok' then
      raise exception 'Con ese valor el punto está mal: marcalo así y contá qué hiciste.' using errcode = '22023';
    end if;
  end if;

  select a.id into v_prev from production.checklist_answers a
   where a.run_id = v_run.id and a.item_id = v_item.id
     and not exists (select 1 from production.checklist_answers n where n.supersedes_id = a.id);
  -- La tablet dice qué respuesta está viendo: si otra la cambió, no la pisa.
  if v_prev is distinct from v_expected then
    return jsonb_build_object('result', 'changed');
  end if;
  if v_prev is null then
    v_why := null;
  elsif not core.is_meaningful_text(v_why) then
    raise exception 'Contá por qué se corrige.' using errcode = '22023';
  end if;
  select m.measured_at, m.late_reason into v_at, v_late from production.measured_moment(p_restaurant_id, p_args) m;
  if production.kitchen_day(p_restaurant_id, v_at) <> v_run.kitchen_day then
    raise exception 'La hora no es del día de este checklist: cargala como tardía, con la hora del papel.'
      using errcode = '22023';
  end if;

  insert into production.checklist_answers
    (group_id, restaurant_id, run_id, item_id, result, value, note, measured_at, late_entry, late_reason,
     supersedes_id, correction_reason, state, limit_value, warn_value, request_id)
  values
    (v_run.group_id, p_restaurant_id, v_run.id, v_item.id, v_result, v_value, v_note, v_at, v_late is not null,
     v_late, v_prev, v_why, v_state, v_limit, v_warn, v_request)
  returning id into v_id;

  select id into v_alert from production.alerts
   where run_id = v_run.id and item_id = v_item.id and resolved_at is null and deleted_at is null for update;
  if v_alert is not null then
    insert into production.alert_events (group_id, restaurant_id, alert_id, event, note)
    values (v_run.group_id, p_restaurant_id, v_alert, 'corrected', left('Respuesta corregida: ' || v_why, 500));
  elsif v_result = 'fail' then
    perform production.open_alert(p_restaurant_id, v_run.station_id, 'checklist_fail',
      'Checklist: ' || v_item.label, 'Se hizo: ' || v_note, v_run.kitchen_day, null, v_run.id, v_item.id);
  end if;
  return jsonb_build_object('result', 'ok', 'id', v_id);
end
$$;
comment on function production.answer_checklist(uuid, uuid, uuid, jsonb) is
  'Interna: responde o corrige un punto de un checklist abierto. «Mal» y «no aplica» piden texto.';
revoke execute on function production.answer_checklist(uuid, uuid, uuid, jsonb) from public;

create function production.close_checklist(p_user_id uuid, p_restaurant_id uuid, p_station_id uuid, p_args jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_run     production.checklist_runs;
  v_missing integer;
begin
  v_run := production.writable_run(p_user_id, p_restaurant_id, p_station_id, (p_args ->> 'run_id')::uuid);
  if v_run.id is null then
    return core.deny('production.close_checklist', 'No podés cerrar ese checklist desde acá.', p_user_id,
                     jsonb_build_object('run_id', p_args ->> 'run_id'), null, null, p_restaurant_id);
  end if;
  if v_run.closed_at is not null then
    return jsonb_build_object('result', 'ok');
  end if;
  select count(*) into v_missing from production.checklist_template_items i
   where i.template_id = v_run.template_id and i.deleted_at is null
     and production.item_enabled(p_restaurant_id, i.item_key)
     and not exists (select 1 from production.checklist_answers a where a.run_id = v_run.id and a.item_id = i.id);
  if v_missing > 0 then
    return jsonb_build_object('result', 'incomplete', 'missing', v_missing);
  end if;
  update production.checklist_runs set closed_at = clock_timestamp(), closed_by = core.current_actor_id()
   where id = v_run.id;
  return jsonb_build_object('result', 'ok');
end
$$;
comment on function production.close_checklist(uuid, uuid, uuid, jsonb) is 'Interna: cierra un checklist si no le falta ningún punto.';
revoke execute on function production.close_checklist(uuid, uuid, uuid, jsonb) from public;

create function production.kitchen_record(p_device_hash text, p_session_hash text, p_action text,
                                          p_args jsonb default '{}'::jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_gate jsonb;
  v_d    production.devices;
  v_user uuid;
begin
  -- La puerta valida tablet, partida, sesión y que la persona siga pudiendo cargar.
  v_gate := production.kitchen_gate('touch', p_device_hash, jsonb_build_object('session_hash', p_session_hash));
  if v_gate ->> 'result' <> 'ok' then
    return v_gate;
  end if;
  select * into v_d from production.devices where token_hash = p_device_hash and deleted_at is null;
  select user_id into v_user from production.device_sessions
   where token_hash = p_session_hash and device_id = v_d.id and ended_at is null;
  perform production.enter_kitchen_context(v_user);
  perform core.set_change_context('Carga de cocina desde la tablet', 'edge_function');

  if p_action = 'temperature' then
    return production.record_temperature(v_d.restaurant_id, v_d.station_id, p_args);
  elsif p_action = 'start_checklist' then
    return production.start_checklist(v_user, v_d.restaurant_id, v_d.station_id, p_args);
  elsif p_action = 'answer' then
    return production.answer_checklist(v_user, v_d.restaurant_id, v_d.station_id, p_args);
  elsif p_action = 'close_checklist' then
    return production.close_checklist(v_user, v_d.restaurant_id, v_d.station_id, p_args);
  end if;
  return jsonb_build_object('result', 'unknown_action');
end
$$;
comment on function production.kitchen_record(text, text, text, jsonb) is
  'Lo que carga la tablet: temperature, start_checklist, answer y close_checklist. Solo la ejecuta la función de servidor.';
revoke execute on function production.kitchen_record(text, text, text, jsonb) from public, anon, authenticated;
grant execute on function production.kitchen_record(text, text, text, jsonb) to service_role;

-- ---------------------------------------------------------------------------
-- 4. Lo que hacen el Jefe de cocina y el Chef con su sesión
-- ---------------------------------------------------------------------------
create function production.resolve_alert(p_alert_id uuid, p_resolution text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_a production.alerts;
begin
  select * into v_a from production.alerts where id = p_alert_id and deleted_at is null for update;
  if v_a.id is null or not core.has_permission('production.resolve_alerts', v_a.restaurant_id) then
    return core.deny('production.resolve_alert', 'No tenés permiso para resolver esa alerta.', null,
                     jsonb_build_object('alert_id', p_alert_id), v_a.group_id, null, v_a.restaurant_id);
  end if;
  if not core.is_meaningful_text(p_resolution) then
    raise exception 'Contá qué se hizo.' using errcode = '22023';
  end if;
  if v_a.resolved_at is not null then
    raise exception 'La alerta ya estaba resuelta.' using errcode = '23514';
  end if;
  perform core.set_change_context(p_resolution, 'manual');
  update production.alerts set resolved_at = now(), resolved_by = core.current_actor_id(), resolution = btrim(p_resolution)
   where id = v_a.id;
  insert into production.alert_events (group_id, restaurant_id, alert_id, event, note)
  values (v_a.group_id, v_a.restaurant_id, v_a.id, 'resolved', btrim(p_resolution));
  return jsonb_build_object('result', 'applied', 'message', 'Alerta resuelta.');
end
$$;
comment on function production.resolve_alert(uuid, text) is 'Resuelve una alerta diciendo qué se hizo. Pide production.resolve_alerts.';
revoke execute on function production.resolve_alert(uuid, text) from public;
grant execute on function production.resolve_alert(uuid, text) to authenticated;

create function production.set_checklist_item(p_restaurant_id uuid, p_item_key uuid, p_enabled boolean, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_rest org.restaurants;
begin
  select * into v_rest from org.restaurants where id = p_restaurant_id and deleted_at is null for no key update;
  if v_rest.id is null or not core.has_permission('production.toggle_items', p_restaurant_id) then
    return core.deny('production.set_checklist_item', 'No tenés permiso para cambiar el checklist de ese local.', null,
                     jsonb_build_object('restaurant_id', p_restaurant_id), v_rest.group_id, v_rest.brand_id, v_rest.id);
  end if;
  if not core.is_meaningful_text(p_reason) then
    raise exception 'Escribí el motivo del cambio.' using errcode = '22023';
  end if;
  if p_enabled is null or not exists (select 1 from production.checklist_template_items i
                                       where i.group_id = v_rest.group_id and i.item_key = p_item_key
                                         and i.deleted_at is null) then
    raise exception 'Ese punto no existe.' using errcode = '22023';
  end if;
  perform core.set_change_context(p_reason, 'manual');
  update production.restaurant_checklist_items set is_enabled = p_enabled
   where restaurant_id = v_rest.id and item_key = p_item_key and deleted_at is null;
  if not found then
    insert into production.restaurant_checklist_items (group_id, restaurant_id, item_key, is_enabled)
    values (v_rest.group_id, v_rest.id, p_item_key, p_enabled);
  end if;
  return jsonb_build_object('result', 'applied', 'message', 'Checklist del local actualizado.');
end
$$;
comment on function production.set_checklist_item(uuid, uuid, boolean, text) is
  'Prende o apaga un punto en un local, con motivo. Pide production.toggle_items.';
revoke execute on function production.set_checklist_item(uuid, uuid, boolean, text) from public;
grant execute on function production.set_checklist_item(uuid, uuid, boolean, text) to authenticated;

-- Editar una plantilla crea una versión nueva: lo ya completado queda como estaba.
create function production.save_checklist_template(p_template_id uuid, p_items jsonb, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_t    production.checklist_templates;
  v_item jsonb;
  v_id   uuid;
  v_pos  integer := 0;
begin
  select * into v_t from production.checklist_templates where id = p_template_id and deleted_at is null for update;
  if v_t.id is null or not core.has_permission_in_group('production.manage_templates', v_t.group_id) then
    return core.deny('production.save_checklist_template', 'No tenés permiso para editar esa plantilla.', null,
                     jsonb_build_object('template_id', p_template_id), v_t.group_id, null, null);
  end if;
  if not core.is_meaningful_text(p_reason) then
    raise exception 'Escribí el motivo del cambio.' using errcode = '22023';
  end if;
  if not v_t.is_current then
    raise exception 'Esa versión ya no es la que se usa: recargá la pantalla.' using errcode = '40001';
  end if;
  if jsonb_typeof(p_items) is distinct from 'array' or jsonb_array_length(p_items) not between 1 and 60 then
    raise exception 'La plantilla lleva entre 1 y 60 puntos.' using errcode = '22023';
  end if;
  perform core.set_change_context(p_reason, 'manual');
  update production.checklist_templates set is_current = false where id = v_t.id;
  insert into production.checklist_templates (group_id, kind, station_id, version)
  values (v_t.group_id, v_t.kind, v_t.station_id, v_t.version + 1)
  returning id into v_id;
  for v_item in select * from jsonb_array_elements(p_items) loop
    perform org.check_keys(v_item, array['item_key', 'label', 'parameter', 'asks_value']);
    v_pos := v_pos + 1;
    -- Contra un límite solo van las temperaturas con mínimo o máximo.
    if nullif(v_item ->> 'parameter', '') is not null and not exists (
         select 1 from production.safety_defaults d
          where d.parameter = (v_item ->> 'parameter')::production.parameter and d.direction in ('min', 'max')
            and d.parameter::text not like 'cooling%') then
      raise exception 'Esa temperatura no sirve para un punto de checklist.' using errcode = '22023';
    end if;
    -- Un punto conserva su identidad (y lo apagado en cada local) solo si venía de la versión anterior.
    insert into production.checklist_template_items (group_id, template_id, item_key, position, label, parameter, asks_value)
    values (v_t.group_id, v_id,
            coalesce((select i.item_key from production.checklist_template_items i
                       where i.template_id = v_t.id and i.item_key = nullif(v_item ->> 'item_key', '')::uuid),
                     gen_random_uuid()),
            v_pos, btrim(v_item ->> 'label'), nullif(v_item ->> 'parameter', '')::production.parameter,
            nullif(v_item ->> 'parameter', '') is not null or coalesce((v_item ->> 'asks_value')::boolean, false));
  end loop;
  return jsonb_build_object('result', 'applied', 'id', v_id, 'message', 'Plantilla guardada como versión nueva.');
end
$$;
comment on function production.save_checklist_template(uuid, jsonb, text) is
  'Guarda una versión nueva de una plantilla. Pide production.manage_templates en todo el grupo: las plantillas son de todas las marcas.';
revoke execute on function production.save_checklist_template(uuid, jsonb, text) from public;
grant execute on function production.save_checklist_template(uuid, jsonb, text) to authenticated;
