-- Rol para siempre o hasta una fecha desde la ficha de la persona (ADR-0084, revisión de staging de Soy, A4).
-- core.save_user_sheet acepta valid_until (aaaa-mm-dd) en roles_add y lo pasa a core.assign_role, que ya lo guarda,
-- lo audita y lo lleva al pedido de aprobación. La base ya respeta el vencimiento (core.is_assignment_current).

create or replace function core.save_user_sheet(p_user_id uuid, p_expected_stamp text, p_changes jsonb, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_group   uuid := core.user_group(p_user_id);
  v_c       jsonb;
  v_item    jsonb;
  v_r       jsonb;
  v_why     text;
  -- El nombre pide más que el puesto y el área.
  v_names   boolean := p_changes -> 'profile' ?| array['first_name', 'last_name'];
  v_first   text;
  v_last    text;
  v_old_first text;
  v_old_last  text;
  v_a       core.user_role_assignments;
  -- Lo que se estaba haciendo cuando la base lo rechazó: el registro lleva el rol y el lugar.
  v_op      text;
  v_detail  jsonb;
  v_dg      uuid;
  v_db      uuid;
  v_dr      uuid;
  v_removed int := 0;
  v_pending int := 0;
  v_waiting int := 0;
  v_until   timestamptz;
  v_uuid    constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$';
begin
  if not core.current_session_ok() or not core.can_view_user(p_user_id) then
    return core.deny('core.save_user_sheet', 'La persona no existe o no la podés ver.', p_user_id, null, v_group);
  end if;
  if p_reason is null or length(btrim(p_reason)) not between 3 and 500 then
    raise exception 'Escribí el motivo de los cambios (de 3 a 500 caracteres).' using errcode = '22023';
  end if;
  if p_changes is null or jsonb_typeof(p_changes) <> 'object'
     or not exists (select 1 from jsonb_each(p_changes) c where c.value not in ('{}'::jsonb, '[]'::jsonb, 'null'::jsonb)) then
    raise exception 'No hay cambios para guardar.' using errcode = '22023';
  end if;
  perform org.check_keys(p_changes, array['profile', 'roles_add', 'roles_remove']);
  -- Solo claves conocidas, antes de registrar nada: el registro de seguridad no se borra (revisión de seguridad, M1).
  if p_changes ? 'profile' then
    perform org.check_keys(p_changes -> 'profile', array['first_name', 'last_name', 'job_title', 'area_id']);
  end if;

  -- Quien no puede, no llega a tomar los bloqueos (revisión de seguridad, m2).
  if p_user_id = core.current_actor_id() then
    v_why := 'No podés hacer esto sobre tu propia cuenta.';
  elsif p_changes ? 'profile' then
    v_why := case when v_names then core.cannot_edit_user(p_user_id, 'users.manage') else core.cannot_place_user(p_user_id) end;
  elsif not core.has_permission_anywhere('roles.assign') then
    v_why := 'No tenés permiso para dar ni quitar roles.';
  end if;
  if v_why is not null then
    return core.deny('core.save_user_sheet', v_why, p_user_id,
                     jsonb_build_object('changes', (select jsonb_agg(k) from jsonb_object_keys(p_changes) k)), v_group);
  end if;

  -- Dos guardados de la misma ficha van de a uno. Primero los roles del grupo y después la persona (el mismo orden que
  -- suspender y desactivar). El permiso se mira con el bloqueo tomado: otra transacción pudo haberlo quitado.
  perform core.lock_group_roles(v_group);
  perform 1 from core.user_profiles where id = p_user_id for no key update;
  if not core.current_session_ok() or not core.can_view_user(p_user_id) then
    return core.deny('core.save_user_sheet', 'La persona no existe o no la podés ver.', p_user_id, null, v_group);
  end if;
  if p_changes ? 'profile' then
    v_why := case when v_names then core.cannot_edit_user(p_user_id, 'users.manage') else core.cannot_place_user(p_user_id) end;
    if v_why is not null then
      return core.deny('core.save_user_sheet', v_why, p_user_id,
                       jsonb_build_object('changes', jsonb_build_array('profile')), v_group);
    end if;
  end if;
  if p_expected_stamp is null or core.user_sheet_stamp_internal(p_user_id) is distinct from p_expected_stamp then
    raise exception 'Otra persona cambió esta ficha mientras la editabas: recargá la página para ver sus cambios.'
      using errcode = '23514';
  end if;

  -- Todo o nada: un rechazo deshace el bloque entero (con él se deshace su registro) y se vuelve a registrar afuera.
  begin
    v_c := p_changes -> 'profile';
    if v_c is not null and v_c <> '{}'::jsonb then
      if exists (select 1 from jsonb_each(v_c) f where jsonb_typeof(f.value) not in ('string', 'null')) then
        raise exception 'Revisá los datos: van como texto.' using errcode = '22023';
      end if;
      if exists (select 1 from jsonb_each_text(v_c) f where length(btrim(f.value)) > 80) then
        raise exception 'El nombre, el apellido y el puesto tienen hasta 80 caracteres.' using errcode = '23514';
      end if;
      -- El espacio duro que viene pegado de Word o Excel se guarda como espacio.
      select case when v_c ? 'first_name' then nullif(btrim(replace(v_c ->> 'first_name', chr(160), ' ')), '') else u.first_name end,
             case when v_c ? 'last_name' then nullif(btrim(replace(v_c ->> 'last_name', chr(160), ' ')), '') else u.last_name end,
             u.first_name, u.last_name
        into v_first, v_last, v_old_first, v_old_last
        from core.user_profiles u where u.id = p_user_id;
      if (v_c ? 'first_name' and v_first is null) or (v_c ? 'last_name' and v_last is null) then
        raise exception 'El nombre y el apellido no pueden quedar vacíos.' using errcode = '23514';
      end if;
      if v_c ? 'first_name' or v_c ? 'last_name' then
        perform core.check_person_name(v_first, v_last);
      end if;
      -- El puesto puede llamarse como un rol (Jefe de Cocina), pero no imitar al sistema.
      if v_c ? 'job_title'
         and (core.has_hidden_characters(v_c ->> 'job_title')
              or lower(btrim(normalize(coalesce(v_c ->> 'job_title', ''), nfkc))) ~ '^(super[^a-z]*admin.*|sistema|system)$') then
        raise exception 'Ese puesto se confunde con el sistema: escribí el puesto real.' using errcode = '22023';
      end if;
      -- Un área nueva está en uso y es de un local donde la persona trabaja y la sesión administra.
      if nullif(v_c ->> 'area_id', '') is not null then
        if (v_c ->> 'area_id') !~* v_uuid then
          raise exception 'Elegí un área de un local donde trabaja y que administrás.' using errcode = '22023';
        end if;
        if not exists (select 1 from core.user_area_ids(p_user_id) a (id) where a.id = (v_c ->> 'area_id')::uuid) then
          v_op := 'core.save_user_sheet';
          v_detail := jsonb_build_object('area_id', (v_c ->> 'area_id')::uuid);
          v_dg := v_group;
          v_r := jsonb_build_object('message', 'Elegí un área de un local donde trabaja y que administrás.');
          raise exception 'rechazado' using errcode = 'LF001';
        end if;
      end if;
      perform core.set_change_context(p_reason, 'manual');
      update core.user_profiles
         set first_name = v_first,
             last_name  = v_last,
             job_title  = case when v_c ? 'job_title' then nullif(btrim(replace(v_c ->> 'job_title', chr(160), ' ')), '') else job_title end,
             area_id    = case when v_c ? 'area_id' then nullif(v_c ->> 'area_id', '')::uuid else area_id end
       where id = p_user_id;
      -- Que otro le cambie el nombre cambia cómo se la ve en todo el sistema: la persona se entera.
      if v_first is distinct from v_old_first or v_last is distinct from v_old_last then
        insert into core.notifications (recipient_user_id, group_id, kind, title, body, link)
        values (p_user_id, v_group, 'account_changed', 'Cambiaron tu nombre',
                left(format('Ahora figurás como «%s %s». Lo cambió %s. Si está mal, corregilo en Mi cuenta.',
                            v_first, v_last, core.display_name(core.current_actor_id())), 500), '/mi-cuenta');
      end if;
    end if;

    -- Primero se quitan y después se dan: así se puede cambiar un rol por otro en un guardado.
    v_c := p_changes -> 'roles_remove';
    if v_c is not null then
      if jsonb_typeof(v_c) <> 'array' or jsonb_array_length(v_c) > 20 then
        raise exception 'Los roles que se quitan van en una lista (hasta 20).' using errcode = '22023';
      end if;
      for v_item in select distinct e from jsonb_array_elements(v_c) e loop
        if jsonb_typeof(v_item) <> 'string' or (v_item #>> '{}') !~* v_uuid then
          raise exception 'Ese rol no es de esta persona.' using errcode = '22023';
        end if;
        select * into v_a from core.user_role_assignments
         where id = (v_item #>> '{}')::uuid and user_id = p_user_id and deleted_at is null and group_id = v_group;
        v_op := 'core.revoke_role';
        if v_a.id is null then
          v_detail := jsonb_build_object('assignment_id', (v_item #>> '{}')::uuid);
          v_dg := v_group; v_db := null; v_dr := null;
          v_r := jsonb_build_object('message', 'Ese rol no es de esta persona.');
          raise exception 'rechazado' using errcode = 'LF001';
        end if;
        v_detail := jsonb_build_object('assignment_id', v_a.id,
                                       'role', (select r.code from core.roles r where r.id = v_a.role_id));
        v_dg := v_a.group_id; v_db := v_a.brand_id; v_dr := v_a.restaurant_id;
        v_r := core.revoke_role(v_a.id, p_reason);
        if v_r ->> 'result' = 'denied' then
          raise exception 'rechazado' using errcode = 'LF001';
        end if;
        v_removed := v_removed + (v_r ->> 'result' = 'applied')::int;
        v_pending := v_pending + (v_r ->> 'result' = 'pending_approval')::int;
      end loop;
    end if;

    v_c := p_changes -> 'roles_add';
    if v_c is not null then
      if jsonb_typeof(v_c) <> 'array' or jsonb_array_length(v_c) > 20 then
        raise exception 'Los roles que se dan van en una lista (hasta 20).' using errcode = '22023';
      end if;
      for v_item in select distinct e from jsonb_array_elements(v_c) e loop
        perform org.check_keys(v_item, array['role_code', 'scope_type', 'group_id', 'brand_id', 'restaurant_id', 'valid_until']);
        if coalesce(v_item ->> 'role_code', '') !~ '^[a-z_]{1,60}$'
           or coalesce(v_item ->> 'scope_type', '') not in ('group', 'brand', 'restaurant')
           or coalesce(v_item ->> 'group_id', '') !~* v_uuid
           or coalesce(nullif(v_item ->> 'brand_id', ''), v_item ->> 'group_id') !~* v_uuid
           or coalesce(nullif(v_item ->> 'restaurant_id', ''), v_item ->> 'group_id') !~* v_uuid then
          raise exception 'Elegí el rol y el lugar.' using errcode = '22023';
        end if;
        -- Hasta una fecha (ADR-0084): vale hasta el final de ese día en Argentina, de hoy a 2 años.
        v_until := null;
        if nullif(v_item ->> 'valid_until', '') is not null then
          if (v_item ->> 'valid_until') !~ '^\d{4}-\d{2}-\d{2}$' then
            raise exception 'La fecha de vencimiento no es válida.' using errcode = '22023';
          end if;
          begin
            v_until := (((v_item ->> 'valid_until')::date + 1)::timestamp) at time zone 'America/Argentina/Buenos_Aires';
          exception when others then
            raise exception 'La fecha de vencimiento no es válida.' using errcode = '22023';
          end;
          if (v_item ->> 'valid_until')::date < (now() at time zone 'America/Argentina/Buenos_Aires')::date
             or (v_item ->> 'valid_until')::date > (now() at time zone 'America/Argentina/Buenos_Aires')::date + interval '2 years' then
            raise exception 'El rol vence desde hoy y hasta dentro de 2 años.' using errcode = '23514';
          end if;
        end if;
        v_op := 'core.assign_role';
        v_detail := v_item - 'role_code' || jsonb_build_object('role', v_item ->> 'role_code');
        v_dg := (v_item ->> 'group_id')::uuid;
        v_db := nullif(v_item ->> 'brand_id', '')::uuid;
        v_dr := nullif(v_item ->> 'restaurant_id', '')::uuid;
        if v_dg is distinct from v_group then
          v_r := jsonb_build_object('message', 'No tenés permiso para dar roles en ese lugar.');
          raise exception 'rechazado' using errcode = 'LF001';
        end if;
        v_r := core.assign_role(p_user_id, v_item ->> 'role_code', (v_item ->> 'scope_type')::core.scope_type,
                                v_dg, v_db, v_dr, v_until, p_reason);
        if v_r ->> 'result' = 'denied' then
          raise exception 'rechazado' using errcode = 'LF001';
        end if;
        v_waiting := v_waiting + (v_r ->> 'result' = 'pending_approval')::int;
      end loop;
    end if;

    -- Cambiar un rol por otro que espera una aprobación dejaría a la persona sin el de antes (y quizás sin ninguno)
    -- hasta que alguien decida. Primero se pide el nuevo.
    if v_removed > 0 and v_waiting > 0 then
      raise exception 'El rol nuevo espera una aprobación: guardalo primero y, cuando lo aprueben, quitá el anterior.'
        using errcode = '23514';
    end if;
  exception
    when sqlstate 'LF001' then
      -- El rechazo se registra igual que por assign_role o revoke_role: con el rol y el lugar.
      return core.deny(v_op, v_r ->> 'message', p_user_id, v_detail || jsonb_build_object('from', 'core.save_user_sheet'),
                       v_dg, v_db, v_dr);
  end;

  v_pending := v_pending + v_waiting;
  return jsonb_build_object(
    'result', case when v_pending > 0 then 'pending_approval' else 'applied' end,
    'pending', v_pending,
    -- Quitarle su último rol puede dejarla fuera de lo que esta sesión ve: la pantalla vuelve a la lista.
    'still_visible', core.can_view_user(p_user_id),
    'message', case when v_pending = 0 then 'Cambios guardados.'
                    when v_pending = 1 then 'Guardado. Un cambio de rol queda pendiente hasta que otra persona lo apruebe.'
                    else 'Guardado. ' || v_pending || ' cambios de rol quedan pendientes hasta que otra persona los apruebe.' end);
end
$$;
comment on function core.save_user_sheet(uuid, text, jsonb, text) is
  'Guarda la ficha de una persona en una transacción, con motivo y sello: profile (nombre y apellido: pide users.manage y tener todos sus permisos; puesto y área: solo users.manage en todos sus lugares), roles_remove (asignaciones) y roles_add (rol, lugar y, opcional, valid_until: hasta el final de ese día en Argentina; ADR-0084). Los roles pasan por revoke_role y assign_role, con sus permisos y aprobaciones. Si algo se rechaza, no queda nada y el rechazo se registra.';
revoke execute on function core.save_user_sheet(uuid, text, jsonb, text) from public;
grant execute on function core.save_user_sheet(uuid, text, jsonb, text) to authenticated;

-- La lista y la ficha muestran hasta cuándo vale cada rol («hasta el 31/12/2026», ADR-0084).
create or replace function core.users_dashboard(p_search text default null, p_brand_id uuid default null,
                                     p_restaurant_id uuid default null, p_status text default null,
                                     p_after_key text default null, p_after_id uuid default null,
                                     p_limit integer default 25, p_user_id uuid default null,
                                     p_role_code text default null, p_area_id uuid default null)
returns table (id uuid, first_name text, last_name text, email text, status core.account_status, locked boolean,
               roles jsonb, sort_key text, job_title text, area_name text, last_seen_at timestamptz)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_search text := nullif(lower(btrim(p_search)), '');
  v_r      org.restaurants;
  v_b      org.brands;
begin
  if p_status is not null and p_status not in ('active', 'suspended', 'deactivated', 'locked') then
    raise exception 'Filtro de estado inválido.' using errcode = '22023';
  end if;
  if (p_after_key is null) <> (p_after_id is null) then
    raise exception 'La página siguiente necesita la clave y el id.' using errcode = '22023';
  end if;
  if p_restaurant_id is not null then
    select * into v_r from org.restaurants where org.restaurants.id = p_restaurant_id;
  end if;
  if p_brand_id is not null then
    select * into v_b from org.brands where org.brands.id = p_brand_id;
  end if;

  return query
  with visible as (select v as user_id from core.visible_user_ids() as v),
       visible_assignments as (select v as assignment_id from core.visible_assignment_ids() as v)
  select p.id, p.first_name, p.last_name, p.email, p.status,
         coalesce(p.locked_until > now(), false),
         coalesce((
           select jsonb_agg(jsonb_build_object(
                    'assignment_id', a.id, 'role_code', r.code, 'role_name', r.name, 'scope_type', a.scope_type,
                    'scope_name', coalesce(rs.name, b.name, g.name), 'valid_until', a.valid_until)
                  order by r.level)
             from core.user_role_assignments a
             -- Solo los roles que la sesión puede ver (la misma regla que la RLS).
             join visible_assignments va on va.assignment_id = a.id
             join core.roles r on r.id = a.role_id
             join org.groups g on g.id = a.group_id
             left join org.brands b on b.id = a.brand_id
             left join org.restaurants rs on rs.id = a.restaurant_id
            where a.user_id = p.id and a.deleted_at is null
              and a.valid_from <= now() and (a.valid_until is null or a.valid_until > now())), '[]'::jsonb),
         lower(coalesce(p.last_name, '') || ' ' || coalesce(p.first_name, '') || ' ' || p.email) as sort_key,
         p.job_title,
         (select ar.name || ' · ' || rs.name from org.areas ar join org.restaurants rs on rs.id = ar.restaurant_id where ar.id = p.area_id),
         -- El último acceso solo para quien administra a la persona (respuesta 2 de Joaco).
         case when core.can_administer_user(p.id) then p.last_seen_at end
    from core.user_profiles p
    join visible vis on vis.user_id = p.id
   where p.deleted_at is null
     and (p_user_id is null or p.id = p_user_id)
     and (v_search is null
          or position(v_search in lower(coalesce(p.first_name, '') || ' ' || coalesce(p.last_name, '') || ' ' || p.email
                                        || ' ' || coalesce(p.username, '') || ' ' || coalesce(p.job_title, ''))) > 0)
     and (p_status is null
          or (p_status = 'active' and p.status = 'active' and (p.locked_until is null or p.locked_until <= now()))
          or (p_status = 'suspended' and p.status = 'suspended')
          or (p_status = 'deactivated' and p.status = 'deactivated')
          or (p_status = 'locked' and p.locked_until > now()))
     and (p_area_id is null or p.area_id = p_area_id)
     -- Por rol: solo entre los roles que la sesión puede ver.
     and (p_role_code is null or exists (
           select 1 from core.user_role_assignments a
             join visible_assignments va on va.assignment_id = a.id
             join core.roles r on r.id = a.role_id and r.code = p_role_code
            where a.user_id = p.id and a.deleted_at is null
              and a.valid_from <= now() and (a.valid_until is null or a.valid_until > now())))
     -- Quienes tienen acceso a ese local o a esa marca (incluidos los roles de grupo).
     and (p_restaurant_id is null or exists (
           select 1 from core.user_role_assignments a
            where a.user_id = p.id and a.deleted_at is null and a.group_id = v_r.group_id
              and a.valid_from <= now() and (a.valid_until is null or a.valid_until > now())
              and (a.scope_type = 'group'
                   or (a.scope_type = 'brand' and a.brand_id = v_r.brand_id)
                   or (a.scope_type = 'restaurant' and a.restaurant_id = v_r.id))))
     and (p_brand_id is null or exists (
           select 1 from core.user_role_assignments a
            where a.user_id = p.id and a.deleted_at is null and a.group_id = v_b.group_id
              and a.valid_from <= now() and (a.valid_until is null or a.valid_until > now())
              and (a.scope_type = 'group' or a.brand_id = v_b.id)))
     and (p_after_key is null
          or (lower(coalesce(p.last_name, '') || ' ' || coalesce(p.first_name, '') || ' ' || p.email), p.id) > (p_after_key, p_after_id))
   order by 8, 1
   limit least(greatest(coalesce(p_limit, 25), 1), 100);
end
$$;

-- Un rol con fecha que se aprueba cuando ya venció no se aplica: se avisa en lugar de chocar con la vigencia (ADR-0084).
create or replace function core.apply_role_assignment(p_request_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_req  workflow.approval_requests := workflow.approved_request(p_request_id);
  v_code text;
  v_p    jsonb := v_req.proposed_changes;
  v_role uuid := (v_req.proposed_changes ->> 'role_id')::uuid;
  v_scope core.scope_type := (v_req.proposed_changes ->> 'scope_type')::core.scope_type;
  v_brand uuid := (v_req.proposed_changes ->> 'brand_id')::uuid;
  v_rest  uuid := (v_req.proposed_changes ->> 'restaurant_id')::uuid;
begin
  select w.code into v_code from workflow.approval_workflows w where w.id = v_req.workflow_id;

  -- Quien pidió todavía puede pedirlo.
  if v_code in ('core.assign_superadmin', 'core.assign_by_superadmin') then
    if not core.user_has_role_for_scope(v_req.requested_by, array['superadmin'], 'group', v_req.group_id) then
      perform workflow.cannot_apply('quien la pidió ya no es Superadministrador');
    end if;
  elsif not core.user_has_permission_for_scope(v_req.requested_by, 'roles.assign', v_scope, v_req.group_id, v_brand, v_rest)
     or cardinality(core.user_missing_permissions_for_role(v_req.requested_by, v_role, v_scope, v_req.group_id, v_brand, v_rest)) > 0 then
    perform workflow.cannot_apply('quien la pidió ya no tiene permiso para dar ese rol');
  end if;

  -- Lo que se aprobó es lo que se aplica: el rol no cambió de permisos desde el pedido.
  if to_jsonb(core.role_permission_codes(v_role)) is distinct from v_p -> 'role_permissions' then
    perform workflow.cannot_apply('los permisos del rol cambiaron desde que se pidió');
  end if;
  if not exists (select 1 from core.user_profiles u
                  where u.id = (v_p ->> 'user_id')::uuid and u.status = 'active' and u.deleted_at is null) then
    perform workflow.cannot_apply('la persona ya no tiene la cuenta activa');
  end if;
  -- El lugar sigue vigente y abierto, y la persona no junta aprobar con administrar la seguridad.
  perform core.check_scope(v_scope, v_req.group_id, v_brand, v_rest);
  perform core.check_person_separation((v_p ->> 'user_id')::uuid, v_role, v_req.group_id);

  -- La membresía pudo terminar mientras la solicitud esperaba.
  if not core.membership_covers((v_p ->> 'user_id')::uuid, v_scope, v_req.group_id, v_brand, v_rest) then
    perform workflow.cannot_apply('la persona ya no trabaja en ese lugar');
  end if;

  if (v_p ->> 'valid_until')::timestamptz <= now() then
    perform workflow.cannot_apply('la fecha hasta la que valía el rol ya pasó');
  end if;

  perform core.set_change_context('Rol aprobado (solicitud ' || p_request_id || ')', 'manual');
  insert into core.user_role_assignments (user_id, role_id, scope_type, group_id, brand_id, restaurant_id, valid_until)
  values ((v_p ->> 'user_id')::uuid, v_role, v_scope, v_req.group_id, v_brand, v_rest, (v_p ->> 'valid_until')::timestamptz);
end
$$;
