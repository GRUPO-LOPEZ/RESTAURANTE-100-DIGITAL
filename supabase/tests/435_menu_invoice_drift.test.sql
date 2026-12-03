-- Fase 4, Prompt 3 (ADR-0076, mejora 2): el aviso a Dirección cuando una factura conforme deja platos sobre la deriva
-- máxima, por el camino de verdad: precio de la factura → cola de costos → cola de alarmas → un solo aviso por
-- factura, con los platos que pasaron la deriva con ella (no los que ya la tenían) y el precio sugerido.
-- Personas: 402 y 412 Dirección, 403 Director de Marca (Pastas), 404 Gerente (Centro), 407 Controller (conforme).
-- Producto: DEMO-PROD-030 (Spaghetti secos, del Spaghetti al fileto, receta 1107) y DEMO-PROD-007 (Albahaca).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(17);

create function pg_temp.u(p_n int) returns uuid language sql as $$
  select format('00000000-0000-4000-8000-%s', lpad(p_n::text, 12, '0'))::uuid
$$;
-- Una factura conforme de Pastas Centro (copia de una del seed, con otro número) con una línea por producto.
create function pg_temp.approved_invoice(p_number int, p_products text[]) returns uuid language plpgsql as $$
declare
  v_id uuid := gen_random_uuid();
begin
  insert into purchasing.invoices
  select (jsonb_populate_record(null::purchasing.invoices, to_jsonb(i) || jsonb_build_object(
            'id', v_id, 'number', p_number, 'restaurant_id', pg_temp.u(201)))).*
    from purchasing.invoices i where i.invoice_class = 'invoice_a' and i.number = 12001;
  insert into purchasing.invoice_lines
  select (jsonb_populate_record(null::purchasing.invoice_lines, to_jsonb(l) || jsonb_build_object(
            'id', gen_random_uuid(), 'invoice_id', v_id, 'line_order', x.n, 'purchase_product_id', pp.id,
            'raw_name', pp.code, 'purchase_order_line_id', null))).*
    from unnest(p_products) with ordinality x(code, n)
    join catalog.purchase_products pp on pp.code = x.code
   cross join lateral (select l.* from purchasing.invoice_lines l join purchasing.invoices i on i.id = l.invoice_id
                        where i.invoice_class = 'invoice_a' and i.number = 12001 order by l.line_order limit 1) l;
  update purchasing.invoices set status = 'approved', approved_by = pg_temp.u(407), approved_at = now() where id = v_id;
  return v_id;
end
$$;
-- El precio que deja la factura al quedar conforme (como purchasing.approve_invoice): del local, con su línea, sobre
-- el precio de grupo que se usaba (factura A: neto, IVA aparte).
create function pg_temp.price(p_invoice uuid, p_product text, p_factor numeric) returns uuid language sql as $$
  insert into costing.price_records (group_id, purchase_product_id, scope_type, restaurant_id, valid_from,
                                     package_price, document_type, vat_rate, price_includes_vat, source,
                                     invoice_line_id, approved_by, approved_at)
  select pg_temp.u(1), pp.id, 'restaurant', pg_temp.u(201), recipes.today(), round(cur.net_package_price * p_factor, 2),
         'invoice', 21, false, 'invoice',
         (select l.id from purchasing.invoice_lines l where l.invoice_id = p_invoice and l.purchase_product_id = pp.id),
         pg_temp.u(407), now()
    from catalog.purchase_products pp
   cross join lateral (select r.net_package_price from costing.price_records r
                        where r.purchase_product_id = pp.id and r.scope_type = 'group' and r.deleted_at is null
                        order by r.valid_from desc, r.entry_number desc limit 1) cur
   where pp.code = p_product
  returning id
$$;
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
create function pg_temp.notice(p_invoice uuid) returns setof menu.invoice_drift_notices language sql as $$
  select * from menu.invoice_drift_notices where invoice_id = p_invoice
$$;
select core.set_change_context('Prueba del aviso de factura', 'maintenance');
create temporary table v as
  select pg_temp.approved_invoice(90001, array['DEMO-PROD-007']) as small,
         pg_temp.approved_invoice(90002, array['DEMO-PROD-030', 'DEMO-PROD-035']) as big;

-- ---------------------------------------------------------------------------
-- 1. Una factura que sube poco: no avisa
-- ---------------------------------------------------------------------------
select pg_temp.price((select small from v), 'DEMO-PROD-007', 1.01);
select costing.process_recalc_queue(1000);
select ok(exists (select 1 from menu.alert_queue q where q.invoice_id = (select small from v) and q.processed_at is null),
          'el recálculo de costos de una factura anota el control de alarmas con la factura');
select ok(menu.process_alert_queue() > 0, 'la cola de alarmas lo procesa');
select ok(not exists (select 1 from pg_temp.notice((select small from v))),
          'la albahaca sube 1 %: ningún plato pasa la deriva con ella (el Spaghetti ya la tenía abierta), no avisa');

-- ---------------------------------------------------------------------------
-- 2. Una factura que triplica los spaghetti secos: un aviso, con los platos que pasaron
-- ---------------------------------------------------------------------------
create temporary table before_items as
  select a.menu_item_id, a.restaurant_id from menu.alerts a where a.kind = 'cost_drift' and a.status <> 'resolved';
select pg_temp.price((select big from v), 'DEMO-PROD-030', 3);
select costing.process_recalc_queue(1000);
select menu.process_alert_queue();
select ok(exists (select 1 from pg_temp.notice((select big from v))), 'triplica los spaghetti secos: avisa');
select ok((select not (pg_temp.u(2001) = any (n.item_ids)) and cardinality(n.item_ids) > 0
             from pg_temp.notice((select big from v)) n),
          'con los platos que pasaron la deriva con esta factura, no el Spaghetti al fileto (ya estaba avisado)');
select ok((select bool_and((d ->> 'drift_rate')::numeric > (d ->> 'max_drift_rate')::numeric
                           and (d ->> 'suggested_list_value')::numeric > (d ->> 'list_value')::numeric)
             from pg_temp.notice((select big from v)) n, jsonb_array_elements(n.detail) d),
          'cada plato con su deriva, la máxima y un precio sugerido mayor al de hoy');
select ok((select bool_and(a.kind = 'cost_drift')
             from pg_temp.notice((select big from v)) n, unnest(n.item_ids) it(id)
             join menu.alerts a on a.menu_item_id = it.id and a.kind = 'cost_drift' and a.status <> 'resolved'
            where (a.menu_item_id, a.restaurant_id) not in (select menu_item_id, restaurant_id from before_items)),
          'y después del aviso, el control les abre la alarma de deriva');
select is((select string_agg(p.email, ',' order by p.email collate "C")
             from core.notifications c join core.user_profiles p on p.id = c.recipient_user_id
            where c.kind = 'menu_invoice_drift'
              and c.link like '%factura=' || (select id from pg_temp.notice((select big from v)))::text),
          'direccion2@ejemplo.test,direccion@ejemplo.test,director@ejemplo.test',
          'un aviso por persona de Dirección (Dirección General y el Director de Marca); al Gerente no');
select ok((select bool_and(c.link like '/precios-y-carta/platos?local=%&factura=%' and c.body like 'Subió spaghetti secos un 200,0 %%')
             from core.notifications c
            where c.kind = 'menu_invoice_drift'
              and c.link like '%factura=' || (select id from pg_temp.notice((select big from v)))::text),
          'dice qué subió y cuánto, y lleva a Platos filtrada en esos platos');
select is((select count(*)::int from purchasing.outbound_messages m
            where m.source_table = 'menu_invoice_drift_notices'
              and m.source_id = (select id from pg_temp.notice((select big from v)))),
          3, 'y un mail a cada una');

-- ---------------------------------------------------------------------------
-- 3. Otro precio de la misma factura: no repite el aviso
-- ---------------------------------------------------------------------------
create temporary table counts as
  select (select count(*) from core.notifications where kind = 'menu_invoice_drift') as notes,
         (select count(*) from purchasing.outbound_messages where source_table = 'menu_invoice_drift_notices') as mails;
select pg_temp.price((select big from v), 'DEMO-PROD-035', 2);
select costing.process_recalc_queue(1000);
select menu.process_alert_queue();
select is((select count(*)::int from pg_temp.notice((select big from v))), 1, 'la misma factura avisa una sola vez');
select ok((select count(*) from core.notifications where kind = 'menu_invoice_drift') = (select notes from counts)
          and (select count(*) from purchasing.outbound_messages where source_table = 'menu_invoice_drift_notices')
              = (select mails from counts),
          'sin avisos ni mails nuevos');

-- ---------------------------------------------------------------------------
-- 4. Quién lee el aviso: el del seed es de Pastas Centro (factura-remito 4568)
-- ---------------------------------------------------------------------------
select is((select string_agg(pg_temp.q(pg_temp.u(n), 'select count(*)::text from menu.invoice_drift_notices'), '/' order by o)
             from unnest(array[402, 404, 408, 409, 406]) with ordinality x(n, o)),
          (select count(*)::text from menu.invoice_drift_notices) || '/'
            || (select count(*)::text from menu.invoice_drift_notices where restaurant_id = pg_temp.u(201)) || '/0/0/0',
          'lo leen Dirección y el Gerente de su local; Compras, el Cocinero y el Jefe de cocina, no');
select ok((select bool_and(n.restaurant_id = i.restaurant_id) from menu.invoice_drift_notices n
             join purchasing.invoices i on i.id = n.invoice_id),
          'cada aviso es del local de su factura (el precio que trajo vale solo ahí)');
select is(pg_temp.q(pg_temp.u(408), format($s$select coalesce(menu.home_panel(%L) ->> 'invoice_notice', 'sin aviso')$s$,
                                           pg_temp.u(201))),
          'sin aviso', 'el Inicio no le muestra el aviso a quien no ve márgenes (Compras)');

-- ---------------------------------------------------------------------------
-- 5. Un plato que lleva una preparación (Prompt 4): cuenta entre los que usan esa preparación
-- ---------------------------------------------------------------------------
-- Si sube algo de la preparación (por ejemplo, el ragú), la cola anota la preparación, no el plato que la lleva.
create temporary table sub as
  select c.sub_recipe_id as prep, i.id as item
    from menu.menu_items i
    join recipes.recipe_versions rv on rv.recipe_id = i.recipe_id and rv.status = 'published'
    join recipes.recipe_components c on c.recipe_version_id = rv.id and c.sub_recipe_id is not null and c.deleted_at is null
   where i.deleted_at is null and i.recipe_id is distinct from c.sub_recipe_id
   limit 1;
select ok(exists (select 1 from sub), 'el seed tiene un plato de carta cuya receta lleva una preparación');
select ok((select item from sub) in (select menu.items_for_recipes(array[(select prep from sub)])),
          'el plato que lleva la preparación está entre los que la usan: la alarma y el aviso de la factura lo ven');

select * from finish();
rollback;
