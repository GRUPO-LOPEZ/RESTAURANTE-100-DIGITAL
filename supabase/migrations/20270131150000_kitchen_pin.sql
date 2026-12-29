-- Cocina y Producción (ADR-0101): la tablet compartida y el ingreso con nombre y PIN.
--   * La tablet se registra para un local y una partida; se guarda solo la huella de su llave.
--   * El PIN llega ya transformado con un secreto del servidor (PIN_PEPPER): la base no conoce el PIN ni el secreto.
--   * El PIN no abre la cuenta: abre una sesión de cocina, que solo pasa por production.kitchen_gate.
-- Ninguna de estas tablas se lee ni se escribe desde la app: todo es por funciones.

-- ---------------------------------------------------------------------------
-- 1. Tablas
-- ---------------------------------------------------------------------------
create table production.devices (
  id            uuid primary key default gen_random_uuid(),
  group_id      uuid not null references org.groups (id) on delete restrict,
  restaurant_id uuid not null,
  station_id    uuid not null,
  name          text not null check (length(btrim(name)) between 1 and 60 and name !~ '[<>]'),
  token_hash    text not null check (token_hash ~ '^[0-9a-f]{64}$'),
  failed_count  integer not null default 0 check (failed_count >= 0),
  failed_since  timestamptz,
  created_at    timestamptz not null default now(),
  created_by    uuid references core.actors (id) on delete restrict,
  updated_at    timestamptz not null default now(),
  updated_by    uuid references core.actors (id) on delete restrict,
  deleted_at    timestamptz,
  deleted_by    uuid references core.actors (id) on delete restrict,
  foreign key (restaurant_id, group_id) references org.restaurants (id, group_id) on delete restrict,
  foreign key (station_id, group_id) references catalog.kitchen_stations (id, group_id) on delete restrict
);
create unique index devices_token_key on production.devices (token_hash);
create index devices_restaurant_idx on production.devices (restaurant_id) where deleted_at is null;
create index devices_station_idx on production.devices (station_id);
create index devices_group_idx on production.devices (group_id);
comment on table production.devices is
  'Tablets o celulares del local registrados para cargar cocina, cada uno en una partida. Darlo de baja es borrado lógico.';

create table production.user_pins (
  id              uuid primary key default gen_random_uuid(),
  user_id         uuid not null references core.user_profiles (id) on delete restrict,
  pin_hash        text check (pin_hash ~ '^[0-9a-f]{64}$'),
  failed_attempts integer not null default 0 check (failed_attempts >= 0),
  locked_until    timestamptz,
  created_at      timestamptz not null default now(),
  created_by      uuid references core.actors (id) on delete restrict,
  updated_at      timestamptz not null default now(),
  updated_by      uuid references core.actors (id) on delete restrict,
  deleted_at      timestamptz,
  deleted_by      uuid references core.actors (id) on delete restrict,
  constraint user_pins_user_key unique (user_id)
);
comment on table production.user_pins is
  'El PIN de cocina de cada persona (su huella con un secreto del servidor) y sus intentos fallidos. Sin huella: tiene que elegir uno.';

create table production.device_sessions (
  id           uuid primary key default gen_random_uuid(),
  device_id    uuid not null references production.devices (id) on delete restrict,
  user_id      uuid not null references core.user_profiles (id) on delete restrict,
  token_hash   text not null check (token_hash ~ '^[0-9a-f]{64}$'),
  started_at   timestamptz not null default now(),
  last_used_at timestamptz not null default now(),
  ended_at     timestamptz
);
create unique index device_sessions_token_key on production.device_sessions (token_hash);
create index device_sessions_device_idx on production.device_sessions (device_id) where ended_at is null;
create index device_sessions_user_idx on production.device_sessions (user_id) where ended_at is null;
comment on table production.device_sessions is
  'Quién está cargando en cada tablet. Vence a los 15 minutos sin uso. Es un dato técnico: la apertura queda en el registro de seguridad.';

comment on column production.devices.id is 'Identificador.';
comment on column production.devices.group_id is 'Grupo del local.';
comment on column production.devices.restaurant_id is 'Local.';
comment on column production.devices.station_id is 'Partida en la que está fija.';
comment on column production.devices.name is 'Cómo se la reconoce (por ejemplo, «Tablet caliente»).';
comment on column production.devices.token_hash is 'Huella de la llave que guarda la tablet. La llave no se guarda.';
comment on column production.devices.failed_count is 'PIN mal puestos en esta tablet en la ventana actual.';
comment on column production.devices.failed_since is 'Cuándo empezó la ventana de PIN mal puestos.';
comment on column production.devices.created_at is 'Cuándo se registró.';
comment on column production.devices.created_by is 'Quién la registró.';
comment on column production.devices.updated_at is 'Último cambio.';
comment on column production.devices.updated_by is 'Quién hizo el último cambio.';
comment on column production.devices.deleted_at is 'Cuándo se dio de baja.';
comment on column production.devices.deleted_by is 'Quién la dio de baja.';
comment on column production.user_pins.id is 'Identificador.';
comment on column production.user_pins.user_id is 'Persona.';
comment on column production.user_pins.pin_hash is 'Huella del PIN. Vacío: se lo borraron y tiene que elegir otro.';
comment on column production.user_pins.failed_attempts is 'Intentos fallidos seguidos.';
comment on column production.user_pins.locked_until is 'Hasta cuándo está bloqueado el PIN (no la cuenta).';
comment on column production.user_pins.created_at is 'Cuándo eligió su primer PIN.';
comment on column production.user_pins.created_by is 'Quién lo creó.';
comment on column production.user_pins.updated_at is 'Último cambio.';
comment on column production.user_pins.updated_by is 'Quién hizo el último cambio.';
comment on column production.user_pins.deleted_at is 'Baja lógica.';
comment on column production.user_pins.deleted_by is 'Quién lo dio de baja.';
comment on column production.device_sessions.id is 'Identificador.';
comment on column production.device_sessions.device_id is 'Tablet.';
comment on column production.device_sessions.user_id is 'Quién está cargando.';
comment on column production.device_sessions.token_hash is 'Huella de la llave de la sesión.';
comment on column production.device_sessions.started_at is 'Cuándo entró.';
comment on column production.device_sessions.last_used_at is 'Último uso: de acá corren los 15 minutos.';
comment on column production.device_sessions.ended_at is 'Cuándo se cerró.';

create trigger set_control_columns before insert or update on production.devices
  for each row execute function core.set_control_columns();
create trigger log_change after insert or update or delete on production.devices
  for each row execute function audit.log_change();
create trigger set_control_columns before insert or update on production.user_pins
  for each row execute function core.set_control_columns();
create trigger log_change after insert or update or delete on production.user_pins
  for each row execute function audit.log_change();
create trigger reject_truncate before truncate on production.devices
  for each statement execute function core.reject_truncate();
create trigger reject_truncate before truncate on production.user_pins
  for each statement execute function core.reject_truncate();
create trigger reject_truncate before truncate on production.device_sessions
  for each statement execute function core.reject_truncate();

alter table production.devices enable row level security;
alter table production.user_pins enable row level security;
alter table production.device_sessions enable row level security;
revoke all on production.devices, production.user_pins, production.device_sessions
  from public, anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 2. El contexto de cocina no da ningún permiso
-- ---------------------------------------------------------------------------
-- La única diferencia con la versión anterior: con la marca «kitchen» en la transacción, la sesión no puede operar.
-- Así, mientras la base actúa a nombre de alguien que entró con PIN (para que la auditoría salga a su nombre),
-- ninguna función de permisos lo deja pasar. La puerta de cocina valida aparte, con user_has_permission_for_scope.
create or replace function core.current_session_ok()
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  -- El JWT se lee una sola vez por llamada (rendimiento: esto corre en cada política).
  v_claims  jsonb := nullif(current_setting('request.jwt.claims', true), '')::jsonb;
  v_actor   uuid := core.current_actor_id();
  v_aal     text := core.current_aal();
  v_session uuid := case when (v_claims ->> 'session_id') ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
                         then (v_claims ->> 'session_id')::uuid end;
begin
  if v_actor is null or coalesce(v_claims ->> 'kitchen', 'false') = 'true' then
    return false;
  end if;
  if v_session is not null and not exists (select 1 from auth.sessions s where s.id = v_session and s.user_id = v_actor) then
    return false;
  end if;
  return exists (
    select 1
      from core.user_profiles p
     where p.id = v_actor
       and p.deleted_at is null
       and p.status = 'active'
       and (p.locked_until is null or p.locked_until <= now())
  )
  and (
    v_aal is not distinct from 'aal2'
    or not exists (
      select 1
        from core.user_role_assignments a
        join core.roles r on r.id = a.role_id and r.deleted_at is null
       where a.user_id = v_actor
         and a.deleted_at is null
         and r.requires_mfa
         and a.valid_from <= now() and (a.valid_until is null or a.valid_until > now())
    )
  );
end
$$;

create function production.enter_kitchen_context(p_user_id uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  select set_config('request.jwt.claims',
                    jsonb_build_object('sub', p_user_id, 'role', 'kitchen', 'kitchen', true)::text, true)
$$;
comment on function production.enter_kitchen_context(uuid) is
  'Interna, solo para la puerta de cocina: el resto de la transacción queda a nombre de esa persona (auditoría), sin ningún permiso general.';
revoke execute on function production.enter_kitchen_context(uuid) from public;

-- ---------------------------------------------------------------------------
-- 3. Quién puede usar PIN
-- ---------------------------------------------------------------------------
-- Nunca quien tiene un rol con doble verificación: un PIN de 4 números no la reemplaza.
create function production.pin_allowed(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select not exists (
      select 1 from core.user_role_assignments a
        join core.roles r on r.id = a.role_id and r.deleted_at is null
       where a.user_id = p_user_id and a.deleted_at is null and r.requires_mfa
         and a.valid_from <= now() and (a.valid_until is null or a.valid_until > now()))
    and exists (
      select 1 from core.user_role_assignments a
        join org.restaurants x on x.group_id = a.group_id and x.deleted_at is null
         and (a.scope_type = 'group'
              or (a.scope_type = 'brand' and x.brand_id = a.brand_id)
              or (a.scope_type = 'restaurant' and x.id = a.restaurant_id))
       where a.user_id = p_user_id and a.deleted_at is null
         and core.user_has_permission_for_scope(p_user_id, 'production.record', 'restaurant',
                                                x.group_id, x.brand_id, x.id))
$$;
comment on function production.pin_allowed(uuid) is
  'Interna: si la persona puede tener PIN de cocina: carga registros en algún local y ningún rol suyo exige doble verificación.';
revoke execute on function production.pin_allowed(uuid) from public;

create function production.can_record(p_user_id uuid, p_restaurant_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select core.user_has_permission_for_scope(p_user_id, 'production.record', 'restaurant',
                                                             r.group_id, r.brand_id, r.id)
                     from org.restaurants r where r.id = p_restaurant_id and r.deleted_at is null), false)
$$;
comment on function production.can_record(uuid, uuid) is 'Interna: si esa persona carga registros en ese local.';
revoke execute on function production.can_record(uuid, uuid) from public;

-- ---------------------------------------------------------------------------
-- 4. Mi PIN
-- ---------------------------------------------------------------------------
create function production.my_pin()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_actor uuid := core.current_actor_id();
begin
  if v_actor is null or not core.current_session_ok() then
    return jsonb_build_object('allowed', false, 'has_pin', false);
  end if;
  return jsonb_build_object(
    'allowed', production.pin_allowed(v_actor),
    'has_pin', exists (select 1 from production.user_pins p where p.user_id = v_actor and p.pin_hash is not null));
end
$$;
comment on function production.my_pin() is 'Si la persona de la sesión puede usar PIN de cocina y si ya eligió uno.';
revoke execute on function production.my_pin() from public;
grant execute on function production.my_pin() to authenticated;

-- La llama la función de servidor kitchen-pin con la sesión de la persona: cada uno elige solo el suyo.
create function production.set_my_pin(p_pin_hash text)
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
  on conflict (user_id) do update set pin_hash = excluded.pin_hash, failed_attempts = 0, locked_until = null;
  update production.device_sessions set ended_at = now() where user_id = v_actor and ended_at is null;
  perform audit.log_security_event('kitchen_pin_set', 'production.set_my_pin', null, v_actor);
  return jsonb_build_object('result', 'applied', 'message', 'PIN guardado.');
end
$$;
comment on function production.set_my_pin(text) is 'La persona elige o cambia su PIN de cocina. Cierra sus sesiones de cocina abiertas.';
revoke execute on function production.set_my_pin(text) from public;
grant execute on function production.set_my_pin(text) to authenticated;

-- ---------------------------------------------------------------------------
-- 5. Administrar tablets y PIN (computadora)
-- ---------------------------------------------------------------------------
create function production.register_device(p_restaurant_id uuid, p_station_id uuid, p_name text, p_token_hash text)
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
  perform core.set_change_context('Tablet registrada para cargar cocina', 'manual');
  insert into production.devices (group_id, restaurant_id, station_id, name, token_hash)
  values (v_rest.group_id, v_rest.id, p_station_id, btrim(p_name), p_token_hash)
  returning id into v_id;
  perform audit.log_security_event('kitchen_device_registered', 'production.register_device', null, null, null,
                                   jsonb_build_object('device_id', v_id), null, null, v_rest.id);
  return jsonb_build_object('result', 'applied', 'id', v_id, 'message', 'Tablet registrada.');
end
$$;
comment on function production.register_device(uuid, uuid, text, text) is
  'Registra una tablet para un local y una partida. Recibe la huella de la llave. Pide production.manage_devices.';
revoke execute on function production.register_device(uuid, uuid, text, text) from public;
grant execute on function production.register_device(uuid, uuid, text, text) to authenticated;

create function production.revoke_device(p_device_id uuid, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_d production.devices;
begin
  select * into v_d from production.devices where id = p_device_id and deleted_at is null for update;
  if v_d.id is null or not core.has_permission('production.manage_devices', v_d.restaurant_id) then
    return core.deny('production.revoke_device', 'No tenés permiso para dar de baja esa tablet.', null,
                     jsonb_build_object('device_id', p_device_id), v_d.group_id, null, v_d.restaurant_id);
  end if;
  if not core.is_meaningful_text(p_reason) then
    raise exception 'Escribí el motivo de la baja.' using errcode = '22023';
  end if;
  perform core.set_change_context(p_reason, 'manual');
  update production.devices set deleted_at = now() where id = v_d.id;
  update production.device_sessions set ended_at = now() where device_id = v_d.id and ended_at is null;
  perform audit.log_security_event('kitchen_device_revoked', 'production.revoke_device', p_reason, null, null,
                                   jsonb_build_object('device_id', v_d.id), null, null, v_d.restaurant_id);
  return jsonb_build_object('result', 'applied', 'message', 'Tablet dada de baja.');
end
$$;
comment on function production.revoke_device(uuid, text) is
  'Da de baja una tablet y cierra su sesión. Pide production.manage_devices y un motivo.';
revoke execute on function production.revoke_device(uuid, text) from public;
grant execute on function production.revoke_device(uuid, text) to authenticated;

create function production.clear_pin(p_user_id uuid, p_restaurant_id uuid, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not core.has_permission('production.manage_devices', p_restaurant_id)
     or not production.can_record(p_user_id, p_restaurant_id) then
    return core.deny('production.clear_pin', 'No tenés permiso para borrar ese PIN.', p_user_id,
                     jsonb_build_object('restaurant_id', p_restaurant_id));
  end if;
  if not core.is_meaningful_text(p_reason) then
    raise exception 'Escribí el motivo.' using errcode = '22023';
  end if;
  perform core.set_change_context(p_reason, 'manual');
  update production.user_pins set pin_hash = null, failed_attempts = 0, locked_until = null
   where user_id = p_user_id and pin_hash is not null;
  if not found then
    raise exception 'Esa persona no tiene un PIN.' using errcode = '22023';
  end if;
  update production.device_sessions set ended_at = now() where user_id = p_user_id and ended_at is null;
  perform audit.log_security_event('kitchen_pin_cleared', 'production.clear_pin', p_reason, p_user_id, null, null,
                                   null, null, p_restaurant_id);
  return jsonb_build_object('result', 'applied', 'message', 'PIN borrado. La persona tiene que elegir uno nuevo.');
end
$$;
comment on function production.clear_pin(uuid, uuid, text) is
  'Borra el PIN de una persona que carga en el local (nadie lo ve ni lo elige por otro). Pide production.manage_devices y motivo.';
revoke execute on function production.clear_pin(uuid, uuid, text) from public;
grant execute on function production.clear_pin(uuid, uuid, text) to authenticated;

-- Tablets y personas con PIN de un local, para quien las administra.
create function production.kitchen_access(p_restaurant_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not core.has_permission('production.manage_devices', p_restaurant_id) then
    return null;
  end if;
  return jsonb_build_object(
    'devices', coalesce((
      select jsonb_agg(jsonb_build_object('id', d.id, 'name', d.name, 'station', s.name, 'registered_at', d.created_at)
                       order by s.name, d.name)
        from production.devices d
        join catalog.kitchen_stations s on s.id = d.station_id
       where d.restaurant_id = p_restaurant_id and d.deleted_at is null), '[]'::jsonb),
    'people', coalesce((
      select jsonb_agg(jsonb_build_object('user_id', u.id, 'name', u.first_name || ' ' || u.last_name,
                                          'locked', coalesce(p.locked_until > now(), false))
                       order by u.first_name, u.last_name)
        from production.user_pins p
        join core.user_profiles u on u.id = p.user_id and u.deleted_at is null
       where p.pin_hash is not null and production.can_record(u.id, p_restaurant_id)), '[]'::jsonb));
end
$$;
comment on function production.kitchen_access(uuid) is
  'Las tablets registradas y las personas con PIN de un local. Nulo sin production.manage_devices.';
revoke execute on function production.kitchen_access(uuid) from public;
grant execute on function production.kitchen_access(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 6. La puerta de cocina: lo único que se puede hacer desde la tablet
-- ---------------------------------------------------------------------------
-- La llama solo la función de servidor `kitchen`, con la clave de servidor. Devuelve {result: ...} y nunca lanza por un
-- PIN mal puesto: si lanzara, se perderían los intentos contados.
--   people: a quién se puede elegir en esa tablet.  open: entrar con PIN.
--   touch:  seguir (renueva los 15 minutos).        close: salir.
create function production.kitchen_gate(p_action text, p_device_hash text, p_args jsonb default '{}'::jsonb)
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
    perform production.enter_kitchen_context(v_user);
    perform core.set_change_context('Ingreso con PIN en la tablet', 'edge_function');
    if v_pin.pin_hash is distinct from (p_args ->> 'pin_hash') then
      v_failed := case when v_pin.locked_until is not null then 1 else v_pin.failed_attempts + 1 end;
      update production.user_pins
         set failed_attempts = v_failed, locked_until = case when v_failed >= 5 then now() + c_lock end
       where id = v_pin.id;
      update production.devices
         set failed_count = case when failed_since > now() - c_lock then failed_count + 1 else 1 end,
             failed_since = case when failed_since > now() - c_lock then failed_since else now() end
       where id = v_d.id;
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
    if v_pin.failed_attempts > 0 then
      update production.user_pins set failed_attempts = 0, locked_until = null where id = v_pin.id;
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
comment on function production.kitchen_gate(text, text, jsonb) is
  'La única puerta de la tablet: people, open, touch y close. Solo la ejecuta la función de servidor. Sesión de 15 minutos sin uso; 5 PIN mal bloquean 10 minutos.';
revoke execute on function production.kitchen_gate(text, text, jsonb) from public, anon, authenticated;
grant execute on function production.kitchen_gate(text, text, jsonb) to service_role;
