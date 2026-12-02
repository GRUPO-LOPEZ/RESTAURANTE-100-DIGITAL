# Precios y Carta, paso 2: las pantallas (lista de cambios)

Resumen para Soy, en simple. Detalle técnico en [ADR-0075](../decisiones/0075-pantallas-de-platos-ficha-y-configuracion.md).

## Dónde está

En el menú de la izquierda, en «Gestión y análisis»: **Precios y Carta**. Adentro hay dos pestañas, **Platos** y **Configuración**. Las demás (Inicio, Cartas, Matriz, Alarmas, Simulador, Decisiones) aparecen cuando estén hechas.

## Platos

- **La pregunta:** «¿Qué platos ganan poco y a cuánto hay que venderlos?».
- **Panel izquierdo:** los rubros de menú, con su cantidad.
- **Arriba, 4 indicadores:**
  - el food cost del rubro;
  - los platos fuera de política;
  - los que perdieron margen por costo;
  - los que no tienen precio o costo.
- **La planilla:** precio de carta, sugerido, costo, contribución, food cost, cuánto subió el costo desde que se fijó el precio, y el estado con palabra.
- **Repreciar:**
  - el precio se cambia en la celda;
  - la contribución y el food cost se recalculan al instante;
  - la celda cambiada queda con borde punteado y el precio de antes;
  - abajo, «Enviar a aprobación», con un motivo;
  - todo va junto a Dirección General.
- **Quién cambia qué:** el Director de Marca y el Controller cambian el precio de la marca; el Gerente, el de su local.
- **Arriba a la derecha, «+ Nuevo plato»:** se elige la receta, se propone el nombre de fantasía y el precio sugerido, y abre la ficha. El plato entra «En prueba».

## Ficha del plato

- **4 indicadores:** precio neto, costo por porción (con cuánto subió), contribución y food cost, comparados con la política.
- **Precio por canal:** lo que deja en salón, PedidosYa y los demás canales que use el local.
- **En la carta:** el nombre de fantasía y la descripción, que se editan ahí mismo.
- **De la receta:** alérgenos, sin TACC y foto. No se cargan acá.
- **La historia del precio:** quién lo propuso y quién lo aprobó.
- **Las etiquetas** (Emblema, Tractor…): se ponen y se sacan con un clic.
- **El precio del local:** «Poner un precio para este local» o «Volver al precio de la marca». Las dos opciones van a aprobación de Dirección.
- **«Cómo se vende»:** dice «Sin ventas todavía» hasta que lleguen las ventas de TapTapChef.

## Configuración

- **Las casillas amarillas las completás vos:**
  - food cost objetivo y máximo, contribución mínima y deriva máxima de cada rubro;
  - el redondeo (a $ 100 o a $ 50);
  - los platos emblema de cada marca;
  - los canales de cada local: si los usa, la comisión y el packaging;
  - el IIBB y el medio de pago del local.
- **Hasta que estén cargadas,** el sistema no inventa valores: dice «Sin política: cargala en Configuración».
- **«+ Agregar canal»:** para sumar Take away, Delivery propio o Rappi.

## Otros lugares

- **Aprobaciones:** los precios propuestos juntos llegan en un solo lote, con «Aprobar los N». También se pueden aprobar de a uno.
- **Ficha de receta de tipo plato:** una fila nueva, «Precio y margen», con el enlace a su ficha de carta.
- **Ficha del local (Panel de control):** «Datos del mes», con los costos fijos, los cubiertos esperados y la utilidad objetivo. Sirven para la contribución por cubierto, que llega con las ventas.
