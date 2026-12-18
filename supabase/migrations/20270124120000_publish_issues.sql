-- Errores que impiden publicar una receta, todos juntos y con su explicación (pedido de Joaco, 2026-12-15).
-- Hasta ahora la base avisaba de uno solo, y recién al pedir la revisión. Ahora la ficha y el listado los muestran
-- antes. Una sola pieza decide qué es un error: recipes.version_errors. La usa la ficha (publish_issues), el listado
-- (issue_summary) y, para las líneas, también el pedido de revisión (first_invalid_line), así que nunca se contradicen.
-- Los avisos de costo (sin precio, sin peso por unidad) no impiden publicar: salen de costing.preview_sheet_lines,
-- que la ficha ya usa.

-- ---------------------------------------------------------------------------
-- 1. Todas las líneas que ya no sirven (antes, solo la primera)
-- ---------------------------------------------------------------------------
create function recipes.invalid_lines(p_version_id uuid)
returns table (line_order integer, item text, why text, ingredient_id uuid, sub_recipe_id uuid)
language sql
stable
security definer
set search_path = ''
as $$
  select x.line_order, x.item, x.why, x.ingredient_id, x.sub_recipe_id
    from (
      select c.line_order, coalesce(i.name, s.name) as item, c.ingredient_id, c.sub_recipe_id,
             case
               when c.ingredient_id is not null and (i.id is null or i.deleted_at is not null or not i.is_active)
                 then 'la materia prima ya no está vigente'
               when c.ingredient_id is not null and b.status is distinct from 'ok'
                 then 'no se puede pasar a la unidad de la materia prima'
               when c.yield_profile_id is not null
                    and not exists (select 1 from catalog.ingredient_yield_profiles p
                                     where p.id = c.yield_profile_id and p.ingredient_id = c.ingredient_id
                                       and p.status = 'approved' and p.deleted_at is null)
                 then 'el rendimiento elegido ya no es el estándar vigente'
               when c.sub_recipe_id is null
                 then null
               when s.id is null or s.deleted_at is not null or not s.is_active or sv.id is null
                 then 'la preparación ya no tiene una versión vigente'
               when not recipes.sub_in_scope(v.recipe_id, c.sub_recipe_id)
                 then 'la preparación está fuera del alcance de esta receta'
               when recipes.unit_to_base(c.unit_id) is null or recipes.unit_to_base(sv.yield_unit_id) is null
                 then 'la unidad no sirve para una preparación'
               when (select dimension from catalog.units where id = c.unit_id)
                    is distinct from (select dimension from catalog.units where id = sv.yield_unit_id)
                 then 'la unidad no se puede pasar a la del rendimiento de la preparación'
               when c.sub_recipe_id = v.recipe_id or recipes.reaches(c.sub_recipe_id, v.recipe_id, true)
                 then 'la preparación ya usa esta receta: se formaría un círculo'
               when recipes.sub_height(v.recipe_id) + 1 + coalesce(recipes.sub_depth(c.sub_recipe_id), 0) > 9
                 then 'se pasaría de 10 niveles de preparaciones'
             end as why
        from recipes.recipe_components c
        join recipes.recipe_versions v on v.id = c.recipe_version_id
        left join catalog.ingredients i on i.id = c.ingredient_id
        left join lateral catalog.to_base_quantity(c.ingredient_id, c.quantity, c.unit_id) b on c.ingredient_id is not null
        left join recipes.recipes s on s.id = c.sub_recipe_id
        left join recipes.recipe_versions sv on sv.recipe_id = c.sub_recipe_id and sv.status = 'published'
       where c.recipe_version_id = p_version_id and c.deleted_at is null) x
   where x.why is not null
   order by x.line_order
$$;
comment on function recipes.invalid_lines(uuid) is
  'Interna: todas las líneas de una versión que ya no sirven (materia prima o preparación no vigente, fuera del alcance, unidad, estándar vencido, círculo o más de 10 niveles), con el porqué. No controla permisos.';
revoke execute on function recipes.invalid_lines(uuid) from public;

-- La primera, como antes: el pedido de revisión sigue diciendo la misma frase.
create or replace function recipes.first_invalid_line(p_version_id uuid)
returns table (line_order integer, item text, why text)
language sql
stable
security definer
set search_path = ''
as $$
  select l.line_order, l.item, l.why from recipes.invalid_lines(p_version_id) l order by l.line_order limit 1
$$;
comment on function recipes.first_invalid_line(uuid) is
  'Interna: la primera línea de una versión que ya no sirve (la primera de recipes.invalid_lines), o nada.';

-- ---------------------------------------------------------------------------
-- 2. Los errores de una versión (interna, sin permisos)
-- ---------------------------------------------------------------------------
-- kind: no_lines, no_steps, no_yield o line_invalid. fix: dónde se arregla (lines, steps, yield, line). ord: el orden
-- en que se muestran (los de la receta primero, después cada línea por su número).
create function recipes.version_errors(p_version_id uuid)
returns table (kind text, line_order integer, item text, message text, fix text, ingredient_id uuid, sub_recipe_id uuid, ord integer)
language sql
stable
security definer
set search_path = ''
as $$
  select e.kind, e.line_order, e.item, e.message, e.fix, e.ingredient_id, e.sub_recipe_id, e.ord
    from (
      select 'no_lines'::text as kind, null::integer as line_order, null::text as item,
             'La receta no tiene ingredientes.'::text as message, 'lines'::text as fix,
             null::uuid as ingredient_id, null::uuid as sub_recipe_id, 1 as ord
        where not exists (select 1 from recipes.recipe_components c
                           where c.recipe_version_id = p_version_id and c.deleted_at is null)
      union all
      select 'no_steps', null, null, 'La receta necesita al menos un paso.', 'steps', null, null, 2
        where not exists (select 1 from recipes.recipe_steps s
                           where s.recipe_version_id = p_version_id and s.deleted_at is null)
      union all
      select 'no_yield', null, null,
             case when r.recipe_type = 'dish'
                  then 'Faltan las porciones: cargá el peso de la porción o pasá los ingredientes a gramos.'
                  else 'Falta el rendimiento de la receta.' end,
             'yield', null, null, 3
        from recipes.recipe_versions v
        join recipes.recipes r on r.id = v.recipe_id
       where v.id = p_version_id and v.yield_quantity is null
      union all
      select 'line_invalid', l.line_order, l.item,
             format('Línea %s (%s): %s.', l.line_order, l.item, l.why), 'line', l.ingredient_id, l.sub_recipe_id, 4
        from recipes.invalid_lines(p_version_id) l) e
   order by e.ord, e.line_order
$$;
comment on function recipes.version_errors(uuid) is
  'Interna: todo lo que hoy impide pedir la revisión de una versión (sin ingredientes, sin pasos, sin rendimiento o porciones, y cada línea que ya no sirve), con el texto en español y dónde se arregla. No controla permisos: la llaman publish_issues e issue_summary.';
revoke execute on function recipes.version_errors(uuid) from public;

-- ---------------------------------------------------------------------------
-- 3. Para la ficha: los errores de una versión
-- ---------------------------------------------------------------------------
create function recipes.publish_issues(p_version_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_recipe uuid;
begin
  select v.recipe_id into v_recipe from recipes.recipe_versions v where v.id = p_version_id and v.deleted_at is null;
  if v_recipe is null or not recipes.can_work_recipe(v_recipe) then
    return null;
  end if;
  return jsonb_build_object('errors', coalesce((
    select jsonb_agg(jsonb_build_object('kind', e.kind, 'line_order', e.line_order, 'item', e.item,
                                        'message', e.message, 'fix', e.fix,
                                        'ingredient_id', e.ingredient_id, 'sub_recipe_id', e.sub_recipe_id)
                         order by e.ord, e.line_order)
      from recipes.version_errors(p_version_id) e), '[]'::jsonb));
end
$$;
comment on function recipes.publish_issues(uuid) is
  'Para la ficha de la receta: los errores que hoy impiden pedir la revisión de esa versión ({errors: [{kind, line_order, item, message, fix, ingredient_id, sub_recipe_id}]}). Vacío si no hay ninguno; null si la sesión no trabaja la receta. Los avisos de costo no están acá: no impiden publicar.';
revoke execute on function recipes.publish_issues(uuid) from public, anon;
grant execute on function recipes.publish_issues(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 4. Para el listado: cuántos errores tiene el borrador de cada receta
-- ---------------------------------------------------------------------------
-- Solo recetas con un borrador (lo único que se puede publicar) y con al menos un error.
create function recipes.issue_summary(p_recipe_ids uuid[])
returns table (recipe_id uuid, version_id uuid, error_count integer, first_message text)
language sql
stable
security definer
set search_path = ''
as $$
  select d.recipe_id, d.id, e.n, e.first_message
    from (
      select distinct on (v.recipe_id) v.recipe_id, v.id
        from recipes.recipe_versions v
       where v.recipe_id = any (p_recipe_ids) and v.status = 'draft' and v.deleted_at is null
         and recipes.can_work_recipe(v.recipe_id)
       order by v.recipe_id, v.version_number desc) d
    cross join lateral (
      select count(*)::integer as n, (array_agg(m.message order by m.ord, m.line_order))[1] as first_message
        from recipes.version_errors(d.id) m) e
   where e.n > 0
$$;
comment on function recipes.issue_summary(uuid[]) is
  'Para el listado de Recetas: de las recetas pedidas, las que tienen un borrador con errores que impiden pedir la revisión, con cuántos son y el primero. Solo de recetas que la sesión trabaja.';
revoke execute on function recipes.issue_summary(uuid[]) from public, anon;
grant execute on function recipes.issue_summary(uuid[]) to authenticated;
