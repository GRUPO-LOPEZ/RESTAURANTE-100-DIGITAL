-- Fase 4, Prompt 1 (ADR-0074): la base de Precios y Carta. Estructura, lectura por rol, nadie escribe directo, solo
-- de inserción (caso 13), auditoría, escrituras con permiso y la aprobación de precios por Dirección General, nunca
-- por quien propuso (caso 14), en lote y de a uno.
-- Personas del seed: 401 superadmin, 402 y 412 Dirección General, 403 Director de Marca (Pastas), 404 Gerente (Pastas
-- Centro 0201), 405 Chef Ejecutivo (Pastas), 407 Controller, 408 Compras, 409 Cocinero, 410 Auditor.
-- Platos del seed: 2001 Spaghetti, 2002 Ravioles, 2003 Ñoquis, 2004 Lasaña, 2005 Sorrentinos (Pastas), 2006 a 2009
-- (Parrilla) y 2010 Ensalada de atún (Café).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(55);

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
create function pg_temp.u(p_n int) returns uuid language sql as $$
  select format('00000000-0000-4000-8000-%s', lpad(p_n::text, 12, '0'))::uuid
$$;
grant execute on function pg_temp.u(int) to authenticated;
create function pg_temp.n(p_user int, p_table text) returns int language sql as $$
  select pg_temp.q(pg_temp.u(p_user), format('select count(*) from menu.%s', p_table))::int
$$;
create function pg_temp.perms(p_role text) returns text[] language sql as $$
  select coalesce(array_agg(p.code order by p.code), '{}')
    from core.role_permissions rp join core.roles r on r.id = rp.role_id join core.permissions p on p.id = rp.permission_id
   where r.code = p_role and rp.deleted_at is null and p.module = 'menu'
$$;
create temporary table ids (k text primary key, id uuid);
grant all on ids to authenticated;
create function pg_temp.k(p_k text) returns uuid language sql as $$ select id from ids where k = p_k $$;
grant execute on function pg_temp.k(text) to authenticated;
insert into ids select 'salon', menu.base_channel(pg_temp.u(1));

-- ---------------------------------------------------------------------------
-- 1. Estructura
-- ---------------------------------------------------------------------------
-- Desde el Prompt 3 (ADR-0076), también las alarmas, su historia, los envíos, el aviso de factura, el informe semanal
-- y la cola de reevaluación (interna, sin auditoría: como la cola de costos).
select tables_are('menu', array['sales_channels', 'channel_terms', 'menu_items', 'menu_item_tags',
                                'menu_item_components', 'pricing_policies', 'sale_prices', 'sale_price_costs',
                                'alerts', 'alert_events', 'alert_deliveries', 'invoice_drift_notices',
                                'weekly_report_deliveries', 'alert_queue',
                                -- Las cartas (Prompt 7, ADR-0078; se prueban en la 450).
                                'service_periods', 'menus', 'menu_versions', 'menu_version_items',
                                -- La matriz (Prompt 6, ADR-0080; se prueba en la 460 y la 461).
                                'engineering_settings', 'menu_engineering_runs', 'menu_engineering_results',
                                'monthly_report_deliveries'],
                  'las 22 tablas del esquema menu');
select is((select count(*)::int from pg_class c join pg_namespace n on n.oid = c.relnamespace
            where n.nspname = 'menu' and c.relkind = 'r' and c.relrowsecurity), 22, 'todas con RLS');
select is((select count(*)::int from pg_trigger g join pg_class c on c.oid = g.tgrelid
             join pg_namespace n on n.oid = c.relnamespace
            where n.nspname = 'menu' and g.tgname = 'log_change'), 19,
          'todas auditadas, salvo la cola de reevaluación y la matriz calculada (solo de inserción, como las fotos de costo)');
select is((select array_agg(c.relname::text order by c.relname) from pg_trigger g join pg_class c on c.oid = g.tgrelid
             join pg_namespace n on n.oid = c.relnamespace
            where n.nspname = 'menu' and g.tgname = 'insert_only'),
          array['alert_deliveries', 'alert_events', 'channel_terms', 'invoice_drift_notices', 'menu_engineering_results',
                'menu_engineering_runs', 'monthly_report_deliveries', 'sale_price_costs', 'sale_prices',
                'weekly_report_deliveries'],
          'precios, costos al fijar, condiciones y la historia de las alarmas: solo de inserción');
select ok(exists (select 1 from menu.sales_channels c where c.group_id = pg_temp.u(1) and c.is_base and c.code = 'SALON'),
          'el grupo tiene su canal base, Salón, desde que se creó');

-- ---------------------------------------------------------------------------
-- 2. Lectura por rol
-- ---------------------------------------------------------------------------
select is(pg_temp.n(402, 'menu_items'), 20, 'Dirección ve los 20 platos del grupo');
select is(pg_temp.n(403, 'menu_items'), 15, 'el Director de Marca ve los 15 de Pastas');
select is(pg_temp.n(404, 'menu_items'), 15, 'el Gerente de Pastas Centro ve la carta de su marca');
select is(pg_temp.n(408, 'menu_items') || '/' || pg_temp.n(408, 'sale_prices'), '20/22',
          'Compras ve los platos y los precios de carta');
select is(pg_temp.n(408, 'sale_price_costs') || '/' || pg_temp.n(408, 'pricing_policies'), '0/0',
          'pero no el costo al fijarlos ni las políticas');
select ok(pg_temp.n(402, 'sale_price_costs') > 0 and pg_temp.n(407, 'pricing_policies') = 2,
          'Dirección ve los costos al fijar y el Controller, las políticas');
select is(pg_temp.n(409, 'menu_items') || '/' || pg_temp.n(409, 'sale_prices'), '0/0', 'el Cocinero no ve nada del módulo');
select is(pg_temp.n(404, 'sale_prices'), 16, 'el Gerente de Centro ve los precios de la marca, no la excepción de Norte');
select is(pg_temp.n(410, 'menu_items') || '/' || pg_temp.n(405, 'menu_items'), '20/15',
          'el Auditor lee todo; el Chef Ejecutivo de Pastas, su marca');
select is(pg_temp.n(408, 'channel_terms') || '/' || pg_temp.n(404, 'channel_terms'), '0/2',
          'las condiciones del canal (costos variables) no las ve Compras; el Gerente, las de su local');
-- Una política de otra marca: el Gerente de Pastas no la ve; Dirección sí.
select core.set_change_context('Prueba', 'maintenance');
insert into menu.pricing_policies (group_id, level, brand_id, target_food_cost_rate)
values (pg_temp.u(1), 'brand', pg_temp.u(102), 0.33);
select is(pg_temp.n(404, 'pricing_policies') || '/' || pg_temp.n(402, 'pricing_policies'), '2/3',
          'las políticas se ven según su alcance: el Gerente no ve la de Parrilla');
select ok(not has_function_privilege('authenticated', 'menu.item_economics(uuid, uuid, uuid, date, boolean, org.vat_condition, menu.channel_terms, uuid)', 'execute')
          and not has_function_privilege('service_role', 'menu.item_cost(uuid, uuid)', 'execute')
          and not has_function_privilege('anon', 'menu.resolve_sale_price(uuid, uuid, uuid, date, uuid)', 'execute')
          and not has_function_privilege('authenticated', 'menu.margin_math(numeric, numeric, org.vat_condition, numeric, numeric, numeric, numeric, numeric)', 'execute'),
          'las funciones internas del motor no se llaman desde la API');
select is(pg_temp.q(pg_temp.u(404), 'select count(*) from org.restaurant_month_targets'), '1',
          'el Gerente ve los datos del mes de su local');
select is(pg_temp.q(pg_temp.u(408), 'select count(*) from org.restaurant_month_targets'), '0', 'Compras no');

-- ---------------------------------------------------------------------------
-- 3. Nadie escribe directo; solo de inserción (caso 13)
-- ---------------------------------------------------------------------------
select is(pg_temp.q(pg_temp.u(402), format($s$insert into menu.menu_items (group_id, brand_id, recipe_id, code,
            display_name, listed_on) values (%L, %L, %L, 'X-1', 'X', current_date) returning 1$s$,
            pg_temp.u(1), pg_temp.u(101), pg_temp.u(1107))),
          'ERROR 42501', 'nadie inserta un plato directo: va por la función');
select throws_ok(format('update menu.sale_prices set list_value = 1 where menu_item_id = %L', pg_temp.u(2001)),
                 '42501', null, 'un precio de carta no se cambia');
select throws_ok(format('delete from menu.channel_terms where restaurant_id = %L', pg_temp.u(201)),
                 '42501', null, 'ni se borran las condiciones de un canal');
select throws_ok('update menu.sale_price_costs set cost_at_set_amount = 1', '42501', null,
                 'ni el costo al fijar un precio');

-- ---------------------------------------------------------------------------
-- 4. Escrituras con permiso y auditoría
-- ---------------------------------------------------------------------------
insert into ids select 'nuevo', (pg_temp.q(pg_temp.u(403), format(
  $s$select menu.create_menu_item(%L, %L, 'Spaghetti a la carbonara', 'Con panceta y yema.') ->> 'id'$s$,
  pg_temp.u(101), pg_temp.u(1107))))::uuid;
select is((select code from menu.menu_items where id = pg_temp.k('nuevo')), 'CAR-PAS-016',
          'el Director de Marca da de alta un plato: código automático después de los del seed');
select ok((select status = 'trial' and listed_on = recipes.today() from menu.menu_items where id = pg_temp.k('nuevo')),
          'entra «en prueba» desde hoy (corre el período de gracia)');
select ok(exists (select 1 from audit.audit_events e where e.table_name = 'menu_items' and e.record_id = pg_temp.k('nuevo')
                     and e.action = 'insert' and e.reason = 'Alta del plato de carta «Spaghetti a la carbonara»'),
          'el alta queda auditada con su motivo');
select is(pg_temp.q(pg_temp.u(404), format($s$select menu.create_menu_item(%L, %L, 'Otro') ->> 'result'$s$,
                                           pg_temp.u(101), pg_temp.u(1107))),
          'denied', 'el Gerente no da de alta platos');
select is(pg_temp.q(pg_temp.u(402), format($s$select menu.create_menu_item(%L, %L, 'Salsa') ->> 'result'$s$,
                                           pg_temp.u(101), pg_temp.u(1101))),
          'ERROR 23514', 'un plato de carta va sobre una receta de tipo plato');
select is(pg_temp.q(pg_temp.u(407), format($s$select menu.save_policy(jsonb_build_object('group_id', %L::uuid,
            'level', 'group', 'max_drift_rate', 0.12, 'grace_days', 35, 'rounding', '50'), 'Ajuste del redondeo') ->> 'result'$s$,
            pg_temp.u(1))),
          'applied', 'el Controller cambia la política del grupo');
select is((select rounding || '/' || max_drift_rate::text from menu.pricing_policies
            where group_id = pg_temp.u(1) and level = 'group'), '50/0.120000', 'y queda una sola fila, cambiada');
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.save_policy(jsonb_build_object('group_id', %L::uuid,
            'level', 'group'), 'Prueba') ->> 'result'$s$, pg_temp.u(1))),
          'denied', 'el Director de Marca no carga políticas');
select is(pg_temp.q(pg_temp.u(407), format($s$select menu.set_channel_terms(%L, %L, 0.035, 0.02, 0, 0,
            current_date, 'Subió IIBB') ->> 'result'$s$, pg_temp.u(201), pg_temp.k('salon'))),
          'applied', 'el Controller carga condiciones nuevas: una fila más, la vieja queda');
select is(pg_temp.q(pg_temp.u(407), format($s$select org.set_month_targets(%L, current_date, 20000000, 6500, 5000000,
            'Presupuesto del mes') ->> 'result'$s$, pg_temp.u(201))),
          'applied', 'el Controller carga los datos del mes del local (P6)');
select is(pg_temp.q(pg_temp.u(409), format($s$select org.set_month_targets(%L, current_date, 1, 1, 1, 'Prueba') ->> 'result'$s$,
                                           pg_temp.u(201))),
          'denied', 'el Cocinero no');

-- ---------------------------------------------------------------------------
-- 5. Precios con aprobación (P2, P8; caso 14)
-- ---------------------------------------------------------------------------
insert into ids select 'lote', (pg_temp.q(pg_temp.u(403), format(
  $s$select menu.propose_prices(jsonb_build_array(
       jsonb_build_object('menu_item_id', %L::uuid, 'list_value', 13300),
       jsonb_build_object('menu_item_id', %L::uuid, 'list_value', 15200)), 'Suba de harina de noviembre') ->> 'batch_id'$s$,
  pg_temp.u(2001), pg_temp.u(2002))))::uuid;
select is((select count(*)::int from workflow.approval_requests q
            where q.proposed_changes ->> 'batch_id' = pg_temp.k('lote')::text and q.status = 'pending'), 2,
          'el Director de Marca propone dos precios: una solicitud por plato, en un lote');
select is((select count(*)::int from core.notifications n join workflow.approval_requests q on q.id = n.request_id
            where q.proposed_changes ->> 'batch_id' = pg_temp.k('lote')::text and n.recipient_user_id = pg_temp.u(402)
              and n.read_at is null), 1, 'Dirección recibe un solo aviso por el lote');
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.decide_price_batch(%L, 'approved') ->> 'result'$s$,
                                           pg_temp.k('lote'))),
          'ERROR 42501', 'quien propuso no aprueba (la base lo valida)');
select is(pg_temp.q(pg_temp.u(407), format($s$select menu.propose_prices(jsonb_build_array(jsonb_build_object(
            'menu_item_id', %L::uuid, 'list_value', 13500)), 'Otra propuesta') ->> 'result'$s$, pg_temp.u(2001))),
          'ERROR 23505', 'no hay dos precios pendientes para el mismo plato, alcance y canal');
select is(pg_temp.q(pg_temp.u(404), format($s$select menu.propose_prices(jsonb_build_array(jsonb_build_object(
            'menu_item_id', %L::uuid, 'list_value', 12000)), 'Prueba') ->> 'result'$s$, pg_temp.u(2003))),
          'denied', 'el Gerente no propone el precio de la marca');
select is(pg_temp.q(pg_temp.u(404), format($s$select menu.propose_prices(jsonb_build_array(
            jsonb_build_object('menu_item_id', %L::uuid, 'restaurant_id', %L::uuid, 'list_value', 12900),
            jsonb_build_object('menu_item_id', %L::uuid, 'list_value', 12000)), 'Lote mixto') ->> 'result'$s$,
            pg_temp.u(2003), pg_temp.u(201), pg_temp.u(2004))),
          'denied', 'un lote con un renglón sin permiso se rechaza entero');
select is((select count(*)::int from workflow.approval_requests where reason = 'Lote mixto'), 0,
          'y no queda ninguna solicitud del lote (todo o nada)');
insert into ids select 'excepcion', (pg_temp.q(pg_temp.u(404), format(
  $s$select menu.propose_prices(jsonb_build_array(jsonb_build_object('menu_item_id', %L::uuid, 'restaurant_id', %L::uuid,
       'list_value', 12900)), 'Centro tiene más costo de alquiler') -> 'request_ids' ->> 0$s$,
  pg_temp.u(2003), pg_temp.u(201))))::uuid;
select ok(pg_temp.k('excepcion') is not null, 'pero sí la excepción de su local');
select is(pg_temp.q(pg_temp.u(408), format($s$select menu.propose_prices(jsonb_build_array(jsonb_build_object(
            'menu_item_id', %L::uuid, 'list_value', 1)), 'Prueba') ->> 'result'$s$, pg_temp.u(2004))),
          'denied', 'Compras no propone precios');
select is(pg_temp.q(pg_temp.u(407), format($s$select menu.propose_prices(jsonb_build_array(jsonb_build_object(
            'menu_item_id', %L::uuid, 'restaurant_id', %L::uuid, 'list_value', 9000)), 'Prueba') ->> 'result'$s$,
            pg_temp.u(2004), pg_temp.u(203))),
          'ERROR 23514', 'una excepción solo en un local de la marca del plato');
select is(pg_temp.q(pg_temp.u(402), format($s$select menu.decide_price_batch(%L, 'approved', 'Todo en orden') ->> 'decided'$s$,
                                           pg_temp.k('lote'))),
          '2', 'Dirección aprueba el lote entero en una sola transacción');
select is((select list_value from menu.sale_prices p
            where p.request_id = (select q.id from workflow.approval_requests q
                                   where q.proposed_changes ->> 'batch_id' = pg_temp.k('lote')::text
                                     and q.proposed_changes ->> 'menu_item_id' = pg_temp.u(2001)::text)),
          13300.0000, 'el precio entra con su solicitud');
select is((select array_agg(c.restaurant_id order by c.restaurant_id) from menu.sale_price_costs c
             join menu.sale_prices p on p.id = c.sale_price_id
            where p.batch_id = pg_temp.k('lote') and p.menu_item_id = pg_temp.u(2001)),
          array[pg_temp.u(201), pg_temp.u(202)], 'y la foto del costo en cada local donde se vende');
select ok(exists (select 1 from audit.audit_events e join menu.sale_prices p on p.id = e.record_id
                   where e.table_name = 'sale_prices' and p.batch_id = pg_temp.k('lote') and e.action = 'insert'),
          'el precio aprobado queda auditado');
-- La solicitud quedó esperando: su fecha ya pasó cuando se aprueba (una solicitud no cambia; se simula solo acá).
alter table workflow.approval_requests disable trigger validate_workflow;
update workflow.approval_requests
   set proposed_changes = jsonb_set(proposed_changes, '{valid_from}', to_jsonb(recipes.today() - 5))
 where id = pg_temp.k('excepcion');
alter table workflow.approval_requests enable trigger validate_workflow;
select is(pg_temp.q(pg_temp.u(412), format($s$select workflow.decide_approval(%L, 'approved', 'Todo en orden')::text is not null$s$,
                                           pg_temp.k('excepcion'))),
          'true', 'otra persona de Dirección aprueba de a uno la excepción del local');
select is((select list_value from menu.sale_prices where request_id = pg_temp.k('excepcion') and restaurant_id = pg_temp.u(201)),
          12900.0000, 'y vale solo en Pastas Centro');
select is((select valid_from from menu.sale_prices where request_id = pg_temp.k('excepcion')), recipes.today(),
          'aprobado después de su fecha, vale desde hoy: nunca para atrás');

-- Quien propone nunca aprueba, aunque tenga el permiso de aprobar (caso 14): Dirección recibe, solo en esta prueba,
-- el permiso de proponer.
insert into core.role_permissions (role_id, permission_id)
select r.id, p.id from core.roles r, core.permissions p where r.code = 'general_management' and p.code = 'menu.propose_prices';
insert into ids select 'propio', (pg_temp.q(pg_temp.u(402), format(
  $s$select menu.propose_prices(jsonb_build_array(jsonb_build_object('menu_item_id', %L::uuid, 'list_value', 16000)),
       'Propuesta de Dirección') ->> 'batch_id'$s$, pg_temp.u(2004))))::uuid;
select is(pg_temp.q(pg_temp.u(402), format($s$select menu.decide_price_batch(%L, 'approved') ->> 'result'$s$,
                                           pg_temp.k('propio'))),
          'ERROR 42501', 'Dirección no aprueba su propia propuesta, ni en lote');
select ok(pg_temp.q(pg_temp.u(402), format($s$select workflow.decide_approval(q.id, 'approved') ->> 'result'
             from workflow.approval_requests q where q.proposed_changes ->> 'batch_id' = %L$s$, pg_temp.k('propio')))
            in ('denied', 'ERROR 42501'), 'ni de a una (la base la rechaza)');
select is(pg_temp.q(pg_temp.u(412), format($s$select menu.decide_price_batch(%L, 'rejected', 'No por ahora') ->> 'decided'$s$,
                                           pg_temp.k('propio'))),
          '1', 'otra persona de Dirección la rechaza («Rechazar todo»)');

-- ---------------------------------------------------------------------------
-- 6. Regla G2: quien administra personas tiene los permisos de los roles que administra
-- ---------------------------------------------------------------------------
select is(
  (select array_agg(format('%s→%s', a, b) order by a, b) from (values
      ('brand_director', 'executive_chef'), ('brand_director', 'head_chef'), ('brand_director', 'restaurant_manager'),
      ('brand_director', 'cook'), ('restaurant_manager', 'head_chef'), ('restaurant_manager', 'cook'),
      ('superadmin', 'restaurant_manager'), ('superadmin', 'head_chef'), ('superadmin', 'cook'),
      ('superadmin', 'purchasing'), ('superadmin', 'auditor')) as x (a, b)
    where not pg_temp.perms(b) <@ pg_temp.perms(a)),
  null, 'quien administra personas tiene los permisos de la carta de los roles que administra');

select * from finish();
rollback;
