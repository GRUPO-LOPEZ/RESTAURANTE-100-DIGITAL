-- Cocina 2B: las reglas de los lotes, el enfriado, las etiquetas, los avisos y la tarea programada.
-- Decisiones de Joaco (2026-12-30 y 31, ADR-0106): la cocción se exige según el alimento; todo lo cocido se enfría,
-- salvo que el jefe lo exceptúe con motivo; un enfriado fuera de rango lo decide el jefe.

-- ---------------------------------------------------------------------------
-- 1. La regla de Soy: qué le falta a un lote
-- ---------------------------------------------------------------------------
create function production.batch_missing(p_batch_id uuid)
returns text[]
language sql
stable
security definer
set search_path = ''
as $$
  select array_remove(array[
    case when b.needs_cooking and not exists (
      select 1 from production.temperature_readings r
       where r.batch_id = b.id and r.kind = 'cooking' and r.state in ('ok', 'warn')
         and not exists (select 1 from production.temperature_readings n where n.supersedes_id = r.id))
      then 'cooking' end,
    case when cooled and not exists (select 1 from production.cooling_logs c
      where c.batch_id = b.id and c.attempt = b.cooling_attempt and c.stage = 'start') then 'cooling_start' end,
    case when cooled and not exists (select 1 from production.cooling_logs c
      where c.batch_id = b.id and c.attempt = b.cooling_attempt and c.stage = 'stage1') then 'cooling_stage1' end,
    case when cooled and not exists (select 1 from production.cooling_logs c
      where c.batch_id = b.id and c.attempt = b.cooling_attempt and c.stage = 'stage2') then 'cooling_stage2' end,
    case when b.deviation_pending then 'decision' end,
    case when b.shelf_life_hours is null then 'shelf_life' end
  ], null)
    from production.batches b
   cross join lateral (select b.needs_cooking and b.cooling_waived_reason is null) as x (cooled)
   where b.id = p_batch_id
$$;
comment on function production.batch_missing(uuid) is
  'Interna: los registros que le faltan a un lote. Con alguno, no se puede etiquetar.';
revoke execute on function production.batch_missing(uuid) from public;

create function production.refresh_batch(p_batch_id uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  update production.batches b
     set status = case when cardinality(production.batch_missing(b.id)) = 0 then 'complete' else 'in_progress' end::production.batch_status
   where b.id = p_batch_id and b.status in ('in_progress', 'complete')
$$;
comment on function production.refresh_batch(uuid) is 'Interna: pone en curso o completo según lo que falte.';
revoke execute on function production.refresh_batch(uuid) from public;

-- El lote abierto de esta tablet (vacío si no es de su local y partida, o ya terminó).
create function production.open_batch(p_restaurant_id uuid, p_station_id uuid, p_batch_id uuid)
returns production.batches
language plpgsql
security definer
set search_path = ''
as $$
declare
  v production.batches;
begin
  select * into v from production.batches
   where id = p_batch_id and restaurant_id = p_restaurant_id and station_id = p_station_id
     and status in ('in_progress', 'complete') and deleted_at is null
     for update;
  return v;
end
$$;
comment on function production.open_batch(uuid, uuid, uuid) is 'Interna: el lote sobre el que puede escribir una tablet.';
revoke execute on function production.open_batch(uuid, uuid, uuid) from public;

-- ---------------------------------------------------------------------------
-- 2. Lo que carga la tablet
-- ---------------------------------------------------------------------------
create function production.start_batch(p_restaurant_id uuid, p_station_id uuid, p_args jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_rest     org.restaurants;
  v_recipe   recipes.recipes;
  v_version  recipes.recipe_versions;
  v_quantity numeric := (p_args ->> 'quantity')::numeric;
  v_request  uuid := nullif(p_args ->> 'request_id', '')::uuid;
  v_batch    production.batches;
  v_code     text;
begin
  if v_request is null or v_quantity is null or v_quantity <= 0 then
    raise exception 'Faltan datos del lote.' using errcode = '22023';
  end if;
  select * into v_batch from production.batches where restaurant_id = p_restaurant_id and request_id = v_request;
  if v_batch.id is not null then
    return jsonb_build_object('result', 'ok', 'batch_id', v_batch.id, 'lot_number', v_batch.lot_number);
  end if;
  select * into v_rest from org.restaurants where id = p_restaurant_id;
  -- Una preparación del grupo, de la marca del local o del local.
  select * into v_recipe from recipes.recipes r
   where r.id = (p_args ->> 'recipe_id')::uuid and r.group_id = v_rest.group_id and r.recipe_type <> 'dish'
     and r.is_active and r.deleted_at is null
     and (r.scope_type = 'group' or (r.scope_type = 'brand' and r.brand_id = v_rest.brand_id)
          or r.restaurant_id = v_rest.id);
  select * into v_version from recipes.recipe_versions
   where recipe_id = v_recipe.id and status = 'published' and deleted_at is null;
  if v_version.id is null then
    raise exception 'Elegí una preparación publicada.' using errcode = '22023';
  end if;
  v_code := catalog.next_code(v_rest.group_id, 'LOTE-' || upper(left(md5(v_rest.id::text), 18)) || '-', 6);
  insert into production.batches
    (group_id, restaurant_id, station_id, recipe_id, recipe_version_id, lot_number, product_name, quantity, unit_id,
     food_category, shelf_life_hours, needs_cooking, kitchen_day, request_id)
  values
    (v_rest.group_id, v_rest.id, p_station_id, v_recipe.id, v_version.id,
     'L-' || lpad((regexp_match(v_code, '([0-9]+)$'))[1], 6, '0'), v_recipe.name, v_quantity, v_version.yield_unit_id,
     v_version.food_safety_category::text, v_version.shelf_life_hours,
     -- Sin tipo de alimento cargado, se exige (denegar por defecto).
     coalesce(v_version.food_safety_category::text, '') not in ('vegetable', 'other'),
     production.kitchen_day(v_rest.id), v_request)
  returning * into v_batch;
  perform production.refresh_batch(v_batch.id);
  return jsonb_build_object('result', 'ok', 'batch_id', v_batch.id, 'lot_number', v_batch.lot_number);
end
$$;
comment on function production.start_batch(uuid, uuid, jsonb) is 'Interna: abre un lote de una preparación publicada.';
revoke execute on function production.start_batch(uuid, uuid, jsonb) from public;

create function production.record_cooling(p_restaurant_id uuid, p_station_id uuid, p_args jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_batch   production.batches;
  v_stage   production.cooling_stage := (p_args ->> 'stage')::production.cooling_stage;
  v_value   numeric := round((p_args ->> 'value')::numeric, 2);
  v_note    text := nullif(btrim(coalesce(p_args ->> 'note', '')), '');
  v_request uuid := nullif(p_args ->> 'request_id', '')::uuid;
  v_start   production.cooling_logs;
  v_state   record;
  v_at      timestamptz;
  v_late    text;
  v_due     timestamptz;
  v_hours   numeric;
  v_overdue boolean;
  v_slow    boolean := false;
  v_cooked  timestamptz;
  v_id      uuid;
  c_max_wait constant interval := interval '2 hours';
begin
  if v_stage is null or v_value is null or v_request is null then
    raise exception 'Faltan datos de la lectura.' using errcode = '22023';
  end if;
  select id into v_id from production.cooling_logs where restaurant_id = p_restaurant_id and request_id = v_request;
  if v_id is not null then
    return jsonb_build_object('result', 'ok', 'id', v_id);
  end if;
  v_batch := production.open_batch(p_restaurant_id, p_station_id, (p_args ->> 'batch_id')::uuid);
  if v_batch.id is null or not v_batch.needs_cooking or v_batch.cooling_waived_reason is not null then
    raise exception 'Ese lote no tiene un enfriado en curso.' using errcode = '22023';
  end if;
  if v_batch.deviation_pending then
    raise exception 'El enfriado salió mal: primero decide el jefe de cocina.' using errcode = '23514';
  end if;
  if 'cooking' = any (production.batch_missing(v_batch.id)) then
    raise exception 'Primero cargá la temperatura de cocción.' using errcode = '23514';
  end if;
  if exists (select 1 from production.cooling_logs c
              where c.batch_id = v_batch.id and c.attempt = v_batch.cooling_attempt and c.stage = v_stage) then
    return jsonb_build_object('result', 'changed');
  end if;
  select * into v_start from production.cooling_logs
   where batch_id = v_batch.id and attempt = v_batch.cooling_attempt and stage = 'start';
  -- La última vez que se cocinó o recalentó bien: de ahí corre el plazo para empezar a enfriar.
  select max(r.measured_at) into v_cooked from production.temperature_readings r
   where r.batch_id = v_batch.id and r.state in ('ok', 'warn')
     and not exists (select 1 from production.temperature_readings n where n.supersedes_id = r.id);
  if v_stage <> 'start' and v_start.id is null then
    raise exception 'Primero cargá el inicio del enfriado.' using errcode = '23514';
  end if;
  if v_stage = 'stage2' and not exists (select 1 from production.cooling_logs c
       where c.batch_id = v_batch.id and c.attempt = v_batch.cooling_attempt and c.stage = 'stage1') then
    raise exception 'Primero cargá la lectura de las 2 h.' using errcode = '23514';
  end if;
  select m.measured_at, m.late_reason into v_at, v_late from production.measured_moment(p_restaurant_id, p_args) m;
  if v_stage = 'start' then
    if v_at < v_cooked then
      raise exception 'La hora es anterior a la cocción.' using errcode = '22023';
    end if;
    v_slow := v_at > v_cooked + c_max_wait;
  else
    if v_at < (select max(c.measured_at) from production.cooling_logs c
                where c.batch_id = v_batch.id and c.attempt = v_batch.cooling_attempt) then
      raise exception 'La hora es anterior a la lectura de antes.' using errcode = '22023';
    end if;
    select t.limit_value into v_hours from production.thresholds_internal(p_restaurant_id) t
     where t.parameter = case v_stage when 'stage1' then 'cooling_stage1_hours' else 'cooling_stage2_hours' end::production.parameter;
    v_due := v_start.measured_at + v_hours * interval '1 hour';
  end if;
  v_overdue := coalesce(v_at > v_due, false);
  select * into v_state from production.reading_state(p_restaurant_id,
    case v_stage when 'start' then 'cooling_start' when 'stage1' then 'cooling_stage1' else 'cooling_stage2' end::production.parameter,
    v_value);
  if v_state.state = 'critical' and not core.is_meaningful_text(v_note) then
    raise exception 'La temperatura está fuera de rango: contá qué hiciste.' using errcode = '22023';
  end if;

  insert into production.cooling_logs
    (group_id, restaurant_id, batch_id, attempt, stage, value, state, limit_value, due_at, overdue, note, measured_at,
     late_entry, late_reason, request_id)
  values
    (v_batch.group_id, p_restaurant_id, v_batch.id, v_batch.cooling_attempt, v_stage, v_value, v_state.state,
     v_state.limit_value, v_due, v_overdue, v_note, v_at, v_late is not null, v_late, v_request)
  returning id into v_id;

  -- Decide el jefe: fuera de rango, la de las 2 h tarde o el inicio más de 2 h después de cocinar. La de las 6 h
  -- tarde pero bien solo avisa (decisiones de Joaco, 2026-12-31).
  if v_state.state = 'critical' or v_slow or (v_overdue and v_stage = 'stage1') then
    update production.batches set deviation_pending = true where id = v_batch.id;
  end if;
  if v_state.state = 'critical' or v_overdue or v_slow then
    perform production.open_batch_alert(v_batch.id, 'cooling',
      'Enfriado ' || case when v_state.state = 'critical' then 'fuera de rango: ' when v_slow then 'empezado tarde: ' else 'medido tarde: ' end
        || v_batch.product_name || ' (' || v_batch.lot_number || ')',
      replace(v_value::text, '.', ',') || ' °C' || coalesce('. Se hizo: ' || v_note, ''),
      'cooling:' || v_batch.id || ':' || v_batch.cooling_attempt || ':' || v_stage);
  end if;
  perform production.refresh_batch(v_batch.id);
  return jsonb_build_object('result', 'ok', 'id', v_id, 'state', v_state.state, 'overdue', v_overdue);
end
$$;
comment on function production.record_cooling(uuid, uuid, jsonb) is
  'Interna: una lectura de enfriado. El vencimiento lo calcula la base; fuera de rango pide la decisión del jefe.';
revoke execute on function production.record_cooling(uuid, uuid, jsonb) from public;

create function production.print_label(p_user_id uuid, p_restaurant_id uuid, p_station_id uuid, p_args jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_rest    org.restaurants;
  v_batch   production.batches;
  v_missing text[];
  v_made    timestamptz;
  v_name    text;
  v_copy    integer;
  v_request uuid := nullif(p_args ->> 'request_id', '')::uuid;
  v_label   production.labels;
begin
  select * into v_rest from org.restaurants where id = p_restaurant_id;
  if not core.user_has_permission_for_scope(p_user_id, 'production.print_labels', 'restaurant', v_rest.group_id,
                                            v_rest.brand_id, v_rest.id) then
    return core.deny('production.print_label', 'No tenés permiso para imprimir etiquetas.', p_user_id,
                     jsonb_build_object('batch_id', p_args ->> 'batch_id'), v_rest.group_id, v_rest.brand_id, v_rest.id);
  end if;
  -- Se puede reimprimir un lote ya etiquetado.
  select * into v_batch from production.batches
   where id = (p_args ->> 'batch_id')::uuid and restaurant_id = p_restaurant_id and station_id = p_station_id
     and status <> 'discarded' and deleted_at is null for update;
  if v_batch.id is null then
    raise exception 'Ese lote no está en esta partida.' using errcode = '22023';
  end if;
  if v_request is null then
    raise exception 'Faltan datos de la etiqueta.' using errcode = '22023';
  end if;
  select * into v_label from production.labels where restaurant_id = p_restaurant_id and request_id = v_request;
  if v_batch.status <> 'labeled' then
    v_missing := production.batch_missing(v_batch.id);
    if cardinality(v_missing) > 0 then
      return jsonb_build_object('result', 'missing', 'missing', to_jsonb(v_missing));
    end if;
  end if;
  -- Elaborado: la primera cocción válida; sin cocción, cuando se abrió el lote.
  select coalesce(min(r.measured_at), v_batch.created_at) into v_made
    from production.temperature_readings r where r.batch_id = v_batch.id and r.kind = 'cooking' and r.state <> 'critical';
  select first_name || ' ' || left(last_name, 1) || '.' into v_name from core.user_profiles
   where id = v_batch.created_by;
  if v_made + v_batch.shelf_life_hours * interval '1 hour' <= clock_timestamp() then
    return jsonb_build_object('result', 'missing', 'missing', jsonb_build_array('expired'));
  end if;
  if v_label.id is not null then
    v_copy := v_label.copy_number;
  else
    select coalesce(max(copy_number), 0) + 1 into v_copy from production.labels where batch_id = v_batch.id;
    insert into production.labels (group_id, restaurant_id, batch_id, copy_number, made_at, expires_at, made_by_name, request_id)
    values (v_batch.group_id, p_restaurant_id, v_batch.id, v_copy, v_made,
            v_made + v_batch.shelf_life_hours * interval '1 hour', coalesce(v_name, '—'), v_request);
  end if;
  update production.batches set status = 'labeled', closed_at = coalesce(closed_at, clock_timestamp())
   where id = v_batch.id;
  return jsonb_build_object('result', 'ok', 'lot_number', v_batch.lot_number, 'product', v_batch.product_name,
                            'quantity', v_batch.quantity, 'made_at', v_made,
                            'expires_at', v_made + v_batch.shelf_life_hours * interval '1 hour',
                            'made_by', coalesce(v_name, '—'), 'copy', v_copy);
end
$$;
comment on function production.print_label(uuid, uuid, uuid, jsonb) is
  'Interna: la etiqueta termina el lote. Si falta algún registro, no se crea.';
revoke execute on function production.print_label(uuid, uuid, uuid, jsonb) from public;

create function production.discard_batch(p_restaurant_id uuid, p_station_id uuid, p_args jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_batch  production.batches;
  v_reason production.discard_reason := (p_args ->> 'reason')::production.discard_reason;
  v_note   text := nullif(btrim(coalesce(p_args ->> 'note', '')), '');
begin
  v_batch := production.open_batch(p_restaurant_id, p_station_id, (p_args ->> 'batch_id')::uuid);
  if v_batch.id is null then
    raise exception 'Ese lote no está abierto en esta partida.' using errcode = '22023';
  end if;
  if v_reason is null or (v_reason = 'other' and not core.is_meaningful_text(v_note)) then
    raise exception 'Contá por qué se descarta.' using errcode = '22023';
  end if;
  update production.batches
     set status = 'discarded', discard_reason = v_reason, discard_note = v_note, deviation_pending = false,
         closed_at = clock_timestamp()
   where id = v_batch.id;
  perform production.open_batch_alert(v_batch.id, 'batch_discarded',
    'Lote descartado: ' || v_batch.product_name || ' (' || v_batch.lot_number || ')', v_note, 'discard:' || v_batch.id);
  return jsonb_build_object('result', 'ok');
end
$$;
comment on function production.discard_batch(uuid, uuid, jsonb) is 'Interna: descartar también termina el lote, con motivo y aviso.';
revoke execute on function production.discard_batch(uuid, uuid, jsonb) from public;

-- ---------------------------------------------------------------------------
-- 3. Alertas de lotes y avisos (campana, mail y cola del celular)
-- ---------------------------------------------------------------------------
create function production.open_batch_alert(p_batch_id uuid, p_kind production.alert_kind, p_title text,
                                            p_detail text, p_dedup text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_b  production.batches;
  v_id uuid;
begin
  select * into v_b from production.batches where id = p_batch_id;
  insert into production.alerts (group_id, restaurant_id, station_id, kind, title, detail, kitchen_day, batch_id, dedup_key)
  values (v_b.group_id, v_b.restaurant_id, v_b.station_id, p_kind, left(p_title, 200), left(p_detail, 500),
          v_b.kitchen_day, v_b.id, p_dedup)
  on conflict (dedup_key) do nothing
  returning id into v_id;
  if v_id is not null then
    insert into production.alert_events (group_id, restaurant_id, alert_id, event, note)
    values (v_b.group_id, v_b.restaurant_id, v_id, 'opened', left(p_detail, 500));
  end if;
end
$$;
comment on function production.open_batch_alert(uuid, production.alert_kind, text, text, text) is
  'Interna: abre una alerta de un lote, una sola vez.';
revoke execute on function production.open_batch_alert(uuid, production.alert_kind, text, text, text) from public;

-- El Jefe de cocina y el Chef que alcanzan ese local.
create function production.alert_recipients(p_restaurant_id uuid)
returns table (user_id uuid, email text)
language sql
stable
security definer
set search_path = ''
as $$
  select distinct p.id, p.email
    from org.restaurants r
    join core.user_role_assignments a on a.group_id = r.group_id and a.deleted_at is null
     and a.valid_from <= now() and (a.valid_until is null or a.valid_until > now())
    join core.roles o on o.id = a.role_id and o.code in ('head_chef', 'executive_chef')
    join core.user_profiles p on p.id = a.user_id and p.status = 'active' and p.deleted_at is null
   where r.id = p_restaurant_id
     and core.user_has_permission_for_scope(p.id, 'production.resolve_alerts', 'restaurant', r.group_id, r.brand_id, r.id)
$$;
comment on function production.alert_recipients(uuid) is 'Interna: a quiénes avisa una alerta de cocina.';
revoke execute on function production.alert_recipients(uuid) from public;

create function production.notify_alert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_place text;
  u       record;
begin
  select name into v_place from org.restaurants where id = new.restaurant_id;
  insert into production.push_queue (alert_id, subscription_id, user_id)
  select new.id, s.id, s.user_id from production.alert_recipients(new.restaurant_id) x
    join production.push_subscriptions s on s.user_id = x.user_id and s.deleted_at is null;
  for u in select * from production.alert_recipients(new.restaurant_id) loop
    insert into core.notifications (recipient_user_id, group_id, kind, title, body, link)
    values (u.user_id, new.group_id, 'kitchen_alert', left(v_place || ': ' || new.title, 200), new.detail, null);
    continue when (select count(*) from purchasing.outbound_messages m
                     join production.alerts a on a.id = m.source_id and a.restaurant_id = new.restaurant_id
                    where m.source_table = 'kitchen_notices' and m.target = u.email
                      and m.created_at > now() - interval '1 hour') >= 10;
    insert into purchasing.outbound_messages (group_id, channel, target, subject, body, source_table, source_id)
    values (new.group_id, 'email', u.email, left(v_place || ': ' || new.title, 200),
            left(v_place || E'\n\n' || new.title || coalesce(E'\n' || new.detail, ''), 8000),
            'kitchen_notices', new.id);
  end loop;
  -- Lo de cocina no espera a la corrida de cada 10 minutos.
  perform purchasing.trigger_dispatch();
  return null;
end
$$;
comment on function production.notify_alert() is 'Trigger: toda alerta nueva sale por campana y mail, y queda en la cola del celular.';
revoke execute on function production.notify_alert() from public;
create trigger notify_alert after insert on production.alerts for each row execute function production.notify_alert();

-- ---------------------------------------------------------------------------
-- 4. Lo que hacen el Jefe de cocina y el Chef con su sesión
-- ---------------------------------------------------------------------------
create function production.decide_batch(p_batch_id uuid, p_decision text, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_b production.batches;
begin
  select * into v_b from production.batches where id = p_batch_id and deleted_at is null for update;
  if v_b.id is null or not core.has_permission('production.resolve_alerts', v_b.restaurant_id) then
    return core.deny('production.decide_batch', 'No tenés permiso para decidir sobre ese lote.', null,
                     jsonb_build_object('batch_id', p_batch_id), v_b.group_id, null, v_b.restaurant_id);
  end if;
  if not core.is_meaningful_text(p_reason) then
    raise exception 'Escribí el motivo.' using errcode = '22023';
  end if;
  if v_b.status not in ('in_progress', 'complete') then
    raise exception 'El lote ya está terminado.' using errcode = '23514';
  end if;
  perform core.set_change_context(p_reason, 'manual');
  if p_decision = 'waive_cooling' and v_b.needs_cooking and not v_b.deviation_pending
     and v_b.cooling_waived_reason is null
     and not exists (select 1 from production.cooling_logs c where c.batch_id = v_b.id) then
    -- Se sirve en el momento: no se enfría.
    update production.batches set cooling_waived_reason = btrim(p_reason) where id = v_b.id;
  elsif p_decision = 'use' and v_b.deviation_pending then
    update production.batches set deviation_pending = false, released_with_deviation = true where id = v_b.id;
  elsif p_decision = 'cool_again' and v_b.deviation_pending then
    update production.batches set deviation_pending = false, cooling_attempt = cooling_attempt + 1 where id = v_b.id;
  elsif p_decision = 'discard' then
    update production.batches
       set status = 'discarded',
           discard_reason = case when v_b.deviation_pending then 'cooling' else 'other' end::production.discard_reason,
           discard_note = btrim(p_reason), deviation_pending = false, closed_at = clock_timestamp()
     where id = v_b.id;
    perform production.open_batch_alert(v_b.id, 'batch_discarded',
      'Lote descartado: ' || v_b.product_name || ' (' || v_b.lot_number || ')', btrim(p_reason), 'discard:' || v_b.id);
  else
    raise exception 'Esa decisión no corresponde a este lote.' using errcode = '22023';
  end if;
  perform production.refresh_batch(v_b.id);
  return jsonb_build_object('result', 'applied', 'message', 'Decisión guardada.');
end
$$;
comment on function production.decide_batch(uuid, text, text) is
  'waive_cooling (no se enfría), use, cool_again o discard, con motivo. Pide production.resolve_alerts.';
revoke execute on function production.decide_batch(uuid, text, text) from public;
grant execute on function production.decide_batch(uuid, text, text) to authenticated;

create function production.save_push_subscription(p_endpoint text, p_p256dh text, p_auth text, p_remove boolean default false)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid;
begin
  select id into v_user from core.user_profiles where id = core.current_actor_id();
  if v_user is null or not core.current_session_ok()
     or not core.has_permission_anywhere('production.resolve_alerts') then
    return core.deny('production.save_push_subscription', 'Tu sesión no puede activar avisos.', v_user);
  end if;
  perform core.set_change_context('Avisos al celular', 'manual');
  if p_remove then
    update production.push_subscriptions set deleted_at = now() where endpoint = p_endpoint and user_id = v_user;
  else
    -- El mismo celular que pasa a otra persona es una suscripción nueva: lo pendiente de la anterior no le llega.
    update production.push_queue q set deleted_at = now()
      from production.push_subscriptions s
     where s.id = q.subscription_id and s.endpoint = p_endpoint and s.deleted_at is null and q.sent_at is null
       and q.deleted_at is null;
    update production.push_subscriptions set deleted_at = now() where endpoint = p_endpoint and deleted_at is null;
    if (select count(*) from production.push_subscriptions where user_id = v_user and deleted_at is null) >= 10 then
      raise exception 'Ya tenés avisos activados en 10 equipos: quitá alguno.' using errcode = '23514';
    end if;
    insert into production.push_subscriptions (user_id, endpoint, p256dh, auth_secret)
    values (v_user, p_endpoint, p_p256dh, p_auth);
  end if;
  return jsonb_build_object('result', 'applied');
end
$$;
comment on function production.save_push_subscription(text, text, text, boolean) is 'Activa o quita los avisos de este celular.';
revoke execute on function production.save_push_subscription(text, text, text, boolean) from public;
grant execute on function production.save_push_subscription(text, text, text, boolean) to authenticated;

-- ---------------------------------------------------------------------------
-- 5. La tarea de cada 5 minutos. No repite: cada aviso tiene su clave.
-- ---------------------------------------------------------------------------
create function production.check_pending(p_now timestamptz default now())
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
      select p.id as restaurant_id, p.group_id, d.day, h.id as shift_id, h.name as shift_name, k.kind, k.station_id, h.created_at as shift_created,
             -- La apertura vence 15 minutos antes del turno; el cierre, una hora después (cocina-plan).
             ((d.day + case when k.kind = 'closing' then h.ends_at else h.starts_at end)
              + case when k.kind = 'closing' and h.ends_at < h.starts_at then interval '1 day' else interval '0' end
              + case when k.kind = 'closing' then interval '1 hour' else interval '-15 minutes' end)
             at time zone p.time_zone as due_at
        from places p
       cross join lateral (values (p.today), (p.today - 1)) d (day)
        join production.restaurant_shifts h on h.restaurant_id = p.id and h.is_active and h.deleted_at is null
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
comment on function production.check_pending(timestamptz) is
  'Cada 5 minutos: recordatorios y lecturas vencidas de enfriados, checklists sin completar y lotes sin terminar.';
revoke execute on function production.check_pending(timestamptz) from public;

create function production.open_pending_alert(p_restaurant_id uuid, p_station_id uuid, p_kind production.alert_kind,
                                              p_title text, p_day date, p_dedup text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_group uuid;
  v_id    uuid;
begin
  select group_id into v_group from org.restaurants where id = p_restaurant_id;
  insert into production.alerts (group_id, restaurant_id, station_id, kind, title, kitchen_day, dedup_key)
  values (v_group, p_restaurant_id, p_station_id, p_kind, left(p_title, 200), p_day, p_dedup)
  on conflict (dedup_key) do nothing
  returning id into v_id;
  if v_id is not null then
    insert into production.alert_events (group_id, restaurant_id, alert_id, event)
    values (v_group, p_restaurant_id, v_id, 'opened');
  end if;
end
$$;
comment on function production.open_pending_alert(uuid, uuid, production.alert_kind, text, date, text) is
  'Interna: abre una alerta de la tarea programada, una sola vez.';
revoke execute on function production.open_pending_alert(uuid, uuid, production.alert_kind, text, date, text) from public;

select cron.schedule('grupo-lf-cocina-pendientes', '*/5 * * * *', 'select production.check_pending()');
insert into ops.scheduled_tasks (code, name, cron_jobname, every_seconds, grace_seconds, source, sort_order)
values ('cocina-pendientes', 'Pendientes y vencimientos de cocina', 'grupo-lf-cocina-pendientes', 300, 900, 'cron', 210);


-- ---------------------------------------------------------------------------
-- 6. Los mails de cocina salen por la cola de siempre, desde la cuenta del local
-- ---------------------------------------------------------------------------
alter table purchasing.outbound_messages drop constraint outbound_messages_source_table_check;
alter table purchasing.outbound_messages add constraint outbound_messages_source_table_check check (
  source_table in ('purchase_orders', 'payments', 'payment_orders', 'price_lists', 'menu_alert_digests',
                   'menu_weekly_reports', 'menu_invoice_drift_notices', 'sales_notices', 'menu_monthly_reports',
                   'menu_cover_notices', 'system_health_notices', 'kitchen_notices', 'kitchen_notices', 'kitchen_notices', 'kitchen_notices', 'kitchen_notices'));

drop index purchasing.outbound_messages_ready_idx;
create index outbound_messages_ready_idx on purchasing.outbound_messages (next_attempt_at)
  where status = 'queued' and deleted_at is null and channel = 'email'
    and source_table in ('price_lists', 'menu_alert_digests', 'menu_weekly_reports', 'menu_invoice_drift_notices',
                         'sales_notices', 'menu_monthly_reports', 'menu_cover_notices', 'system_health_notices', 'kitchen_notices');

create or replace function purchasing.dispatchable(p_source_table text, p_channel purchasing.channel)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p_channel = 'email'
         and p_source_table in ('price_lists', 'menu_alert_digests', 'menu_weekly_reports', 'menu_invoice_drift_notices',
                                'sales_notices', 'menu_monthly_reports', 'menu_cover_notices', 'system_health_notices', 'kitchen_notices')
$$;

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
                                           'menu_cover_notices', 'system_health_notices', 'kitchen_notices')) then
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
   where m.source_table in ('menu_alert_digests', 'menu_weekly_reports', 'menu_invoice_drift_notices', 'sales_notices', 'menu_monthly_reports', 'menu_cover_notices', 'system_health_notices', 'kitchen_notices')
     and m.channel = 'email' and m.status = 'queued' and m.deleted_at is null
     -- Son resúmenes y avisos del día o de la semana: con más de 48 horas no sirven, y la persona pudo dejar de ver ese
     -- local (por ejemplo, si los mails esperaron en la cola a que se configure el Gmail). Lo de hoy está en la pantalla.
     and (m.created_at < now() - interval '48 hours'
          or not exists (select 1 from core.user_profiles p
                          where lower(p.email) = lower(m.target) and p.status = 'active' and p.deleted_at is null));

  perform core.set_change_context('Envío de mails de cocina', 'edge_function');
  update purchasing.outbound_messages m set status = 'cancelled'
    from production.alerts a
   where m.source_table = 'kitchen_notices' and m.status = 'queued' and m.deleted_at is null and a.id = m.source_id
     and not exists (select 1 from production.alert_recipients(a.restaurant_id) x where lower(x.email) = lower(m.target));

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
       and m.source_table in ('menu_alert_digests', 'menu_weekly_reports', 'menu_invoice_drift_notices', 'sales_notices', 'menu_monthly_reports', 'menu_cover_notices', 'system_health_notices', 'kitchen_notices')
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

create or replace function purchasing.message_restaurant(p_source_table text, p_source_id uuid)
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  -- Una lista explícita de las tablas de Compras que tienen local (las demás, como los pedidos de lista o los mails
  -- de la carta, salen por el principal). Una tabla nueva que encole mensajes de un local se suma acá.
  select case p_source_table
           when 'purchase_orders' then (select restaurant_id from purchasing.purchase_orders where id = p_source_id)
           when 'invoices'        then (select restaurant_id from purchasing.invoices where id = p_source_id)
           when 'receipts'        then (select restaurant_id from purchasing.receipts where id = p_source_id)
           when 'payments'        then (select restaurant_id from purchasing.payments where id = p_source_id)
           when 'payment_orders'  then (select restaurant_id from purchasing.payment_orders where id = p_source_id)
           when 'kitchen_notices' then (select restaurant_id from production.alerts where id = p_source_id)
         end
$$;

-- ---------------------------------------------------------------------------
-- 7. La carga de la tablet, con lotes
-- ---------------------------------------------------------------------------
create or replace function production.record_temperature(p_restaurant_id uuid, p_station_id uuid, p_args jsonb)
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
  v_batch      uuid := nullif(p_args ->> 'batch_id', '')::uuid;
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
  -- Con lote: es su cocción o su recalentado, y la categoría sale de la receta, no de la tablet.
  if v_batch is not null then
    select coalesce(b.food_category, 'poultry'), b.product_name into v_category, v_subject
      from production.open_batch(p_restaurant_id, p_station_id, v_batch) b where b.id is not null;
    if not found or v_kind not in ('cooking', 'reheating') then
      raise exception 'Ese lote no está abierto en esta partida.' using errcode = '22023';
    end if;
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
       or v_old.subject <> v_subject or v_old.batch_id is distinct from v_batch then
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
     corrective_action, kitchen_day, measured_at, late_entry, late_reason, supersedes_id, correction_reason, request_id, batch_id)
  values
    (v_group, p_restaurant_id, p_station_id, v_kind, v_category, v_subject, v_value, v_state.state,
     v_state.limit_value, v_state.warn_value, v_action, v_day, v_at, v_late is not null, v_late, v_supersedes,
     v_why, v_request, v_batch)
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
  -- Volver a cocinar invalida el enfriado anterior.
  if v_batch is not null and v_supersedes is null then
    update production.batches b set cooling_attempt = cooling_attempt + 1
     where b.id = v_batch and exists (select 1 from production.cooling_logs c
                                       where c.batch_id = b.id and c.attempt = b.cooling_attempt);
  end if;
  if v_batch is not null then
    perform production.refresh_batch(v_batch);
  end if;
  return jsonb_build_object('result', 'ok', 'id', v_id, 'state', v_state.state);
end
$$;

create or replace function production.kitchen_record(p_device_hash text, p_session_hash text, p_action text,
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
  elsif p_action = 'start_batch' then
    return production.start_batch(v_d.restaurant_id, v_d.station_id, p_args);
  elsif p_action = 'cooling' then
    return production.record_cooling(v_d.restaurant_id, v_d.station_id, p_args);
  elsif p_action = 'label' then
    return production.print_label(v_user, v_d.restaurant_id, v_d.station_id, p_args);
  elsif p_action = 'discard' then
    return production.discard_batch(v_d.restaurant_id, v_d.station_id, p_args);
  end if;
  return jsonb_build_object('result', 'unknown_action');
end
$$;
