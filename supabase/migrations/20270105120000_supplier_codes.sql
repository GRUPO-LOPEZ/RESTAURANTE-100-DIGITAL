-- M3 de la revisión de staging de Soy (2026-12-08): el código del proveedor.
-- Una materia prima puede tener varios proveedores, cada uno con su código (catalog.purchase_products.supplier_sku, que
-- ya existía pero no se veía ni se editaba). Esta migración:
--   1. normaliza el código de una factura antes de reconocerlo y antes de mandarlo a la cola (antes, uno con minúsculas o
--      espacios rompía el check de purchasing.unmapped_articles y la carga se caía);
--   2. reconoce un pendiente de la cola también por el código, no solo por el nombre (si el proveedor cambia la
--      descripción y manda el mismo código, no se duplica);
--   3. deja cargar y cambiar el código desde la ficha (alta y edición del producto de compra).

-- ---------------------------------------------------------------------------
-- 1. El código que se puede guardar
-- ---------------------------------------------------------------------------
-- El normalizado, si entra en los 40 caracteres de las columnas de código; si no, ninguno (el papel queda en la factura).
create function purchasing.storable_sku(p_sku text)
returns text
language sql
immutable
parallel safe
set search_path = ''
as $$
  select case when length(purchasing.normalize_sku(p_sku)) <= 40 then purchasing.normalize_sku(p_sku) end
$$;
comment on function purchasing.storable_sku(text) is
  'Interna: el código del proveedor normalizado (sin espacios y en mayúsculas) si entra en 40 caracteres; si no, vacío.';
revoke execute on function purchasing.storable_sku(text) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2. Un artículo que ya está en la cola: primero por el código, después por el nombre
-- ---------------------------------------------------------------------------
create function purchasing.find_queued_article(p_supplier_id uuid, p_sku text, p_name text)
returns uuid
language sql
stable
security invoker
set search_path = ''
as $$
  select u.id
    from purchasing.unmapped_articles u
   where u.supplier_id = p_supplier_id and u.status in ('pending', 'discarded') and u.deleted_at is null
     and ((purchasing.storable_sku(p_sku) is not null and u.supplier_sku = purchasing.storable_sku(p_sku))
          or u.normalized_name = purchasing.normalize_name(p_name))
   order by (purchasing.storable_sku(p_sku) is not null and u.supplier_sku = purchasing.storable_sku(p_sku)) desc,
            u.status = 'pending' desc, u.resolved_at desc nulls first
   limit 1
$$;
comment on function purchasing.find_queued_article(uuid, text, text) is
  'Interna: el artículo de la cola de mapeo (pendiente o descartado) de un proveedor con ese código o, si no, con ese nombre. Primero el código: el proveedor puede cambiar la descripción y mandar el mismo código.';
revoke execute on function purchasing.find_queued_article(uuid, text, text) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 3. Facturas: el código, normalizado
-- ---------------------------------------------------------------------------
create or replace function purchasing.match_invoice_article(p_inv purchasing.invoices, p_sku text, p_name text)
returns table (purchase_product_id uuid, unmapped_article_id uuid, is_new boolean)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_product  uuid;
  v_unmapped uuid;
begin
  -- match_article normaliza el código por su cuenta.
  v_product := purchasing.match_article(p_inv.supplier_id, p_sku, p_name);
  if v_product is not null then
    return query select v_product, null::uuid, false;
    return;
  end if;
  v_unmapped := purchasing.find_queued_article(p_inv.supplier_id, p_sku, p_name);
  if v_unmapped is not null then
    return query select null::uuid, v_unmapped, false;
    return;
  end if;
  insert into purchasing.unmapped_articles (group_id, supplier_id, raw_name, supplier_sku, found_in, source_id)
  values (p_inv.group_id, p_inv.supplier_id, btrim(p_name), purchasing.storable_sku(p_sku), 'invoice', p_inv.id)
  returning id into v_unmapped;
  return query select null::uuid, v_unmapped, true;
end
$$;
comment on function purchasing.match_invoice_article(purchasing.invoices, text, text) is
  'Interna: reconoce un artículo de factura (por código del proveedor o por nombre) o lo manda a la cola de mapeo con origen «invoice», con el código normalizado. Reusa el que ya esté en la cola con ese código o ese nombre.';

-- ---------------------------------------------------------------------------
-- 4. Listas de precios: la cola, también por el código
-- ---------------------------------------------------------------------------
create or replace function purchasing.add_price_list_items(p_list purchasing.price_lists, p_items jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_item     jsonb;
  v_order    integer := 0;
  v_product  uuid;
  v_unmapped uuid;
  v_new      integer := 0;
  v_queued   integer := 0;
begin
  if p_items is null or jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'La lista no tiene renglones.' using errcode = '22023';
  end if;
  if jsonb_array_length(p_items) > 2000 then
    raise exception 'Una lista va hasta 2000 renglones.' using errcode = '22023';
  end if;
  for v_item in select value from jsonb_array_elements(p_items) loop
    perform org.check_keys(v_item, array['name', 'sku', 'package_hint', 'list_price', 'bonus1_pct', 'bonus2_pct',
                                         'bonus_per_unit_amount', 'vat_rate', 'includes_vat', 'purchase_product_id']);
    v_order := v_order + 1;
    if nullif(btrim(v_item ->> 'name'), '') is null then
      raise exception 'Al renglón % le falta el nombre del artículo.', v_order using errcode = '23514';
    end if;
    v_product := purchasing.price_line_product(p_list.supplier_id, v_item);
    v_unmapped := null;
    if v_product is null then
      -- Primero lo que ya está en la cola (por código o por nombre); si el chef ya lo descartó, el renglón queda con
      -- ese artículo y no vuelve a la cola.
      v_unmapped := purchasing.find_queued_article(p_list.supplier_id, v_item ->> 'sku', v_item ->> 'name');
      if v_unmapped is null then
        insert into purchasing.unmapped_articles (group_id, supplier_id, raw_name, supplier_sku, package_hint,
                                                  found_in, source_id)
        values (p_list.group_id, p_list.supplier_id, btrim(v_item ->> 'name'),
                purchasing.storable_sku(v_item ->> 'sku'), nullif(btrim(v_item ->> 'package_hint'), ''),
                'price_list', p_list.id)
        returning id into v_unmapped;
        v_new := v_new + 1;
      end if;
      if (select status from purchasing.unmapped_articles where id = v_unmapped) = 'pending' then
        v_queued := v_queued + 1;
      end if;
    end if;
    insert into purchasing.price_list_items (group_id, price_list_id, line_order, purchase_product_id,
                                             unmapped_article_id, raw_name, supplier_sku, list_price, bonus1_pct,
                                             bonus2_pct, bonus_per_unit_amount, vat_rate, includes_vat)
    values (p_list.group_id, p_list.id, v_order, v_product, v_unmapped, btrim(v_item ->> 'name'),
            purchasing.storable_sku(v_item ->> 'sku'), (v_item ->> 'list_price')::numeric,
            coalesce((v_item ->> 'bonus1_pct')::numeric, 0), coalesce((v_item ->> 'bonus2_pct')::numeric, 0),
            coalesce((v_item ->> 'bonus_per_unit_amount')::numeric, 0), (v_item ->> 'vat_rate')::numeric,
            coalesce((v_item ->> 'includes_vat')::boolean, false));
  end loop;
  perform purchasing.notify_unmapped(p_list.supplier_id, v_new);
  return jsonb_build_object('items', v_order, 'queued', v_queued, 'new_unmapped', v_new);
end
$$;
comment on function purchasing.add_price_list_items(purchasing.price_lists, jsonb) is
  'Interna: carga los renglones de una lista (reconoce cada uno o lo manda a la cola de mapeo, que reconoce por código o nombre, y avisa al chef). La usan create_price_list y correct_price_list.';

-- ---------------------------------------------------------------------------
-- 5. El código desde la ficha
-- ---------------------------------------------------------------------------
-- El código que se pide guardar en un producto: normalizado, con proveedor y libre en ese proveedor.
create function catalog.check_supplier_sku(p_group_id uuid, p_product_id uuid, p_supplier_id uuid, p_sku text)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_sku   text := purchasing.normalize_sku(p_sku);
  v_owner text;
begin
  if v_sku is null then
    return null;
  end if;
  if length(v_sku) > 40 then
    raise exception 'El código del proveedor va hasta 40 caracteres.' using errcode = '22023';
  end if;
  if p_supplier_id is null then
    raise exception 'Para cargar el código del proveedor, elegí primero el proveedor.' using errcode = '22023';
  end if;
  -- Solo dentro del grupo: el mensaje nombra el producto dueño del código, y no puede ser uno de otro grupo.
  if not exists (select 1 from catalog.suppliers s where s.id = p_supplier_id and s.group_id = p_group_id
                                                     and s.deleted_at is null) then
    raise exception 'Elegí un proveedor de la lista.' using errcode = '22023';
  end if;
  select pp.description into v_owner
    from catalog.purchase_products pp
   where pp.group_id = p_group_id and pp.supplier_id = p_supplier_id and pp.supplier_sku = v_sku and pp.deleted_at is null
     and pp.id is distinct from p_product_id
   limit 1;
  if v_owner is not null then
    raise exception 'Ese código ya es de «%» en este proveedor.', v_owner using errcode = '22023';
  end if;
  return v_sku;
end
$$;
comment on function catalog.check_supplier_sku(uuid, uuid, uuid, text) is
  'Interna: el código del proveedor de un producto de compra, normalizado. Exige proveedor y que ningún otro producto vigente de ese proveedor lo tenga.';
revoke execute on function catalog.check_supplier_sku(uuid, uuid, uuid, text) from public, anon, authenticated;

create or replace function catalog.create_purchase_product(p_ingredient_id uuid, p_code text, p_description text, p_package_unit text,
                                                           p_units_per_package integer, p_content_per_unit numeric,
                                                           p_content_unit text, p_details jsonb, p_reason text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_constraint text;
  v_message    text;
  v_group uuid := catalog.ingredient_group(p_ingredient_id);
  v_id    uuid;
begin
  perform org.check_keys(coalesce(p_details, '{}'::jsonb), array['supplier_id', 'brand_name', 'notes', 'supplier_sku']);
  perform core.set_change_context(p_reason, 'manual');
  insert into catalog.purchase_products (group_id, code, ingredient_id, supplier_id, description, brand_name,
                                         package_unit_id, units_per_package, content_per_unit, content_unit_id, notes,
                                         supplier_sku)
  values (v_group, coalesce(nullif(upper(btrim(p_code)), ''), catalog.next_product_code(p_ingredient_id)), p_ingredient_id,
          nullif(p_details ->> 'supplier_id', '')::uuid,
          btrim(p_description), nullif(btrim(p_details ->> 'brand_name'), ''), catalog.unit_id(p_package_unit),
          coalesce(p_units_per_package, 1), p_content_per_unit, catalog.unit_id(p_content_unit),
          nullif(btrim(p_details ->> 'notes'), ''),
          catalog.check_supplier_sku(v_group, null, nullif(p_details ->> 'supplier_id', '')::uuid, p_details ->> 'supplier_sku'))
  returning id into v_id;
  return v_id;
exception when unique_violation or check_violation or foreign_key_violation then
  get stacked diagnostics v_constraint = constraint_name, v_message = message_text;
  perform catalog.raise_friendly(sqlstate, v_constraint, v_message);
end
$$;
comment on function catalog.create_purchase_product(uuid, text, text, text, integer, numeric, text, jsonb, text) is
  'Crea un producto de compra de una materia prima. Pide catalog.manage y un motivo. Sin código (nulo o vacío), lo arma solo (catalog.next_product_code). p_details: supplier_id, brand_name, notes y supplier_sku (el código del proveedor, que exige proveedor y no se repite en él).';

create or replace function catalog.update_purchase_product(p_id uuid, p_changes jsonb, p_reason text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_constraint text;
  v_message    text;
  v_current    catalog.purchase_products;
  v_supplier   uuid;
begin
  select * into v_current from catalog.purchase_products where id = p_id and deleted_at is null;
  if not found then
    raise exception 'No existe ese producto de compra.' using errcode = 'P0002';
  end if;
  perform catalog.ingredient_group(v_current.ingredient_id);
  -- El ingrediente y el código no cambian: un producto de otro ingrediente es otro producto.
  perform org.check_keys(p_changes, array['description', 'brand_name', 'supplier_id', 'package_unit', 'units_per_package',
                                          'content_per_unit', 'content_unit', 'is_active', 'notes', 'supplier_sku']);
  perform core.set_change_context(p_reason, 'manual');
  v_supplier := case when p_changes ? 'supplier_id' then nullif(p_changes ->> 'supplier_id', '')::uuid else v_current.supplier_id end;
  update catalog.purchase_products
     set description       = coalesce(btrim(p_changes ->> 'description'), description),
         brand_name        = case when p_changes ? 'brand_name' then nullif(btrim(p_changes ->> 'brand_name'), '') else brand_name end,
         supplier_id       = v_supplier,
         package_unit_id   = coalesce(catalog.unit_id(p_changes ->> 'package_unit'), package_unit_id),
         units_per_package = coalesce((p_changes ->> 'units_per_package')::integer, units_per_package),
         content_per_unit  = coalesce((p_changes ->> 'content_per_unit')::numeric, content_per_unit),
         content_unit_id   = coalesce(catalog.unit_id(p_changes ->> 'content_unit'), content_unit_id),
         is_active         = coalesce((p_changes ->> 'is_active')::boolean, is_active),
         notes             = case when p_changes ? 'notes' then nullif(btrim(p_changes ->> 'notes'), '') else notes end,
         -- El código es de un proveedor: sin proveedor, o con otro y sin código nuevo, se va con él (no se le
         -- pasa al nuevo un código ajeno).
         supplier_sku      = case when p_changes ? 'supplier_sku'
                                    then catalog.check_supplier_sku(v_current.group_id, p_id, v_supplier, p_changes ->> 'supplier_sku')
                                  when v_supplier is distinct from v_current.supplier_id then null
                                  else supplier_sku end
   where id = p_id;
exception when unique_violation or check_violation or foreign_key_violation then
  get stacked diagnostics v_constraint = constraint_name, v_message = message_text;
  perform catalog.raise_friendly(sqlstate, v_constraint, v_message);
end
$$;
comment on function catalog.update_purchase_product(uuid, jsonb, text) is
  'Edita un producto de compra. El ingrediente y el código no cambian. supplier_sku: el código del proveedor (exige proveedor y no se repite en él; sin proveedor, se borra). Pide catalog.manage y un motivo.';
