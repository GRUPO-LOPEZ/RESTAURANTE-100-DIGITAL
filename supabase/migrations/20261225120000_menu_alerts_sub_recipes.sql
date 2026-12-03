-- Fase 4, Prompt 4 (corrige ADR-0076): las alarmas y el aviso de la factura ven los platos que usan una preparación.
--
-- Cuando sube una materia prima, la cola de costos anota la receta que la usa directo: si es una preparación (por
-- ejemplo, el ragú), el plato que la lleva (los tagliatelle al ragú) no estaba entre los platos «que usan esas recetas».
-- Así la cola de alarmas no lo controlaba en el momento (lo hacía recién el control de la noche) y la factura que lo dejó
-- sobre la deriva máxima no avisaba a Dirección. Se vio al armar la prueba de la Fase 4 para Soy.
--
-- Ahora se sube por las recetas que las usan, con la misma función que usa el recálculo de costos
-- (costing.recipes_above: por las versiones publicadas, recursivo y con las variantes como su maestra).

create or replace function menu.items_for_recipes(p_recipe_ids uuid[])
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  with above as (select costing.recipes_above(coalesce(p_recipe_ids, '{}')) as recipe_id)
  select i.id from menu.menu_items i
   where i.deleted_at is null
     and (i.recipe_id in (select recipe_id from above)
          or exists (select 1 from menu.menu_item_components c
                      where c.menu_item_id = i.id and c.deleted_at is null
                        and c.recipe_id in (select recipe_id from above)))
$$;
comment on function menu.items_for_recipes(uuid[]) is
  'Interna: los platos de carta que usan alguna de esas recetas: la propia, una que la lleva como preparación (a cualquier profundidad), su variante local o una parte de un combo.';
revoke execute on function menu.items_for_recipes(uuid[]) from public;
