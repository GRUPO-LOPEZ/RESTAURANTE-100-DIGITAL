# Precios y Carta, paso 3: Inicio, alarmas y aviso por factura (lista de cambios)

Resumen para Soy, en simple. Detalle técnico en [ADR-0076](../decisiones/0076-inicio-alarmas-y-aviso-por-factura.md).

## Dónde está

En **Precios y Carta** ahora hay cuatro pestañas: **Inicio**, **Platos**, **Alarmas** (con cuántas hay abiertas) y **Configuración**. Alarmas y Configuración las ve quien ve costos.

Todavía no hay ventas: lo que necesita ventas dice «Sin ventas todavía» y aparece cuando se conecte TapTapChef.

## Inicio

- **La pregunta:** «¿Cómo está la rentabilidad de {el local}?».
- **«Requiere atención»:** si una factura conforme subió algo y dejó platos ganando de menos, lo dice, con «Ver los platos y el precio sugerido».
- **4 indicadores:**
  - el food cost teórico de la carta;
  - los platos fuera de política;
  - las alarmas abiertas y cuántas son críticas;
  - los precios esperando aprobación.
- **4 tarjetas, una por pregunta:**
  - ¿Cómo está la rentabilidad? (por rubro);
  - ¿Qué está fuera de objetivo? (las alarmas más urgentes);
  - ¿Dónde están las oportunidades? (por ahora, los platos que más dejan por plato);
  - ¿Qué decisiones tengo pendientes?
- **Con «Todos mis locales»** arriba, compara los locales.

## Alarmas

- **La pregunta:** «¿Qué hay que corregir en la carta?».
- **A la izquierda**, los tipos de alarma con su cantidad. **Arriba**, el estado: Abiertas, Asignadas, Pospuestas, Resueltas.
- **Cada alarma dice:**
  - qué pasó y qué hacer (por ejemplo, «subí el precio a $ 43.900»);
  - cuánta plata se pierde **por plato vendido** (sin ventas no se puede calcular por mes);
  - quién tiene que actuar.
- **«Gestionar»:** la vi, asignar a alguien, posponer hasta una fecha o cerrar, **siempre con un motivo**, que queda guardado.
  - Si la pospone o la cierra alguien que no es quien tiene que actuar (por ejemplo, el Gerente una de Dirección), a Dirección le llega a la campana, con el motivo.
  - Una alarma pospuesta vuelve en la fecha elegida si el problema sigue.
  - Una cerrada vuelve a los 7 días si el plato sigue fuera de la política.
- **Las alarmas se cierran solas** cuando el problema se arregla (por ejemplo, se aprobó el precio nuevo).

## Qué avisa el sistema

| Alarma                           | Cuándo                                                         | Quién actúa    |
| -------------------------------- | -------------------------------------------------------------- | -------------- |
| Sin costo confiable / Sin precio | Al plato le falta la receta, el costo o el precio              | Chef y Gerente |
| Perdió margen                    | El costo subió más de lo permitido desde que se fijó el precio | Dirección      |
| Food cost alto                   | El food cost pasa el máximo                                    | Chef           |
| Contribución bajo el mínimo      | El plato deja menos plata que la mínima                        | Dirección      |
| Canal no rentable                | Rinde en el salón pero no en un canal (por ejemplo, PedidosYa) | Dirección      |
| Precio inconsistente             | La diferencia de precio entre canales pasa la máxima           | Gerente        |

«Dirección» es Dirección General más el Director de la Marca.

## Avisos y mails

- **La campana** avisa en el momento cuando aparece una alarma crítica.
- **A las 8:00** sale un mail por persona, solo si hay algo nuevo, con hasta 5 críticas. Una alarma no se repite hasta que cambie o pasen 7 días.
- **Factura conforme:** si sube un producto y deja platos ganando de menos, avisa una sola vez a Dirección, con el producto, cuánto subió y los platos.
- **Los lunes a las 8:00**, el informe semanal: una sección por local, con el food cost, los platos fuera de política, las alarmas más urgentes y las 3 acciones de la semana.
- Los mails salen cuando esté cargada la contraseña del Gmail del grupo. Mientras tanto, la campana funciona igual.

## Lo que hay que cargar en Configuración

En la política de cada rubro hay un dato nuevo: **«Diferencia máxima entre canales»** (por ejemplo, 15 %: un plato no puede costar en PedidosYa más de un 15 % que en el salón). Si queda vacío, esa alarma no sale.
