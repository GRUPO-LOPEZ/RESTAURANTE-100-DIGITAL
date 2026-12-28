-- El menú en una consulta (Prompt 1 de las mejoras del sistema, 2026-12-09): core.my_menu_permissions da, para cada
-- persona del seed (una por rol), exactamente lo mismo que las 49 llamadas sueltas que hacía getMenus().
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(11);

-- Los mismos permisos que pide lib/auth/session.ts.
create function pg_temp.anywhere() returns text[] language sql immutable as $$
  select array['users.view', 'users.invite', 'approvals.view', 'audit.view', 'audit.export', 'permissions.manage',
    'catalog.view', 'yields.record', 'recipes.view', 'recipes.draft', 'imports.run', 'imports.approve', 'org.manage',
    'prices.view', 'prices.propose', 'recipes.view_costs', 'scenarios.manage', 'reports.export',
    'purchasing.view_suppliers', 'purchasing.view_payment_terms', 'purchasing.view_price_lists', 'catalog.map_articles',
    'purchasing.view_orders', 'purchasing.create_orders', 'purchasing.record_order_news', 'purchasing.approve_orders',
    'purchasing.receive', 'inventory.view', 'purchasing.view_invoices', 'purchasing.manage_invoices',
    'purchasing.approve_invoices', 'purchasing.view_payments', 'purchasing.pay', 'purchasing.view_dashboard',
    'menu.view', 'menu.manage_items', 'menu.propose_prices', 'menu.manage_policies', 'menu.view_margins', 'sales.view',
    'production.view', 'production.manage_settings']
$$;
create function pg_temp.group_wide() returns text[] language sql immutable as $$
  select array['catalog.manage', 'yields.approve', 'recipes.draft', 'org.manage', 'prices.configure',
    'recipes.manage_categories', 'purchasing.manage_suppliers', 'purchasing.manage_price_lists',
    'catalog.create_ingredients', 'org.mail_accounts', 'ops.view_health']
$$;

-- Con la sesión de la persona: lo de la función nueva contra lo de las llamadas sueltas.
create function pg_temp.differs(p_user uuid) returns boolean language plpgsql as $$
declare
  v_new jsonb;
  v_old jsonb;
  a text[] := pg_temp.anywhere();
  g text[] := pg_temp.group_wide();
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_user, 'role', 'authenticated', 'aal', 'aal2')::text, true);
  set local role authenticated;
  v_new := core.my_menu_permissions(a, g);
  select jsonb_build_object(
    'anywhere', (select jsonb_object_agg(p, core.has_permission_anywhere(p)) from unnest(a) p),
    'group_wide', (select jsonb_object_agg(p, (select count(*) > 0 from core.permitted_group_ids(p)))
                     from unnest(g) p))
    into v_old;
  reset role;
  perform set_config('request.jwt.claims', '', true);
  return v_new is distinct from v_old;
end
$$;

create temp table people as
  select distinct a.user_id from core.user_role_assignments a where a.deleted_at is null;

select cmp_ok((select count(*)::int from people), '>=', 8, 'hay personas de varios roles para comparar');
select is((select count(*)::int from people where pg_temp.differs(user_id)), 0,
  'para cada persona del seed, la función nueva da lo mismo que preguntar permiso por permiso, como hacía el menú');

-- Al menos una persona ve algo y otra no ve todo: la comparación no es trivial.
create function pg_temp.trues(p_user uuid) returns int language plpgsql as $$
declare
  v int;
  a text[] := pg_temp.anywhere();
  g text[] := pg_temp.group_wide();
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_user, 'role', 'authenticated', 'aal', 'aal2')::text, true);
  set local role authenticated;
  select count(*) into v from jsonb_each(core.my_menu_permissions(a, g)->'anywhere') e
   where e.value = 'true'::jsonb;
  reset role;
  perform set_config('request.jwt.claims', '', true);
  return v;
end
$$;
select ok((select max(pg_temp.trues(user_id)) > 0 and min(pg_temp.trues(user_id)) < array_length(pg_temp.anywhere(), 1) from people),
  'los permisos cambian según la persona');

-- Lo que la función responde con la sesión de una persona.
create function pg_temp.menu(p_user uuid, a text[], g text[]) returns jsonb language plpgsql as $$
declare v jsonb;
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_user, 'role', 'authenticated', 'aal', 'aal2')::text, true);
  set local role authenticated;
  v := core.my_menu_permissions(a, g);
  reset role;
  perform set_config('request.jwt.claims', '', true);
  return v;
end
$$;

-- Valores fijos por rol, para que la prueba ancle la regla y no solo la equivalencia.
select is(pg_temp.menu('00000000-0000-4000-8000-000000000401', array['users.view'], array['catalog.manage']),
  '{"anywhere": {"users.view": true}, "group_wide": {"catalog.manage": true}}'::jsonb,
  'la superadministradora ve Personas y administra el catálogo del grupo');
select is(pg_temp.menu('00000000-0000-4000-8000-000000000409', array['users.view', 'recipes.view'], array['catalog.manage']),
  '{"anywhere": {"users.view": false, "recipes.view": true}, "group_wide": {"catalog.manage": false}}'::jsonb,
  'la cocinera ve recetas, pero no Personas ni la administración del catálogo');
select is(pg_temp.menu('00000000-0000-4000-8000-000000000401', array['no.existe'], array['no.existe']),
  '{"anywhere": {"no.existe": false}, "group_wide": {"no.existe": false}}'::jsonb,
  'con una sesión, un permiso que no existe da false');

select is(
  (select (core.my_menu_permissions(array['no.existe'], array['no.existe'])) ),
  '{"anywhere": {"no.existe": false}, "group_wide": {"no.existe": false}}'::jsonb,
  'un permiso que no existe da false');

select is(
  core.my_menu_permissions(array(select 'p' || g from generate_series(1, 101) g), null),
  '{"anywhere": {}, "group_wide": {}}'::jsonb,
  'más de 100 permisos por lista no se responden');

select ok(not has_function_privilege('anon', 'core.my_menu_permissions(text[], text[])', 'execute'),
  'anon no la puede ejecutar');
select ok(not (select prosecdef from pg_proc where oid = 'core.my_menu_permissions(text[], text[])'::regprocedure),
  'es security invoker');
select ok((select proconfig @> array['search_path=""'] from pg_proc
            where oid = 'core.my_menu_permissions(text[], text[])'::regprocedure),
  'search_path vacío');

select * from finish();
rollback;
