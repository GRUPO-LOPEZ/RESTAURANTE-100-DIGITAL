# ADR-0106: la seguridad de la cocina la controla la base

- **Fecha:** 2026-12-30
- **Estado:** aceptada (decisiones de Joaco; hay que contárselas a Soy)
- **Amplía:** ADR-0100 y ADR-0101

## Problema

Los checklists, las temperaturas y los enfriados son controles sanitarios. No pueden depender de que la pantalla pida los datos.

## Decisiones de negocio

1. **Enfriado fuera de rango:** abre una alerta y decide el Jefe de Cocina o el Chef (descartar, recalentar y volver a enfriar, o usar), con motivo. Con «usar», el lote se puede etiquetar y queda marcado. Se aplica en el PR de lotes.
2. **Checklists:** los 26 puntos de las planillas en papel. Cada local puede apagar los que no le corresponden.
3. **Carga tardía:** se escribe la hora del papel y el motivo, y los plazos usan esa hora. La base guarda también cuándo se cargó y la marca. No puede ser futura ni anterior al día de cocina de ayer.
4. **Checklist cerrado:** no se cambia. Si algo estaba mal, la alerta y su resolución cuentan lo que se hizo.
5. **Cocción:** se exige según el alimento de la receta (ave, carne picada, cerdo, pescado, huevo, relleno o sin dato). «Vegetal» y «otro» no la piden.
6. **Enfriado:** todo lo que exige cocción se enfría. El jefe puede exceptuarlo con motivo (se sirve en el momento).
7. **Lectura tarde:** la de las 2 h tarde, aunque dé bien, la decide el jefe. La de las 6 h tarde pero bien solo avisa.
8. **Inicio del enfriado:** más de 2 h después de cocinar, decide el jefe (a validar con el bromatólogo).

## Decisiones técnicas

- La tablet escribe por `production.kitchen_record`, que solo ejecuta la función de servidor. Queda separada de `kitchen_gate` (entrar y salir) para no mezclar la sesión con la carga. Antes de escribir pasa por la puerta: tablet, partida, sesión y permiso.
- Respuestas, lecturas y eventos son de solo inserción: corregir es cargar de nuevo apuntando al registro anterior.
- El estado de una temperatura (bien, atención, crítico o sin límite) lo calcula la base con las temperaturas del local y queda guardado, para que un cambio posterior no reescriba la historia.
- Las plantillas son del grupo y se versionan. Un punto conserva su identidad entre versiones, así sigue apagado donde lo apagaron.
- Se carga o se corrige solo lo de hoy y lo de ayer. Una corrección pide motivo, es de la misma medición y conserva la hora y el día; la alerta abierta anota que se corrigió.
- Cada envío de la tablet lleva un identificador: un reintento no duplica. La tablet dice qué respuesta está viendo, para no pisar la de otra.
- El número de lote sale de un contador por local (`L-000124`). El vencimiento es la primera cocción válida (o la apertura del lote, sin cocción) más la vida útil de la receta, congelada al abrir el lote.
- Una tarea cada 5 minutos avisa lo pendiente, sin repetir. Solo mira checklists de los locales con tablet registrada.
- Volver a cocinar o recalentar invalida el enfriado anterior. Las horas van en orden: cocción, inicio, 2 h y 6 h.
- En un lote, el mínimo de cocción sale de la receta. Sin tipo de alimento se exige el más alto.
- Un lote vencido no se etiqueta ni se reimprime.
- Hasta 10 mails de cocina por persona y local en una hora; la campana avisa siempre. El mail no sale si la persona ya no es destinataria.

## Queda abierto

- Una carga tardía se controla contra el límite vigente al cargarla, no el de la hora del papel.
- La cocción de «verdura» u «otro» no tiene mínimo: queda «sin límite» y no pide acción. Confirmarlo con el bromatólogo.
- El turno lo elige la tablet; no se valida contra el horario. El termómetro en agua con hielo se anota pero no tiene límite.
- El envío de los avisos al celular, el botón para activarlos y la planilla van con las pantallas (Prompt 3).
- Los turnos no tienen días de la semana: un local que cierra un día igual recibe los avisos de checklist. Hay que definirlo antes del piloto.
