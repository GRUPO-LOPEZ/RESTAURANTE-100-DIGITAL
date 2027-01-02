# Diccionario de datos — production

> Generado desde los `comment on` de la base local el 2027-01-02 con `npm run db:dictionary`. No editar a mano: regenerar después de cada migración.

## `production.alert_events`

Historia de cada alerta. Solo se agrega.

| Columna         | Tipo                       | Nulo | Qué guarda                        |
| --------------- | -------------------------- | ---- | --------------------------------- |
| `id`            | `uuid`                     | no   | Identificador.                    |
| `group_id`      | `uuid`                     | no   | Grupo.                            |
| `restaurant_id` | `uuid`                     | no   | Local.                            |
| `alert_id`      | `uuid`                     | no   | Alerta.                           |
| `event`         | `text`                     | no   | opened, corrected o resolved.     |
| `note`          | `text`                     | sí   | Detalle.                          |
| `created_at`    | `timestamp with time zone` | no   | Cuándo se creó (lo pone la base). |
| `created_by`    | `uuid`                     | sí   | Quién lo creó.                    |
| `updated_at`    | `timestamp with time zone` | no   | Cuándo cambió por última vez.     |
| `updated_by`    | `uuid`                     | sí   | Quién lo cambió por última vez.   |
| `deleted_at`    | `timestamp with time zone` | sí   | Baja lógica: cuándo.              |
| `deleted_by`    | `uuid`                     | sí   | Baja lógica: quién.               |

## `production.alerts`

Alertas de cocina de cada local. Se resuelven diciendo qué se hizo.

| Columna         | Tipo                       | Nulo | Qué guarda                                         |
| --------------- | -------------------------- | ---- | -------------------------------------------------- |
| `id`            | `uuid`                     | no   | Identificador.                                     |
| `group_id`      | `uuid`                     | no   | Grupo.                                             |
| `restaurant_id` | `uuid`                     | no   | Local.                                             |
| `station_id`    | `uuid`                     | sí   | Partida.                                           |
| `kind`          | `production.alert_kind`    | no   | Por qué se abrió.                                  |
| `title`         | `text`                     | no   | Qué pasó.                                          |
| `detail`        | `text`                     | sí   | Detalle y qué se hizo en el momento.               |
| `kitchen_day`   | `date`                     | no   | Día de cocina.                                     |
| `reading_id`    | `uuid`                     | sí   | Lectura que la abrió.                              |
| `run_id`        | `uuid`                     | sí   | Checklist que la abrió.                            |
| `item_id`       | `uuid`                     | sí   | Punto del checklist que la abrió.                  |
| `resolved_at`   | `timestamp with time zone` | sí   | Cuándo se resolvió.                                |
| `resolved_by`   | `uuid`                     | sí   | Quién la resolvió.                                 |
| `resolution`    | `text`                     | sí   | Qué se hizo para resolverla.                       |
| `created_at`    | `timestamp with time zone` | no   | Cuándo se creó (lo pone la base).                  |
| `created_by`    | `uuid`                     | sí   | Quién lo creó.                                     |
| `updated_at`    | `timestamp with time zone` | no   | Cuándo cambió por última vez.                      |
| `updated_by`    | `uuid`                     | sí   | Quién lo cambió por última vez.                    |
| `deleted_at`    | `timestamp with time zone` | sí   | Baja lógica: cuándo.                               |
| `deleted_by`    | `uuid`                     | sí   | Baja lógica: quién.                                |
| `batch_id`      | `uuid`                     | sí   | Lote.                                              |
| `dedup_key`     | `text`                     | sí   | Para que la tarea programada no repita una alerta. |

## `production.batches`

Lotes de preparaciones. Cada uno termina etiquetado o descartado.

| Columna                   | Tipo                        | Nulo | Qué guarda                                 |
| ------------------------- | --------------------------- | ---- | ------------------------------------------ |
| `id`                      | `uuid`                      | no   | Identificador.                             |
| `group_id`                | `uuid`                      | no   | Grupo.                                     |
| `restaurant_id`           | `uuid`                      | no   | Local.                                     |
| `station_id`              | `uuid`                      | no   | Partida.                                   |
| `recipe_id`               | `uuid`                      | no   | Preparación.                               |
| `recipe_version_id`       | `uuid`                      | no   | Versión publicada con la que se hizo.      |
| `lot_number`              | `text`                      | no   | Número de lote, por local. No cambia.      |
| `product_name`            | `text`                      | no   | Nombre de la preparación al hacer el lote. |
| `quantity`                | `numeric(14,4)`             | no   | Cantidad hecha.                            |
| `unit_id`                 | `uuid`                      | no   | Unidad de la cantidad.                     |
| `food_category`           | `text`                      | sí   | Tipo de alimento de la receta.             |
| `shelf_life_hours`        | `numeric`                   | sí   | Vida útil de la receta al hacer el lote.   |
| `needs_cooking`           | `boolean`                   | no   | Si exige cocción (y enfriado).             |
| `cooling_waived_reason`   | `text`                      | sí   | Por qué el jefe lo exceptuó del enfriado.  |
| `cooling_attempt`         | `integer`                   | no   | Número de enfriado.                        |
| `reminded_attempt`        | `integer`                   | no   | Último enfriado con recordatorio enviado.  |
| `deviation_pending`       | `boolean`                   | no   | Enfriado fuera de rango sin decisión.      |
| `released_with_deviation` | `boolean`                   | no   | El jefe decidió usarlo a pesar del desvío. |
| `status`                  | `production.batch_status`   | no   | Estado.                                    |
| `kitchen_day`             | `date`                      | no   | Día de cocina.                             |
| `discard_reason`          | `production.discard_reason` | sí   | Por qué se descartó.                       |
| `discard_note`            | `text`                      | sí   | Detalle del descarte.                      |
| `closed_at`               | `timestamp with time zone`  | sí   | Cuándo se etiquetó o descartó.             |
| `request_id`              | `uuid`                      | no   | Envío de la tablet.                        |
| `created_at`              | `timestamp with time zone`  | no   | Cuándo se creó (lo pone la base).          |
| `created_by`              | `uuid`                      | sí   | Quién lo creó.                             |
| `updated_at`              | `timestamp with time zone`  | no   | Cuándo cambió por última vez.              |
| `updated_by`              | `uuid`                      | sí   | Quién lo cambió por última vez.            |
| `deleted_at`              | `timestamp with time zone`  | sí   | Baja lógica: cuándo.                       |
| `deleted_by`              | `uuid`                      | sí   | Baja lógica: quién.                        |

## `production.checklist_answers`

Respuestas de un checklist. Solo se agregan: corregir es responder de nuevo.

| Columna             | Tipo                       | Nulo | Qué guarda                                                                  |
| ------------------- | -------------------------- | ---- | --------------------------------------------------------------------------- |
| `id`                | `uuid`                     | no   | Identificador.                                                              |
| `group_id`          | `uuid`                     | no   | Grupo.                                                                      |
| `restaurant_id`     | `uuid`                     | no   | Local.                                                                      |
| `run_id`            | `uuid`                     | no   | Checklist.                                                                  |
| `item_id`           | `uuid`                     | no   | Punto.                                                                      |
| `result`            | `production.answer_result` | no   | Bien, mal o no aplica.                                                      |
| `value`             | `numeric(6,2)`             | sí   | Valor anotado, en °C.                                                       |
| `note`              | `text`                     | sí   | Qué se hizo (mal) o por qué no aplica.                                      |
| `measured_at`       | `timestamp with time zone` | no   | Cuándo se controló: la hora de la base, o la del papel en una carga tardía. |
| `late_entry`        | `boolean`                  | no   | Carga tardía.                                                               |
| `late_reason`       | `text`                     | sí   | Por qué se cargó tarde.                                                     |
| `supersedes_id`     | `uuid`                     | sí   | Respuesta que corrige.                                                      |
| `correction_reason` | `text`                     | sí   | Por qué se corrige.                                                         |
| `state`             | `production.reading_state` | sí   | Estado del valor contra el límite de ese momento.                           |
| `limit_value`       | `numeric(6,2)`             | sí   | Límite con el que se controló.                                              |
| `warn_value`        | `numeric(6,2)`             | sí   | «Atención desde» con el que se controló.                                    |
| `request_id`        | `uuid`                     | no   | Identificador del envío de la tablet: un reintento no duplica.              |
| `created_at`        | `timestamp with time zone` | no   | Cuándo se creó (lo pone la base).                                           |
| `created_by`        | `uuid`                     | sí   | Quién lo creó.                                                              |
| `updated_at`        | `timestamp with time zone` | no   | Cuándo cambió por última vez.                                               |
| `updated_by`        | `uuid`                     | sí   | Quién lo cambió por última vez.                                             |
| `deleted_at`        | `timestamp with time zone` | sí   | Baja lógica: cuándo.                                                        |
| `deleted_by`        | `uuid`                     | sí   | Baja lógica: quién.                                                         |

## `production.checklist_runs`

Un checklist de un local, para un turno y un día de cocina.

| Columna         | Tipo                        | Nulo | Qué guarda                                      |
| --------------- | --------------------------- | ---- | ----------------------------------------------- |
| `id`            | `uuid`                      | no   | Identificador.                                  |
| `group_id`      | `uuid`                      | no   | Grupo.                                          |
| `restaurant_id` | `uuid`                      | no   | Local.                                          |
| `template_id`   | `uuid`                      | no   | Versión de la plantilla con la que se completó. |
| `kind`          | `production.checklist_kind` | no   | Apertura general, de partida o cierre.          |
| `station_id`    | `uuid`                      | sí   | Partida (solo en la apertura de partida).       |
| `shift_id`      | `uuid`                      | no   | Turno.                                          |
| `kitchen_day`   | `date`                      | no   | Día de cocina.                                  |
| `closed_at`     | `timestamp with time zone`  | sí   | Cuándo se cerró.                                |
| `closed_by`     | `uuid`                      | sí   | Quién lo cerró.                                 |
| `created_at`    | `timestamp with time zone`  | no   | Cuándo se creó (lo pone la base).               |
| `created_by`    | `uuid`                      | sí   | Quién lo creó.                                  |
| `updated_at`    | `timestamp with time zone`  | no   | Cuándo cambió por última vez.                   |
| `updated_by`    | `uuid`                      | sí   | Quién lo cambió por última vez.                 |
| `deleted_at`    | `timestamp with time zone`  | sí   | Baja lógica: cuándo.                            |
| `deleted_by`    | `uuid`                      | sí   | Baja lógica: quién.                             |

## `production.checklist_template_items`

Puntos de una plantilla. Todos son críticos: un «mal» pide decir qué se hizo.

| Columna       | Tipo                       | Nulo | Qué guarda                                      |
| ------------- | -------------------------- | ---- | ----------------------------------------------- |
| `id`          | `uuid`                     | no   | Identificador.                                  |
| `group_id`    | `uuid`                     | no   | Grupo.                                          |
| `template_id` | `uuid`                     | no   | Plantilla.                                      |
| `item_key`    | `uuid`                     | no   | Identifica el punto entre versiones.            |
| `position`    | `integer`                  | no   | Orden.                                          |
| `label`       | `text`                     | no   | Qué hay que controlar.                          |
| `parameter`   | `production.parameter`     | sí   | Temperatura contra la que se controla el valor. |
| `asks_value`  | `boolean`                  | no   | Si pide anotar un valor.                        |
| `created_at`  | `timestamp with time zone` | no   | Cuándo se creó (lo pone la base).               |
| `created_by`  | `uuid`                     | sí   | Quién lo creó.                                  |
| `updated_at`  | `timestamp with time zone` | no   | Cuándo cambió por última vez.                   |
| `updated_by`  | `uuid`                     | sí   | Quién lo cambió por última vez.                 |
| `deleted_at`  | `timestamp with time zone` | sí   | Baja lógica: cuándo.                            |
| `deleted_by`  | `uuid`                     | sí   | Baja lógica: quién.                             |

## `production.checklist_templates`

Plantillas de checklist del grupo. Editarlas crea una versión nueva.

| Columna      | Tipo                        | Nulo | Qué guarda                                |
| ------------ | --------------------------- | ---- | ----------------------------------------- |
| `id`         | `uuid`                      | no   | Identificador.                            |
| `group_id`   | `uuid`                      | no   | Grupo.                                    |
| `kind`       | `production.checklist_kind` | no   | Apertura general, de partida o cierre.    |
| `station_id` | `uuid`                      | sí   | Partida (solo en la apertura de partida). |
| `version`    | `integer`                   | no   | Número de versión.                        |
| `is_current` | `boolean`                   | no   | Si es la versión que se usa.              |
| `created_at` | `timestamp with time zone`  | no   | Cuándo se creó (lo pone la base).         |
| `created_by` | `uuid`                      | sí   | Quién lo creó.                            |
| `updated_at` | `timestamp with time zone`  | no   | Cuándo cambió por última vez.             |
| `updated_by` | `uuid`                      | sí   | Quién lo cambió por última vez.           |
| `deleted_at` | `timestamp with time zone`  | sí   | Baja lógica: cuándo.                      |
| `deleted_by` | `uuid`                      | sí   | Baja lógica: quién.                       |

## `production.cooling_logs`

Lecturas de cada enfriado. Solo se agregan.

| Columna         | Tipo                       | Nulo | Qué guarda                        |
| --------------- | -------------------------- | ---- | --------------------------------- |
| `id`            | `uuid`                     | no   | Identificador.                    |
| `group_id`      | `uuid`                     | no   | Grupo.                            |
| `restaurant_id` | `uuid`                     | no   | Local.                            |
| `batch_id`      | `uuid`                     | no   | Lote.                             |
| `attempt`       | `integer`                  | no   | Número de enfriado.               |
| `stage`         | `production.cooling_stage` | no   | Inicio, 2 h o 6 h.                |
| `value`         | `numeric(6,2)`             | no   | Temperatura en °C.                |
| `state`         | `production.reading_state` | no   | Estado contra el límite.          |
| `limit_value`   | `numeric(6,2)`             | sí   | Límite de ese momento.            |
| `due_at`        | `timestamp with time zone` | sí   | Hasta cuándo había que medir.     |
| `overdue`       | `boolean`                  | no   | Se midió después de la hora.      |
| `note`          | `text`                     | sí   | Qué se hizo.                      |
| `measured_at`   | `timestamp with time zone` | no   | Cuándo se midió.                  |
| `late_entry`    | `boolean`                  | no   | Carga tardía.                     |
| `late_reason`   | `text`                     | sí   | Por qué se cargó tarde.           |
| `request_id`    | `uuid`                     | no   | Envío de la tablet.               |
| `created_at`    | `timestamp with time zone` | no   | Cuándo se creó (lo pone la base). |
| `created_by`    | `uuid`                     | sí   | Quién lo creó.                    |
| `updated_at`    | `timestamp with time zone` | no   | Cuándo cambió por última vez.     |
| `updated_by`    | `uuid`                     | sí   | Quién lo cambió por última vez.   |
| `deleted_at`    | `timestamp with time zone` | sí   | Baja lógica: cuándo.              |
| `deleted_by`    | `uuid`                     | sí   | Baja lógica: quién.               |

## `production.device_sessions`

Quién está cargando en cada tablet. Vence a los 15 minutos sin uso. Es un dato técnico: la apertura queda en el registro de seguridad.

| Columna        | Tipo                       | Nulo | Qué guarda                                |
| -------------- | -------------------------- | ---- | ----------------------------------------- |
| `id`           | `uuid`                     | no   | Identificador.                            |
| `device_id`    | `uuid`                     | no   | Tablet.                                   |
| `user_id`      | `uuid`                     | no   | Quién está cargando.                      |
| `token_hash`   | `text`                     | no   | Huella de la llave de la sesión.          |
| `started_at`   | `timestamp with time zone` | no   | Cuándo entró.                             |
| `last_used_at` | `timestamp with time zone` | no   | Último uso: de acá corren los 15 minutos. |
| `ended_at`     | `timestamp with time zone` | sí   | Cuándo se cerró.                          |

## `production.devices`

Tablets o celulares del local registrados para cargar cocina, cada uno en una partida. Darlo de baja es borrado lógico.

| Columna         | Tipo                       | Nulo | Qué guarda                                                      |
| --------------- | -------------------------- | ---- | --------------------------------------------------------------- |
| `id`            | `uuid`                     | no   | Identificador.                                                  |
| `group_id`      | `uuid`                     | no   | Grupo del local.                                                |
| `restaurant_id` | `uuid`                     | no   | Local.                                                          |
| `station_id`    | `uuid`                     | no   | Partida en la que está fija.                                    |
| `name`          | `text`                     | no   | Cómo se la reconoce (por ejemplo, «Tablet caliente»).           |
| `token_hash`    | `text`                     | no   | Huella de la llave que guarda la tablet. La llave no se guarda. |
| `failed_count`  | `integer`                  | no   | PIN mal puestos en esta tablet en la ventana actual.            |
| `failed_since`  | `timestamp with time zone` | sí   | Cuándo empezó la ventana de PIN mal puestos.                    |
| `created_at`    | `timestamp with time zone` | no   | Cuándo se registró.                                             |
| `created_by`    | `uuid`                     | sí   | Quién la registró.                                              |
| `updated_at`    | `timestamp with time zone` | no   | Último cambio.                                                  |
| `updated_by`    | `uuid`                     | sí   | Quién hizo el último cambio.                                    |
| `deleted_at`    | `timestamp with time zone` | sí   | Cuándo se dio de baja.                                          |
| `deleted_by`    | `uuid`                     | sí   | Quién la dio de baja.                                           |

## `production.labels`

Etiquetas impresas de cada lote. Solo se agregan.

| Columna         | Tipo                       | Nulo | Qué guarda                                   |
| --------------- | -------------------------- | ---- | -------------------------------------------- |
| `id`            | `uuid`                     | no   | Identificador.                               |
| `group_id`      | `uuid`                     | no   | Grupo.                                       |
| `restaurant_id` | `uuid`                     | no   | Local.                                       |
| `batch_id`      | `uuid`                     | no   | Lote.                                        |
| `copy_number`   | `integer`                  | no   | Número de impresión.                         |
| `made_at`       | `timestamp with time zone` | no   | Elaborado.                                   |
| `expires_at`    | `timestamp with time zone` | no   | Vence.                                       |
| `made_by_name`  | `text`                     | no   | Quién lo hizo.                               |
| `request_id`    | `uuid`                     | no   | Envío de la tablet: un reintento no duplica. |
| `created_at`    | `timestamp with time zone` | no   | Cuándo se creó (lo pone la base).            |
| `created_by`    | `uuid`                     | sí   | Quién lo creó.                               |
| `updated_at`    | `timestamp with time zone` | no   | Cuándo cambió por última vez.                |
| `updated_by`    | `uuid`                     | sí   | Quién lo cambió por última vez.              |
| `deleted_at`    | `timestamp with time zone` | sí   | Baja lógica: cuándo.                         |
| `deleted_by`    | `uuid`                     | sí   | Baja lógica: quién.                          |

## `production.push_queue`

Avisos al celular por mandar. El envío se construye con las pantallas (Prompt 3).

| Columna           | Tipo                       | Nulo | Qué guarda                        |
| ----------------- | -------------------------- | ---- | --------------------------------- |
| `id`              | `uuid`                     | no   | Identificador.                    |
| `alert_id`        | `uuid`                     | no   | Alerta.                           |
| `subscription_id` | `uuid`                     | no   | Celular.                          |
| `user_id`         | `uuid`                     | no   | Persona a la que iba.             |
| `sent_at`         | `timestamp with time zone` | sí   | Cuándo se mandó.                  |
| `created_at`      | `timestamp with time zone` | no   | Cuándo se creó (lo pone la base). |
| `created_by`      | `uuid`                     | sí   | Quién lo creó.                    |
| `updated_at`      | `timestamp with time zone` | no   | Cuándo cambió por última vez.     |
| `updated_by`      | `uuid`                     | sí   | Quién lo cambió por última vez.   |
| `deleted_at`      | `timestamp with time zone` | sí   | Baja lógica: cuándo.              |
| `deleted_by`      | `uuid`                     | sí   | Baja lógica: quién.               |

## `production.push_subscriptions`

Celulares que pidieron avisos. No se lee desde la app.

| Columna       | Tipo                       | Nulo | Qué guarda                                      |
| ------------- | -------------------------- | ---- | ----------------------------------------------- |
| `id`          | `uuid`                     | no   | Identificador.                                  |
| `user_id`     | `uuid`                     | no   | Persona.                                        |
| `endpoint`    | `text`                     | no   | Dirección del servicio de avisos del navegador. |
| `p256dh`      | `text`                     | no   | Clave pública del navegador.                    |
| `auth_secret` | `text`                     | no   | Secreto del navegador.                          |
| `created_at`  | `timestamp with time zone` | no   | Cuándo se creó (lo pone la base).               |
| `created_by`  | `uuid`                     | sí   | Quién lo creó.                                  |
| `updated_at`  | `timestamp with time zone` | no   | Cuándo cambió por última vez.                   |
| `updated_by`  | `uuid`                     | sí   | Quién lo cambió por última vez.                 |
| `deleted_at`  | `timestamp with time zone` | sí   | Baja lógica: cuándo.                            |
| `deleted_by`  | `uuid`                     | sí   | Baja lógica: quién.                             |

## `production.restaurant_checklist_items`

Puntos que un local apaga (o vuelve a prender). Sin fila: prendido.

| Columna         | Tipo                       | Nulo | Qué guarda                        |
| --------------- | -------------------------- | ---- | --------------------------------- |
| `id`            | `uuid`                     | no   | Identificador.                    |
| `group_id`      | `uuid`                     | no   | Grupo.                            |
| `restaurant_id` | `uuid`                     | no   | Local.                            |
| `item_key`      | `uuid`                     | no   | Punto.                            |
| `is_enabled`    | `boolean`                  | no   | Si el local lo controla.          |
| `created_at`    | `timestamp with time zone` | no   | Cuándo se creó (lo pone la base). |
| `created_by`    | `uuid`                     | sí   | Quién lo creó.                    |
| `updated_at`    | `timestamp with time zone` | no   | Cuándo cambió por última vez.     |
| `updated_by`    | `uuid`                     | sí   | Quién lo cambió por última vez.   |
| `deleted_at`    | `timestamp with time zone` | sí   | Baja lógica: cuándo.              |
| `deleted_by`    | `uuid`                     | sí   | Baja lógica: quién.               |

## `production.restaurant_shifts`

Turnos del local (mediodía, noche), en su hora local. Si termina antes de empezar, cruza la medianoche.

| Columna               | Tipo                       | Nulo | Qué guarda                                                                     |
| --------------------- | -------------------------- | ---- | ------------------------------------------------------------------------------ |
| `id`                  | `uuid`                     | no   | Identificador.                                                                 |
| `group_id`            | `uuid`                     | no   | Grupo del local.                                                               |
| `restaurant_id`       | `uuid`                     | no   | Local.                                                                         |
| `name`                | `text`                     | no   | Nombre del turno.                                                              |
| `starts_at`           | `time without time zone`   | no   | Hora local en que empieza.                                                     |
| `ends_at`             | `time without time zone`   | no   | Hora local en que termina; si es menor que la de inicio, es del día siguiente. |
| `is_active`           | `boolean`                  | no   | Si el turno se usa.                                                            |
| `created_at`          | `timestamp with time zone` | no   | Cuándo se creó.                                                                |
| `created_by`          | `uuid`                     | sí   | Quién lo creó.                                                                 |
| `updated_at`          | `timestamp with time zone` | no   | Cuándo cambió por última vez.                                                  |
| `updated_by`          | `uuid`                     | sí   | Quién lo cambió por última vez.                                                |
| `deleted_at`          | `timestamp with time zone` | sí   | Baja lógica: cuándo.                                                           |
| `deleted_by`          | `uuid`                     | sí   | Baja lógica: quién.                                                            |
| `weekdays`            | `smallint[]`               | no   | Días en que se trabaja ese turno: 1 lunes a 7 domingo.                         |
| `schedule_changed_at` | `timestamp with time zone` | sí   | Desde cuándo rige el horario actual del turno.                                 |

## `production.restaurant_stations`

Qué partidas tiene habilitadas cada local. La partida es la del catálogo del grupo: no se crean partidas por local.

| Columna         | Tipo                       | Nulo | Qué guarda                           |
| --------------- | -------------------------- | ---- | ------------------------------------ |
| `id`            | `uuid`                     | no   | Identificador.                       |
| `group_id`      | `uuid`                     | no   | Grupo del local.                     |
| `restaurant_id` | `uuid`                     | no   | Local.                               |
| `station_id`    | `uuid`                     | no   | Partida del catálogo del grupo.      |
| `is_enabled`    | `boolean`                  | no   | Si el local trabaja con esa partida. |
| `created_at`    | `timestamp with time zone` | no   | Cuándo se creó.                      |
| `created_by`    | `uuid`                     | sí   | Quién lo creó.                       |
| `updated_at`    | `timestamp with time zone` | no   | Cuándo cambió por última vez.        |
| `updated_by`    | `uuid`                     | sí   | Quién lo cambió por última vez.      |
| `deleted_at`    | `timestamp with time zone` | sí   | Baja lógica: cuándo.                 |
| `deleted_by`    | `uuid`                     | sí   | Baja lógica: quién.                  |

## `production.safety_defaults`

Valores de referencia (Anexo 1 del pedido de Soy), a validar por un bromatólogo. Rigen en un local hasta que se cargan los suyos. Se cambian solo por migración.

| Columna       | Tipo                         | Nulo | Qué guarda           |
| ------------- | ---------------------------- | ---- | -------------------- |
| `parameter`   | `production.parameter`       | no   | Qué límite es.       |
| `direction`   | `production.limit_direction` | no   | Cómo se compara.     |
| `unit`        | `text`                       | no   | En qué se mide.      |
| `limit_value` | `numeric(6,2)`               | no   | Valor de referencia. |

## `production.safety_settings`

Temperaturas de control de cada local, con historia: cada cambio es una fila nueva y rige la última.

| Columna              | Tipo                       | Nulo | Qué guarda                                                 |
| -------------------- | -------------------------- | ---- | ---------------------------------------------------------- |
| `id`                 | `uuid`                     | no   | Identificador.                                             |
| `group_id`           | `uuid`                     | no   | Grupo del local.                                           |
| `restaurant_id`      | `uuid`                     | no   | Local.                                                     |
| `parameter`          | `production.parameter`     | no   | Qué límite es.                                             |
| `limit_value`        | `numeric(6,2)`             | no   | Límite: fuera de él es crítico.                            |
| `warn_value`         | `numeric(6,2)`             | sí   | «Atención desde», en la misma unidad. Vacío: sin amarillo. |
| `pending_validation` | `boolean`                  | no   | Si todavía no lo confirmó un bromatólogo («a validar»).    |
| `valid_from`         | `timestamp with time zone` | no   | Desde cuándo rige.                                         |
| `created_at`         | `timestamp with time zone` | no   | Cuándo se creó.                                            |
| `created_by`         | `uuid`                     | sí   | Quién lo creó.                                             |
| `updated_at`         | `timestamp with time zone` | no   | Cuándo cambió por última vez.                              |
| `updated_by`         | `uuid`                     | sí   | Quién lo cambió por última vez.                            |
| `deleted_at`         | `timestamp with time zone` | sí   | Baja lógica: cuándo.                                       |
| `deleted_by`         | `uuid`                     | sí   | Baja lógica: quién.                                        |

## `production.temperature_readings`

Lecturas de temperatura. Solo se agregan. El estado lo calcula la base con las temperaturas vigentes y queda guardado.

| Columna             | Tipo                       | Nulo | Qué guarda                                                               |
| ------------------- | -------------------------- | ---- | ------------------------------------------------------------------------ |
| `id`                | `uuid`                     | no   | Identificador.                                                           |
| `group_id`          | `uuid`                     | no   | Grupo.                                                                   |
| `restaurant_id`     | `uuid`                     | no   | Local.                                                                   |
| `station_id`        | `uuid`                     | no   | Partida donde se midió.                                                  |
| `kind`              | `production.reading_kind`  | no   | Qué se midió.                                                            |
| `food_category`     | `text`                     | sí   | Tipo de alimento (cocción).                                              |
| `subject`           | `text`                     | no   | Preparación o equipo.                                                    |
| `value`             | `numeric(6,2)`             | no   | Temperatura en °C.                                                       |
| `state`             | `production.reading_state` | no   | Estado calculado al cargar.                                              |
| `limit_value`       | `numeric(6,2)`             | sí   | Límite vigente al cargar.                                                |
| `warn_value`        | `numeric(6,2)`             | sí   | «Atención desde» vigente al cargar.                                      |
| `corrective_action` | `text`                     | sí   | Qué se hizo si salió mal.                                                |
| `kitchen_day`       | `date`                     | no   | Día de cocina de la medición.                                            |
| `measured_at`       | `timestamp with time zone` | no   | Cuándo se midió: la hora de la base, o la del papel en una carga tardía. |
| `late_entry`        | `boolean`                  | no   | Carga tardía.                                                            |
| `late_reason`       | `text`                     | sí   | Por qué se cargó tarde.                                                  |
| `supersedes_id`     | `uuid`                     | sí   | Lectura que corrige.                                                     |
| `correction_reason` | `text`                     | sí   | Por qué se corrige.                                                      |
| `request_id`        | `uuid`                     | no   | Identificador del envío de la tablet: un reintento no duplica.           |
| `created_at`        | `timestamp with time zone` | no   | Cuándo se creó (lo pone la base).                                        |
| `created_by`        | `uuid`                     | sí   | Quién lo creó.                                                           |
| `updated_at`        | `timestamp with time zone` | no   | Cuándo cambió por última vez.                                            |
| `updated_by`        | `uuid`                     | sí   | Quién lo cambió por última vez.                                          |
| `deleted_at`        | `timestamp with time zone` | sí   | Baja lógica: cuándo.                                                     |
| `deleted_by`        | `uuid`                     | sí   | Baja lógica: quién.                                                      |
| `batch_id`          | `uuid`                     | sí   | Lote al que pertenece la lectura.                                        |

## `production.user_pins`

El PIN de cocina de cada persona (su huella con un secreto del servidor) y sus intentos fallidos. Sin huella: tiene que elegir uno.

| Columna           | Tipo                       | Nulo | Qué guarda                                                      |
| ----------------- | -------------------------- | ---- | --------------------------------------------------------------- |
| `id`              | `uuid`                     | no   | Identificador.                                                  |
| `user_id`         | `uuid`                     | no   | Persona.                                                        |
| `pin_hash`        | `text`                     | sí   | Huella del PIN. Vacío: se lo borraron y tiene que elegir otro.  |
| `failed_attempts` | `integer`                  | no   | Intentos fallidos seguidos.                                     |
| `locked_until`    | `timestamp with time zone` | sí   | Hasta cuándo está bloqueado el PIN (no la cuenta).              |
| `created_at`      | `timestamp with time zone` | no   | Cuándo eligió su primer PIN.                                    |
| `created_by`      | `uuid`                     | sí   | Quién lo creó.                                                  |
| `updated_at`      | `timestamp with time zone` | no   | Último cambio.                                                  |
| `updated_by`      | `uuid`                     | sí   | Quién hizo el último cambio.                                    |
| `deleted_at`      | `timestamp with time zone` | sí   | Baja lógica.                                                    |
| `deleted_by`      | `uuid`                     | sí   | Quién lo dio de baja.                                           |
| `lock_count`      | `integer`                  | no   | Bloqueos seguidos sin un ingreso bien hecho: cada uno dura más. |

## Tipos

| Tipo                         | Valores                                                                                                                                                                                                                                                            | Qué significa                                                                                                         |
| ---------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | --------------------------------------------------------------------------------------------------------------------- |
| `production.alert_kind`      | `temperature`, `checklist_fail`, `cooling`, `overdue_reading`, `incomplete_checklist`, `batch_discarded`, `pending_batches`                                                                                                                                        | Por qué se abrió la alerta.                                                                                           |
| `production.answer_result`   | `ok`, `fail`, `na`                                                                                                                                                                                                                                                 | Respuesta de un punto: bien, mal o no aplica.                                                                         |
| `production.batch_status`    | `in_progress`, `complete`, `labeled`, `discarded`                                                                                                                                                                                                                  | En curso, con todos los registros, etiquetado o descartado.                                                           |
| `production.checklist_kind`  | `opening_general`, `opening_station`, `closing`                                                                                                                                                                                                                    | Apertura general, apertura de una partida o cierre.                                                                   |
| `production.cooling_stage`   | `start`, `stage1`, `stage2`                                                                                                                                                                                                                                        | Lectura de un enfriado: al inicio, a las 2 h y a las 6 h.                                                             |
| `production.discard_reason`  | `temperature`, `cooling`, `expired`, `accident`, `quality`, `other`                                                                                                                                                                                                | Por qué se descartó un lote.                                                                                          |
| `production.limit_direction` | `min`, `max`, `exact`                                                                                                                                                                                                                                              | min: el valor tiene que llegar al límite; max: no lo puede pasar; exact: es un plazo.                                 |
| `production.parameter`       | `poultry_core`, `ground_meat_core`, `pork_core`, `fish_core`, `egg_core`, `filling_core`, `hot_holding`, `fridge`, `freezer`, `reheating`, `cooling_start`, `cooling_stage1`, `cooling_stage2`, `cooling_stage1_hours`, `cooling_stage2_hours`, `cooling_reminder` | Qué límite de seguridad de la cocina es: temperaturas, horas de enfriado y recordatorio.                              |
| `production.reading_kind`    | `cooking`, `hot_holding`, `fridge`, `freezer`, `reheating`                                                                                                                                                                                                         | Qué se midió.                                                                                                         |
| `production.reading_state`   | `ok`, `warn`, `critical`, `no_limit`                                                                                                                                                                                                                               | Estado de una lectura contra las temperaturas del local. no_limit: no hay mínimo para ese alimento (nunca es «bien»). |
