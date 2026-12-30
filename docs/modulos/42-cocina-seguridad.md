# Cocina y Producción, Prompt 2A: checklists, temperaturas y alertas

Decisiones: ADR-0106. Las pantallas son del Prompt 3. Los lotes, el enfriado, las etiquetas y los avisos van en el 2B.

## En simple

La base no guarda una temperatura crítica sin decir qué se hizo, no cierra un checklist con puntos sin responder, pide texto en cada «mal» o «no aplica» y abre una alerta que el jefe resuelve.

## Tablas (esquema `production`)

| Tabla                        | Qué guarda                                        |
| ---------------------------- | ------------------------------------------------- |
| `checklist_templates`        | Plantillas del grupo, con versión                 |
| `checklist_template_items`   | Sus puntos (26 iniciales)                         |
| `restaurant_checklist_items` | Puntos apagados en un local                       |
| `checklist_runs`             | Un checklist de un local, turno y día de cocina   |
| `checklist_answers`          | Respuestas (solo se agregan)                      |
| `temperature_readings`       | Lecturas con su estado y el límite de ese momento |
| `alerts` y `alert_events`    | Alertas y su historia                             |

Todas se leen con `production.view` del local (las plantillas, del grupo). Nadie escribe directo.

## Funciones

| Función                   | Quién                                                       |
| ------------------------- | ----------------------------------------------------------- |
| `kitchen_record` (tablet) | Función de servidor: temperatura, abrir, responder y cerrar |
| `resolve_alert`           | `production.resolve_alerts`, con «qué se hizo»              |
| `set_checklist_item`      | `production.toggle_items`, con motivo                       |
| `save_checklist_template` | `production.manage_templates` en todo el grupo, con motivo  |

Un checklist cerrado no se cambia. Solo se carga o corrige lo de hoy y lo de ayer, y cada corrección pide motivo.

Desde la tablet, la apertura general y el cierre los completa quien puede resolver alertas; la apertura de partida, quien carga, solo en su partida.

Columna por columna: [diccionario de la cocina](42-cocina-diccionario.md) (`node scripts/data-dictionary.mjs production docs/modulos/42-cocina-diccionario.md`).
