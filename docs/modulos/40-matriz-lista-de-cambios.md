# Precios y Carta, paso 6: la matriz de la carta (lista de cambios)

Resumen para Soy, en simple. El detalle técnico está en [ADR-0080](../decisiones/0080-matriz-de-ingenieria-de-menu.md).

## Qué cambia

Con las ventas de TapTapChef, el sistema ahora responde **qué platos convienen y cuáles no**, rubro por rubro.

## La pestaña Matriz

En Precios y Carta hay una pestaña nueva, **Matriz**. Cada plato es un punto:

- **a la derecha**, los que se venden más de lo esperado;
- **arriba**, los que dejan más plata por plato que el promedio del rubro.

Así quedan 4 grupos, cada uno con su consejo:

| Grupo                  | Qué es                      | Qué hacer                                                            |
| ---------------------- | --------------------------- | -------------------------------------------------------------------- |
| **Estrella**           | Se vende mucho y deja mucho | Mantener: cuidar la porción y la calidad                             |
| **Caballo de batalla** | Se vende mucho y deja poco  | Subir el precio de a poco o revisar la receta (nunca las dos juntas) |
| **Enigma**             | Deja mucho y se vende poco  | Darle más lugar en la carta, mejor nombre, descripción o foto        |
| **Perro**              | Se vende poco y deja poco   | Evaluar la baja                                                      |

- Arriba se elige el **canal** (salón y delivery nunca se mezclan) y el **mes**. El mes en curso dice «en curso» porque todavía puede cambiar.
- A la izquierda están los rubros. Si un rubro dice **«Pocos datos»**, vendió menos de 30 platos en el mes y no alcanza para comparar. Si dice **«Sin mapear»**, tiene productos de TapTapChef sin su plato: hasta que se mapeen, la matriz daría mal.
- **«Cómo se calculó»** muestra los dos cortes y quién quedó afuera, con el motivo: recién dado de alta, pocos días en la carta o sin costo confiable.
- **«Qué hacer»** da el consejo de cada plato y si cambió de grupo contra el mes anterior.
- **«Otras lecturas»** suma tres miradas más: qué platos dejan poco y cuestan mucho, si los precios del rubro están muy dispersos y si hay demasiados platos.
- **Un plato emblema nunca se sugiere dar de baja,** aunque quede en Perro: dice «Perro estratégico».
- Con **«Todos mis locales»** arriba, muestra el mismo plato en cada local de la marca y marca los que caen en grupos distintos.
- En el celular, los platos por grupo, sin el gráfico.

La matriz se arma sola cada mañana, con las ventas hasta el día anterior.

## En el Inicio

Debajo de los 5 indicadores hay una franja, **«Ventas de {mes}»**:

- ventas netas;
- contribución total;
- food cost real y cuánto se cobró de la lista;
- **contribución por cubierto** contra el objetivo del mes: **Al día** o **Crítico**. Sin los datos del mes cargados, dice «Sin objetivo».

En un mes cerrado, también la variación contra el mes anterior.

## En la ficha del plato

La tarjeta **«Cómo se vende»** suma:

- lo vendido en el mes por canal;
- el precio real que se cobró contra el de lista;
- su grupo del último mes cerrado, con el consejo.

## Alarmas nuevas

| Alarma                         | Cuándo                                                                      | A quién   |
| ------------------------------ | --------------------------------------------------------------------------- | --------- |
| **Fuga por descuentos**        | En los últimos 7 días se cobró menos del 95 % de la lista (10 platos o más) | Gerente   |
| **Caída de popularidad**       | El plato vende menos dos meses seguidos                                     | Gerente   |
| **Enigma con poca exposición** | Deja bien pero se vende poco                                                | Dirección |
| **Cambio de grupo**            | Cambió de grupo contra el mes anterior                                      | Dirección |

Además, un aviso aparte: si la **contribución por cubierto** del mes queda debajo del objetivo, Dirección recibe un aviso en la campana y un mail, una vez por semana (los lunes).

## Informe mensual

El día 2 de cada mes, a las 8, llega un mail con el mes cerrado:

- cada rubro con sus grupos y lo que cambió;
- el consejo de cada plato;
- las 5 decisiones que más plata mueven;
- los platos que en un local son una cosa y en otro, otra.

Lo recibe quien ya recibe el informe semanal.

## En Configuración

En la tarjeta de políticas hay una sección nueva, **«Metodología de la matriz»**, con los 6 valores que usa: el factor de popularidad, los días en carta mínimos, las unidades mínimas del rubro, los meses de caída y los dos de la fuga por descuentos. Se cambian como el resto, con motivo.

## Quién ve qué

- **Ven la matriz:** quien ve las ventas y los márgenes del local (Dirección, Director de Marca, Gerente, Controller y Auditor).
- **No la ven:** Compras, Chef y cocina.
- **Cambia la metodología:** quien cambia las políticas.
