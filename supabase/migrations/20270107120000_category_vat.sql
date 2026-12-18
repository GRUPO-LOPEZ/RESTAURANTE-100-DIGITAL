-- M4 de la revisión de staging de Soy (2026-12-08): el IVA lo define el rubro y se ve dónde.
-- Hasta ahora la alícuota solo vivía en cada precio (21 % por defecto). El rubro suma su IVA; los precios nuevos lo
-- proponen y las fichas lo muestran. Los precios y facturas ya cargados conservan su alícuota: la historia no cambia, y el
-- motor de costos tampoco (el neto sigue saliendo de la alícuota de cada precio).
-- Los rubros que ya existen arrancan en 21 % sin revisar (decisión de Joaco, 2026-12-11): la ficha avisa «Revisá el IVA»
-- hasta que alguien lo guarde.

alter table catalog.ingredient_categories
  add column vat_rate numeric(4,1) not null default 21,
  add column vat_confirmed_at timestamptz,
  add constraint ingredient_categories_vat_rate_check check (vat_rate in (0, 2.5, 5, 10.5, 21, 27)),
  -- Un subrubro no tiene IVA propio: hereda el de su rubro (la pantalla lo lee del rubro madre).
  add constraint ingredient_categories_vat_only_top check (parent_id is null or (vat_rate = 21 and vat_confirmed_at is null));
comment on column catalog.ingredient_categories.vat_rate is
  'El IVA del rubro (0; 2,5; 5; 10,5; 21 o 27 %). Vale solo en el rubro: el subrubro hereda el de su madre. Lo proponen los precios nuevos de sus materias primas; los ya cargados conservan el suyo.';
comment on column catalog.ingredient_categories.vat_confirmed_at is
  'Cuándo se revisó el IVA del rubro (al guardarlo en su ficha). Vacío: arrancó en 21 % sin revisar y la ficha lo avisa.';

-- La ficha de un rubro. Los números son de lo que ve quien consulta (RLS). null si no lo ve.
create or replace function recipes.top_category_sheet(p_class recipes.category_class, p_id uuid)
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select case when p_class = 'purchase' then (
    select jsonb_build_object(
             'id', c.id, 'group_id', c.group_id, 'code', c.code, 'name', c.name, 'icon', c.icon, 'description', c.description,
             'is_active', c.is_active, 'used_in_recipes', c.used_in_recipes, 'stamp', c.updated_at,
             'vat_rate', c.vat_rate, 'vat_confirmed', c.vat_confirmed_at is not null,
             'subcategories', coalesce((
               select jsonb_agg(s.name order by lower(s.name)) from catalog.ingredient_categories s
                where s.parent_id = c.id and s.deleted_at is null and s.is_active), '[]'::jsonb),
             'ingredients', (
               select jsonb_build_object('total', count(*), 'active', count(*) filter (where i.is_active))
                 from catalog.ingredients i
                where i.deleted_at is null
                  and i.category_id in (select x.id from catalog.ingredient_categories x where x.id = c.id or x.parent_id = c.id)),
             'recipes', (
               select jsonb_build_object('total', count(distinct v.recipe_id),
                                         'published', count(distinct v.recipe_id) filter (where v.status = 'published'))
                 from catalog.ingredients i
                 join recipes.recipe_components l on l.ingredient_id = i.id and l.deleted_at is null
                 join recipes.recipe_versions v on v.id = l.recipe_version_id and v.status in ('published', 'draft', 'in_review')
                where i.deleted_at is null
                  and i.category_id in (select x.id from catalog.ingredient_categories x where x.id = c.id or x.parent_id = c.id)))
      from catalog.ingredient_categories c
     where c.id = p_id and c.parent_id is null and c.deleted_at is null)
  else (
    select jsonb_build_object(
             'id', c.id, 'group_id', c.group_id, 'code', c.code, 'name', c.name, 'icon', c.icon, 'description', c.description,
             'is_active', c.is_active, 'used_in_recipes', true, 'stamp', c.updated_at,
             'subcategories', coalesce((
               select jsonb_agg(s.name order by lower(s.name)) from recipes.recipe_categories s
                where s.parent_id = c.id and s.deleted_at is null and s.is_active), '[]'::jsonb),
             'recipes', (
               select jsonb_build_object(
                        'total', count(*),
                        'published', count(*) filter (where exists (
                          select 1 from recipes.recipe_versions v where v.recipe_id = r.id and v.status = 'published')),
                        'open', count(*) filter (where exists (
                          select 1 from recipes.recipe_versions v where v.recipe_id = r.id and v.status in ('draft', 'in_review'))))
                 from recipes.recipes r
                where r.deleted_at is null
                  and r.category_id in (select x.id from recipes.recipe_categories x where x.id = c.id or x.parent_id = c.id)))
      from recipes.recipe_categories c
     where c.id = p_id and c.parent_id is null and c.deleted_at is null and c.kind = p_class)
  end
$$;
comment on function recipes.top_category_sheet(recipes.category_class, uuid) is
  'La ficha de un rubro: sus datos (en los de compra, el IVA y si está revisado), el sello del último cambio, sus subcategorías activas y los indicadores (compra: materias primas y recetas que las usan; sub-recetas y menú: recetas, publicadas y con una versión abierta). Con los permisos de quien consulta; null si no lo ve.';

create or replace function recipes.save_top_category(p_class recipes.category_class, p_id uuid, p_expected_stamp timestamptz,
                                          p_changes jsonb, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_group      uuid;
  v_stamp      timestamptz;
  v_name       text;
  v_text       text;
  v_icon       catalog.category_icon;
  v_constraint text;
  v_message    text;
begin
  -- Se busca acá (y no con recipes.top_category_group, que corta con error): así el rechazo queda registrado. Dos
  -- guardados del mismo rubro van de a uno.
  if p_class = 'purchase' then
    select group_id into v_group from catalog.ingredient_categories
     where id = p_id and parent_id is null and deleted_at is null;
  else
    select group_id into v_group from recipes.recipe_categories
     where id = p_id and parent_id is null and deleted_at is null and kind = p_class;
  end if;
  if v_group is null or not recipes.can_manage_category(p_class, v_group) then
    return core.deny('recipes.save_top_category', 'No tenés permiso para editar este rubro.', null,
                     jsonb_build_object('category_id', p_id, 'class', p_class), v_group);
  end if;
  if p_reason is null or length(btrim(p_reason)) < 3 then
    raise exception 'Escribí el motivo de los cambios.' using errcode = '22023';
  end if;
  perform org.check_keys(p_changes, case when p_class = 'purchase' then array['name', 'description', 'icon', 'used_in_recipes', 'vat_rate']
                                         else array['name', 'description', 'icon'] end);
  if p_changes = '{}'::jsonb then
    raise exception 'No hay cambios para guardar.' using errcode = '22023';
  end if;
  if p_class = 'purchase' then
    select updated_at into v_stamp from catalog.ingredient_categories where id = p_id and deleted_at is null for update;
  else
    select updated_at into v_stamp from recipes.recipe_categories where id = p_id and deleted_at is null for update;
  end if;
  if p_expected_stamp is null or v_stamp is distinct from p_expected_stamp then
    raise exception 'Otra persona cambió este rubro mientras lo editabas: recargá la página para ver sus cambios.'
      using errcode = '23514';
  end if;

  if (p_changes ? 'name' and jsonb_typeof(p_changes -> 'name') <> 'string')
     or (p_changes ? 'description' and jsonb_typeof(p_changes -> 'description') not in ('string', 'null')) then
    raise exception 'El nombre y la descripción van como texto.' using errcode = '22023';
  end if;
  v_name := p_changes ->> 'name';
  if p_changes ? 'name' then
    perform catalog.require_name(v_name);
  end if;
  -- Sin espacios ni renglones de más en las puntas.
  v_text := nullif(regexp_replace(p_changes ->> 'description', '^\s+|\s+$', '', 'g'), '');
  if length(v_text) > 500 then
    raise exception 'La descripción va hasta 500 caracteres.' using errcode = '22023';
  end if;
  if p_changes ? 'icon' then
    if p_changes ->> 'icon' is null or not (p_changes ->> 'icon' = any (enum_range(null::catalog.category_icon)::text[])) then
      raise exception 'Elegí un ícono de la lista.' using errcode = '22023';
    end if;
    v_icon := (p_changes ->> 'icon')::catalog.category_icon;
  end if;
  if p_changes ? 'used_in_recipes' and jsonb_typeof(p_changes -> 'used_in_recipes') <> 'boolean' then
    raise exception 'Elegí si va a recetas.' using errcode = '22023';
  end if;
  -- M4: el IVA del rubro. Guardarlo (aunque quede igual) lo da por revisado.
  if p_changes ? 'vat_rate' and (jsonb_typeof(p_changes -> 'vat_rate') <> 'number'
                                 or (p_changes ->> 'vat_rate')::numeric not in (0, 2.5, 5, 10.5, 21, 27)) then
    raise exception 'El IVA es 0; 2,5; 5; 10,5; 21 o 27 %%.' using errcode = '22023';
  end if;

  perform core.set_change_context(p_reason, 'manual');
  if p_class = 'purchase' then
    update catalog.ingredient_categories
       set name = case when p_changes ? 'name' then btrim(v_name) else name end,
           description = case when p_changes ? 'description' then v_text else description end,
           icon = coalesce(v_icon, icon),
           used_in_recipes = coalesce((p_changes ->> 'used_in_recipes')::boolean, used_in_recipes),
           vat_rate = coalesce((p_changes ->> 'vat_rate')::numeric, vat_rate),
           vat_confirmed_at = case when p_changes ? 'vat_rate' then now() else vat_confirmed_at end
     where id = p_id
    returning updated_at into v_stamp;
  else
    update recipes.recipe_categories
       set name = case when p_changes ? 'name' then btrim(v_name) else name end,
           description = case when p_changes ? 'description' then v_text else description end,
           icon = coalesce(v_icon, icon)
     where id = p_id
    returning updated_at into v_stamp;
  end if;
  return jsonb_build_object('result', 'applied', 'stamp', v_stamp, 'message', 'Rubro guardado.');
exception when unique_violation or check_violation then
  -- Solo se traducen las restricciones de la tabla; los mensajes propios (sin restricción) pasan tal cual.
  get stacked diagnostics v_constraint = constraint_name, v_message = message_text;
  if coalesce(v_constraint, '') = '' then
    raise;
  end if;
  perform recipes.raise_category_error(p_class, sqlstate, v_constraint, v_message);
end
$$;
comment on function recipes.save_top_category(recipes.category_class, uuid, timestamptz, jsonb, text) is
  'Guarda la ficha de un rubro en una transacción, con motivo: name, description, icon y, en los de compra, used_in_recipes y vat_rate (que lo da por revisado) (solo lo que cambió). Pide el permiso de su clase (recipes.can_manage_category); si no, devuelve denied y queda registrado. Rechaza si el rubro cambió desde p_expected_stamp. El código no cambia.';
