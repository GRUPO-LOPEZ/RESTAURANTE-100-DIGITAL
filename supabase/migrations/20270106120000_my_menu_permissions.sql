-- Prompt 1 de las mejoras del sistema (2026-12-09): el menú en una sola consulta.
-- Antes, getMenus() hacía 49 llamadas sueltas a has_permission_anywhere y permitted_group_ids en cada pantalla.
-- Esta función hace las mismas preguntas, con las mismas funciones, en un solo viaje a la base.
-- Más de 100 permisos por lista no se responden (todo en false): el menú pide 49 y así nadie la usa para cargar la base.
-- No decide nada por su cuenta: la regla sigue siendo core.has_permission_anywhere y core.permitted_group_ids.

create function core.my_menu_permissions(p_anywhere text[], p_group_wide text[])
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select jsonb_build_object(
    'anywhere', coalesce(
      (select jsonb_object_agg(p, core.has_permission_anywhere(p))
         from unnest(coalesce(p_anywhere, '{}'::text[])) as p
        where cardinality(p_anywhere) <= 100),
      '{}'::jsonb),
    'group_wide', coalesce(
      (select jsonb_object_agg(p, exists (select 1 from core.permitted_group_ids(p)))
         from unnest(coalesce(p_group_wide, '{}'::text[])) as p
        where cardinality(p_group_wide) <= 100),
      '{}'::jsonb)
  );
$$;

comment on function core.my_menu_permissions(text[], text[]) is
  'Qué menús ve la sesión, en una sola llamada. anywhere: has_permission_anywhere de cada permiso; group_wide: si tiene el permiso para algún grupo entero (permitted_group_ids). Solo para la interfaz: cada acción la vuelve a validar la base.';

revoke all on function core.my_menu_permissions(text[], text[]) from public;
grant execute on function core.my_menu_permissions(text[], text[]) to authenticated;
