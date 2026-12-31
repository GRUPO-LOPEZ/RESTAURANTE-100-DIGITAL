# Cocina y Producción, Prompt 2B: lotes, enfriado, etiquetas y avisos

Decisiones: ADR-0106. Las pantallas y la impresión son del Prompt 3.

## En simple

Un lote no se puede etiquetar si le falta algún control. Si un enfriado sale mal, decide el jefe. Lo vencido y lo pendiente avisan solos.

## Tablas (esquema `production`)

| Tabla                              | Qué guarda                                              |
| ---------------------------------- | ------------------------------------------------------- |
| `batches`                          | Lotes, con número por local y estado                    |
| `cooling_logs`                     | Lecturas de enfriado (solo se agregan)                  |
| `labels`                           | Etiquetas impresas (solo se agregan)                    |
| `push_subscriptions`, `push_queue` | Celulares y avisos por mandar (no se leen desde la app) |

## Qué falta para poder etiquetar

Cocción válida (según el alimento), enfriado completo (inicio, 2 h y 6 h), decisión del jefe si salió mal y vida útil en la receta. Lo responde `production.batch_missing`.

## Funciones

- Tablet (`kitchen_record`): `start_batch`, `temperature` con lote, `cooling`, `label` y `discard`.
- Jefe y Chef (`decide_batch`): exceptuar el enfriado, usar, enfriar de nuevo o descartar.
- `check_pending` (cada 5 minutos): recordatorio a los 90 minutos, lectura vencida, checklist sin completar y lotes sin terminar.
- Cada alerta avisa al Jefe de Cocina y al Chef por campana y mail.
