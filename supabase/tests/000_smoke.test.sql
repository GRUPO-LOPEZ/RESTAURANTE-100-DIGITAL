-- Prueba de humo de la Fase 0: pgTAP funciona y existen los esquemas de la sección 5.
begin;
create extension if not exists pgtap with schema extensions;

select plan(70);

select has_schema(s, format('existe el esquema %s', s))
from unnest(array[
  'core', 'org', 'audit', 'workflow', 'catalog', 'recipes',
  'costing', 'purchasing', 'inventory', 'production', 'ai', 'reporting', 'menu', 'sales'
]) as s;

-- Cada esquema tiene su descripción en español.
select ok(obj_description(s::regnamespace, 'pg_namespace') is not null, format('el esquema %s tiene comentario', s))
from unnest(array[
  'core', 'org', 'audit', 'workflow', 'catalog', 'recipes',
  'costing', 'purchasing', 'inventory', 'production', 'ai', 'reporting', 'menu', 'sales'
]) as s;

-- Denegar por defecto: ningún rol de la API entra a ningún esquema de negocio, salvo
-- authenticated a core, org y workflow (M5 y M7, ADR-0005) y a catalog, recipes y costing (Fase 2, ADR-0020, ADR-0023 y ADR-0029), purchasing (Fase 3, ADR-0050), inventory (ADR-0056), menu (Fase 4, ADR-0074) sales (ADR-0077) y production (Cocina, ADR-0100). service_role a core, para las dos funciones de ingreso (M8), a production, para la puerta de la tablet (ADR-0101; solo kitchen_gate), y a purchasing, para la función que manda los pedidos de lista (ADR-0072; solo ejecuta next_messages_to_send y mark_message), y a sales, para la función que trae las ventas (ADR-0077; solo next_sync_request, record_sync_result y reprocess_raw). anon, a ninguno.
-- Si una migración futura da acceso, tiene que actualizar esta prueba a propósito.
select is(
  has_schema_privilege(r, s, 'usage'),
  (r = 'authenticated' and s in ('core', 'org', 'workflow', 'catalog', 'recipes', 'costing', 'purchasing', 'inventory', 'production', 'menu', 'sales')) or (r = 'service_role' and s in ('core', 'production', 'purchasing', 'sales')),
  format('%s %s acceso al esquema %s', r,
         case when (r = 'authenticated' and s in ('core', 'org', 'workflow', 'catalog', 'recipes', 'costing', 'purchasing', 'inventory', 'production', 'menu', 'sales')) or (r = 'service_role' and s in ('core', 'production', 'purchasing', 'sales')) then 'tiene' else 'no tiene' end, s)
)
from unnest(array[
  'core', 'org', 'audit', 'workflow', 'catalog', 'recipes',
  'costing', 'purchasing', 'inventory', 'production', 'ai', 'reporting', 'menu', 'sales'
]) as s
cross join unnest(array['anon', 'authenticated', 'service_role']) as r;

select * from finish();
rollback;
