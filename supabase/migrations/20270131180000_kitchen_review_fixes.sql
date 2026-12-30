-- Cocina y Producción, correcciones de la revisión del Prompt 1.

alter table production.user_pins add column lock_count integer not null default 0 check (lock_count >= 0);
comment on column production.user_pins.lock_count is 'Bloqueos seguidos sin un ingreso bien hecho: cada uno dura más.';

-- Una sola persona por tablet, garantizado por la base.
drop index production.device_sessions_device_idx;
create unique index device_sessions_device_idx on production.device_sessions (device_id) where ended_at is null;

create or replace function production.kitchen_day(p_restaurant_id uuid, p_at timestamptz default now())
returns date
language sql
stable
security definer
set search_path = ''
as $$
  with here as (
    select (p_at at time zone r.time_zone) as local_at from org.restaurants r where r.id = p_restaurant_id
  ), shifts as (
    select s.starts_at, s.ends_at
      from production.restaurant_shifts s
     where s.restaurant_id = p_restaurant_id and s.deleted_at is null and s.is_active
  ), night as (
    select max(ends_at) as ends from shifts where ends_at < starts_at
  ), cut as (
    -- Una hora después del cierre, o antes si ya empezó otro turno. Con intervalos: no da la vuelta a las 24 h.
    select case when night.ends is not null then least(
             night.ends::interval + interval '1 hour',
             (select min(x.starts_at)::interval from shifts x where x.starts_at >= night.ends and x.ends_at >= x.starts_at)
           ) end as ends
      from night
  )
  select case when cut.ends is not null and here.local_at::time::interval < cut.ends
              then here.local_at::date - 1
              else here.local_at::date end
    from here, cut
$$;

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

create or replace function production.register_device(p_restaurant_id uuid, p_station_id uuid, p_name text, p_token_hash text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_rest org.restaurants;
  v_id   uuid;
begin
  select * into v_rest from org.restaurants where id = p_restaurant_id and deleted_at is null;
  if v_rest.id is null or not core.has_permission('production.manage_devices', p_restaurant_id) then
    return core.deny('production.register_device', 'No tenés permiso para registrar tablets en ese local.', null,
                     jsonb_build_object('restaurant_id', p_restaurant_id), v_rest.group_id, v_rest.brand_id, v_rest.id);
  end if;
  if not exists (select 1 from production.restaurant_stations s
                  where s.restaurant_id = v_rest.id and s.station_id = p_station_id
                    and s.is_enabled and s.deleted_at is null) then
    raise exception 'Elegí una partida habilitada en el local.' using errcode = '22023';
  end if;
  if p_token_hash is null or p_token_hash !~ '^[0-9a-f]{64}$' or length(btrim(coalesce(p_name, ''))) not between 1 and 60 then
    raise exception 'Falta el nombre de la tablet.' using errcode = '22023';
  end if;
  if p_name ~ '[<>]' then
    raise exception 'El nombre de la tablet no puede llevar los signos < ni >.' using errcode = '22023';
  end if;
  perform core.set_change_context('Tablet registrada para cargar cocina', 'manual');
  insert into production.devices (group_id, restaurant_id, station_id, name, token_hash)
  values (v_rest.group_id, v_rest.id, p_station_id, btrim(p_name), p_token_hash)
  returning id into v_id;
  perform audit.log_security_event('kitchen_device_registered', 'production.register_device', null, null, null,
                                   jsonb_build_object('device_id', v_id), null, null, v_rest.id);
  return jsonb_build_object('result', 'applied', 'id', v_id, 'message', 'Tablet registrada.');
end
$$;

create or replace function production.set_my_pin(p_pin_hash text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := core.current_actor_id();
begin
  if v_actor is null or not core.current_session_ok() or not production.pin_allowed(v_actor) then
    return core.deny('production.set_my_pin', 'Tu cuenta no usa PIN de cocina.', v_actor);
  end if;
  if p_pin_hash is null or p_pin_hash !~ '^[0-9a-f]{64}$' then
    raise exception 'No pudimos guardar el PIN.' using errcode = '22023';
  end if;
  perform core.set_change_context('PIN de cocina elegido por la persona', 'manual');
  insert into production.user_pins (user_id, pin_hash) values (v_actor, p_pin_hash)
  on conflict (user_id) do update set pin_hash = excluded.pin_hash, failed_attempts = 0, locked_until = null, lock_count = 0;
  update production.device_sessions set ended_at = now() where user_id = v_actor and ended_at is null;
  perform audit.log_security_event('kitchen_pin_set', 'production.set_my_pin', null, v_actor);
  return jsonb_build_object('result', 'applied', 'message', 'PIN guardado.');
end
$$;

create or replace function production.kitchen_gate(p_action text, p_device_hash text, p_args jsonb default '{}'::jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  c_idle      constant interval := interval '15 minutes';
  c_lock      constant interval := interval '10 minutes';
  v_d         production.devices;
  v_pin       production.user_pins;
  v_s         production.device_sessions;
  v_user      uuid;
  v_restaurant text;
  v_station   text;
  v_failed    integer;
  v_locks     integer;
  v_device_failed integer;
  v_session   text := p_args ->> 'session_hash';
begin
  select * into v_d from production.devices where token_hash = p_device_hash and deleted_at is null for update;
  if v_d.id is null then
    return jsonb_build_object('result', 'unknown_device');
  end if;
  select name into v_restaurant from org.restaurants where id = v_d.restaurant_id and deleted_at is null and status = 'active';
  if v_restaurant is null
     or not exists (select 1 from production.restaurant_stations x
                     where x.restaurant_id = v_d.restaurant_id and x.station_id = v_d.station_id
                       and x.is_enabled and x.deleted_at is null) then
    return jsonb_build_object('result', 'station_closed');
  end if;
  select name into v_station from catalog.kitchen_stations where id = v_d.station_id;

  if p_action = 'people' then
    return jsonb_build_object('result', 'ok', 'restaurant', v_restaurant, 'station', v_station, 'people', coalesce((
      select jsonb_agg(jsonb_build_object('user_id', u.id, 'name', u.first_name || ' ' || left(u.last_name, 1) || '.')
                       order by u.first_name, u.last_name)
        from production.user_pins p
        join core.user_profiles u on u.id = p.user_id and u.deleted_at is null
       where p.pin_hash is not null and production.can_record(u.id, v_d.restaurant_id)
         and production.pin_allowed(u.id)), '[]'::jsonb));
  end if;

  if p_action = 'open' then
    -- Tope por tablet: 20 PIN mal en 10 minutos la frenan.
    if v_d.failed_count >= 20 and v_d.failed_since > now() - c_lock then
      return jsonb_build_object('result', 'device_locked');
    end if;
    v_user := (p_args ->> 'user_id')::uuid;
    select * into v_pin from production.user_pins where user_id = v_user for update;
    if v_pin.pin_hash is null or not production.can_record(v_user, v_d.restaurant_id)
       or not production.pin_allowed(v_user) then
      return jsonb_build_object('result', 'not_allowed');
    end if;
    if v_pin.locked_until > now() then
      return jsonb_build_object('result', 'locked');
    end if;
    -- Todavía no se sabe quién está tocando la tablet: un PIN mal puesto no queda a nombre de la persona elegida.
    perform core.set_change_context('Ingreso con PIN en la tablet', 'edge_function');
    if v_pin.pin_hash is distinct from (p_args ->> 'pin_hash') then
      v_failed := case when v_pin.locked_until is not null then 1 else v_pin.failed_attempts + 1 end;
      -- Cada bloqueo seguido dura más: 10 minutos, 1 hora y después un día. Un ingreso bien hecho lo reinicia.
      v_locks := v_pin.lock_count + case when v_failed >= 5 then 1 else 0 end;
      update production.user_pins
         set failed_attempts = v_failed, lock_count = v_locks,
             locked_until = case when v_failed >= 5 then
               now() + case v_locks when 1 then c_lock when 2 then interval '1 hour' else interval '24 hours' end end
       where id = v_pin.id;
      update production.devices
         set failed_count = case when failed_since > now() - c_lock then failed_count + 1 else 1 end,
             failed_since = case when failed_since > now() - c_lock then failed_since else now() end
       where id = v_d.id
      returning failed_count into v_device_failed;
      if v_device_failed = 20 then
        perform audit.log_security_event('kitchen_device_locked', 'production.kitchen_gate', null, null, null,
                                         jsonb_build_object('device_id', v_d.id), null, null, v_d.restaurant_id);
      end if;
      perform audit.log_security_event(
        case when v_failed >= 5 then 'kitchen_pin_locked' else 'kitchen_pin_failed' end::audit.security_event_type,
        'production.kitchen_gate', null, v_user, null, jsonb_build_object('device_id', v_d.id),
        null, null, v_d.restaurant_id);
      return jsonb_build_object('result', case when v_failed >= 5 then 'locked' else 'wrong_pin' end,
                                'attempts_left', greatest(5 - v_failed, 0));
    end if;
    if v_session is null or v_session !~ '^[0-9a-f]{64}$' then
      return jsonb_build_object('result', 'not_allowed');
    end if;
    perform production.enter_kitchen_context(v_user);
    perform core.set_change_context('Ingreso con PIN en la tablet', 'edge_function');
    if v_pin.failed_attempts > 0 or v_pin.lock_count > 0 then
      update production.user_pins set failed_attempts = 0, locked_until = null, lock_count = 0 where id = v_pin.id;
    end if;
    -- En una tablet hay una sola persona a la vez.
    update production.device_sessions set ended_at = now() where device_id = v_d.id and ended_at is null;
    insert into production.device_sessions (device_id, user_id, token_hash) values (v_d.id, v_user, v_session);
    perform audit.log_security_event('kitchen_session_opened', 'production.kitchen_gate', null, v_user, null,
                                     jsonb_build_object('device_id', v_d.id), null, null, v_d.restaurant_id);
    return jsonb_build_object('result', 'ok', 'restaurant', v_restaurant, 'station', v_station,
                              'name', (select first_name || ' ' || last_name from core.user_profiles where id = v_user));
  end if;

  if p_action in ('touch', 'close') then
    select * into v_s from production.device_sessions
     where token_hash = v_session and device_id = v_d.id and ended_at is null;
    if v_s.id is null then
      return jsonb_build_object('result', 'expired');
    end if;
    -- Vencida, o la persona dejó de poder cargar (baja, rol quitado, PIN borrado): se cierra.
    if p_action = 'close' or v_s.last_used_at < now() - c_idle
       or not production.can_record(v_s.user_id, v_d.restaurant_id) or not production.pin_allowed(v_s.user_id) then
      update production.device_sessions set ended_at = now() where id = v_s.id;
      return jsonb_build_object('result', case when p_action = 'close' then 'ok' else 'expired' end);
    end if;
    update production.device_sessions set last_used_at = now() where id = v_s.id;
    return jsonb_build_object('result', 'ok', 'restaurant', v_restaurant, 'station', v_station,
                              'name', (select first_name || ' ' || last_name from core.user_profiles where id = v_s.user_id));
  end if;

  return jsonb_build_object('result', 'unknown_action');
end
$$;

create or replace function recipes.request_review(p_version_id uuid, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $$
declare
  v_v        recipes.recipe_versions;
  v_r        recipes.recipes;
  v_current  recipes.recipe_versions;
  v_lines    integer;
  v_steps    integer;
  v_changes  jsonb;
  v_request  uuid;
  v_bad      record;
  v_new      jsonb := '{}';
  v_old      jsonb := '{}';
begin
  perform recipes.share_measures(x.group_id) from recipes.recipe_versions x where x.id = p_version_id;
  select * into v_v from recipes.recipe_versions where id = p_version_id and deleted_at is null for update;
  select * into v_r from recipes.recipes where id = v_v.recipe_id and deleted_at is null;
  if v_v.id is null or v_r.id is null or not recipes.allowed('recipes.review', v_r.group_id, v_r.brand_id, v_r.restaurant_id) then
    return core.deny('recipes.request_review', 'No tenés permiso para pedir la revisión de esa receta.', null,
                     jsonb_build_object('version_id', p_version_id), v_r.group_id, v_r.brand_id, v_r.restaurant_id);
  end if;
  perform recipes.reopen_returned(p_version_id);
  select * into v_v from recipes.recipe_versions where id = p_version_id;
  perform 1 from recipes.recipes where id = v_r.id and is_active for share;
  if not found then
    raise exception 'La receta está archivada.' using errcode = '23514';
  end if;
  if v_v.status <> 'draft' then
    raise exception 'Solo se pide la revisión de un borrador.' using errcode = '23514';
  end if;
  -- Las líneas copiadas de una versión anterior se vuelven a validar con las reglas de set_components.
  select * into v_bad from recipes.first_invalid_line(p_version_id);
  if v_bad.line_order is not null then
    raise exception 'Línea % (%): %. Corregila antes de pedir la revisión.', v_bad.line_order, v_bad.item, v_bad.why
      using errcode = '23514';
  end if;
  select count(*) into v_lines from recipes.recipe_components where recipe_version_id = p_version_id and deleted_at is null;
  select count(*) into v_steps from recipes.recipe_steps where recipe_version_id = p_version_id and deleted_at is null;
  if v_lines = 0 or v_steps = 0 or v_v.yield_quantity is null then
    raise exception 'Para pedir la revisión, la receta necesita al menos un componente, un paso y su rendimiento.'
      using errcode = '23514';
  end if;
  select * into v_current from recipes.recipe_versions where recipe_id = v_r.id and status = 'published';
  -- La solicitud la ve cualquiera con approvals.view: lleva solo cuántas líneas cambian, sin la fórmula.
  -- El detalle lo lee quien trabaja la receta, con version_diff (revisión de seguridad, M3).
  select jsonb_build_object('added', count(*) filter (where d.change = 'added'),
                            'removed', count(*) filter (where d.change = 'removed'),
                            'changed', count(*) filter (where d.change = 'changed'))
    into v_changes from recipes.version_diff(p_version_id) d;
  perform core.set_change_context(p_reason, 'manual');
  -- Vida útil y tipo de alimento son datos sanitarios: si cambian, quien aprueba los ve (antes y después).
  if v_current.id is not null and v_v.shelf_life_hours is distinct from v_current.shelf_life_hours then
    v_new := v_new || jsonb_build_object('shelf_life_hours', v_v.shelf_life_hours);
    v_old := v_old || jsonb_build_object('shelf_life_hours', v_current.shelf_life_hours);
  end if;
  if v_current.id is not null and v_v.food_safety_category is distinct from v_current.food_safety_category then
    v_new := v_new || jsonb_build_object('food_safety_category', v_v.food_safety_category);
    v_old := v_old || jsonb_build_object('food_safety_category', v_current.food_safety_category);
  end if;
  perform recipes.refresh_measures(p_version_id);
  update recipes.recipe_versions set status = 'in_review', review_requested_by = core.current_actor_id()
   where id = p_version_id;
  v_request := workflow.request_approval(
    'recipes.publish_version', v_r.group_id, v_r.brand_id, v_r.restaurant_id, null, p_version_id,
    jsonb_build_object('recipe', v_r.name, 'code', v_r.code, 'version_number', v_v.version_number,
                       'lines', v_lines, 'steps', v_steps, 'line_changes', v_changes, 'recipe_id', v_r.id,
                       'version_id', p_version_id) || v_new,
    case when v_current.id is null then jsonb_build_object('version_number', null)
         else jsonb_build_object('version_number', v_current.version_number,
                                 'lines', (select count(*) from recipes.recipe_components
                                            where recipe_version_id = v_current.id and deleted_at is null)) || v_old end,
    p_reason);
  update recipes.recipe_versions set approval_request_id = v_request where id = p_version_id;
  return jsonb_build_object('result', 'pending_approval', 'request_id', v_request,
                            'message', 'Queda en revisión: la tiene que aprobar otra persona con permiso de publicar.');
end
$$;
