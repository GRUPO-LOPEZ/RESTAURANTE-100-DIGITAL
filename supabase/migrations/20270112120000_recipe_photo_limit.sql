-- M9 de la revisión de staging de Soy (c14, decisión de Joaco del 2026-12-12): hasta 5 fotos por versión de receta.
-- La ficha de Foto muestra la principal y 4 más; también sirven para redes. El control va en la función que agrega
-- (y no en un trigger) para que copiar una versión vieja con más de 5 no falle.

create or replace function recipes.add_media(p_recipe_id uuid, p_storage_path text, p_kind recipes.media_kind,
                                  p_description text, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_r          recipes.recipes;
  v_draft      recipes.recipe_versions;
  v_id         uuid;
  v_constraint text;
begin
  select * into v_r from recipes.recipes where id = p_recipe_id and deleted_at is null for share;
  if not found or not recipes.allowed('recipes.draft', v_r.group_id, v_r.brand_id, v_r.restaurant_id) then
    return core.deny('recipes.add_media', 'No tenés permiso para agregar fotos a esa receta.', null,
                     jsonb_build_object('recipe_id', p_recipe_id), v_r.group_id, v_r.brand_id, v_r.restaurant_id);
  end if;
  select * into v_draft from recipes.recipe_versions where recipe_id = v_r.id and status in ('draft', 'in_review');
  if v_draft.id is null then
    raise exception 'Las fotos van con una versión: creá una versión nueva para agregarlas.' using errcode = '23514';
  end if;
  v_draft := recipes.open_draft(v_draft.id, null);
  if p_kind is null then
    raise exception 'Elegí qué muestra la foto.' using errcode = '22023';
  end if;
  -- El archivo tiene que estar en la carpeta de la receta y ya subido al bucket.
  if p_storage_path is null or split_part(p_storage_path, '/', 1) <> v_r.group_id::text
     or recipes.media_recipe_id(p_storage_path) is distinct from v_r.id
     or not exists (select 1 from storage.objects o where o.bucket_id = 'recipe-media' and o.name = p_storage_path) then
    raise exception 'La foto no se subió bien: probá de nuevo.' using errcode = '22023';
  end if;
  -- Hasta 5 fotos por versión (M9). Solo para lo que se agrega: copiar una versión vieja con más no falla.
  -- open_draft ya bloquea la versión; se repite a propósito: dos fotos agregadas a la vez no pasan juntas el tope.
  perform 1 from recipes.recipe_versions where id = v_draft.id for update;
  if (select count(*) from recipes.recipe_media m
       where m.recipe_version_id = v_draft.id and m.deleted_at is null) >= 5 then
    raise exception 'Van hasta 5 fotos por receta. Quitá una para agregar otra.' using errcode = '22023';
  end if;
  perform core.set_change_context(p_reason, 'manual');
  insert into recipes.recipe_media (group_id, recipe_id, recipe_version_id, kind, storage_path, description)
  values (v_r.group_id, v_r.id, v_draft.id, p_kind, p_storage_path, nullif(btrim(p_description), ''))
  returning id into v_id;
  return jsonb_build_object('result', 'applied', 'id', v_id,
                            'message', 'Foto agregada al borrador. La cocina la ve cuando se publique la versión.');
exception when unique_violation or check_violation then
  -- Solo se traducen las restricciones de la tabla; los mensajes propios (sin restricción) pasan tal cual.
  get stacked diagnostics v_constraint = constraint_name;
  if v_constraint = 'recipe_media_version_path_key' then
    raise exception 'Esa foto ya está cargada.' using errcode = '23505';
  elsif v_constraint like 'recipe_media_%_check' then
    raise exception 'La descripción va hasta 300 caracteres, y la foto tiene que ser JPG, PNG o WebP.' using errcode = '23514';
  end if;
  raise;
end
$$;
comment on function recipes.add_media(uuid, text, recipes.media_kind, text, text) is
  'Agrega al borrador abierto una foto ya subida al bucket recipe-media en la carpeta de la receta, hasta 5 por versión. Pide recipes.draft y un motivo; sin permiso devuelve denied y queda registrado.';
