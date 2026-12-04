# Precios y Carta, paso 5B: ventas ordenadas y platos mapeados (lista de cambios)

Resumen para Soy, en simple. El detalle técnico está en [ADR-0079](../decisiones/0079-ventas-ordenadas-tope-diario-y-mapeo.md).

## Qué cambia

El sistema ya no solo trae los tickets de TapTapChef: ahora ordena **qué se vendió en cada ticket**, los turnos, las facturas y las notas de crédito. Y cruza cada producto de TapTapChef con su plato de la carta.

## El tope de 50 consultas por día

TapTapChef deja hacer 50 consultas por día. El sistema las cuenta y nunca se pasa.

- Por defecto pide todo **de noche**, lo de ayer: 5 consultas por local (15 con 3 locales).
- En **Ventas** se puede sumar una consulta durante el día (cada 2, 4 o 6 horas). Siempre quedan libres las que necesita la noche (5 por local, más 5).
- El tercer indicador de Ventas dice cuántas se usaron en las últimas 24 horas: «N de 50 por día».

## Productos sin plato

En **Platos** hay un grupo nuevo a la izquierda: **«Sin mapear en TapTapChef»**, con la cantidad.

- Muestra cada producto que se vendió en los últimos 30 días y no tiene plato: cuánto se vendió y hasta 3 sugerencias.
- El Gerente confirma una sugerencia con un clic, elige otro plato de la lista o crea el plato nuevo con el nombre de TapTapChef ya puesto.
- Los cambios se guardan juntos, abajo, con un motivo, y quedan en la historia.
- Si ayer se vendió algo sin plato, el Gerente recibe un aviso en la campana y un mail, una vez por día.

## La cobertura en el Inicio

El Inicio de Precios y Carta tiene una quinta tarjeta, **«Cobertura de datos»**: qué parte de la venta de los últimos 7 días tiene su plato.

- Al día desde el 98 %, Atención desde el 90 %, Crítico por debajo.
- Sin ventas, dice «Sin ventas todavía» (nunca 100 %).
- «Ver cuáles» lleva a los productos sin plato.
- Un rubro con un producto sin plato no entra en el análisis de popularidad (Prompt 6) hasta que se mapee.

## En la ficha del plato

La tarjeta «Cómo se vende» dice cómo se llama en TapTapChef: «Mapeado», «Sin mapear» o «Cambió el nombre». Si cambió, el Gerente confirma «Sigue siendo este plato».

## Controles que hace solo

- **Notas de crédito:** una anulación baja la venta, sin borrar lo vendido.
- **Turnos:** compara el cierre de cada turno con sus tickets. Si no coincide, lo vuelve a pedir una vez; si sigue sin cerrar, Ventas lo marca: «N turnos no cierran».
- **Nada se duplica** aunque se pida lo mismo dos veces.

## Quién hace qué

- **Mapean:** el Gerente (en su local), Dirección y el Controller.
- **Ven sin cambiar:** Director de Marca, Chef y Auditor.

## Lo que no se guarda

El CUIT y la razón social de los clientes de las facturas no se pasan a las tablas que lee la app: quedan solo en lo crudo, que la app no puede leer.
