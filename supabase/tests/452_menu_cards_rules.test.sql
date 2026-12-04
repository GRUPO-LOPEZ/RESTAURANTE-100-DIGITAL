-- Cartas (Prompt 7, ADR-0078), reglas que pidieron las revisiones de base, seguridad y pantallas:
--   - un combo o menú suma los alérgenos de todas sus partes; si falta una receta publicada, «sin verificar» (null);
--   - no aprueba quien armó o cambió el borrador (además de quien lo mandó);
--   - una carta en revisión no se cambia, ni siquiera desde la base;
--   - un plato que se dio de baja no va a una versión nueva (se avisa) ni se puede mandar;
--   - la sección que ya existe en la marca se escribe igual; la descripción propia no acepta < ni >;
--   - las secciones para elegir solo van a quien arma cartas; el código de una carta no se reutiliza nunca;
--   - el aviso de carta publicada va a los gerentes de los locales donde vale.
-- Seed: «Carta de salón» de Pastas (CARTA-PAS-001) publicada; «Carta de mediodía» de Pastas Centro (CARTA-PAS-002)
-- en borrador, armada por la Controller (407). Dirección 402 y 412, Director de Marca 403, Gerente de Centro 404,
-- Compras 408.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(18);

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
-- 1. Alérgenos de un combo
-- ---------------------------------------------------------------------------
select core.set_change_context('Prueba de combos en la carta', 'maintenance');
-- Los Ñoquis (receta 1109: gluten y huevo) pasan a ser un combo con los Ravioles (receta 1110: además, leche).
insert into menu.menu_item_components (group_id, menu_item_id, recipe_id)
values (pg_temp.u(1), pg_temp.u(2003), pg_temp.u(1109)), (pg_temp.u(1), pg_temp.u(2003), pg_temp.u(1110));
select is((select l.allergens::text from menu.version_lines((pg_temp.ver('CARTA-PAS-002', 1)).id, true, true) l
            where l.menu_item_id = pg_temp.u(2003)),
          '["Cereales con gluten", "Huevo", "Leche"]', 'un combo suma los alérgenos de todas sus partes');
select is((select l.gluten_free from menu.version_lines((pg_temp.ver('CARTA-PAS-002', 1)).id, true, true) l
            where l.menu_item_id = pg_temp.u(2003)),
          false, 'y no es sin TACC si una parte tiene gluten');
-- Una parte sin receta publicada (el Risotto, 1111): todo el combo queda sin verificar.
insert into menu.menu_item_components (group_id, menu_item_id, recipe_id)
values (pg_temp.u(1), pg_temp.u(2003), pg_temp.u(1111));
select is((select coalesce(l.allergens::text, 'null') || '|' || coalesce(l.gluten_free::text, 'null')
             from menu.version_lines((pg_temp.ver('CARTA-PAS-002', 1)).id, true, true) l
            where l.menu_item_id = pg_temp.u(2003)),
          'null|null', 'con una parte sin receta publicada, sin verificar (nunca una lista vacía)');
update menu.menu_item_components set deleted_at = now()
 where menu_item_id = pg_temp.u(2003) and recipe_id = pg_temp.u(1111);

-- ---------------------------------------------------------------------------
-- 2. Sección y descripción
-- ---------------------------------------------------------------------------
select is(pg_temp.q(pg_temp.u(412), format($s$select menu.save_menu_draft(%L, jsonb_build_object('items',
                                              jsonb_build_array(jsonb_build_object('menu_item_id', %L, 'section', ' pastas ',
                                                                                   'sort_order', 5))),
                                              'Los Ñoquis primero') ->> 'result'$s$,
                                           (pg_temp.ver('CARTA-PAS-002', 1)).id, pg_temp.u(2003))),
          'applied', 'Dirección (412) cambia el borrador');
select is((select section from menu.menu_version_items
            where menu_version_id = (pg_temp.ver('CARTA-PAS-002', 1)).id and menu_item_id = pg_temp.u(2003)),
          'Pastas', 'la sección que ya existe en la marca se escribe igual: no se duplica');
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.save_menu_draft(%L, jsonb_build_object('items',
                                              jsonb_build_array(jsonb_build_object('menu_item_id', %L,
                                                                                   'description', 'Con <b>salsa</b>'))),
                                              'Descripción con etiquetas')::text$s$,
                                           (pg_temp.ver('CARTA-PAS-002', 1)).id, pg_temp.u(2003))),
          'ERROR 22023', 'la descripción propia no acepta < ni >');
select ok(jsonb_array_length(pg_temp.q(pg_temp.u(403), format($s$select (menu.menu_sheet(%L) -> 'sections')::text$s$,
                                                              pg_temp.menu('CARTA-PAS-002')))::jsonb) > 0,
          'quien arma cartas recibe las secciones para elegir');
select is(pg_temp.q(pg_temp.u(408), format($s$select (menu.menu_sheet(%L) -> 'sections')::text$s$, pg_temp.menu('CARTA-PAS-002'))),
          '[]', 'Compras, no');

-- ---------------------------------------------------------------------------
-- 3. No aprueba quien armó o cambió el borrador
-- ---------------------------------------------------------------------------
-- Sin los Sorrentinos (sin precio en el salón), la manda el Director de Marca.
select pg_temp.q(pg_temp.u(403), format($s$select menu.save_menu_draft(%L, jsonb_build_object('remove', jsonb_build_array(%L)),
                                           'Los Sorrentinos siguen en prueba')::text$s$,
                                        (pg_temp.ver('CARTA-PAS-002', 1)).id, pg_temp.u(2005)));
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.submit_menu_version(%L, 'Carta de mediodía para Centro') ->> 'result'$s$,
                                           (pg_temp.ver('CARTA-PAS-002', 1)).id)),
          'applied', 'el Director de Marca la manda a aprobar');
select ok((select r.proposed_changes -> 'excluded_approvers' @> jsonb_build_array(pg_temp.u(403), pg_temp.u(407), pg_temp.u(412))
             from workflow.approval_requests r where r.id = (pg_temp.ver('CARTA-PAS-002', 1)).request_id),
          'quedan afuera quien la mandó (403), quien la armó (407) y quien cambió el borrador (412)');
select isnt(pg_temp.q(pg_temp.u(412), format($s$select workflow.decide_approval(%L, 'approved') ->> 'result'$s$,
                                             (pg_temp.ver('CARTA-PAS-002', 1)).request_id)),
            'approved', 'Dirección (412) no aprueba un borrador que cambió');

-- ---------------------------------------------------------------------------
-- 4. En revisión no se cambia, ni desde la base
-- ---------------------------------------------------------------------------
select throws_ok(format($s$update menu.menu_version_items set section = 'Otra' where menu_version_id = %L$s$,
                        (pg_temp.ver('CARTA-PAS-002', 1)).id),
                 '42501', null, 'una carta en revisión no cambia de sección');
select throws_ok(format($s$insert into menu.menu_version_items (group_id, menu_version_id, menu_item_id, section)
                           values (%L, %L, %L, 'Pastas')$s$,
                        pg_temp.u(1), (pg_temp.ver('CARTA-PAS-002', 1)).id, pg_temp.u(2005)),
                 '42501', null, 'ni suma platos');

-- ---------------------------------------------------------------------------
-- 5. La aprueba otra persona de Dirección: el aviso va al gerente del local donde vale
-- ---------------------------------------------------------------------------
select is(pg_temp.q(pg_temp.u(402), format($s$select workflow.decide_approval(%L, 'approved') ->> 'result'$s$,
                                           (pg_temp.ver('CARTA-PAS-002', 1)).request_id)),
          'approved', 'Dirección (402), que no la tocó, la aprueba');
select is((select string_agg(recipient_user_id::text, ',' order by recipient_user_id) from core.notifications
            where kind = 'menu_published' and link = '/precios-y-carta/cartas/' || pg_temp.menu('CARTA-PAS-002')),
          pg_temp.u(404)::text || ',' || pg_temp.u(411)::text,
          'el aviso va a los gerentes de Centro (la carta es de ese local; 411 lleva Centro y Norte)');

-- ---------------------------------------------------------------------------
-- 6. Un plato dado de baja no pasa a la versión nueva
-- ---------------------------------------------------------------------------
update menu.menu_items set status = 'retired' where id = pg_temp.u(2001);
select is(pg_temp.q(pg_temp.u(403), format($s$select (menu.new_menu_version(%L, 'Sale el Spaghetti al fileto') -> 'left_out')::text$s$,
                                           pg_temp.menu('CARTA-PAS-001'))),
          '["Spaghetti al fileto"]', 'la versión nueva deja afuera el plato dado de baja y dice cuál');
select is((select count(*)::int from menu.menu_version_items
            where menu_version_id = (pg_temp.ver('CARTA-PAS-001', 2)).id and menu_item_id = pg_temp.u(2001)
              and deleted_at is null),
          0, 'y no está en el borrador');

-- ---------------------------------------------------------------------------
-- 7. Códigos
-- ---------------------------------------------------------------------------
select ok((select i.indpred is null from pg_index i where i.indexrelid = 'menu.menus_code_key'::regclass),
          'el código de una carta no se reutiliza nunca, ni el de una dada de baja');

select * from finish();
rollback;
