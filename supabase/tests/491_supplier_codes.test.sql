-- M3 de la revisión de Soy: el código del proveedor. Se carga desde la ficha (normalizado, con proveedor y sin repetirse
-- en él), la factura lo reconoce aunque venga con minúsculas o espacios, y la cola de mapeo reconoce un pendiente por el
-- código aunque cambie la descripción.
-- Seed: DEMO-PROD-001 (tomate) y DEMO-PROD-002 (cebolla) son del proveedor ...0901; DEMO-PROD-033 (aceite), del ...0904.
-- Personas: ...0401 superadmin, ...0408 compras, ...0409 cocinera.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(16);

create function pg_temp.u(n integer) returns uuid language sql as $$
  select ('00000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid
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
    v := 'ERROR ' || sqlerrm;
  end;
  reset role;
  perform set_config('request.jwt.claims', '', true);
  return v;
end
$$;

create function pg_temp.product(p_code text) returns uuid language sql as $$
  select id from catalog.purchase_products where code = p_code and deleted_at is null
$$;

create function pg_temp.inv() returns purchasing.invoices language sql as $$
  select i from purchasing.invoices i where i.supplier_id = '00000000-0000-4000-8000-000000000901' order by i.id limit 1
$$;

-- 1 a 3. Desde la ficha: Compras carga el código, normalizado; queda en la auditoría con su motivo.
select is(pg_temp.q(pg_temp.u(408),
  format($f$select catalog.update_purchase_product(%L, '{"supplier_sku": " tom 10k "}', 'Código del proveedor del tomate')::text$f$,
         pg_temp.product('DEMO-PROD-001'))),
  '', 'se carga el código del proveedor desde la ficha');
select is((select supplier_sku from catalog.purchase_products where code = 'DEMO-PROD-001'), 'TOM10K',
          'queda normalizado: sin espacios y en mayúsculas');
select ok(exists (select 1 from audit.audit_events
                   where table_name = 'purchase_products' and record_id = pg_temp.product('DEMO-PROD-001')
                     and new_values ->> 'supplier_sku' = 'TOM10K' and reason = 'Código del proveedor del tomate'),
          'el cambio queda en la auditoría con su motivo');

-- 4 y 5. El mismo código en otro producto del mismo proveedor no; en otro proveedor, sí.
select matches(pg_temp.q(pg_temp.u(408),
  format($f$select catalog.update_purchase_product(%L, '{"supplier_sku": "TOM10K"}', 'Código repetido a propósito')::text$f$,
         pg_temp.product('DEMO-PROD-002'))),
  'ERROR Ese código ya es de «Tomate perita', 'el código no se repite en el mismo proveedor');
select is(pg_temp.q(pg_temp.u(401),
  format($f$select catalog.update_purchase_product(%L, '{"supplier_sku": "TOM10K"}', 'Otro proveedor usa el mismo')::text$f$,
         pg_temp.product('DEMO-PROD-033'))),
  '', 'otro proveedor puede usar el mismo código');

-- 6. Sin proveedor no hay código.
select is(pg_temp.q(pg_temp.u(401),
  format($f$select catalog.create_purchase_product(%L, null, 'Tomate en lata sin proveedor', 'can', 1, 400, 'g',
                                                  '{"supplier_sku": "LATA400"}', 'Producto sin proveedor')::text$f$,
         (select ingredient_id from catalog.purchase_products where code = 'DEMO-PROD-001'))),
  'ERROR Para cargar el código del proveedor, elegí primero el proveedor.', 'sin proveedor no se carga el código');

-- 7. La Cocinera no lo puede cambiar.
select matches(pg_temp.q(pg_temp.u(409),
  format($f$select catalog.update_purchase_product(%L, '{"supplier_sku": "OTRO"}', 'Cambio sin permiso')::text$f$,
         pg_temp.product('DEMO-PROD-002'))),
  '^ERROR', 'la Cocinera no cambia el código');
select is((select supplier_sku from catalog.purchase_products where code = 'DEMO-PROD-002'), null,
          'y el producto queda sin código');

-- 9. La factura reconoce el producto por el código, aunque venga con minúsculas, espacios y otra descripción.
select is((select purchase_product_id from purchasing.match_invoice_article(pg_temp.inv(), 'tom 10k', 'Tomate redondo x10')),
          pg_temp.product('DEMO-PROD-001'), 'la factura reconoce el producto por el código del proveedor');

-- 10 y 11. Un código nuevo con minúsculas va a la cola normalizado (antes rompía la carga).
create temp table first_new as
select * from purchasing.match_invoice_article(pg_temp.inv(), 'zan 5 k', 'Zanahoria bolsa 5 kg');
select ok((select is_new from first_new), 'un código nuevo va a la cola de mapeo');
select is((select supplier_sku from purchasing.unmapped_articles where id = (select unmapped_article_id from first_new)),
          'ZAN5K', 'con el código normalizado');

-- 12. El mismo código con otra descripción reusa el pendiente: se vincula una sola vez.
select is((select unmapped_article_id from purchasing.match_invoice_article(pg_temp.inv(), 'ZAN5K', 'Zanahoria x 5kg')),
          (select unmapped_article_id from first_new), 'el mismo código con otra descripción reusa el pendiente');

-- 13. Un código de más de 40 caracteres va a la cola sin código (la factura guarda el del papel).
select is((select supplier_sku from purchasing.unmapped_articles
            where id = (select unmapped_article_id from purchasing.match_invoice_article(
                          pg_temp.inv(), repeat('A', 45), 'Artículo con código larguísimo'))),
          null, 'un código de más de 40 caracteres va a la cola sin código');

-- 14. Si se cambia el proveedor sin código nuevo, el código del anterior no pasa al nuevo.
select is(pg_temp.q(pg_temp.u(408),
  format($f$select catalog.update_purchase_product(%L, '{"supplier_id": "00000000-0000-4000-8000-000000000904"}', 'Cambia de proveedor')::text$f$,
         pg_temp.product('DEMO-PROD-001'))),
  '', 'se cambia el proveedor');
select is((select supplier_sku from catalog.purchase_products where code = 'DEMO-PROD-001'), null,
          'y el código del proveedor anterior no pasa al nuevo');

-- 16. Las internas no se abren a la sesión.
select is(pg_temp.q(pg_temp.u(408), $$select purchasing.find_queued_article(null, 'X', 'Y')::text$$),
          'ERROR permission denied for function find_queued_article', 'la búsqueda en la cola es interna');

select * from finish();
rollback;
