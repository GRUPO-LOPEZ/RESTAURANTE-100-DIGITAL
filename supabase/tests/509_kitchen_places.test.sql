-- Cocina, base (ADR-0100): roles y permisos, temperaturas, partidas, turnos, día de cocina y vida útil.
-- Personas del seed: ...0404 Gerente (Pastas Centro), ...0405 Chef de Pastas, ...0406 Jefe de cocina (Centro),
-- ...0409 Cocinera (Centro), ...0414 Usuario de carga (Centro), ...0415 Auditor de procesos (grupo).
-- Locales: ...0201 Pastas Centro, ...0203 Parrilla Centro (otra marca).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(28);

create function pg_temp.q(p_user uuid, p_sql text)
returns text
language plpgsql
as $$
declare
  v text;
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_user, 'role', 'authenticated', 'aal', 'aal2')::text, true);
  set local role authenticated;
  begin
    execute p_sql into v;
  exception when others then
    v := 'ERROR ' || sqlstate || ' ' || sqlerrm;
  end;
  reset role;
  perform set_config('request.jwt.claims', '', true);
  return v;
end
$$;
create function pg_temp.u(p_n int) returns uuid language sql as $$
  select format('00000000-0000-4000-8000-%s', lpad(p_n::text, 12, '0'))::uuid
$$;
create function pg_temp.save_temp(p_user int, p_local int, p_changes text) returns text language sql as $$
  select pg_temp.q(pg_temp.u(p_user), format('select production.save_thresholds(%L, %L::jsonb, %L) ->> %L',
                                              pg_temp.u(p_local), p_changes, 'Ajuste del bromatólogo', 'result'))
$$;

-- Permisos: quién carga y quién no ve el historial.
select is(pg_temp.q(pg_temp.u(414), format('select core.has_permission(%L, %L)::text', 'production.record', pg_temp.u(201))), 'true',
          'el Usuario de carga carga en su local');
select is(pg_temp.q(pg_temp.u(414), format('select core.has_permission(%L, %L)::text', 'production.record', pg_temp.u(203))), 'false',
          'y no en otro local');
select is(pg_temp.q(pg_temp.u(414), format('select core.has_permission(%L, %L)::text', 'production.view', pg_temp.u(201))), 'false',
          'no ve el historial');
select is(pg_temp.q(pg_temp.u(414), format('select core.has_permission(%L, %L)::text', 'costing.view_costs', pg_temp.u(201))), 'false',
          'ni costos');
select is(pg_temp.q(pg_temp.u(415), format('select core.has_permission(%L, %L)::text', 'production.record', pg_temp.u(201))), 'false',
          'el Auditor de procesos no carga');
select ok(not has_function_privilege('anon', 'production.save_thresholds(uuid,jsonb,text)', 'execute'), 'anónimo no guarda');
select ok(not has_table_privilege('authenticated', 'production.safety_settings', 'insert'), 'nadie escribe la tabla directo');

-- La matriz completa de Cocina, rol por rol.
select is(
  (select string_agg(r.code || ':' || x.perms, ' ' order by r.code collate "C")
     from core.roles r
     join lateral (select string_agg(split_part(p.code, '.', 2), ',' order by p.code collate "C") as perms
                     from core.role_permissions rp join core.permissions p on p.id = rp.permission_id and p.module = 'production'
                    where rp.role_id = r.id and rp.deleted_at is null) x on x.perms is not null),
  'brand_director:manage_devices,manage_kitchen,manage_settings,manage_templates,print_labels,record,resolve_alerts,toggle_items,view cook:print_labels,record data_entry:print_labels,record '
  || 'executive_chef:manage_devices,manage_kitchen,manage_settings,manage_templates,print_labels,record,resolve_alerts,toggle_items,view '
  || 'general_management:view head_chef:manage_devices,print_labels,record,resolve_alerts,toggle_items,view process_auditor:view '
  || 'restaurant_manager:manage_devices,manage_kitchen,print_labels,record,resolve_alerts,toggle_items,view '
  || 'superadmin:manage_devices,manage_kitchen,manage_settings,manage_templates,print_labels,record,resolve_alerts,toggle_items,view',
  'los permisos de Cocina, rol por rol (ADR-0100)');

-- Temperaturas.
select is(pg_temp.q(pg_temp.u(405), format($$select limit_value::text || ' ' || is_default::text from production.thresholds(%L) where parameter = 'poultry_core'$$, pg_temp.u(201))),
          '74.00 true', 'sin cargar, rige el valor de referencia');
select is(pg_temp.save_temp(405, 201, '[{"parameter":"poultry_core","limit_value":75,"warn_value":77}]'), 'applied', 'el Chef cambia una temperatura');
select is(pg_temp.q(pg_temp.u(405), format($$select limit_value::text || ' ' || warn_value::text || ' ' || pending_validation::text from production.thresholds(%L) where parameter = 'poultry_core'$$, pg_temp.u(201))),
          '75.00 77.00 true', 'rige la nueva, a validar');
select is(pg_temp.save_temp(404, 201, '[{"parameter":"fridge","limit_value":4}]'), 'denied', 'el Gerente no cambia temperaturas');
select is(pg_temp.save_temp(405, 203, '[{"parameter":"fridge","limit_value":4}]'), 'denied', 'el Chef de Pastas no toca Parrilla');
select alike(pg_temp.save_temp(405, 201, '[{"parameter":"poultry_core","limit_value":75,"warn_value":70}]'), 'ERROR 23514%',
            '«Atención desde» del lado prohibido se rechaza');
select is(pg_temp.q(pg_temp.u(414), format('select count(*)::text from production.thresholds(%L)', pg_temp.u(201))), '0',
          'quien solo carga no lee la configuración');
select ok(exists (select 1 from audit.audit_events where table_name = 'safety_settings' and reason = 'Ajuste del bromatólogo'
                     and actor_user_id = pg_temp.u(405)), 'el cambio queda auditado con quién y por qué');

-- Partidas y turnos.
select is(pg_temp.q(pg_temp.u(404), format($$select production.save_kitchen(%L, %L::jsonb, '[{"name":"Madrugada","starts_at":"04:00","ends_at":"07:00"}]', 'Turno nuevo del local') ->> 'result'$$,
            pg_temp.u(201), (select jsonb_build_array(jsonb_build_object('station_id', id, 'enabled', true)) from catalog.kitchen_stations
                               where name = 'Plonge' and group_id = (select group_id from org.restaurants where id = pg_temp.u(201))))),
          'applied', 'el Gerente habilita una partida y agrega un turno');
select is(pg_temp.q(pg_temp.u(406), format($$select production.save_kitchen(%L, '[]', '[]', 'Prueba sin permiso') ->> 'result'$$, pg_temp.u(201))),
          'denied', 'el Jefe de cocina no arma la cocina');
select alike(pg_temp.q(pg_temp.u(404), format($$select production.save_kitchen(%L, '[]', '[{"name":"Mal","starts_at":"10:00","ends_at":"10:00"}]', 'Turno sin horas') ->> 'result'$$, pg_temp.u(201))),
            'ERROR 23514%', 'un turno que empieza y termina a la misma hora se rechaza');
select is(pg_temp.q(pg_temp.u(409), 'select count(*)::text from production.restaurant_shifts'), '0', 'la Cocinera no lee la configuración de turnos');

-- Día de cocina: con la noche de 19 a 02 (seed), el día termina a las 03.
create function pg_temp.day(p_local_time text) returns text language sql as $$
  select production.kitchen_day(pg_temp.u(201), (p_local_time::timestamp at time zone 'America/Argentina/Buenos_Aires'))::text
$$;
select is(pg_temp.day('2027-03-05 01:59'), '2027-03-04', '01:59 es del día anterior');
select is(pg_temp.day('2027-03-05 02:59'), '2027-03-04', 'la ventana de cierre también');
select is(pg_temp.day('2027-03-05 03:00'), '2027-03-05', 'a las 03 empieza el día nuevo');
select is(pg_temp.day('2027-04-01 00:30'), '2027-03-31', 'cruzando el mes');

-- Partidas en la lista del grupo, sin repetidas.
select is((select count(*)::int from catalog.kitchen_stations where group_id = pg_temp.u(1) and deleted_at is null
            and name in ('Fría', 'Caliente', 'Parrilla', 'Pastas', 'Pastelería', 'Plonge', 'Depósito')), 7, 'están las 7 partidas');

-- Vida útil: viaja a la versión nueva y no cambia en la vigente.
create function pg_temp.pub() returns uuid language sql as $$
  select v.id from recipes.recipe_versions v where v.status = 'published' and v.deleted_at is null order by v.id limit 1
$$;
select throws_ok($$update recipes.recipe_versions set shelf_life_hours = 48 where id = pg_temp.pub()$$, '42501', null,
                 'la vida útil de una versión vigente no se cambia');
select throws_ok($$update recipes.recipe_versions set shelf_life_hours = 0 where status = 'draft'$$, '23514', null,
                 'la vida útil es de al menos una hora');
select col_type_is('recipes', 'recipe_versions', 'food_safety_category', 'recipes.food_safety_category', 'tipo de alimento en la versión');

select * from finish();
rollback;
