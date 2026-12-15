# ADR-0097: errores y avisos de la receta, con dónde se arreglan

- **Fecha:** 2026-12-15
- **Estado:** propuesta, a aprobar por Joaco.
- **Pedido:** Joaco, 2026-12-15: «si hay un error en una receta, que diga cuáles son». Boceto mirado y aceptado por Joaco el mismo día.

## El problema

La ficha de la receta decía «Incompleto: faltan 8 datos» y el listado solo mostraba el estado. Nadie sabía qué faltaba ni dónde arreglarlo. Y lo que de verdad impide publicar (sin pasos, sin ingredientes, sin rendimiento, una línea que ya no sirve) solo aparecía al apretar «Enviar a revisión», y de a un error por vez.

## Decisión

1. **Dos clases de problema, con su palabra y su color:**
   - **Error (rojo):** lo que hoy impide pedir la revisión. Lo decide la base.
   - **Aviso (amarillo):** no impide publicar pero deja un dato sin calcular (sin precio, sin peso por unidad o densidad, sin merma, preparación sin versión vigente, sin rubro). Salen del mismo motor de costos que ya calcula cada fila.
2. **Una sola regla en la base:** `recipes.version_errors` (interna). La usan `recipes.publish_issues` (la ficha) y `recipes.issue_summary` (el listado). Las líneas que ya no sirven salen todas juntas de `recipes.invalid_lines`; `recipes.first_invalid_line`, que usa el pedido de revisión, es ahora la primera de esa lista, así que el aviso de siempre no cambia.
3. **En la ficha:** franja sobre la planilla con la cantidad y los nombres de los errores, columna «Qué pasa» solo cuando hay algo que decir, «Ver cuáles» en los indicadores de costo y un panel lateral con todo agrupado por causa y con un enlace a donde se arregla (la ficha de la materia prima, la preparación o el tramo de la misma ficha).
4. **«Enviar a revisión» con errores no envía:** el botón dice «(hay errores)» y abre la lista. Con solo avisos, envía como siempre.
5. **En el listado:** columna «Qué le pasa» con los errores del borrador, solo cuando alguna receta de la página los tiene.

## Lo que se decidió no hacer

- **No hay pestaña «Con problemas» en el listado todavía.** Filtrar por error obliga a calcularlo para todas las recetas, no para las 15 de la página. Queda para cuando se mida.
- **Los avisos de costo no se muestran en el listado.** Ya tiene la columna de costo con su confiabilidad; los detalles están en la ficha.
- **No se bloquea publicar por avisos.** Un plato sin precio se puede publicar: se marca el costo como incompleto, nunca se inventa un número.

## Riesgo conocido

Tres de los errores (sin ingredientes, sin pasos, sin rendimiento) se calculan también en la pantalla, con lo escrito y no guardado, para que desaparezcan al instante. Esa regla está duplicada con la de la base. La base manda: vuelve a controlar al pedir la revisión. Una prueba de Playwright lo vigila: el rendimiento cuenta como cargado si la versión guardada ya lo tiene, aunque el cálculo en vivo no lo dé (descubierto en la prueba «las fotos van con la versión», con «Sorrentinos de zapallo»).

## Pruebas

pgTAP `504_publish_issues` (12 pruebas, con permisos: la cocinera no ve los errores de un borrador), Vitest `recipe-issues` (13) y Playwright `errores-de-la-receta`.
