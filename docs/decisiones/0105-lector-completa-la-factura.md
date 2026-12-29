# ADR-0105: el lector completa la factura entera

- **Fecha:** 2026-12-29
- **Estado:** aceptada (pedido de Joaco y Soy; plan aprobado por Joaco)
- **Amplía:** ADR-0087

## Problema

«Leer con la IA» completaba solo parte de la cabecera. Los renglones, el IVA, las percepciones y el total quedaban guardados en la propuesta y había que cargarlos a mano.

## Opciones

1. El navegador recibe los renglones y los manda junto con el alta.
2. La base lee la propuesta guardada y completa la factura después de crearla.

## Decisión

La opción 2, con `purchasing.ai_fill_invoice`. El navegador no puede alterar lo leído, y los renglones entran por las mismas funciones que la carga a mano (reconocimiento del artículo, cola de mapeo, asociación con la orden y auditoría).

- Con orden de compra, **mandan los renglones del papel** y se asocian a la orden. Si no se leyó ninguno, quedan los de la orden.
- No pisa lo que la persona escribió en el alta.
- Los importes entran solo si las partes dan el total (hasta $1 de redondeo).
- Lo que no se puede cargar, la unidad que no coincide y el CUIT de otro receptor quedan en «Revisar».
- Se hace una sola vez, solo quien pidió la lectura y con la factura recién cargada.
- En una A, un renglón sin alícuota toma la única del pie o la de la lista de precios; si no hay, se avisa.
- Fletes, servicios y envases leídos quedan en «Revisar», porque no se comparan con la orden ni con la lista. Lo mismo el CUIT, el punto de venta o el número que no coinciden con lo cargado.
- Quien da el conforme ve los avisos de una factura que completó la IA.
- La persona sigue controlando y dando el conforme: ningún costo se mueve sin eso.

Además, cada falla de la lectura dice qué pasó (clave, saldo, límite, servicio caído, factura muy larga), con textos fijos que no repiten lo que contestó la API.

## Pendiente

- El agente ahora escribe en `purchasing` (con origen `agent`, a pedido de quien leyó): `.claude/rules/agents.md` dice que escribe solo en `ai`. Falta que Joaco confirme el texto nuevo de la regla.
- Decidir si un cargo fuera de la orden tiene que pedir el conforme de otra persona.
- Si el CUIT leído no es de ningún proveedor, abrir el alta de proveedor con los datos puestos (PR aparte).

## Riesgo

La unidad: una factura en kilos de un producto cargado por envase (o al revés) deja mal el precio. Se avisa en «Revisar»; sin lista de precios cargada, la persona es el único control.
