-- Cartas versionadas (Prompt 7, ADR-0078): la estructura, el circuito borrador → en revisión → publicada (y el rechazo
-- y el retiro que la devuelven a borrador), quién aprueba (Dirección General, nunca quien la mandó), lo inmutable de una
-- publicada, el congelado de precios y alérgenos («Hay precios nuevos»), la versión nueva que archiva la anterior, el
-- aviso a los locales, el impacto sin mix, los platos en prueba con su gracia y la carta para imprimir (sin costos).
-- Seed: la «Carta de salón» de Pastas (CARTA-PAS-001, Salón · Todo el día) publicada en su versión 1, sin los Sorrentinos
-- (2005, en prueba y sin precio); la «Carta de mediodía» de Pastas Centro (CARTA-PAS-002) en borrador.
-- Usuarios: Dirección 402 y 412, Director de Marca 403, Gerente de Centro 404, Controller 407.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(53);

create function pg_temp.u(p_n int) returns uuid language sql as $$
  select format('00000000-0000-4000-8000-%s', lpad(p_n::text, 12, '0'))::uuid
$$;
grant execute on function pg_temp.u(int) to authenticated;
-- Corre una consulta con la sesión de un usuario (MFA hecha); un error vuelve como «ERROR <código>».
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
create function pg_temp.period(p_name text) returns uuid language sql as $$
  select id from menu.service_periods where group_id = pg_temp.u(1) and name = p_name
$$;
grant execute on function pg_temp.period(text) to authenticated;
create function pg_temp.salon() returns uuid language sql as $$
  select id from menu.sales_channels where group_id = pg_temp.u(1) and is_base and deleted_at is null
$$;
grant execute on function pg_temp.salon() to authenticated;
create function pg_temp.menu(p_code text) returns uuid language sql as $$
  select id from menu.menus where code = p_code
$$;
grant execute on function pg_temp.menu(text) to authenticated;
create function pg_temp.ver(p_code text, p_number int) returns menu.menu_versions language sql as $$
  select v.* from menu.menu_versions v join menu.menus m on m.id = v.menu_id
   where m.code = p_code and v.version_number = p_number
$$;
grant execute on function pg_temp.ver(text, int) to authenticated;

-- ---------------------------------------------------------------------------
-- 1. Estructura
-- ---------------------------------------------------------------------------
select is((select count(*)::int from pg_class c join pg_namespace n on n.oid = c.relnamespace
            where n.nspname = 'menu' and c.relname in ('service_periods', 'menus', 'menu_versions', 'menu_version_items')
              and c.relkind = 'r' and c.relrowsecurity),
          4, 'las 4 tablas de las cartas, con RLS');
select is((select array_agg(c.relname::text order by c.relname) from pg_trigger g join pg_class c on c.oid = g.tgrelid
             join pg_namespace n on n.oid = c.relnamespace
            where n.nspname = 'menu' and g.tgname = 'log_change'
              and c.relname in ('service_periods', 'menus', 'menu_versions', 'menu_version_items')),
          array['menu_version_items', 'menu_versions', 'menus', 'service_periods'], 'y las 4 auditadas');
select is((select array_agg(r.code order by r.code) from core.role_permissions rp
             join core.roles r on r.id = rp.role_id join core.permissions p on p.id = rp.permission_id
            where p.code = 'menu.publish_menus' and rp.deleted_at is null),
          array['general_management'], 'publicar cartas: solo Dirección General');
select ok((select is_sensitive from core.permissions where code = 'menu.publish_menus'), 'y es un permiso sensible');
select is((select apply_function::text || '|' || required_permission || '|' || array_to_string(approver_role_codes, ',')
             from workflow.approval_workflows where code = 'menu.publish_menu'),
          'menu.apply_menu_version(uuid)|menu.publish_menus|general_management', 'la aprobación de cartas');
select is((select array_agg(name order by sort_order) from menu.service_periods where group_id = pg_temp.u(1)),
          array['Todo el día', 'Mediodía', 'Noche', 'Menú ejecutivo'], 'los 4 horarios de carta del grupo');
-- Un grupo nuevo nace con sus horarios.
select core.set_change_context('Prueba', 'maintenance');
insert into org.groups (id, name) values ('99999999-0000-4000-8000-000000000001', 'Grupo de prueba');
select is((select count(*)::int from menu.service_periods where group_id = '99999999-0000-4000-8000-000000000001'), 4,
          'un grupo nuevo nace con los 4 horarios');

-- ---------------------------------------------------------------------------
-- 2. El seed: una publicada y un borrador
-- ---------------------------------------------------------------------------
select is((select status::text || '|' || (published_by = pg_temp.u(402))::text from pg_temp.ver('CARTA-PAS-001', 1)),
          'published|true', 'la carta de salón está publicada y la aprobó Dirección');
select is((select count(*)::int from menu.menu_version_items
            where menu_version_id = (pg_temp.ver('CARTA-PAS-001', 1)).id and deleted_at is null
              and list_value is not null and display_name is not null and allergens is not null),
          14, 'sus 14 platos, con precio, nombre y alérgenos congelados');

-- ---------------------------------------------------------------------------
-- 3. El alta y el borrador
-- ---------------------------------------------------------------------------
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.create_menu(%L, null, %L, %L, 'Carta de la noche', 'Abrimos de noche') ->> 'code'$s$,
                                           pg_temp.u(101), pg_temp.salon(), pg_temp.period('Noche'))),
          'CARTA-PAS-003', 'el Director de Marca arma una carta: código automático');
select is((select status::text || '|' || (select count(*) from menu.menu_version_items l
                                            where l.menu_version_id = v.id and l.deleted_at is null)
             from pg_temp.ver('CARTA-PAS-003', 1) v),
          'draft|15', 'nace en borrador 1 con los 15 platos de la marca que se venden');
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.create_menu(%L, null, %L, %L, 'Otra', 'Duplicada')::text$s$,
                                           pg_temp.u(101), pg_temp.salon(), pg_temp.period('Noche'))),
          'ERROR 23505', 'una sola carta por marca, local, canal y horario');
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.create_menu(%L, %L, %L, %L, 'Otra', 'Local de otra marca')::text$s$,
                                           pg_temp.u(101), pg_temp.u(203), pg_temp.salon(), pg_temp.period('Noche'))),
          'ERROR 22023', 'el local tiene que ser de la marca');
-- Sin precio no se manda: los Sorrentinos no tienen precio.
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.submit_menu_version(%L, 'Lista para aprobar')::text$s$,
                                           (pg_temp.ver('CARTA-PAS-003', 1)).id)),
          'ERROR 23514', 'un plato sin precio en el canal no deja mandarla');
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.save_menu_draft(%L, jsonb_build_object(
                                               'name', 'Carta de noche',
                                               'remove', jsonb_build_array(%L),
                                               'items', jsonb_build_array(jsonb_build_object('menu_item_id', %L,
                                                 'section', 'Para compartir', 'sort_order', 5,
                                                 'description', 'Fileto casero'))), 'Sin los Sorrentinos') ->> 'changes'$s$,
                                           (pg_temp.ver('CARTA-PAS-003', 1)).id, pg_temp.u(2005), pg_temp.u(2001))),
          '3', 'guarda en lote: el nombre, una baja y la sección, el orden y la descripción de un plato');
select is((select section || '|' || sort_order || '|' || description_override from menu.menu_version_items
            where menu_version_id = (pg_temp.ver('CARTA-PAS-003', 1)).id and menu_item_id = pg_temp.u(2001)),
          'Para compartir|5|Fileto casero', 'y quedan en el borrador');
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.save_menu_draft(%L, jsonb_build_object('add', jsonb_build_array(%L)), 'Vuelve')->>'result'$s$,
                                           (pg_temp.ver('CARTA-PAS-003', 1)).id, pg_temp.u(2005))),
          'applied', 'un plato quitado se puede volver a agregar');
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.save_menu_draft(%L, jsonb_build_object('remove', jsonb_build_array(%L)), 'Se va')->>'result'$s$,
                                           (pg_temp.ver('CARTA-PAS-003', 1)).id, pg_temp.u(2005))),
          'applied', 'y quitar de nuevo');

-- ---------------------------------------------------------------------------
-- 4. Mandar, rechazar, retirar y aprobar
-- ---------------------------------------------------------------------------
select ok(pg_temp.q(pg_temp.u(403), format($s$select menu.submit_menu_version(%L, 'Lista para la noche') ->> 'request_id'$s$,
                                           (pg_temp.ver('CARTA-PAS-003', 1)).id)) is not null,
          'el Director la manda a aprobar');
select is((select status::text || '|' || (submitted_by = pg_temp.u(403))::text from pg_temp.ver('CARTA-PAS-003', 1)),
          'in_review|true', 'queda en revisión');
select is((select proposed_changes ->> 'items' from workflow.approval_requests
            where id = (pg_temp.ver('CARTA-PAS-003', 1)).request_id),
          '14', 'la solicitud dice cuántos platos lleva');
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.save_menu_draft(%L, '{"name":"Otra"}', 'Cambio de nombre')::text$s$,
                                           (pg_temp.ver('CARTA-PAS-003', 1)).id)),
          'ERROR 23514', 'en revisión no se cambia');
select is(pg_temp.q(pg_temp.u(402), format($s$select workflow.decide_approval(%L, 'rejected', 'Falta el postre') ->> 'result'$s$,
                                           (pg_temp.ver('CARTA-PAS-003', 1)).request_id)),
          'rejected', 'Dirección la rechaza');
select is((select status::text || '|' || (request_id is null)::text from pg_temp.ver('CARTA-PAS-003', 1)),
          'draft|true', 'y vuelve a borrador para corregirla');
select pg_temp.q(pg_temp.u(403), format($s$select menu.submit_menu_version(%L, 'Otra vez')::text$s$,
                                        (pg_temp.ver('CARTA-PAS-003', 1)).id));
select is(pg_temp.q(pg_temp.u(403), format($s$select workflow.cancel_request(%L, 'Me olvidé el postre') ->> 'result'$s$,
                                           (pg_temp.ver('CARTA-PAS-003', 1)).request_id)),
          'cancelled', 'quien la mandó la retira');
select is((select status::text from pg_temp.ver('CARTA-PAS-003', 1)), 'draft', 'y también vuelve a borrador');

-- Dirección (402) la manda: no la puede aprobar ella; sí la otra persona de Dirección (412).
select pg_temp.q(pg_temp.u(402), format($s$select menu.submit_menu_version(%L, 'La mando yo')::text$s$,
                                        (pg_temp.ver('CARTA-PAS-003', 1)).id));
select is(pg_temp.q(pg_temp.u(402), format($s$select workflow.decide_approval(%L, 'approved') ->> 'result'$s$,
                                           (pg_temp.ver('CARTA-PAS-003', 1)).request_id)),
          'denied', 'quien la mandó no la aprueba, aunque sea de Dirección');
select is(pg_temp.q(pg_temp.u(403), format($s$select workflow.decide_approval(%L, 'approved') ->> 'result'$s$,
                                           (pg_temp.ver('CARTA-PAS-003', 1)).request_id)),
          'denied', 'el Director de Marca no aprueba cartas');
select is(pg_temp.q(pg_temp.u(412), format($s$select workflow.decide_approval(%L, 'approved', 'Todo en orden') ->> 'result'$s$,
                                           (pg_temp.ver('CARTA-PAS-003', 1)).request_id)),
          'approved', 'otra persona de Dirección General la aprueba');
select is((select status::text || '|' || (published_by = pg_temp.u(412))::text || '|' || (published_at is not null)::text
             from pg_temp.ver('CARTA-PAS-003', 1)),
          'published|true|true', 'y queda publicada en el mismo acto');
select is((select display_name || '|' || menu_description || '|' || list_value::numeric(10,0) from menu.menu_version_items
            where menu_version_id = (pg_temp.ver('CARTA-PAS-003', 1)).id and menu_item_id = pg_temp.u(2001)),
          'Spaghetti al fileto|Fileto casero|12100', 'congela el nombre, la descripción propia y el precio');
select ok(exists (select 1 from core.notifications n
                   where n.kind = 'menu_published' and n.recipient_user_id = pg_temp.u(404)
                     and n.link = '/precios-y-carta/cartas/' || pg_temp.menu('CARTA-PAS-003')),
          'avisa al gerente de cada local de la marca, con el enlace a la carta');

-- ---------------------------------------------------------------------------
-- 5. Una publicada no se toca
-- ---------------------------------------------------------------------------
select throws_ok(format($s$update menu.menu_version_items set list_value = 1 where menu_version_id = %L$s$,
                        (pg_temp.ver('CARTA-PAS-003', 1)).id),
                 '42501', null, 'los platos de una publicada no se cambian');
select throws_ok(format($s$update menu.menu_versions set status = 'draft' where id = %L$s$,
                        (pg_temp.ver('CARTA-PAS-003', 1)).id),
                 '42501', null, 'una publicada no vuelve a borrador');
select throws_ok(format($s$delete from menu.menu_versions where id = %L$s$, (pg_temp.ver('CARTA-PAS-003', 1)).id),
                 '42501', null, 'ni se borra');

-- ---------------------------------------------------------------------------
-- 6. Congelado: un precio nuevo no cambia la publicada; una versión nueva lo toma
-- ---------------------------------------------------------------------------
select core.set_change_context('Prueba: precio nuevo', 'maintenance');
insert into menu.sale_prices (group_id, menu_item_id, brand_id, channel_id, list_value, vat_rate, valid_from)
values (pg_temp.u(1), pg_temp.u(2001), pg_temp.u(101), pg_temp.salon(), 12900, 0.21, recipes.today());
select is((select list_value::numeric(10,0) from menu.menu_version_items
            where menu_version_id = (pg_temp.ver('CARTA-PAS-001', 1)).id and menu_item_id = pg_temp.u(2001)),
          12100::numeric, 'la publicada sigue con el precio congelado');
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.menu_sheet(%L) ->> 'new_prices'$s$, pg_temp.menu('CARTA-PAS-001'))),
          'true', 'y la ficha avisa «Hay precios nuevos»');
select is(pg_temp.q(pg_temp.u(403), format($s$select (menu.menus_overview() -> 'menus') @> jsonb_build_array(jsonb_build_object('code', 'CARTA-PAS-001', 'new_prices', true))$s$)),
          'true', 'también el listado');
-- Una materia prima de los Ñoquis pasa a tener leche: la publicada no cambia; la versión nueva sí lo muestra.
insert into catalog.ingredient_allergens (group_id, ingredient_id, allergen_id, status, source)
select pg_temp.u(1), c.ingredient_id, a.id, 'contains', (enum_range(null::catalog.data_source))[1]
  from recipes.recipe_versions rv
  join recipes.recipe_components c on c.recipe_version_id = rv.id and c.deleted_at is null and c.ingredient_id is not null
  join catalog.allergens a on a.group_id = pg_temp.u(1) and a.name = 'Leche'
 where rv.recipe_id = (select recipe_id from menu.menu_items where id = pg_temp.u(2003)) and rv.status = 'published'
   and not exists (select 1 from catalog.ingredient_allergens x where x.ingredient_id = c.ingredient_id
                                                                   and x.allergen_id = a.id and x.deleted_at is null)
 limit 1;
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.new_menu_version(%L, 'Precios nuevos') ->> 'version_number'$s$,
                                           pg_temp.menu('CARTA-PAS-001'))),
          '2', 'el Director arma la versión 2');
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.new_menu_version(%L, 'Otra versión')::text$s$, pg_temp.menu('CARTA-PAS-001'))),
          'ERROR 23505', 'una sola versión abierta por carta');
select is(pg_temp.q(pg_temp.u(403), format($s$select (l -> 'allergens')::text from jsonb_array_elements(menu.menu_sheet(%L) -> 'lines') l
                                                where l ->> 'menu_item_id' = %L$s$,
                                           pg_temp.menu('CARTA-PAS-001'), pg_temp.u(2003))),
          '["Cereales con gluten", "Huevo", "Leche"]', 'el borrador muestra los alérgenos de hoy');
select is((select allergens::text from menu.menu_version_items
            where menu_version_id = (pg_temp.ver('CARTA-PAS-001', 1)).id and menu_item_id = pg_temp.u(2003)),
          '["Cereales con gluten", "Huevo"]', 'la publicada, los congelados');
select is(pg_temp.q(pg_temp.u(403), format($s$select concat_ws('|', d ->> 'against_version', jsonb_array_length(d -> 'added'),
                                                         jsonb_array_length(d -> 'removed'),
                                                         (d -> 'changed' -> 0 ->> 'before_value')::numeric(10,0),
                                                         (d -> 'changed' -> 0 ->> 'after_value')::numeric(10,0))
                                                from (select menu.menu_sheet(%L) -> 'diff' as d) x$s$, pg_temp.menu('CARTA-PAS-001'))),
          '1|0|0|12100|12900', 'qué cambia contra la publicada: el precio del Spaghetti');
select pg_temp.q(pg_temp.u(403), format($s$select menu.submit_menu_version(%L, 'Precios nuevos')::text$s$,
                                        (pg_temp.ver('CARTA-PAS-001', 2)).id));
select is(pg_temp.q(pg_temp.u(402), format($s$select workflow.decide_approval(%L, 'approved') ->> 'result'$s$,
                                           (pg_temp.ver('CARTA-PAS-001', 2)).request_id)),
          'approved', 'Dirección aprueba la versión 2');
select is((select string_agg(version_number || ':' || status::text || ':' || (archived_at is not null)::text, ','
                             order by version_number)
             from menu.menu_versions where menu_id = pg_temp.menu('CARTA-PAS-001')),
          '1:archived:true,2:published:false', 'la 1 queda archivada y la 2 publicada');
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.menu_sheet(%L) ->> 'new_prices'$s$, pg_temp.menu('CARTA-PAS-001'))),
          'false', 'y ya no hay precios nuevos');
select throws_ok(format($s$update menu.menu_versions set status = 'published' where id = %L$s$,
                        (pg_temp.ver('CARTA-PAS-001', 1)).id),
                 '42501', null, 'una archivada queda quieta');

-- ---------------------------------------------------------------------------
-- 7. La ficha: impacto sin mix y platos en prueba
-- ---------------------------------------------------------------------------
select is(pg_temp.q(pg_temp.u(402), format($s$select concat_ws('|', i ->> 'restaurant_name', (i ->> 'items')::int > 0,
                                                         (i ->> 'reliable')::int <= (i ->> 'items')::int,
                                                         i ->> 'avg_net_margin' is not null)
                                                from (select menu.menu_sheet(%L) -> 'impact' as i) x$s$, pg_temp.menu('CARTA-PAS-002'))),
          'Demo Pastas Centro|t|t|t', 'la excepción de Centro: el impacto en su local');
select is(pg_temp.q(pg_temp.u(402), format($s$select menu.menu_sheet(%L) ->> 'impact_reason'$s$, pg_temp.menu('CARTA-PAS-001'))),
          'Elegí un local arriba para ver el impacto: los costos cambian por local.',
          'una carta de la marca sin local elegido: dice por qué no hay impacto');
select is(pg_temp.q(pg_temp.u(402), format($s$select (menu.menu_sheet(%L, null, %L) -> 'impact' ->> 'restaurant_id')$s$,
                                           pg_temp.menu('CARTA-PAS-001'), pg_temp.u(201))),
          pg_temp.u(201)::text, 'con el local de arriba, el impacto en ese local');
select is(pg_temp.q(pg_temp.u(402), format($s$select concat_ws('|', t ->> 'menu_item_id', t ->> 'grace_days',
                                                         t ->> 'days_left')
                                                from jsonb_array_elements(menu.menu_sheet(%L) -> 'trial') t$s$,
                                           pg_temp.menu('CARTA-PAS-002'))),
          pg_temp.u(2005)::text || '|35|'
          || greatest(0, (select listed_on from menu.menu_items where id = pg_temp.u(2005)) + 35 - recipes.today()), 'los Sorrentinos en prueba, con su gracia y los días que faltan');

-- ---------------------------------------------------------------------------
-- 8. Para imprimir
-- ---------------------------------------------------------------------------
select is(pg_temp.q(pg_temp.u(408), format($s$select concat_ws('|', p ->> 'version_number', p ->> 'status', p ->> 'published_by_name',
                                                         jsonb_array_length(p -> 'lines'), p ->> 'gluten_marked')
                                                from menu.menu_print(%L) p$s$, (pg_temp.ver('CARTA-PAS-001', 2)).id)),
          '2|published|' || (select core.display_name(pg_temp.u(402))) || '|14|true',
          'la carta para imprimir: versión, quién la aprobó y sus platos');
select is(pg_temp.q(pg_temp.u(408), format($s$select count(*)::text from jsonb_array_elements(menu.menu_print(%L) -> 'lines') l,
                                                     jsonb_object_keys(l) k
                                                where k ~ '(cost|margin|economic)'$s$, (pg_temp.ver('CARTA-PAS-001', 2)).id)),
          '0', 'nunca lleva costos ni márgenes');

select * from finish();
rollback;
