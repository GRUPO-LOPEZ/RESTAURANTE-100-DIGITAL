-- Cocina y Producción (ADR-0100, mejora M10): la vida útil y el tipo de alimento de una receta.
-- Van en la versión: se publican con aprobación y una versión publicada no cambia. De la vida útil sale el vencimiento
-- de la etiqueta del lote; del tipo, la temperatura mínima de cocción.

create type recipes.food_safety_category as enum (
  'poultry', 'ground_meat', 'pork', 'fish', 'egg', 'filling', 'vegetable', 'other');
comment on type recipes.food_safety_category is
  'Tipo de alimento para la seguridad en cocina: ave, carne picada, cerdo, pescado, huevo, relleno, vegetal u otro.';

alter table recipes.recipe_versions
  add column shelf_life_hours integer check (shelf_life_hours between 1 and 8760),
  add column food_safety_category recipes.food_safety_category;
comment on column recipes.recipe_versions.shelf_life_hours is
  'Cuántas horas dura lo preparado, guardado como dicen las notas. Sin este dato no se imprime la etiqueta del lote.';
comment on column recipes.recipe_versions.food_safety_category is
  'Tipo de alimento: define la temperatura mínima de cocción.';

-- Las tres funciones que copian o editan una versión, con los dos datos nuevos. Lo demás queda como estaba
-- (20261215130000_recipe_measures.sql).
create or replace function recipes.new_version(p_recipe_id uuid, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $$
declare
  v_r      recipes.recipes;
  v_base   recipes.recipe_versions;
  v_id     uuid;
  v_open   uuid;
begin
  perform recipes.share_measures(x.group_id) from recipes.recipes x where x.id = p_recipe_id;
  select * into v_r from recipes.recipes where id = p_recipe_id and deleted_at is null for update;
  if not found or not recipes.allowed('recipes.draft', v_r.group_id, v_r.brand_id, v_r.restaurant_id) then
    return core.deny('recipes.new_version', 'No tenés permiso para crear versiones de esa receta.', null,
                     jsonb_build_object('recipe_id', p_recipe_id), v_r.group_id, v_r.brand_id, v_r.restaurant_id);
  end if;
  if not v_r.is_active then
    raise exception 'La receta está archivada.' using errcode = '23514';
  end if;
  select id into v_open from recipes.recipe_versions where recipe_id = p_recipe_id and status in ('draft', 'in_review');
  if v_open is not null then
    raise exception 'Ya hay una versión en borrador o en revisión: seguí con esa.' using errcode = '23505';
  end if;
  -- La base es la vigente; si no hay, la última.
  select * into v_base from recipes.recipe_versions
   where recipe_id = p_recipe_id order by (status = 'published') desc, version_number desc limit 1;
  perform core.set_change_context(p_reason, 'manual');
  insert into recipes.recipe_versions (group_id, recipe_id, version_number, previous_version_id, yield_quantity,
                                       yield_unit_id, portions, portion_grams, description, storage_notes,
                                       presentation_notes, shelf_life_hours, food_safety_category)
  select v_r.group_id, p_recipe_id, (select max(version_number) + 1 from recipes.recipe_versions where recipe_id = p_recipe_id),
         v_base.id, v_base.yield_quantity, v_base.yield_unit_id, v_base.portions, v_base.portion_grams, v_base.description,
         v_base.storage_notes, v_base.presentation_notes, v_base.shelf_life_hours, v_base.food_safety_category
  returning id into v_id;
  perform recipes.copy_version_content(v_base.id, v_id);
  return jsonb_build_object('result', 'applied', 'id', v_id,
                            'message', 'Versión nueva en borrador. La vigente sigue igual hasta que se publique esta.');
end
$$;

create or replace function recipes.create_variant(p_master_id uuid, p_restaurant_id uuid, p_name text, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $$
declare
  v_m          recipes.recipes;
  v_mv         recipes.recipe_versions;
  v_rest       org.restaurants;
  v_code       text;
  v_recipe     uuid;
  v_version    uuid;
  v_constraint text;
  v_message    text;
begin
  perform recipes.share_measures(x.group_id) from recipes.recipes x where x.id = p_master_id;
  select * into v_m from recipes.recipes where id = p_master_id and deleted_at is null;
  select * into v_rest from org.restaurants where id = p_restaurant_id and deleted_at is null;
  if v_m.id is null or v_rest.id is null or not core.has_permission('recipes.approve', p_restaurant_id)
     or not (recipes.can_view_recipe(v_m.id) or recipes.can_work_recipe(v_m.id)) then
    return core.deny('recipes.create_variant', 'No tenés permiso para crear variantes en ese local.', null,
                     jsonb_build_object('recipe_id', p_master_id, 'restaurant_id', p_restaurant_id),
                     coalesce(v_m.group_id, v_rest.group_id), v_rest.brand_id, p_restaurant_id);
  end if;
  -- Recién con permiso se bloquea la maestra (para que no se archive mientras tanto).
  select * into v_m from recipes.recipes where id = v_m.id for share;
  if not v_m.is_active or v_m.scope_type = 'restaurant' or v_m.variant_of_recipe_id is not null then
    raise exception 'Solo se hacen variantes de una receta maestra del grupo o de una marca, activa.' using errcode = '23514';
  end if;
  if v_rest.group_id <> v_m.group_id or (v_m.scope_type = 'brand' and v_rest.brand_id <> v_m.brand_id) then
    raise exception 'Ese local no usa esa receta: está fuera de su alcance.' using errcode = '23514';
  end if;
  select * into v_mv from recipes.recipe_versions where recipe_id = v_m.id and status = 'published';
  if v_mv.id is null then
    raise exception 'La receta maestra no tiene una versión vigente.' using errcode = '23514';
  end if;
  -- El código de la maestra y -V01, -V02… (decisión de Joaco, ADR-0041).
  if length(v_m.code) + 4 > 30 then
    raise exception 'El código de la maestra es demasiado largo para sumarle -V01.' using errcode = '23514';
  end if;
  perform core.set_change_context(p_reason, 'manual');
  v_code := catalog.next_code(v_m.group_id, v_m.code || '-V', 2);
  insert into recipes.recipes (group_id, brand_id, restaurant_id, scope_type, code, name, recipe_type, category_id,
                               sector, station, variant_of_recipe_id)
  values (v_m.group_id, v_rest.brand_id, v_rest.id, 'restaurant', v_code, btrim(p_name), v_m.recipe_type,
          v_m.category_id, v_m.sector, v_m.station, v_m.id)
  returning id into v_recipe;
  insert into recipes.recipe_versions (group_id, recipe_id, version_number, yield_quantity, yield_unit_id, portions,
                                       portion_grams, description, storage_notes, presentation_notes, change_summary,
                                       shelf_life_hours, food_safety_category)
  values (v_m.group_id, v_recipe, 1, v_mv.yield_quantity, v_mv.yield_unit_id, v_mv.portions, v_mv.portion_grams,
          v_mv.description, v_mv.storage_notes, v_mv.presentation_notes,
          format('Variante de «%s» (v%s) para %s.', v_m.name, v_mv.version_number, v_rest.name), v_mv.shelf_life_hours, v_mv.food_safety_category)
  returning id into v_version;
  perform recipes.copy_version_content(v_mv.id, v_version);
  insert into recipes.recipe_assignments (group_id, recipe_id, restaurant_id, valid_from)
  values (v_m.group_id, v_recipe, v_rest.id, recipes.today());
  return jsonb_build_object('result', 'applied', 'id', v_recipe, 'version_id', v_version, 'code', v_code,
                            'message', format('Variante %s creada en borrador. Cuando se publique, el local deja de usar la maestra.', v_code));
exception when unique_violation or check_violation or not_null_violation then
  get stacked diagnostics v_constraint = constraint_name, v_message = message_text;
  if v_constraint = 'recipes_variant_key' then
    raise exception 'Ese local ya tiene una variante de esta receta.' using errcode = '23505';
  elsif v_constraint is null and sqlstate = '23502' then
    raise exception 'Falta el nombre.' using errcode = '22023';
  elsif v_constraint is null then
    raise;
  end if;
  perform recipes.raise_friendly(sqlstate, v_constraint, v_message);
end
$$;

create or replace function recipes.save_draft(p_version_id uuid, p_data jsonb, p_reason text, p_expected_updated_at timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $$
declare
  v_v          recipes.recipe_versions;
  v_r          recipes.recipes;
  v_unit       uuid;
  v_constraint text;
  v_message    text;
begin
  perform recipes.share_measures(x.group_id) from recipes.recipe_versions x where x.id = p_version_id;
  select * into v_v from recipes.recipe_versions where id = p_version_id and deleted_at is null for update;
  select * into v_r from recipes.recipes where id = v_v.recipe_id and deleted_at is null;
  if v_v.id is null or v_r.id is null or not recipes.allowed('recipes.draft', v_r.group_id, v_r.brand_id, v_r.restaurant_id) then
    return core.deny('recipes.save_draft', 'No tenés permiso para editar esa receta.', null,
                     jsonb_build_object('version_id', p_version_id), v_r.group_id, v_r.brand_id, v_r.restaurant_id);
  end if;
  v_v := recipes.open_draft(p_version_id, p_expected_updated_at);
  perform org.check_keys(p_data, array['yield_quantity', 'yield_unit', 'portions', 'portion_grams', 'description',
                                       'storage_notes', 'presentation_notes', 'change_summary',
                                       'shelf_life_hours', 'food_safety_category']);
  if p_data ? 'yield_unit' and nullif(p_data ->> 'yield_unit', '') is not null then
    select id into v_unit from catalog.units where code = p_data ->> 'yield_unit';
    if v_unit is null then
      raise exception 'Elegí la unidad del rendimiento.' using errcode = '22023';
    end if;
  end if;
  perform core.set_change_context(p_reason, 'manual');
  update recipes.recipe_versions
     set yield_quantity     = case when p_data ? 'yield_quantity' then nullif(p_data ->> 'yield_quantity', '')::numeric else yield_quantity end,
         yield_unit_id      = case when p_data ? 'yield_unit' then v_unit else yield_unit_id end,
         portions           = case when p_data ? 'portions' then nullif(p_data ->> 'portions', '')::integer else portions end,
         portion_grams      = case when p_data ? 'portion_grams' then nullif(p_data ->> 'portion_grams', '')::numeric else portion_grams end,
         description        = case when p_data ? 'description' then nullif(btrim(p_data ->> 'description'), '') else description end,
         storage_notes      = case when p_data ? 'storage_notes' then nullif(btrim(p_data ->> 'storage_notes'), '') else storage_notes end,
         presentation_notes = case when p_data ? 'presentation_notes' then nullif(btrim(p_data ->> 'presentation_notes'), '')
                                   else presentation_notes end,
         change_summary     = case when p_data ? 'change_summary' then nullif(btrim(p_data ->> 'change_summary'), '') else change_summary end,
         shelf_life_hours   = case when p_data ? 'shelf_life_hours' then nullif(p_data ->> 'shelf_life_hours', '')::integer else shelf_life_hours end,
         food_safety_category = case when p_data ? 'food_safety_category'
                                     then nullif(p_data ->> 'food_safety_category', '')::recipes.food_safety_category
                                     else food_safety_category end
   where id = p_version_id;
  return jsonb_build_object('result', 'applied', 'message', 'Borrador guardado.');
exception when check_violation or invalid_text_representation or numeric_value_out_of_range then
  get stacked diagnostics v_constraint = constraint_name, v_message = message_text;
  if v_constraint = 'recipe_versions_yield_unit_check' then
    raise exception 'El rendimiento necesita la cantidad y la unidad.' using errcode = '23514';
  elsif sqlstate in ('22P02', '22003') then
    raise exception 'Algún número no es válido.' using errcode = '22023';
  end if;
  perform recipes.raise_friendly(sqlstate, v_constraint, v_message);
end
$$;
