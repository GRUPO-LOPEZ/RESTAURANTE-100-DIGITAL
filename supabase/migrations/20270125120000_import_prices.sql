-- Importar el recetario con precios (M10, ADR-0098).
-- Al confirmar las materias primas de un Excel, cada una nueva con presentación y precio recibe su producto de compra
-- (sin proveedor: el Excel no lo trae) y todos los precios viajan en UNA solicitud para el Controller. Al aprobarla, entran
-- juntos a costing.price_records, como valor importado de Excel. Antes de confirmar, la validación avisa qué falta.

-- ---------------------------------------------------------------------------
-- 1. Columnas nuevas
-- ---------------------------------------------------------------------------
alter table imports.import_staging_rows add column purchase_product_id uuid;
alter table imports.import_staging_rows
  add constraint import_staging_rows_product_fkey foreign key (purchase_product_id, group_id)
    references catalog.purchase_products (id, group_id) on delete restrict;
create index import_staging_rows_product_idx on imports.import_staging_rows (purchase_product_id, group_id)
  where purchase_product_id is not null;
comment on column imports.import_staging_rows.purchase_product_id is
  'Producto de compra que creó la confirmación para esta materia prima (si el Excel traía su presentación).';

alter table imports.import_jobs add column price_request_id uuid references workflow.approval_requests (id) on delete restrict;
create index import_jobs_price_request_idx on imports.import_jobs (price_request_id) where price_request_id is not null;
comment on column imports.import_jobs.price_request_id is
  'La solicitud de precios (un lote) que dejó la confirmación de las materias primas, para que la apruebe el Controller.';

-- ---------------------------------------------------------------------------
-- 2. Aprobación: un lote de precios por importación
-- ---------------------------------------------------------------------------
-- Aplica todos los precios del lote en una sola transacción: si uno no se puede registrar, no entra ninguno.
create function costing.apply_import_prices(p_request_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_req    workflow.approval_requests := workflow.approved_request(p_request_id);
  v_common jsonb := (v_req.proposed_changes - 'items');
  v_one    workflow.approval_requests;
  v_item   jsonb;
begin
  for v_item in select value from jsonb_array_elements(v_req.proposed_changes -> 'items') loop
    v_one := v_req;
    v_one.proposed_changes := v_common || v_item;
    perform costing.insert_approved_price(v_one);
  end loop;
end
$$;
comment on function costing.apply_import_prices(uuid) is
  'Interna (aprobación costing.approve_import_prices): registra todos los precios del Excel de una importación, juntos. Si uno ya no se puede registrar, la aprobación entera falla y nada queda a medias.';
revoke execute on function costing.apply_import_prices(uuid) from public;

do $$
begin
  perform core.set_change_context('Aprobación de los precios de una importación (M10)', 'maintenance');
  insert into workflow.approval_workflows (code, name, description, required_permission, approver_role_codes, min_approvers,
                                           apply_function, entity_table)
  values ('costing.approve_import_prices', 'Precios de un recetario importado',
          'Los precios que trae el Excel de un recetario, todos juntos: son valores de prueba, sin factura ni proveedor. Los propone quien confirma las materias primas y los aprueba el Controller de todo el grupo.',
          'prices.approve', array['controller'], 1, 'costing.apply_import_prices(uuid)'::regprocedure, 'imports.import_jobs');
end
$$;

-- ---------------------------------------------------------------------------
-- 3. Confirmar las materias primas: ahora también crea productos y deja la solicitud de precios
-- ---------------------------------------------------------------------------
create or replace function imports.confirm_ingredients(p_job_id uuid, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_job      imports.import_jobs := imports.find_job(p_job_id);
  v_bad      text;
  v_n        integer;
  v_row      record;
  v_product  uuid;
  v_base     numeric;
  v_grams    numeric;
  v_price    numeric;
  v_items    jsonb := '[]'::jsonb;
  v_products integer := 0;
  v_unpriced integer := 0;
  v_unit_g   uuid := catalog.unit_id('g');
  v_today    date := (now() at time zone 'America/Argentina/Buenos_Aires')::date;
  v_request  uuid;
  v_can_price boolean;
  v_text     text;
begin
  if v_job.id is null or not core.has_permission_in_group('catalog.manage', v_job.group_id) then
    return core.deny('imports.confirm_ingredients', 'No tenés permiso para crear materias primas.', null,
                     jsonb_build_object('job_id', p_job_id), v_job.group_id, v_job.brand_id, null);
  end if;
  v_job := imports.lock_job(p_job_id);
  if v_job.status <> 'validated' then
    raise exception 'Las materias primas se confirman con la importación validada (y una sola vez).' using errcode = '23514';
  end if;
  -- Las altas de materias primas del grupo, de a una importación por vez.
  perform pg_advisory_xact_lock(hashtextextended('catalog.ingredients:' || v_job.group_id::text, 0));
  perform core.set_change_context(p_reason, 'import');
  -- Lo que se reutiliza sigue vigente; lo que se crea sigue libre (código y nombre).
  select string_agg(r.sheet || ' fila ' || r.row_number, ', ' order by r.sheet, r.row_number) into v_bad
    from imports.import_staging_rows r
    left join catalog.ingredients i on i.id = r.ingredient_id
   where r.job_id = v_job.id and r.deleted_at is null and r.kind = 'ingredient'
     and ((r.action = 'reuse' and (i.deleted_at is not null or not i.is_active))
          or (r.action = 'create' and exists (select 1 from catalog.ingredients x
                                               where x.group_id = v_job.group_id and x.deleted_at is null
                                                 and (x.code = imports.full_code(v_job.code_prefix, r.source_code)
                                                      or lower(x.name) = imports.norm(r.parsed ->> 'name')))));
  if v_bad is not null then
    perform imports.changed_since_validation(left(v_bad, 200));
  end if;
  -- Los rubros que falten, como categorías del primer nivel (con el mismo corte con el que se comparan).
  insert into catalog.ingredient_categories (group_id, name)
  select distinct on (lower(imports.category_name(r.parsed))) v_job.group_id, imports.category_name(r.parsed)
    from imports.import_staging_rows r
   where r.job_id = v_job.id and r.deleted_at is null and r.kind = 'ingredient' and r.action = 'create'
     and not exists (select 1 from catalog.ingredient_categories c
                      where c.group_id = v_job.group_id and c.parent_id is null and c.deleted_at is null
                        and lower(c.name) = lower(imports.category_name(r.parsed)))
   order by lower(imports.category_name(r.parsed));
  -- Las materias primas nuevas, en gramos (el Excel mide todo en gramos).
  with created as (
    insert into catalog.ingredients (group_id, code, name, category_id, recipe_unit_id, notes)
    select v_job.group_id, imports.full_code(v_job.code_prefix, r.source_code), imports.clean(r.parsed ->> 'name'),
           (select c.id from catalog.ingredient_categories c
             where c.group_id = v_job.group_id and c.parent_id is null and c.deleted_at is null
               and lower(c.name) = lower(imports.category_name(r.parsed))
             order by c.created_at limit 1),
           v_unit_g, left(format('Importada del recetario «%s».', v_job.file_name), 500)
      from imports.import_staging_rows r
     where r.job_id = v_job.id and r.deleted_at is null and r.kind = 'ingredient' and r.action = 'create'
    returning id, code)
  update imports.import_staging_rows r set ingredient_id = c.id
    from created c
   where r.job_id = v_job.id and r.deleted_at is null and r.kind = 'ingredient' and r.action = 'create'
     and imports.full_code(v_job.code_prefix, r.source_code) = c.code;
  get diagnostics v_n = row_count;

  -- Un producto de compra por cada materia prima nueva que trae su presentación, con el precio del Excel.
  -- De a una: el código automático mira los que ya existen.
  v_can_price := costing.has_scope_permission('prices.propose', 'group', v_job.group_id, null, null);
  for v_row in
    select r.id, r.ingredient_id, i.name as ingredient_name,
           (r.parsed ->> 'presentation_grams')::numeric as grams,
           coalesce(p.price, p.price_per_kg * (r.parsed ->> 'presentation_grams')::numeric / 1000) as price
      from imports.import_staging_rows r
      join catalog.ingredients i on i.id = r.ingredient_id
      left join imports.import_prices p on p.row_id = r.id and p.deleted_at is null
     where r.job_id = v_job.id and r.deleted_at is null and r.kind = 'ingredient' and r.action = 'create'
       and coalesce((r.parsed ->> 'presentation_grams')::numeric, 0) > 0
     order by r.sheet, r.row_number
  loop
    v_grams := v_row.grams;
    v_price := round(v_row.price, 4);
    insert into catalog.purchase_products (group_id, code, ingredient_id, description, package_unit_id, units_per_package,
                                           content_per_unit, content_unit_id)
    values (v_job.group_id, catalog.next_product_code(v_row.ingredient_id), v_row.ingredient_id,
            format('Envase de %s g', trim_scale(v_grams)), catalog.unit_id('pack'), 1, v_grams, v_unit_g)
    returning id into v_product;
    update imports.import_staging_rows set purchase_product_id = v_product where id = v_row.id;
    v_products := v_products + 1;
    if coalesce(v_price, 0) > 0 and not v_can_price then
      v_unpriced := v_unpriced + 1;
    elsif coalesce(v_price, 0) > 0 then
      v_base := null;
      select b.base_quantity into v_base
        from catalog.to_base_quantity(v_row.ingredient_id, v_grams, v_unit_g) b where b.status = 'ok';
    end if;
    if v_base is not null and coalesce(v_price, 0) > 0 and v_can_price then
      v_items := v_items || jsonb_build_object('purchase_product_id', v_product, 'ingredient_id', v_row.ingredient_id,
                                               'ingredient', v_row.ingredient_name,
                                               'product', format('Envase de %s g', trim_scale(v_grams)),
                                               'package_price', v_price, 'base_quantity', v_base);
    end if;
  end loop;

  if jsonb_array_length(v_items) > 0 then
    v_request := workflow.request_approval(
      'costing.approve_import_prices', v_job.group_id, null, null, null, v_job.id,
      jsonb_build_object('kind', 'import_prices', 'job_id', v_job.id, 'file_name', v_job.file_name,
                         'count', jsonb_array_length(v_items), 'scope_type', 'group', 'brand_id', null,
                         'restaurant_id', null, 'valid_from', v_today, 'document_type', 'no_invoice', 'vat_rate', null,
                         'price_includes_vat', true, 'discount_amount', 0, 'supplier_id', null, 'source', 'excel_import',
                         'recipe_unit_id', v_unit_g, 'reference_price_record_id', null,
                         'notes', left(format('Precio del Excel «%s», valor de prueba sin factura.', v_job.file_name), 1000),
                         'items', v_items),
      jsonb_build_object('net_unit_cost', null),
      left(format('Precios del recetario «%s»: %s', v_job.file_name, p_reason), 500));
    perform core.set_change_context(p_reason, 'import');
  end if;
  update imports.import_jobs
     set status = 'ingredients_confirmed', ingredients_confirmed_by = core.current_actor_id(), ingredients_confirmed_at = now(),
         price_request_id = v_request
   where id = v_job.id;
  v_text := format('Materias primas confirmadas: %s nuevas, %s con su producto de compra.', v_n, v_products);
  if v_unpriced > 0 then
    v_text := v_text || format(' %s precios no se propusieron: no tenés permiso para proponer precios.', v_unpriced);
  end if;
  if v_request is not null then
    v_text := v_text || format(' Quedó una solicitud con %s precios para el Controller.', jsonb_array_length(v_items));
  end if;
  return jsonb_build_object('result', 'applied', 'message', v_text || ' Ahora la cocina confirma las recetas.',
                            'products', v_products, 'prices', jsonb_array_length(v_items), 'price_request_id', v_request);
exception when unique_violation then
  perform imports.changed_since_validation('una materia prima, un rubro o un código de producto ya existe');
end
$$;
comment on function imports.confirm_ingredients(uuid, text) is
  'Paso 1 de la confirmación: crea las materias primas nuevas en gramos (y los rubros que falten), un producto de compra por cada una que trae su presentación, y deja UNA solicitud con los precios del Excel para el Controller (si quien confirma puede proponer precios). Reutiliza las que ya existen, comprobando que nada haya cambiado. Pide catalog.manage en el grupo (Compras) y un motivo.';

-- ---------------------------------------------------------------------------
-- 4. Avisos de lo que falta, antes de confirmar
-- ---------------------------------------------------------------------------
alter function imports.validate_job(uuid) rename to validate_job_core;
revoke execute on function imports.validate_job_core(uuid) from authenticated;
comment on function imports.validate_job_core(uuid) is
  'Interna: las reglas de validación del recetario. La llama imports.validate_job, que suma los avisos de lo que falta.';

create function imports.validate_job(p_job_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_before text;
  v_result jsonb;
  v_job    imports.import_jobs;
begin
  select status::text into v_before from imports.import_jobs where id = p_job_id;
  v_result := imports.validate_job_core(p_job_id);
  select * into v_job from imports.import_jobs where id = p_job_id;
  -- Con las materias primas ya confirmadas, la validación solo repasa las recetas: los avisos de las materias primas
  -- se calcularon antes, y los de las recetas se repiten.
  if v_result ->> 'result' is distinct from 'applied' then
    return v_result;
  end if;
  if v_before is distinct from 'ingredients_confirmed' then
    insert into imports.import_errors (group_id, job_id, row_id, sheet, row_number, field, code, severity, message)
    select r.group_id, r.job_id, r.id, r.sheet, r.row_number, 'presentación', 'missing_presentation', 'warning',
           'No trae el peso de la presentación: se crea la materia prima sin producto de compra ni precio.'
      from imports.import_staging_rows r
     where r.job_id = v_job.id and r.deleted_at is null and r.kind = 'ingredient' and r.action = 'create'
       and coalesce((r.parsed ->> 'presentation_grams')::numeric, 0) <= 0;
    insert into imports.import_errors (group_id, job_id, row_id, sheet, row_number, field, code, severity, message)
    select r.group_id, r.job_id, r.id, r.sheet, r.row_number, 'precio', 'missing_price', 'warning',
           'No trae el precio: se crea el producto de compra pero queda sin precio.'
      from imports.import_staging_rows r
     where r.job_id = v_job.id and r.deleted_at is null and r.kind = 'ingredient' and r.action = 'create'
       and coalesce((r.parsed ->> 'presentation_grams')::numeric, 0) > 0
       and not exists (select 1 from imports.import_prices p
                        where p.row_id = r.id and p.deleted_at is null
                          and coalesce(p.price, p.price_per_kg, 0) > 0);
  end if;
  insert into imports.import_errors (group_id, job_id, row_id, sheet, row_number, field, code, severity, message)
  select r.group_id, r.job_id, r.id, r.sheet, r.row_number, 'porciones', 'missing_portions', 'warning',
         'No trae la cantidad de porciones: completala en la ficha.'
    from imports.import_staging_rows r
   where r.job_id = v_job.id and r.deleted_at is null and r.kind = 'dish' and r.action = 'create'
     and coalesce((r.parsed ->> 'portions')::numeric, 0) <= 0;
  insert into imports.import_errors (group_id, job_id, row_id, sheet, row_number, field, code, severity, message)
  select r.group_id, r.job_id, r.id, r.sheet, r.row_number, 'rendimiento', 'missing_yield', 'warning',
         'No trae el peso total: completalo en la ficha.'
    from imports.import_staging_rows r
   where r.job_id = v_job.id and r.deleted_at is null and r.kind = 'preparation' and r.action = 'create'
     and coalesce((r.parsed ->> 'yield_grams')::numeric, 0) <= 0;
  return v_result;
end
$$;
comment on function imports.validate_job(uuid) is
  'Valida la importación con las reglas del recetario y suma los avisos de lo que falta: materias primas sin presentación o sin precio, platos sin porciones y preparaciones sin peso total. Pide imports.run en la marca.';
revoke execute on function imports.validate_job(uuid) from public;
grant execute on function imports.validate_job(uuid) to authenticated;
