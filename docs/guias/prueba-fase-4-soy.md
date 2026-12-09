# Prueba de la Fase 4 para Soy: precios, márgenes y alarmas de la carta

La trattoria inventada de las Fases 2 y 3 (en **Demo Pastas Centro**) ahora tiene carta: 9 platos con nombre de fantasía, precios aprobados, un canal de delivery y las políticas de margen de cada rubro. Es para ver la etapa 4.1 funcionando en staging antes de seguir: **cuánto deja cada plato, qué precio sugiere el sistema y qué alarmas avisan** (la compuerta de la 4.1, `docs/fases/fase-4-plan.md`).

**Todo es inventado**: los platos salen de las recetas de prueba de la Fase 2, el canal se llama PedidosYa pero sus comisiones son de mentira, y la factura que sube el osobuco es del Frigorífico «(ficticio)», con número, CAE e importes de prueba. Los avisos van a la campana de las personas de prueba; sus correos son `@ejemplo.test` y no llegan a nadie.

## Qué se carga

| Qué                    | Detalle                                                                                                                                                                                                                                                                       |
| ---------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Canal                  | **PedidosYa**, además del salón: en Demo Pastas Centro cobra 28 % de comisión y $ 400 de packaging por plato                                                                                                                                                                  |
| Datos del local        | Demo Pastas Centro: 3 % de IIBB y 2 % de medio de pago                                                                                                                                                                                                                        |
| Política del grupo     | Suba máxima del costo 10 % (cuánto puede subir el costo desde que se fijó el precio), 35 días de gracia para un plato en prueba y redondeo a $ 100                                                                                                                            |
| Política de los rubros | Pastas, Risottos y Vegetarianos: food cost objetivo 28 %, máximo 32 % y contribución mínima $ 4.500. Carnes: 30 %, 34 % y $ 5.000. En todos, hasta 15 % de diferencia entre canales                                                                                           |
| Banda amarilla         | «Atención desde» de cada límite (ADR-0083): food cost desde 30 % (Carnes, 32 %), contribución desde $ 6.500, suba del costo desde 8 % y diferencia entre canales desde 12 %. Cerca del límite, amarillo; pasado, rojo                                                         |
| Platos                 | 9, de las recetas de la Fase 2. Los carga la Directora de Marca. Todos «Activo» salvo el Pollo al romero, «En prueba»                                                                                                                                                         |
| Precios                | De marca, que propone la Directora de Marca y aprueba la Directora General. Uno propio de PedidosYa y una **excepción de Centro** (la Lasaña), que propone el Gerente de Centro y aprueba Dirección                                                                           |
| Cartas                 | La **Carta de salón** de Demo Pastas (todo el día), publicada: la arma la Directora de Marca y la aprueba la Directora General. La **Carta de PedidosYa**, que arma la Controller, queda **en revisión** para que la apruebe Soy. Las dos sin el Alfredo, que no tiene precio |
| Ventas de ayer         | Una tienda de prueba (fuente «archivo», nunca TapTapChef) con 4 tickets de ayer en Demo Pastas Centro: lo vendido, el turno (cierra), una factura y una nota de crédito que anula el delivery. 4 productos con su plato; «Tiramisú de la casa» y «Pasta del día» sin plato    |
| La factura del osobuco | El Frigorífico manda una lista nueva con el osobuco un 35 % más caro. La cocinera pide 3 kg, el Gerente los recibe, Compras carga la factura A 0002-00010650 y la Controller la da por conforme                                                                               |

El osobuco va en el ragú, y el ragú en los Tagliatelle: con la factura, el plato pierde margen, se abre su alarma y Dirección recibe **un aviso por la factura** con el precio sugerido.

## Los 9 platos en el salón de Demo Pastas Centro

| Plato                          | Receta (Fase 2)        | Precio de carta   | Costo         | Food cost | Contribución | Sugerido | Alarma                                   |
| ------------------------------ | ---------------------- | ----------------- | ------------- | --------- | ------------ | -------- | ---------------------------------------- |
| Tagliatelle de la nonna        | Tagliatelle al ragú    | $ 15.900          | $ 3.526,39    | 26,8 %    | $ 8.957,08   | $ 19.600 | **Perdió margen**, en rojo (suba 22,7 %) |
| Fettuccine pomodoro e basilico | Fettuccine al pomodoro | $ 9.900           | $ 1.455,03    | 17,8 %    | $ 6.317,70   | $ 7.600  | **Precio inconsistente** (PedidosYa)     |
| Carbonara romana               | Carbonara              | $ 13.500          | $ 2.313,24    | 20,7 %    | $ 8.285,94   | $ 10.000 | —                                        |
| Fettuccine Alfredo             | Alfredo                | **sin precio**    | $ 1.698,03    | —         | —            | $ 7.900  | **Sin precio**                           |
| Ñoquis verdes a la salvia      | Ñoquis                 | $ 11.500          | $ 1.251,16    | 13,2 %    | $ 7.777,77   | $ 7.400  | — (costo desactualizado)                 |
| Risotto alla milanese          | Risotto                | $ 12.900          | **sin costo** | —         | —            | —        | **Sin receta completa**                  |
| Pollo al romero                | Pollo                  | $ 9.500           | $ 2.882,07    | 36,7 %    | $ 4.576,61   | $ 11.700 | — (en prueba: período de gracia)         |
| Lasaña de berenjenas           | Lasaña                 | $ 15.500 (Centro) | $ 2.874,91    | 22,4 %    | $ 9.294,51   | $ 12.500 | —                                        |
| Peceto al vino blanco          | Peceto                 | $ 13.500          | $ 4.117,35    | 36,9 %    | $ 6.481,82   | $ 16.700 | **Food cost alto**                       |

Son **5 alarmas rojas abiertas** en Demo Pastas Centro: perdió margen, precio inconsistente, sin precio, sin receta completa y food cost alto.

Con la banda amarilla quedan además **alarmas amarillas «cerca del límite»** (en el ensayo, 7): el Fettuccine pomodoro y el Peceto dejan menos de $ 6.500 por plato en salón, y varios platos dejan poco en PedidosYa. Las amarillas van a la bandeja de Alarmas y al mail de las 8:00, **no a la campana**.

**Los costos de staging pueden ser algo distintos.** Salen de los precios que dejaron las facturas de la Fase 3 y de lo que se haya cargado después. Los de esta tabla son los del ensayo en una copia local de staging. El paso de Actions imprime la misma tabla con los números reales: **esos son los que valen para el recorrido**. El script controla que las 5 alarmas sean exactamente estas; si no, deshace todo.

### Las cuentas a mano (Tagliatelle de la nonna)

1. **Precio neto de IVA:** $ 15.900 / 1,21 = **$ 13.140,50**. La carta tiene IVA incluido; el margen se calcula sin él.
2. **Costos variables del salón:** 3 % de IIBB + 2 % de medio de pago = 5 % del neto = **$ 657,02**.
3. **Contribución:** $ 13.140,50 − $ 657,02 − $ 3.526,39 (costo de la receta) = **$ 8.957,08**. Es lo que deja cada plato para pagar sueldos, alquiler y ganancia.
4. **Food cost:** $ 3.526,39 / $ 13.140,50 = **26,8 %** (el costo sobre el neto). Está bajo el máximo de Pastas (32 %).
5. **Suba del costo:** cuando se aprobó el precio, el plato costaba unos $ 2.873; con el osobuco nuevo cuesta $ 3.526,39: **subió 22,7 %**, más que el 10 % que permite el grupo. Por eso va en rojo: fuera del parámetro, siempre en rojo (regla 2). Son **$ 653 menos por plato**.
6. **Sugerido:** el mayor de tres precios, redondeado hacia arriba a $ 100:
   - por food cost objetivo: $ 3.526,39 / 28 % = $ 12.594 neto → × 1,21 = $ 15.239 → **$ 15.300**;
   - por contribución mínima: ($ 3.526,39 + $ 4.500) / 95 % = $ 8.449 neto → × 1,21 = $ 10.223 → **$ 10.300**;
   - para recuperar el food cost que tenía: $ 15.900 × 1,227 = $ 19.513 → **$ 19.600**.

   El mayor es **$ 19.600**.

**El Peceto:** $ 13.500 / 1,21 = $ 11.157,02 neto; $ 4.117,35 / $ 11.157,02 = **36,9 %**, sobre el máximo de Carnes (34 %). Sugerido: $ 4.117,35 / 30 % × 1,21 = $ 16.607 → **$ 16.700**.

**El Pollo al romero** tiene casi el mismo food cost (36,7 %), pero está «En prueba»: no da alarmas de margen durante los 35 días de gracia.

### PedidosYa

Ninguno de los platos tiene precio propio en PedidosYa salvo el **Fettuccine pomodoro e basilico ($ 11.900)**: los demás usan el de la carta. En el canal se suman la comisión y el packaging:

- neto: $ 11.900 / 1,21 = $ 9.834,71;
- variables: (3 % + 2 % + 28 %) × $ 9.834,71 + $ 400 = **$ 3.645,45**;
- contribución: $ 9.834,71 − $ 3.645,45 − $ 1.455,03 = **$ 4.734,23**.

Ese precio está **20,2 % arriba** del salón ($ 9.900), más que el 15 % que permite Pastas: alarma de **precio inconsistente**.

### El aviso de la factura

A Dirección (Directora General, Director de Marca y la segunda cuenta de Dirección) le llega a la campana:

> **Factura A 0002-00010650 de Frigorífico El Corral (ficticio): 1 plato quedó sobre la deriva máxima**
> Subió osobuco un 45,8 %. Tagliatelle de la nonna (Demo Pastas Centro): deriva 22,7 %, sugerido $ 19.600

El porcentaje del osobuco compara con el último precio que tenía el osobuco en el local (el de la Fase 2), no con la lista anterior: por eso es más que el 35 % de la lista. En staging puede dar otro número.

La factura primero queda **observada** (la lista nueva la aceptó Compras, la misma persona que carga la factura) y la Controller la da por conforme: es la doble firma de la Fase 3.

## Cómo se carga (Joaco)

1. Que staging esté activo y que ya estén las **pruebas de las Fases 2 y 3**: esta usa sus recetas, el Frigorífico con su lista aceptada, y el código y la razón social de Demo Pastas Centro.
2. GitHub → Actions → **Publicar en staging** → Run workflow, desde `main`, con **«Cargar platos y precios de prueba»** y **«Con la anterior: solo ensayar»** tildadas. Tiene que terminar con «Ensayo (DRY_RUN): se hizo todo y se deshizo».
3. Correrlo de nuevo **sin «solo ensayar»**. El paso termina con dos tablas (los platos con sus números y las alarmas) que se comparan con las de arriba. El paso siguiente, **«Subir las fotos de la carta de prueba»**, termina con «Fotos de la carta de prueba subidas: 3» (la factura y las dos de la recepción).
4. Volver a correr **«Crear el superadministrador de prueba»**, para que el superadministrador tenga el permiso de gestionar alarmas (del Prompt 3).
5. **Si la prueba ya estaba cargada** (antes del Prompt 7 o del 5B), correr de nuevo «Cargar platos y precios de prueba»: carga solo las cartas y las ventas que faltan (primero con «solo ensayar»).
6. Después del 5B, volver a correr **«Crear el superadministrador de prueba»**, para que tenga el permiso de mapear productos de TapTapChef.

Es todo o nada: antes de confirmar, el script controla los estados, los precios de Centro, las 5 alarmas, el aviso de la factura, que la factura quede conforme y las 3 fotos. Si algo no coincide, deshace todo. Si ya se cargó, no hace nada y solo vuelve a listar las fotos (si la subida se cortó, se puede correr de nuevo). Si falta una fase anterior, o la carta de Demo Pastas ya tiene platos, canales o políticas cargados a mano, frena sin tocar nada.

## Recorrido para Soy (15 a 20 minutos)

En la dirección de staging, con el **superadministrador de prueba** (la contraseña la tiene Joaco) y el local **Demo Pastas Centro** elegido arriba.

1. **Inicio de Precios y Carta:** el aviso «Requiere atención» con la factura del osobuco, los indicadores de la carta y las alarmas.
2. **Platos:** la planilla con el precio, el costo, la contribución, el food cost, la suba del costo y el sugerido de cada plato. El Tagliatelle en rojo («Perdió margen») y el Peceto en rojo («Fuera de política», por el food cost); el Fettuccine pomodoro en amarillo («Cerca del límite»: deja unos $ 6.300, con la mínima en $ 4.500 y la atención desde $ 6.500); el Pollo con «En prueba»; el Alfredo sin precio.
3. **La ficha de un plato** (el Fettuccine pomodoro e basilico): el precio y el margen en cada canal; en PedidosYa, la comisión y el packaging.
4. **Alarmas:** las 5 rojas y las amarillas «cerca del límite», con su prioridad, el plato y qué hacer.
5. **Configuración:** el canal PedidosYa, los datos del local y la política de cada rubro, con el «desde» (amarillo) debajo de cada límite.

6. **Cartas:** la «Carta de salón» publicada (versión 1) y la «Carta de PedidosYa» en revisión. En la ficha, los platos, qué cambia, el impacto sin mix de ventas y las versiones. **Imprimir** abre la carta para imprimir o guardar como PDF: por sección, con el precio, los alérgenos y, al pie, la versión y quién la aprobó.

7. **Productos sin plato (Prompt 5B):** en el Inicio, la tarjeta «Cobertura de datos» en Atención (casi todo lo vendido en 7 días tiene plato, pero no el 98 %: ayer se vendieron 2 productos sin plato). «Ver cuáles» lleva a Platos → «Sin mapear en TapTapChef», con el Tiramisú y la Pasta del día. En Ventas, «Consultas a TapTapChef»: cuántas de las 50 del día se usaron.

### Las 3 tareas (la compuerta de la 4.1)

1. **Repreciar el plato que perdió margen.** En Platos, cambiar el precio del Tagliatelle de la nonna por el **sugerido ($ 19.600)**: la contribución y el food cost se recalculan al instante. «Enviar a aprobación» con un motivo.
2. **Aprobarlo con otra persona.** Nunca aprueba quien propuso, y el superadministrador de prueba no aprueba precios: entrar con la cuenta de **Dirección General de prueba** (`direccion@ejemplo.test`, con su doble verificación: la contraseña la tiene Joaco), ir a **Aprobaciones** y aprobar el precio del Tagliatelle. Volviendo a Platos, el Tagliatelle queda en $ 19.600, con food cost 21,8 %, contribución $ 11.862,04 y suba del costo 0 %, y **su alarma se cierra sola** (puede tardar hasta un minuto: la cola corre cada minuto). Quedan 4 alarmas rojas abiertas.
3. **Posponer una alarma.** En Alarmas, la del Peceto: «Gestionar» → «Posponer», con una fecha y un motivo. Pasa a «Pospuestas» y quedan 3 abiertas. Si para esa fecha el Peceto sigue igual, vuelve a abrirse y avisa en la campana. Mientras está pospuesta no suena, aunque empeore.

### Las cartas (Prompt 7)

1. **Aprobar la carta de PedidosYa.** Con la cuenta de Dirección General de prueba, en **Aprobaciones**: la carta con su versión y cuántos platos lleva. Al aprobarla queda **publicada** y la ficha dice «Versión 1: Publicada».
2. **Imprimirla.** En la ficha, **Imprimir** → «Imprimir / Guardar como PDF». Al pie dice quién la aprobó.
3. **Ver el aviso de precios nuevos.** Después de la tarea 2 de arriba (el Tagliatelle a $ 19.600), la «Carta de salón» dice **«Hay precios nuevos: armá una versión nueva»**: la publicada sigue con el precio de antes. Con la Directora de Marca o la Controller, «Versión nueva» arma el borrador con el precio nuevo; «Qué cambia» muestra el Tagliatelle de $ 15.900 a $ 19.600.

### Las ventas (Prompt 5B)

1. **Mapear un producto.** En Platos → «Sin mapear en TapTapChef», elegir para «Pasta del día» un plato de la lista (por ejemplo, el Fettuccine) y guardar con un motivo. Sale de la lista y la cobertura sube.
2. **Crear un plato desde un producto.** Para «Tiramisú de la casa», «Crear plato» abre el alta con el nombre de TapTapChef ya puesto. Hay que elegir una receta: como no hay receta de postre, alcanza con ver el formulario y cancelar.
3. **Ver la ficha.** En la ficha del Tagliatelle de la nonna, «Cómo se vende» dice «En TapTapChef: «Tagliatelle de la nonna» · Mapeado».

### La matriz (Prompt 6, etapa 4.2)

Centro tiene dos meses de ventas de salón inventadas, hasta anteayer, más las de ayer. En el mes cerrado (el pasado), Pastas tiene un plato en cada grupo:

| Plato                          | Grupo              | El mes anterior    |
| ------------------------------ | ------------------ | ------------------ |
| Tagliatelle de la nonna        | Estrella           | Estrella           |
| Ñoquis verdes a la salvia      | Caballo de batalla | Enigma             |
| Carbonara romana               | Enigma             | Enigma             |
| Fettuccine pomodoro e basilico | Perro              | Caballo de batalla |

1. **Ver la matriz.** En **Matriz**, el mes pasado, Salón: el gráfico de Pastas con los 4 grupos, los dos cortes en «Cómo se calculó» y el consejo de cada plato en «Qué hacer» (en el Fettuccine, «Antes: Caballo de batalla → Perro»).
2. **El mes en curso.** Con el botón del mes actual («en curso»), Pastas dice **«Sin mapear»**: ayer se vendió la «Pasta del día» sin plato. Después de mapearla (tarea 1 de las ventas), la matriz del mes se rearma a la mañana siguiente.
3. **El Inicio.** La franja «Ventas de {mes}»: ventas netas, contribución total, food cost real y la contribución por cubierto contra el objetivo del mes ($ 3.750), en **Al día**.
4. **La ficha.** En la ficha del Fettuccine pomodoro, «Cómo se vende»: lo vendido en el mes, el precio real contra el de lista y «Perro (Caballo de batalla → Perro)», con el consejo.
5. **Configuración.** En la tarjeta de políticas, abajo, «Metodología de la matriz» tiene 6 valores: factor 70 %, días en carta 80 %, 30 unidades, 2 meses de caída, fuga 95 % y 10 unidades.

Las alarmas con ventas (cambio de grupo, Enigma con poca exposición) las abre el control de la mañana siguiente a la carga. El informe mensual sale el día 2.

## Cómo está hecho

El script es `supabase/staging/demo-menu.sql`. Como los de las Fases 2 y 3, no escribe en las tablas directamente: llama a las funciones de la app (`menu.create_channel`, `menu.save_settings`, `menu.create_menu_item_with_price`, `menu.save_menu_item`, `menu.propose_prices` y `menu.decide_price_batch`; para las cartas, `menu.create_menu`, `menu.save_menu_draft` y `menu.submit_menu_version` en `demo-menu-cards.sql`; para la factura, las de Compras) con la sesión de cada persona de prueba. Así pasa por el control de permisos (si alguna dice «sin permiso», se corta todo), la doble firma y la auditoría. Al final corre la cola de costos y la de alarmas, como hace la base cada minuto.

**Las ventas** (`supabase/staging/demo-sales.sql`) son la excepción: no hay una pantalla que cargue ventas. El script deja lo crudo como si hubiera corrido la noche y lo ordena con las mismas funciones de la sincronización (`sales.normalize` y `sales.check_shifts`). Nunca llama a TapTapChef: staging no tiene la clave.

Para la matriz, el script también:

- carga dos meses de historia, día por día;
- corre el alta de los 4 platos a dos meses antes del período (si no, quedan «en gracia»);
- carga los datos del mes de Centro;
- arma la matriz con `menu.compute_matrix`, como hace la base cada mañana.

Los precios de la historia son los de hoy, porque staging no tiene precios viejos.

En la historia, cada paso lleva el motivo «Prueba de la Fase 4 para Soy (corrida N de GitHub Actions): …».

**Las fotos** de la factura y la recepción se suben como en la Fase 3: el script deja el registro vacío y el paso «Subir las fotos de la carta de prueba» sube `supabase/staging/factura-de-prueba.jpg` en cada ruta.

**Solo para el Grupo Demo y con datos inventados.** Para probarlo en la base local sin dejar nada: `DRY_RUN=1` hace todo y al final lo deshace.

Al armar esta prueba apareció un error del Prompt 3: si subía un insumo de una preparación (el osobuco del ragú), las alarmas y el aviso de la factura no veían el plato que lleva la preparación hasta el control de la noche. Lo corrige la migración `20261225120000_menu_alerts_sub_recipes.sql`.
