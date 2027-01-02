-- Cocina 3A: lo que la tablet necesita de la base. Días por turno y la lectura para la tablet.

alter table production.restaurant_shifts
  add column weekdays smallint[] not null default '{1,2,3,4,5,6,7}'
  constraint restaurant_shifts_weekdays_check
    check (cardinality(weekdays) between 1 and 7 and weekdays <@ array[1, 2, 3, 4, 5, 6, 7]::smallint[]);
comment on column production.restaurant_shifts.weekdays is 'Días en que se trabaja ese turno: 1 lunes a 7 domingo.';

-- Cambiar días, horas o reactivar un turno no genera avisos de lo que vencía antes del cambio.
alter table production.restaurant_shifts add column schedule_changed_at timestamptz;
comment on column production.restaurant_shifts.schedule_changed_at is 'Desde cuándo rige el horario actual del turno.';
create function production.mark_schedule_change()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if (new.weekdays, new.starts_at, new.ends_at, new.is_active)
     is distinct from (old.weekdays, old.starts_at, old.ends_at, old.is_active) then
    new.schedule_changed_at := now();
  end if;
  return new;
end
$$;
comment on function production.mark_schedule_change() is 'Anota cuándo cambió el horario de un turno.';
revoke execute on function production.mark_schedule_change() from public;
create trigger mark_schedule_change before update on production.restaurant_shifts
  for each row execute function production.mark_schedule_change();

-- ---------------------------------------------------------------------------
-- La lectura de la tablet. Sin costos ni fórmulas. Solo la ejecuta la función de servidor.
-- ---------------------------------------------------------------------------
create function production.kitchen_view(p_device_hash text, p_session_hash text, p_view text,
                                        p_args jsonb default '{}'::jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_gate  jsonb;
  v_d     production.devices;
  v_rest  org.restaurants;
  v_user  uuid;
  v_chief boolean;
  v_day   date;
  v_run   production.checklist_runs;
  v_base  jsonb;
begin
  v_gate := production.kitchen_gate('touch', p_device_hash, jsonb_build_object('session_hash', p_session_hash));
  if v_gate ->> 'result' <> 'ok' then
    return v_gate;
  end if;
  select * into v_d from production.devices where token_hash = p_device_hash and deleted_at is null;
  select * into v_rest from org.restaurants where id = v_d.restaurant_id;
  select user_id into v_user from production.device_sessions
   where token_hash = p_session_hash and device_id = v_d.id and ended_at is null;
  v_chief := core.user_has_permission_for_scope(v_user, 'production.resolve_alerts', 'restaurant',
                                                v_rest.group_id, v_rest.brand_id, v_rest.id);
  v_day := production.kitchen_day(v_rest.id);
  v_base := v_gate || jsonb_build_object('kitchen_day', v_day, 'time_zone', v_rest.time_zone, 'chief', v_chief,
    'thresholds', (select coalesce(jsonb_agg(jsonb_build_object('parameter', t.parameter, 'direction', t.direction,
        'limit_value', t.limit_value, 'warn_value', t.warn_value, 'unit', t.unit,
        'pending_validation', t.pending_validation)), '[]'::jsonb) from production.thresholds_internal(v_rest.id) t));

  if p_view = 'home' then
    return v_base || jsonb_build_object(
      -- Los turnos del día y, por cada uno, los checklists que esta persona puede completar.
      'shifts', (select coalesce(jsonb_agg(jsonb_build_object('id', h.id, 'name', h.name,
            'starts_at', to_char(h.starts_at, 'HH24:MI'), 'ends_at', to_char(h.ends_at, 'HH24:MI'),
            'checklists', (select coalesce(jsonb_agg(jsonb_build_object('kind', t.kind, 'run_id', c.id,
                 'closed', c.closed_at is not null,
                 'total', (select count(*) from production.checklist_template_items i
                            where i.template_id = coalesce(c.template_id, t.id) and i.deleted_at is null
                              and production.item_enabled(v_rest.id, i.item_key)),
                 'answered', (select count(distinct a.item_id) from production.checklist_answers a
                              join production.checklist_template_items i on i.id = a.item_id
                             where a.run_id = c.id and production.item_enabled(v_rest.id, i.item_key)))
                 order by t.kind), '[]'::jsonb)
               from production.checklist_templates t
               left join production.checklist_runs c on c.restaurant_id = v_rest.id and c.kitchen_day = v_day
                and c.shift_id = h.id and c.kind = t.kind and c.station_id is not distinct from t.station_id
                and c.deleted_at is null
              where t.group_id = v_rest.group_id and t.is_current and t.deleted_at is null
                and (t.station_id = v_d.station_id or (t.station_id is null and v_chief))))
            order by h.starts_at), '[]'::jsonb)
          from production.restaurant_shifts h
         where h.restaurant_id = v_rest.id and h.is_active and h.deleted_at is null
           and extract(isodow from v_day)::smallint = any (h.weekdays)),
      'batches', (select coalesce(jsonb_agg(x order by x ->> 'lot_number'), '[]'::jsonb)
                    from production.open_batches_json(v_rest.id, v_d.station_id) x),
      'alerts', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'title', a.title, 'created_at', a.created_at)
                          order by a.created_at desc), '[]'::jsonb)
                   from (select * from production.alerts a
                          where a.restaurant_id = v_rest.id and a.resolved_at is null and a.deleted_at is null
                            and (a.station_id = v_d.station_id or (a.station_id is null and v_chief))
                          order by a.created_at desc limit 20) a));

  elsif p_view = 'checklist' then
    v_run := production.writable_run(v_user, v_rest.id, v_d.station_id, (p_args ->> 'run_id')::uuid);
    if v_run.id is null then
      return jsonb_build_object('result', 'denied');
    end if;
    return v_base || jsonb_build_object('run_id', v_run.id, 'kind', v_run.kind, 'run_day', v_run.kitchen_day,
      'closed', v_run.closed_at is not null,
      'items', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'label', i.label, 'asks_value', i.asks_value,
            'parameter', i.parameter,
            'answer', (select jsonb_build_object('id', a.id, 'result', a.result, 'value', a.value, 'note', a.note)
                         from production.checklist_answers a
                        where a.run_id = v_run.id and a.item_id = i.id
                          and not exists (select 1 from production.checklist_answers n where n.supersedes_id = a.id)))
            order by i.position), '[]'::jsonb)
          from production.checklist_template_items i
         where i.template_id = v_run.template_id and i.deleted_at is null
           and production.item_enabled(v_rest.id, i.item_key)));

  elsif p_view = 'batches' then
    return v_base || jsonb_build_object(
      'recipes', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'name', r.name,
            'food_category', v.food_safety_category, 'shelf_life_hours', v.shelf_life_hours,
            'unit', u.code, 'mine', r.station_id is not distinct from v_d.station_id)
            order by (r.station_id is not distinct from v_d.station_id) desc, r.name), '[]'::jsonb)
          from recipes.recipes r
          join recipes.recipe_versions v on v.recipe_id = r.id and v.status = 'published' and v.deleted_at is null
          join catalog.units u on u.id = v.yield_unit_id
         where r.group_id = v_rest.group_id and r.recipe_type <> 'dish' and r.is_active and r.deleted_at is null
           and (r.scope_type = 'group' or (r.scope_type = 'brand' and r.brand_id = v_rest.brand_id)
                or r.restaurant_id = v_rest.id)),
      'batches', (select coalesce(jsonb_agg(x order by x ->> 'lot_number'), '[]'::jsonb)
                    from production.open_batches_json(v_rest.id, v_d.station_id) x),
      'readings', (select coalesce(jsonb_agg(jsonb_build_object('id', q.id, 'kind', q.kind, 'subject', q.subject,
            'value', q.value, 'state', q.state, 'measured_at', q.measured_at, 'food_category', q.food_category,
            'batch_id', q.batch_id) order by q.measured_at desc), '[]'::jsonb)
          from (select * from production.temperature_readings q
                 where q.restaurant_id = v_rest.id and q.station_id = v_d.station_id and q.kitchen_day = v_day
                   and not exists (select 1 from production.temperature_readings n where n.supersedes_id = q.id)
                 order by q.measured_at desc limit 20) q));
  end if;
  return jsonb_build_object('result', 'unknown_action');
end
$$;
comment on function production.kitchen_view(text, text, text, jsonb) is
  'Lo que ve la tablet (home, checklist y batches). Solo la ejecuta la función de servidor.';
revoke execute on function production.kitchen_view(text, text, text, jsonb) from public, anon, authenticated;
grant execute on function production.kitchen_view(text, text, text, jsonb) to service_role;

-- Los lotes abiertos de la partida, con lo que les falta y la próxima lectura.
create function production.open_batches_json(p_restaurant_id uuid, p_station_id uuid)
returns setof jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('id', b.id, 'lot_number', b.lot_number, 'product_name', b.product_name,
      'quantity', b.quantity, 'unit', u.code, 'status', b.status, 'needs_cooking', b.needs_cooking,
      'food_category', b.food_category, 'cooling_waived', b.cooling_waived_reason is not null,
      'deviation_pending', b.deviation_pending, 'missing', to_jsonb(production.batch_missing(b.id)),
      'created_at', b.created_at,
      'cooling', (select coalesce(jsonb_agg(jsonb_build_object('stage', c.stage, 'value', c.value, 'state', c.state,
                     'measured_at', c.measured_at, 'overdue', c.overdue) order by c.stage), '[]'::jsonb)
                    from production.cooling_logs c where c.batch_id = b.id and c.attempt = b.cooling_attempt),
      -- Vence la de las 2 h mientras no esté; después, la de las 6 h. Las dos cuentan desde el inicio.
      'next_due', (select s.measured_at + (select t.limit_value from production.thresholds_internal(b.restaurant_id) t
                      where t.parameter = case when exists (select 1 from production.cooling_logs x
                              where x.batch_id = b.id and x.attempt = b.cooling_attempt and x.stage = 'stage1')
                            then 'cooling_stage2_hours' else 'cooling_stage1_hours' end::production.parameter)
                      * interval '1 hour'
                     from production.cooling_logs s
                    where s.batch_id = b.id and s.attempt = b.cooling_attempt and s.stage = 'start'
                      and not exists (select 1 from production.cooling_logs y
                                       where y.batch_id = b.id and y.attempt = b.cooling_attempt and y.stage = 'stage2')))
    from production.batches b
    join catalog.units u on u.id = b.unit_id
   where b.restaurant_id = p_restaurant_id and b.station_id = p_station_id
     and b.status in ('in_progress', 'complete') and b.deleted_at is null
$$;
comment on function production.open_batches_json(uuid, uuid) is 'Interna: los lotes abiertos de una partida.';
revoke execute on function production.open_batches_json(uuid, uuid) from public;

-- ---------------------------------------------------------------------------
-- Días por turno: al guardar la cocina y al avisar lo pendiente.
-- ---------------------------------------------------------------------------
create or replace function production.save_kitchen(p_restaurant_id uuid, p_stations jsonb, p_shifts jsonb, p_reason text)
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
  v_days    smallint[];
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
    -- Una partida dada de baja en la lista del grupo no se vuelve a habilitar.
    if v_enabled
       and not exists (select 1 from catalog.kitchen_stations s where s.id = v_station and s.is_active)
       and not exists (select 1 from production.restaurant_stations x
                        where x.restaurant_id = v_rest.id and x.station_id = v_station and x.is_enabled and x.deleted_at is null) then
      raise exception 'Esa partida está dada de baja en la lista del grupo.' using errcode = '22023';
    end if;
    update production.restaurant_stations set is_enabled = v_enabled
     where restaurant_id = v_rest.id and station_id = v_station and deleted_at is null;
    if not found then
      insert into production.restaurant_stations (group_id, restaurant_id, station_id, is_enabled)
      values (v_rest.group_id, v_rest.id, v_station, v_enabled);
    end if;
  end loop;

  for v_item in select * from jsonb_array_elements(coalesce(p_shifts, '[]')) loop
    perform org.check_keys(v_item, array['id', 'name', 'starts_at', 'ends_at', 'active', 'remove', 'days']);
    v_id := nullif(v_item ->> 'id', '')::uuid;
    if v_id is not null and not exists (select 1 from production.restaurant_shifts s
                                         where s.id = v_id and s.restaurant_id = v_rest.id and s.deleted_at is null) then
      raise exception 'Ese turno no es de este local.' using errcode = '22023';
    end if;
    -- Sin «days», el turno queda como estaba (o, si es nuevo, todos los días).
    v_days := case when v_item ? 'days' then
      array(select distinct d::smallint from jsonb_array_elements_text(v_item -> 'days') d order by 1) end;
    if coalesce((v_item ->> 'remove')::boolean, false) then
      update production.restaurant_shifts set deleted_at = now() where id = v_id;
    elsif v_id is null then
      insert into production.restaurant_shifts (group_id, restaurant_id, name, starts_at, ends_at, is_active, weekdays)
      values (v_rest.group_id, v_rest.id, btrim(v_item ->> 'name'), (v_item ->> 'starts_at')::time,
              (v_item ->> 'ends_at')::time, coalesce((v_item ->> 'active')::boolean, true),
              coalesce(v_days, '{1,2,3,4,5,6,7}'));
    else
      update production.restaurant_shifts
         set name = btrim(v_item ->> 'name'), starts_at = (v_item ->> 'starts_at')::time,
             ends_at = (v_item ->> 'ends_at')::time, is_active = coalesce((v_item ->> 'active')::boolean, true),
             weekdays = coalesce(v_days, weekdays)
       where id = v_id;
    end if;
  end loop;
  return jsonb_build_object('result', 'applied', 'message', 'Cocina guardada.');
exception
  when unique_violation then
    raise exception 'Ya hay un turno con ese nombre en el local.' using errcode = '23505';
  when not_null_violation or check_violation then
    raise exception 'Cada turno necesita nombre, hora de inicio y hora de fin distintas, y al menos un día.' using errcode = '23514';
  when invalid_text_representation or invalid_datetime_format or datetime_field_overflow then
    raise exception 'Algún dato del turno no es válido.' using errcode = '22023';
end
$$;

create or replace function production.check_pending(p_now timestamptz default now())
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r record;
  v_day date;
begin
  perform core.set_change_context('Control de pendientes de cocina', 'maintenance');

  -- Recordatorio del enfriado (a los 90 minutos, si no está la lectura de las 2 h).
  for r in
    select b.*, c.measured_at as started from production.batches b
      join production.cooling_logs c on c.batch_id = b.id and c.attempt = b.cooling_attempt and c.stage = 'start'
     where b.status = 'in_progress' and b.cooling_waived_reason is null and b.reminded_attempt < b.cooling_attempt
       and not b.deviation_pending
       and not exists (select 1 from production.cooling_logs x
                        where x.batch_id = b.id and x.attempt = b.cooling_attempt and x.stage = 'stage1')
       and p_now >= c.measured_at + (select t.limit_value from production.thresholds_internal(b.restaurant_id) t
                                      where t.parameter = 'cooling_reminder') * interval '1 minute'
  loop
    insert into core.notifications (recipient_user_id, group_id, kind, title, body, link)
    select u.user_id, r.group_id, 'kitchen_alert',
           left('Falta medir: ' || r.product_name || ' (' || r.lot_number || ')', 200),
           'Se acerca la hora de la lectura de las 2 h del enfriado.', null
      from production.alert_recipients(r.restaurant_id) u;
    update production.batches set reminded_attempt = r.cooling_attempt where id = r.id;
  end loop;

  -- Lecturas vencidas.
  for r in
    select b.id, b.product_name, b.lot_number, b.cooling_attempt, s.stage
      from production.batches b
      join production.cooling_logs c on c.batch_id = b.id and c.attempt = b.cooling_attempt and c.stage = 'start'
     cross join (values ('stage1'::production.cooling_stage, 'cooling_stage1_hours'::production.parameter),
                        ('stage2', 'cooling_stage2_hours')) s (stage, parameter)
     where b.status = 'in_progress' and b.cooling_waived_reason is null and not b.deviation_pending
       and not exists (select 1 from production.cooling_logs x
                        where x.batch_id = b.id and x.attempt = b.cooling_attempt and x.stage = s.stage)
       and p_now > c.measured_at + (select t.limit_value from production.thresholds_internal(b.restaurant_id) t
                                     where t.parameter = s.parameter) * interval '1 hour'
  loop
    perform production.open_batch_alert(r.id, 'overdue_reading',
      'Enfriado sin lectura: ' || r.product_name || ' (' || r.lot_number || ')',
      'Pasó la hora de la lectura de las ' || case r.stage when 'stage1' then '2' else '6' end || ' h.',
      'overdue:' || r.id || ':' || r.cooling_attempt || ':' || r.stage);
  end loop;

  -- Checklists sin cerrar al fin de su ventana, en los locales que ya usan la cocina (tienen tablet).
  for r in
    with places as (
      select t.id, t.group_id, t.time_zone, production.kitchen_day(t.id, p_now) as today
        from org.restaurants t
       where t.status = 'active' and t.deleted_at is null
    ), expected as (
      select p.id as restaurant_id, p.group_id, d.day, h.id as shift_id, h.name as shift_name, k.kind, k.station_id, coalesce(h.schedule_changed_at, h.created_at) as shift_created,
             -- La apertura vence 15 minutos antes del turno; el cierre, una hora después (cocina-plan).
             ((d.day + case when k.kind = 'closing' then h.ends_at else h.starts_at end)
              + case when k.kind = 'closing' and h.ends_at < h.starts_at then interval '1 day' else interval '0' end
              + case when k.kind = 'closing' then interval '1 hour' else interval '-15 minutes' end)
             at time zone p.time_zone as due_at
        from places p
       cross join lateral (values (p.today), (p.today - 1)) d (day)
        join production.restaurant_shifts h on h.restaurant_id = p.id and h.is_active and h.deleted_at is null
         and extract(isodow from d.day)::smallint = any (h.weekdays)
       cross join lateral (
         select 'opening_general'::production.checklist_kind as kind, null::uuid as station_id
         union all select 'closing', null
         union all select 'opening_station', s.station_id from production.restaurant_stations s
          where s.restaurant_id = p.id and s.is_enabled and s.deleted_at is null
            and exists (select 1 from production.checklist_templates t
                         where t.group_id = p.group_id and t.kind = 'opening_station' and t.station_id = s.station_id
                           and t.is_current and t.deleted_at is null)) k
    )
    select e.* from expected e
     -- Solo lo vencido en las últimas 12 horas: activar un local no llena la bandeja de atrasos.
     where p_now > e.due_at and p_now < e.due_at + interval '12 hours'
       and e.shift_created <= e.due_at
       and exists (select 1 from production.devices d
                    where d.restaurant_id = e.restaurant_id and d.deleted_at is null and d.created_at <= e.due_at)
       and not exists (select 1 from production.checklist_runs c
                        where c.restaurant_id = e.restaurant_id and c.kitchen_day = e.day and c.shift_id = e.shift_id
                          and c.kind = e.kind and c.station_id is not distinct from e.station_id
                          and c.closed_at is not null and c.deleted_at is null)
  loop
    perform production.open_pending_alert(r.restaurant_id, r.station_id, 'incomplete_checklist',
      'Checklist sin completar: ' || case r.kind when 'closing' then 'cierre' when 'opening_general' then 'apertura general'
         else 'apertura de ' || (select name from catalog.kitchen_stations where id = r.station_id) end
        || ' (' || r.shift_name || ')',
      r.day, 'checklist:' || r.restaurant_id || ':' || r.day || ':' || r.shift_id || ':' || r.kind || ':' || coalesce(r.station_id::text, ''));
  end loop;

  -- Pendientes del día: a las 03 del local, los lotes de ayer sin etiqueta ni descarte.
  for r in
    select b.restaurant_id, b.kitchen_day, count(*) as open_count
      from production.batches b
      join org.restaurants t on t.id = b.restaurant_id
     where b.status in ('in_progress', 'complete') and b.deleted_at is null
       and b.kitchen_day < (p_now at time zone t.time_zone - interval '3 hours')::date
     group by 1, 2
  loop
    perform production.open_pending_alert(r.restaurant_id, null, 'pending_batches',
      'Lotes sin terminar: ' || r.open_count, r.kitchen_day, 'pending:' || r.restaurant_id || ':' || r.kitchen_day);
  end loop;
end
$$;
