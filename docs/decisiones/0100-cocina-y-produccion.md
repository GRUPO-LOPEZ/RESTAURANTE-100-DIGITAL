# ADR-0100: módulo Cocina y Producción, seguridad en cocina primero

- **Fecha:** 2026-12-28
- **Estado:** aceptada (plan aprobado por Joaco).
- **Pedido:** Soy, 2026-12-03 a 2026-12-28 ([decisiones](../fases/cocina-y-produccion.md)).
- **Plan:** [cocina-plan.md](../fases/cocina-plan.md).

## Contexto

El documento original de Soy propone otra tecnología (Python, Google Sheets, ingreso propio, tablas en español). El sistema ya tiene identidad, auditoría, recetas, partidas y códigos.

## Decisión

1. **Alcance:** C1 (base) y C2 (checklists, temperaturas, enfriado, lotes con etiqueta y alertas). El plan de producción, las mermas y la auditoría de porciones quedan para después, cuando estén las ventas.
2. **Mismo sistema:** Supabase, Next.js, `core.has_permission`, auditoría. Se usa el esquema `production`, que ya existe vacío. Permisos con el prefijo `production.`.
3. **Roles:** se crean `data_entry` y `process_auditor`. `cook` convive con `data_entry` y los dos cargan.
4. **Número de lote:** correlativo por local, con `catalog.code_series` y el prefijo `LOTE-<código del local>-`.
5. **Checklists:** el general de cocina es uno por turno y el de partida, uno por partida y turno.
6. **Vida útil y tipo de alimento** van en la versión de la receta.
7. **El Gerente tiene todo lo de cocina del Jefe de Cocina y el Director de Marca, todo lo del Chef** (decisión de Joaco, 2026-12-28): nadie puede dar un rol con permisos que no tiene, y sin eso no podían dar de alta ni de baja a su equipo. La regla de seguridad no cambia.

## Opciones descartadas

- **Reemplazar `cook` por `data_entry`:** obligaba a migrar gente y a decidir quién pide y recibe mercadería desde la cocina.
- **Columna de local en `code_series`:** cambiaba una tabla que usan todos los códigos. Las órdenes de compra ya numeran por local con un prefijo.
- **Vida útil en la receta, fuera de la versión:** permitía cambiar un dato sanitario sin aprobación.
- **Ítems generales repetidos en cada partida** (como dibuja el boceto): el gas se contestaba una vez por partida.

## Consecuencias

- Las subrecetas ya publicadas necesitan una versión nueva para tener vida útil. Sin ella no se imprime la etiqueta, y la pantalla lo dice.
- Queda abierta la regla del enfriado fuera de rango, que se cierra con Soy antes del Prompt 2.
