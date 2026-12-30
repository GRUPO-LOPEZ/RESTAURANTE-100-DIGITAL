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

## Decisiones técnicas

- La tablet escribe por `production.kitchen_record`, que solo ejecuta la función de servidor. Queda separada de `kitchen_gate` (entrar y salir) para no mezclar la sesión con la carga. Antes de escribir pasa por la puerta: tablet, partida, sesión y permiso.
- Respuestas, lecturas y eventos son de solo inserción: corregir es cargar de nuevo apuntando al registro anterior.
- El estado de una temperatura (bien, atención, crítico o sin límite) lo calcula la base con las temperaturas del local y queda guardado, para que un cambio posterior no reescriba la historia.
- Las plantillas son del grupo y se versionan. Un punto conserva su identidad entre versiones, así sigue apagado donde lo apagaron.
- Se carga o se corrige solo lo de hoy y lo de ayer. Una corrección pide motivo, es de la misma medición y conserva la hora y el día; la alerta abierta anota que se corrigió.
- Cada envío de la tablet lleva un identificador: un reintento no duplica. La tablet dice qué respuesta está viendo, para no pisar la de otra.

## Queda abierto

- Una carga tardía se controla contra el límite vigente al cargarla, no el de la hora del papel.
- La cocción de «verdura» u «otro» no tiene mínimo: queda «sin límite» y no pide acción. Confirmarlo con el bromatólogo.
- El turno lo elige la tablet; no se valida contra el horario. El termómetro en agua con hielo se anota pero no tiene límite.
