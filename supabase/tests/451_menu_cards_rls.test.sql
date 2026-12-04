-- Cartas versionadas (Prompt 7, ADR-0078): quién ve y quién arma cartas en cada rol y alcance, que nadie escriba las
-- tablas directo, el lote que se rechaza entero, la auditoría con motivo y los horarios de Configuración.
-- Seed: CARTA-PAS-001 (de la marca Pastas, publicada) y CARTA-PAS-002 (excepción de Pastas Centro, en borrador). Acá se
-- suma una excepción de Pastas Norte. Usuarios: Dirección 402, Director de Pastas 403, Gerente de Centro 404, Controller
-- 407, Compras 408, Cocinero de Centro 409, Auditor 410.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(32);

create function pg_temp.u(p_n int) returns uuid language sql as $$
  select format('00000000-0000-4000-8000-%s', lpad(p_n::text, 12, '0'))::uuid
$$;
grant execute on function pg_temp.u(int) to authenticated;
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
    v := 'ERROR ' || sqlstate;
  end;
  reset role;
  perform set_config('request.jwt.claims', '', true);
  return v;
end
$$;
create function pg_temp.menu(p_code text) returns uuid language sql as $$
  select id from menu.menus where code = p_code
$$;
grant execute on function pg_temp.menu(text) to authenticated;
create function pg_temp.open_version(p_code text) returns uuid language sql as $$
  select v.id from menu.menu_versions v join menu.menus m on m.id = v.menu_id
   where m.code = p_code and v.status in ('draft', 'in_review')
$$;
grant execute on function pg_temp.open_version(text) to authenticated;
create function pg_temp.codes(p_user uuid) returns text language sql as $$
  select pg_temp.q(p_user, 'select string_agg(code, '','' order by code) from menu.menus')
$$;

-- La excepción de Pastas Norte (por el circuito: la arma el Director).
select pg_temp.q(pg_temp.u(403), format($s$select menu.create_menu(%L, %L, %L, %L, 'Carta de Norte', 'Norte tiene la suya')::text$s$,
                                        pg_temp.u(101), pg_temp.u(202),
                                        (select id from menu.sales_channels where group_id = pg_temp.u(1) and is_base),
                                        (select id from menu.service_periods where group_id = pg_temp.u(1) and name = 'Noche')));

-- ---------------------------------------------------------------------------
-- 1. Quién ve qué
-- ---------------------------------------------------------------------------
select is(pg_temp.codes(pg_temp.u(402)), 'CARTA-PAS-001,CARTA-PAS-002,CARTA-PAS-003', 'Dirección ve todas');
select is(pg_temp.codes(pg_temp.u(403)), 'CARTA-PAS-001,CARTA-PAS-002,CARTA-PAS-003', 'el Director, las de su marca');
select is(pg_temp.codes(pg_temp.u(404)), 'CARTA-PAS-001,CARTA-PAS-002',
          'el Gerente de Centro: la de la marca y la de su local, no la de Norte');
select is(pg_temp.codes(pg_temp.u(408)), 'CARTA-PAS-001,CARTA-PAS-002,CARTA-PAS-003', 'Compras las ve');
select is(pg_temp.codes(pg_temp.u(410)), 'CARTA-PAS-001,CARTA-PAS-002,CARTA-PAS-003', 'el Auditor las ve');
select is(pg_temp.codes(pg_temp.u(409)), null, 'el Cocinero no ve cartas');
select is(pg_temp.q(pg_temp.u(409), 'select count(*)::text from menu.menu_version_items'), '0',
          'ni sus platos');
select is(pg_temp.q(pg_temp.u(409), 'select menu.menus_overview()::text'), null, 'ni el listado');
select is(pg_temp.q(pg_temp.u(404), format('select menu.menu_sheet(%L)::text', pg_temp.menu('CARTA-PAS-003'))), null,
          'el Gerente de Centro no abre la carta de Norte');
select is(pg_temp.q(pg_temp.u(404), format('select menu.menu_print(%L)::text', pg_temp.open_version('CARTA-PAS-003'))), null,
          'ni la imprime');
select is(pg_temp.q(pg_temp.u(404), format($s$select jsonb_array_length(menu.menus_overview(%L) -> 'menus')::text$s$,
                                           pg_temp.u(201))),
          '2', 'con su local elegido, el listado trae la de la marca y la de su local');
select is(pg_temp.q(pg_temp.u(402), 'select count(*)::text from menu.service_periods'), '4', 'los horarios los ve quien ve cartas');

-- Márgenes: Compras ve la carta pero no el impacto.
select is(pg_temp.q(pg_temp.u(408), format($s$select concat_ws('|', (s -> 'impact')::text, s ->> 'impact_reason', s ->> 'can_see_margins')
                                                from menu.menu_sheet(%L) s$s$, pg_temp.menu('CARTA-PAS-002'))),
          'null|No ves costos ni márgenes en este local.|false', 'Compras no ve el impacto, y dice por qué');
select ok(pg_temp.q(pg_temp.u(404), format($s$select menu.menu_sheet(%L) -> 'impact' ->> 'items'$s$,
                                           pg_temp.menu('CARTA-PAS-002'))) is not null,
          'el Gerente sí, en su local');

-- Qué puede hacer cada uno en la ficha.
select is(pg_temp.q(pg_temp.u(410), format($s$select concat_ws('|', s ->> 'can_edit', s ->> 'can_new_version', jsonb_array_length(s -> 'candidates'))
                                                from menu.menu_sheet(%L) s$s$, pg_temp.menu('CARTA-PAS-002'))),
          'false|false|0', 'el Auditor solo lee');
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.menu_sheet(%L) ->> 'can_edit'$s$, pg_temp.menu('CARTA-PAS-002'))),
          'true', 'el Director edita el borrador');

-- ---------------------------------------------------------------------------
-- 2. Quién arma cartas
-- ---------------------------------------------------------------------------
select is(pg_temp.q(pg_temp.u(404), format($s$select menu.save_menu_draft(%L, '{"name":"Mía"}', 'Cambio')->>'result'$s$,
                                           pg_temp.open_version('CARTA-PAS-002'))),
          'denied', 'el Gerente no arma cartas (ni la de su local)');
select is(pg_temp.q(pg_temp.u(408), format($s$select menu.submit_menu_version(%L, 'La mando')->>'result'$s$,
                                           pg_temp.open_version('CARTA-PAS-002'))),
          'denied', 'Compras no manda cartas a aprobar');
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.create_menu(%L, null,
                                               (select id from menu.sales_channels where group_id = %L and is_base),
                                               (select id from menu.service_periods where group_id = %L and name = 'Noche'),
                                               'De otra marca', 'Prueba') ->> 'result'$s$,
                                           pg_temp.u(102), pg_temp.u(1), pg_temp.u(1))),
          'denied', 'el Director de Pastas no arma cartas de Parrilla');
select is(pg_temp.q(pg_temp.u(407), format($s$select menu.save_menu_draft(%L, '{"name":"Carta del mediodía"}', 'Nombre más claro')->>'result'$s$,
                                           pg_temp.open_version('CARTA-PAS-002'))),
          'applied', 'el Controller sí');
select ok(exists (select 1 from audit.authentication_security_events e
                   where e.event_type = 'operation_denied' and e.operation = 'menu.save_menu_draft'
                     and e.actor_id = pg_temp.u(404) and e.scope_restaurant_id = pg_temp.u(201)),
          'el intento negado queda registrado');

-- Nadie escribe las tablas directo.
select is(pg_temp.q(pg_temp.u(402), format($s$update menu.menus set name = 'X' where id = %L returning name$s$,
                                           pg_temp.menu('CARTA-PAS-002'))),
          'ERROR 42501', 'ni Dirección cambia una carta por fuera de las funciones');
select is(pg_temp.q(pg_temp.u(402), format($s$insert into menu.menu_version_items (group_id, menu_version_id, menu_item_id, section, sort_order)
                                               values (%L, %L, %L, 'X', 1) returning id::text$s$,
                                           pg_temp.u(1), pg_temp.open_version('CARTA-PAS-002'), pg_temp.u(2001))),
          'ERROR 42501', 'ni agrega platos');
select is(pg_temp.q(pg_temp.u(402), 'select menu.apply_menu_version(gen_random_uuid())::text'), 'ERROR 42501',
          'la función que publica no se llama desde la API');

-- ---------------------------------------------------------------------------
-- 3. El lote entero o nada, y la auditoría
-- ---------------------------------------------------------------------------
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.save_menu_draft(%L, jsonb_build_object(
                                               'name', 'No se guarda',
                                               'remove', jsonb_build_array(%L),
                                               'add', jsonb_build_array(gen_random_uuid())), 'Lote con error')::text$s$,
                                           pg_temp.open_version('CARTA-PAS-002'), pg_temp.u(2001))),
          'ERROR 23514', 'un plato que no es de la marca rechaza el lote');
select is((select name || '|' || (select count(*) from menu.menu_version_items l
                                    where l.menu_version_id = pg_temp.open_version('CARTA-PAS-002') and l.deleted_at is null
                                      and l.menu_item_id = pg_temp.u(2001))
             from menu.menus where code = 'CARTA-PAS-002'),
          'Carta del mediodía|1', 'y no guarda nada: ni el nombre ni la baja');
select ok(exists (select 1 from audit.audit_events e
                   where e.table_name = 'menus' and e.record_id = pg_temp.menu('CARTA-PAS-002') and e.action = 'update'
                     and e.actor_user_id = pg_temp.u(407) and e.reason = 'Nombre más claro'),
          'el cambio del Controller queda auditado con su motivo');
select ok(exists (select 1 from audit.audit_events e
                   where e.table_name = 'menu_version_items' and e.reason = 'Los Sorrentinos siguen en prueba'),
          'la baja de un plato también');

-- ---------------------------------------------------------------------------
-- 4. Horarios de carta (Configuración)
-- ---------------------------------------------------------------------------
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.save_service_periods(%L, '[{"name":"Brunch"}]', 'Abrimos brunch')->>'result'$s$,
                                           pg_temp.u(1))),
          'denied', 'el Director no cambia los horarios');
select is(pg_temp.q(pg_temp.u(407), format($s$select menu.save_service_periods(%L, jsonb_build_array(
                                               jsonb_build_object('name', 'Brunch'),
                                               jsonb_build_object('id', (select id from menu.service_periods where group_id = %L and name = 'Menú ejecutivo'),
                                                                  'is_active', false)), 'Brunch sí, ejecutivo no')->>'changes'$s$,
                                           pg_temp.u(1), pg_temp.u(1))),
          '2', 'el Controller agrega uno y da de baja otro, en lote');
select is(pg_temp.q(pg_temp.u(407), format($s$select menu.save_service_periods(%L, '[{"name":"brunch"}]', 'Repetido')::text$s$,
                                           pg_temp.u(1))),
          'ERROR 23505', 'un nombre repetido (sin importar mayúsculas) no');
select is(pg_temp.q(pg_temp.u(403), $s$select string_agg(p ->> 'name', ',') from jsonb_array_elements(menu.menus_overview() -> 'periods') p$s$),
          'Todo el día,Mediodía,Noche,Brunch', 'el modal ofrece solo los activos');

select * from finish();
rollback;
