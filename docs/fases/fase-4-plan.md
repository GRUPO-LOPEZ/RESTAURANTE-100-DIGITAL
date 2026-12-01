# Plan de la Fase 4 — Precios y Carta (Módulo 3, órbita Rentabilidad)

- **Fecha:** 2026-12-01
- **Estado:** aprobado por Joaco el 2026-12-01, con las recomendaciones de P1 a P12 aceptadas (punto 11, «Respuestas de Joaco»).
- **Fuentes:**
  - el documento de Soy, [fase-4-precios-y-carta.md](fase-4-precios-y-carta.md);
  - la API de TapTapChef, [fase-4-taptapchef-api.md](fase-4-taptapchef-api.md);
  - los prompts, las decisiones y las mejoras aprobadas, [2026-11-23-precios-y-carta-modulo-3.md](../prompts/2026-11-23-precios-y-carta-modulo-3.md). **Mandan sobre el documento de Soy** donde lo ajustan a lo que ya existe;
  - el boceto aprobado, [2026-11-23-boceto-precios-y-carta](../prompts/2026-11-23-boceto-precios-y-carta/README.md);
  - lo construido en las Fases 1 a 3 (migraciones hasta `20261221120100`, ADR-0001 a ADR-0072).
- **ADR:** [0073](../decisiones/0073-modulo-de-precios-y-carta.md).
- **Sin datos reales:** este plan no tiene ningún valor de TapTapChef ni de los locales. Los números son de ejemplo.

## Resumen para Soy

El módulo cierra la órbita **Rentabilidad**: **receta → costo → precio de carta → venta → decisión**. El costo ya lo da el Recetario y ya lo alimentan las facturas. Este módulo le agrega el precio de carta, mira cuánto deja cada plato y avisa cuando algo se sale de la política.

Se construye en **tres etapas**. Cada una deja algo usable y termina con una prueba para vos en staging, con datos inventados de Demo Pastas.

**Al terminar la etapa 4.1 (precios, márgenes y alarmas; no necesita ventas):**

- **Director de Marca y Controller:**
  - ven cada plato con su precio de carta, su costo, cuánto deja y su food cost;
  - al lado ven el precio sugerido según la política del rubro;
  - cambian precios en una planilla y los mandan juntos a aprobación, con un motivo.
- **Dirección General:**
  - aprueba los precios, todos juntos o plato por plato. Nunca puede aprobar quien los propuso;
  - cuando una factura conforme sube un costo, recibe en el momento un solo aviso: «estos N platos perdieron margen», con el precio sugerido de cada uno.
- **Gerente:**
  - ve los márgenes de su local;
  - propone un precio propio para su local (por ejemplo, un shopping más caro).
- **Chef:** ve el food cost y lo que deja cada plato, para la reingeniería, sin aprobar precios.
- **Todos los que ven el módulo:** reciben las alarmas en la campana y por mail. Los lunes llega un informe semanal por local.
- **Vos:** cargás las políticas por rubro, los canales, las comisiones, el IIBB y el redondeo en la pestaña Configuración. Hasta que estén cargados, el sistema no inventa valores: dice «Sin política: cargala en Configuración».

**Al terminar la etapa 4.2 (ventas de TapTapChef e ingeniería de menú):**

- **Ventas:** entran solas cada noche desde TapTapChef, sin cargar nada a mano.
- **Gerente:** con un clic une cada producto de TapTapChef con su plato de carta. El sistema le sugiere cuál es.
- **Matriz de cada rubro:** Estrella, Caballo de batalla, Enigma o Perro, con qué hacer con cada plato. Un plato emblema nunca se sugiere dar de baja.
- **Contribución por cubierto:** se calcula con los comensales de cada ticket y se compara contra el objetivo del local.
- **Informe mensual** de la matriz.

**Al terminar la etapa 4.3 (decisiones):**

- **Cartas versionadas:** qué se ofreció, cuándo y quién la aprobó. Se imprimen en PDF con la versión.
- **Simulador:** qué pasa si subo este precio o doy de baja este plato.
- **Decisiones con un objetivo medible:** a los 30 días el sistema compara lo esperado con lo que pasó.

**Para arrancar:** Joaco aprobó el plan y las 12 recomendaciones el 2026-12-01 (punto 11). Lo próximo es el Prompt 1.

---

## 1. Auditoría: qué se reutiliza (paso A del documento de Soy)

La base ya tiene casi todo lo que el módulo necesita para leer. Este módulo **agrega lo comercial** y no duplica lo técnico.

| Lo que pide Soy (`pc_…`)           | Lo que ya existe y cumple ese papel                                                                                                                                    | Qué se agrega                                                                                                                      |
| ---------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------- |
| `pc_platos`                        | Una receta de tipo `dish` (`recipes.recipes.recipe_type`) con su rubro de menú, versión publicada, alérgenos (`recipes.version_allergens`) y fotos (`recipe_media`)    | `menu.menu_items`: lo comercial (código, nombre de fantasía, descripción, estado comercial, alta, estación). Sin alérgenos propios |
| Categorías                         | Rubros de menú de `recipes.recipe_categories` (clase `menu`: PL-ENT, PL-PAS, PL-RIS…). El trigger `enforce_recipe_category_class` ya obliga a que un `dish` vaya a uno | Nada                                                                                                                               |
| En qué local se vende              | `recipes.recipe_assignments` (receta ↔ local, con vigencia)                                                                                                            | Nada. Un plato sin receta asignada al local no entra en la carta de ese local                                                      |
| `pc_costos_snapshot`               | `costing.recipe_cost_current` (costo por porción vigente, por local, con su confiabilidad) y `costing.recipe_cost_snapshots` (la historia)                             | Nada. El precio guarda la foto del costo al fijarlo (`cost_snapshot_id`)                                                           |
| Costo de reposición                | Ya es así: el costo usa el último precio aprobado o de factura conforme (ADR-0029, ADR-0058)                                                                           | Nada                                                                                                                               |
| `DATO_INSUFICIENTE`                | La confiabilidad `incomplete` (o el costo vacío) de `costing.cost_reliability`                                                                                         | Nada: el motor devuelve vacío con el motivo                                                                                        |
| IVA                                | `org.legal_entities.vat_condition` (`registered`, `monotax`, `exempt`) por `org.restaurants.legal_entity_id`                                                           | Nada                                                                                                                               |
| `aprobado_por`, `fecha_aprobacion` | `workflow.approval_workflows` / `approval_requests` / `approval_decisions`, con `approver_role_codes`, `excluded_approvers` y `apply_function`                         | Los tipos `menu.approve_price` y `menu.approve_menu`, y sus funciones `apply_*`                                                    |
| `pc_alarmas` (la entrega)          | `core.notifications` (la campana) y la cola `purchasing.outbound_messages` (mail, ADR-0072)                                                                            | `menu.alerts` (el estado de cada alarma) y tipos nuevos de `core.notification_kind`                                                |
| Eventos                            | `integration.integration_outbox` (`cost.changed`, `price.approved`, `recipe.published`)                                                                                | El aviso de la mejora 2 sale de `cost.changed`                                                                                     |
| `pc_escenarios`                    | `costing.cost_scenarios` y `cost_scenario_overrides` (hoy simulan precio de compra, rendimiento y gramaje; solo leen)                                                  | Tipos nuevos: precio de venta, volumen, mix, promoción, alta, baja y comisiones (Prompt 8)                                         |
| Códigos                            | `catalog.code_series` y `catalog.next_code` (ADR-0041)                                                                                                                 | Series nuevas para platos de carta y cartas                                                                                        |
| `pc_sync_log`                      | No hace falta como tabla aparte: lo cubren la cola y lo crudo de `sales`                                                                                               | `sales.pos_sync_requests` (cada consulta, con su resultado) y `sales.pos_raw_payloads`                                             |
| Tareas programadas                 | `pg_cron`, como el trabajo diario de costos y el de compras                                                                                                            | Trabajos nuevos: alarmas, informe semanal, sincronización                                                                          |
| Importes ocultos                   | `core.hide_costs`: oculta toda clave que **contenga** `cost`, `price`, `margin` o `amount` (`20261020225120_accounts_and_login.sql:730`)                               | El precio de carta se nombra sin esas palabras (pregunta P1)                                                                       |
| Selector de local                  | El selector global (`core.my_active_restaurant`, ADR-0048)                                                                                                             | Nada: ninguna pestaña agrega otro                                                                                                  |

**No se crean:**

- `pc_platos` con nombre, alérgenos y sin TACC propios. Los alérgenos y el sin TACC salen de la versión publicada de la receta (criterio 11: lo que el sistema ya sabe no se vuelve a pedir);
- categorías nuevas;
- `pc_costos_snapshot`;
- `pc_sync_log`;
- un segundo simulador.

**El módulo nunca recalcula el costo de una receta.** Lo lee de `recipe_cost_current` (documento de Soy, sección 4). Tampoco cambia nada en TapTapChef: la API es de lectura.

---

## 2. Arquitectura

### Esquemas

- **`menu`** (nuevo, Prompt 1): carta, precios, políticas, canales, alarmas, decisiones, objetivos y resultados de la matriz. Se expone por la API con RLS.
- **`sales`** (nuevo, Prompt 5): lo que llega del POS. Las tablas normalizadas (turnos, tickets, líneas, productos, mapeos) se exponen para lectura con RLS. **`pos_raw_payloads` no se lee desde la app**: sin grant a `authenticated`.
- **`org`** (se completa): `restaurant_month_targets`, los datos del local por mes para el CM por cubierto (pregunta P6).
- **`reporting`** (existe): vistas de lectura para los tableros. No guardan datos propios.
- La tabla de esquemas de `.claude/rules/database.md` se actualiza en el Prompt 1 (`menu`) y en el Prompt 5 (`sales`).

### El flujo de los datos

```text
Recetario (receta dish publicada, asignada al local)
  → costing.recipe_cost_current (costo por porción, por local, con su confiabilidad)
  → menu.sale_prices (precio de carta aprobado, con la foto del costo al fijarlo)
  → motor (funciones SQL de lectura): precio neto, costos variables, MC1, MC2, food cost, deriva, sugeridos
  → sales.pos_ticket_lines (ventas de TapTapChef, mapeadas a platos de carta)
  → menu.menu_engineering_results (matriz guardada por período)
  → menu.decisions y menu.objectives (lo que se decidió y cómo se mide)
```

- **Relación con Compras:** una factura conforme genera un precio, el precio recalcula el costo (cola de cada minuto, ADR-0032) y el costo nuevo emite `cost.changed`. El módulo escucha ese evento:
  - recalcula la deriva y las alarmas de los platos afectados;
  - manda **un solo aviso por factura** a Dirección (mejora 2).

  Para eso, el evento tiene que llevar de qué precio (y de qué factura) vino. Hoy lo sabe `cost_recalc_queue.price_record_id`; el Prompt 3 lo lleva hasta el payload.

### El motor (una sola capa)

- **Funciones SQL de solo lectura en `menu`.** Las leen todos: la pantalla, las alarmas, los informes, el simulador y la matriz. Ninguna pantalla calcula márgenes por su cuenta (documento de Soy, principio 12).
- **Sin costo confiable, no hay número.**
  - Con costo `incomplete`, sin costo o con el precio en cero, el motor devuelve `null` y el motivo («Costo incompleto», «Sin precio», «Sin razón social»), nunca 0.
  - Con costo `stale`, devuelve el número marcado en «Atención».
  - La pantalla lo muestra con `components/ui/metric.tsx`.
- **IVA según la razón social del local:**
  - **Responsable inscripto:** precio neto = precio de carta / (1 + alícuota del plato); se compara con el costo sin IVA (`total_cost`).
  - **Monotributo o exento:** el precio de carta es lo que se cobra, sin IVA que restar; se compara con el costo con IVA (`total_gross_cost`), como ya lo da el motor de costos.
  - **Sin razón social:** `missing_legal_entity`, como hoy.
  - **Nunca se mezclan bases.**
- **Fechas:** todo en la hora de la Argentina (`recipes.today()`). La franja horaria de los tableros se calcula con la zona del local (`org.restaurants.time_zone`).

### Reglas de diseño que se heredan (las mismas de la Fase 3)

1. RLS en la misma migración que crea la tabla.
2. La API solo lee. Toda escritura va por funciones que validan el permiso, fijan el motivo y el origen (`core.set_change_context`) y dejan la auditoría a los triggers. Nunca hay `delete`.
3. Políticas con conjuntos de ids (`core.permitted_restaurant_ids`, `core.visible_group_ids`), nunca una función por fila.
4. FKs compuestas `(restaurant_id, group_id)`, `(menu_item_id, group_id)` para que el alcance sea consistente.
5. Vistas con `security_invoker = true`.
6. **Solo inserción** (caso 13): `sale_prices`, `channel_terms`, `pos_raw_payloads`, `pos_ticket_lines`, `menu_engineering_results`, `decisions` y `alert_events`. Sin grant de `update` y con un trigger que rechaza `update` y `delete`. Una corrección es un registro nuevo que anula al anterior.
7. **Dinero en `numeric(18,4)`; porcentajes en `numeric(9,6)` como fracción** (0,30 = 30 %).
8. Auditoría con `audit.log_change()` y `reject_truncate` en cada tabla de negocio.
9. Comentarios en español en cada esquema, tabla y columna.

---

## 3. Diagrama de entidades

Las tablas que ya existen van en gris y las nuevas, en azul.

```mermaid
flowchart LR
  classDef existe fill:#F1F2F4,stroke:#6B7280,color:#1F2937
  classDef nueva fill:#DBEAFE,stroke:#1E40AF,color:#1E40AF

  recipes[recipes.recipes<br/>dish]:::existe
  categories[recipes.recipe_categories<br/>rubros de menú]:::existe
  assignments[recipes.recipe_assignments]:::existe
  media[recipes.recipe_media]:::existe
  cost[costing.recipe_cost_current]:::existe
  snapshots[costing.recipe_cost_snapshots]:::existe
  scenarios[costing.cost_scenarios]:::existe
  restaurants[org.restaurants]:::existe
  legal[org.legal_entities]:::existe
  workflow[workflow.approval_requests]:::existe
  notifications[core.notifications]:::existe
  outbound[purchasing.outbound_messages]:::existe

  items[menu.menu_items]:::nueva
  tags[menu.menu_item_tags]:::nueva
  components[menu.menu_item_components]:::nueva
  channels[menu.sales_channels]:::nueva
  terms[menu.channel_terms]:::nueva
  prices[menu.sale_prices]:::nueva
  policies[menu.pricing_policies]:::nueva
  alerts[menu.alerts]:::nueva
  results[menu.menu_engineering_results]:::nueva
  decisions[menu.decisions]:::nueva
  objectives[menu.objectives]:::nueva
  menus[menu.menus / menu_versions / menu_version_items]:::nueva
  targets[org.restaurant_month_targets]:::nueva
  stores[sales.pos_stores]:::nueva
  sync[sales.pos_sync_requests]:::nueva
  raw[sales.pos_raw_payloads]:::nueva
  tickets[sales.pos_tickets / pos_ticket_lines / pos_shifts]:::nueva
  products[sales.pos_products]:::nueva
  mappings[sales.pos_mappings]:::nueva

  recipes --> items
  categories --> items
  items --> tags
  items --> components
  components --> recipes
  items --> prices
  channels --> prices
  channels --> terms
  restaurants --> terms
  cost --> prices
  snapshots --> prices
  workflow --> prices
  policies --> categories
  assignments --> items
  media --> items
  legal --> restaurants
  restaurants --> targets
  restaurants --> stores
  stores --> sync --> raw --> tickets
  products --> mappings --> items
  tickets --> results
  items --> results
  items --> alerts --> notifications
  alerts --> outbound
  results --> decisions --> objectives
  decisions --> workflow
  scenarios --> decisions
  items --> menus
```

---

## 4. Diccionario inicial de datos

Las columnas de control (`created_at`, `created_by`, `updated_at`, `updated_by`, `deleted_at`, `deleted_by`) van en todas las tablas que se modifican, completadas por trigger. No se repiten abajo. Toda tabla lleva `group_id`, y `brand_id` / `restaurant_id` cuando corresponde.

**Importes ocultos.** `core.hide_costs` oculta cualquier columna con `cost`, `price`, `margin` o `amount` en el nombre, para quien no ve costos.

- **Se nombran con esas palabras (se ocultan):** el costo al fijar, el packaging, los costos fijos del local y todo resultado de margen.
- **Se nombran sin esas palabras (no se ocultan):** el precio de carta, que lo ve quien no ve costos (por ejemplo, Compras). Por eso es `list_value` y no `menu_price` (pregunta P1).

### `menu` (nuevo, Prompt 1 salvo donde se dice)

| Tabla                                          | Columnas principales                                                                                                                                                                                                                                                                           | Notas                                                                                                                             |
| ---------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------- |
| `menu_items`                                   | `id`, `group_id`, `brand_id`, `recipe_id` (→ receta `dish`), `code` (automático, `CAR-PAS-001`), `display_name` (nombre de fantasía, obligatorio), `menu_description`, `status` (`menu_item_status`), `listed_on` (alta, para el período de gracia), `kitchen_station_id` (lista del catálogo) | Uno por receta y marca. El rubro sale de la receta. Nombre de fantasía y descripción son los de la carta y TapTapChef (mejora 5)  |
| `menu_item_tags`                               | `menu_item_id`, `tag` (`menu_tag`), `reason`, `valid_from`, `valid_to`                                                                                                                                                                                                                         | Varias por plato. Quién la puso queda en la auditoría                                                                             |
| `menu_item_components`                         | `menu_item_id`, `recipe_id`, `portion_factor numeric(9,6)`, `kind` (base, variante, guarnición, modificador), `choice_share numeric(9,6)`                                                                                                                                                      | Combos y menú ejecutivo como suma ponderada. El costo del combo = Σ costo × factor × elección                                     |
| `sales_channels`                               | `code` (`SALON`, `TAKE`, `DELIVERY`, `PEDIDOSYA`, `RAPPI`), `name`, `is_base`                                                                                                                                                                                                                  | Catálogo por grupo. El de salón es la base: un plato sin precio propio en otro canal usa el de salón (regla 7.4)                  |
| `channel_terms`                                | `restaurant_id`, `channel_id`, `iibb_rate`, `payment_fee_rate`, `channel_fee_rate`, `packaging_amount`, `valid_from`                                                                                                                                                                           | **Solo inserción.** Un cambio es una fila nueva con su vigencia                                                                   |
| `pricing_policies`                             | `level` (grupo, marca, local, carta, rubro, plato), el id del nivel, `channel_id` (opcional), `target_food_cost_rate`, `max_food_cost_rate`, `min_margin_amount`, `max_drift_rate`, `grace_days` (35), `min_list_value`, `max_list_value`, `rounding` (`00`, `50`), `valid_from`               | Jerarquía plato > rubro > carta > local > marca > grupo. **Sin política, sin alarma** (mejora 6)                                  |
| `sale_prices`                                  | `menu_item_id`, `scope_type` (marca o local), `brand_id` / `restaurant_id`, `channel_id`, `list_value` (precio de carta con IVA), `vat_rate` (0,21 o 0,105), `cost_snapshot_id`, `cost_at_set_amount`, `valid_from`, `request_id`, `batch_id`, `voids_id`                                      | **Solo inserción.** Entra recién al aprobarse. `cost_at_set_amount` es la base de la deriva                                       |
| `alerts`                                       | `kind` (`alert_kind`), `severity`, `status` (`alert_status`), `restaurant_id`, `menu_item_id`, `observed_value`, `threshold_value`, `monthly_impact_amount`, `priority`, `assignee_id`, `snoozed_until`, `last_sent_at`                                                                        | Prompt 3. **Una sola abierta por plato, local y tipo** (índice único parcial). El estado cambia; la historia va en `alert_events` |
| `alert_events`                                 | `alert_id`, `status`, `reason`, `observed_value`                                                                                                                                                                                                                                               | Prompt 3. **Solo inserción**: cada cambio de estado o de valor                                                                    |
| `menu_engineering_results`                     | `restaurant_id`, `category_id`, `channel_id`, `period_start`, `period_end`, `menu_item_id`, `quantity`, `share_rate`, `net_margin_amount`, `total_margin_amount`, `food_cost_rate`, `quadrant`, `previous_quadrant`, `pavesic`, `in_grace`, `status`                                           | Prompt 6. **Solo inserción**: si una venta tarde cambia un período, se guarda una versión nueva y la anterior queda reemplazada   |
| `menus`, `menu_versions`, `menu_version_items` | Carta por local o marca, canal y horario; versión con `core.version_status`; renglones con plato, orden y descripción                                                                                                                                                                          | Prompt 7. Una versión publicada no se toca                                                                                        |
| `decisions`                                    | `kind` (`decision_kind`), `menu_item_id`, `restaurant_id`, `detail`, `expected_kpi`, `review_on` (+30 días), `request_id`, `scenario_id`, `measured_result`                                                                                                                                    | Prompt 8. **Solo inserción** (el resultado medido es una fila nueva que la cierra)                                                |
| `objectives`                                   | `decision_id`, `area` (salón, cocina, producción, compras, gerencia), `baseline_value`, `target_value`, `period`, `owner_id`, `actual_value`, `evaluation`                                                                                                                                     | Prompt 8                                                                                                                          |

### `org` (se completa, Prompt 1)

| Tabla                      | Columnas                                                                                               | Notas                                                                                                       |
| -------------------------- | ------------------------------------------------------------------------------------------------------ | ----------------------------------------------------------------------------------------------------------- |
| `restaurant_month_targets` | `restaurant_id`, `month` (primer día), `fixed_costs_amount`, `expected_covers`, `target_profit_amount` | Una fila por local y mes. Con eso sale `cm_objetivo_cubierto`. Se carga en la ficha del local (pregunta P6) |

### `sales` (nuevo, Prompt 5)

| Tabla               | Columnas principales                                                                                                                                                | Notas                                                                                  |
| ------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------- |
| `pos_stores`        | `restaurant_id`, `source` (`taptapchef`, `file`), `store_code` (ID de tienda), `is_active`                                                                          | Se carga en la ficha del local. Sin ID, el local no sincroniza y su tablero lo dice    |
| `pos_sync_requests` | `store_id`, `table_name`, `requested_date` o `shift_ref`, `status`, `attempts`, `next_attempt_at`, `http_status`, `error_message`, `row_count`                      | La cola **única del grupo**. Cada consulta y su resultado: reemplaza a `pc_sync_log`   |
| `pos_raw_payloads`  | `sync_request_id`, `store_id`, `table_name`, `requested_date`, `payload jsonb`, `row_count`                                                                         | **Solo inserción.** Sin acceso desde la app. Se reprocesa desde acá sin volver a pedir |
| `pos_shifts`        | `store_id`, `external_id` (`turnoid`), `opened_at`, `closed_at`, `report_total_amount`, `tickets_total_amount`, `coverage_status`                                   | El informe del turno, para el control de cobertura                                     |
| `pos_tickets`       | `store_id`, `external_id` (`ticketid`), `shift_id`, `ticket_at` (`ticketdate`), `uploaded_at` (`uploaddate`), `channel_id`, `covers` (`comensales`), `total_amount` | Único por tienda e id externo (caso 16)                                                |
| `pos_ticket_lines`  | `ticket_id`, `external_id`, `pos_product_id`, `quantity`, `charged_amount`, `discount_amount`, `is_courtesy`, `voids_id`                                            | **Solo inserción.** Una anulación es una línea nueva que anula a otra (caso 12)        |
| `pos_products`      | `store_id`, `external_id`, `pos_name`, `last_seen_at`                                                                                                               | El maestro `productosweb`                                                              |
| `pos_mappings`      | `pos_product_id`, `menu_item_id`, `factor`, `is_active`                                                                                                             | Lo confirma el Gerente con un clic. Sin mapeo, el rubro no genera matriz (caso 15)     |
| `pos_channel_map`   | `source`, `tiponame`, `channel_id`                                                                                                                                  | Equivalencias. Un `tiponame` desconocido es un aviso, no un canal nuevo                |

Los nombres exactos de las columnas de `pos_tickets` y `pos_ticket_lines` se confirman con la consulta de prueba de Joaco (punto 8.12).

### Tipos (enums) nuevos

- `menu.menu_item_status`: `active`, `seasonal`, `trial` (en prueba), `retired`.
- `menu.menu_tag`: `flagship` (emblema), `traffic_builder` (tractor), `margin_maker` (contribución), `complement`, `starter`, `seasonal`, `experimental`, `retire_candidate`.
- `menu.alert_kind`: los 14 códigos de la sección 10 del documento de Soy, más `POS_NAME_CHANGED` (mejora 9).
- `menu.alert_status`: `open`, `seen`, `assigned`, `snoozed`, `resolved`.
- `menu.alert_severity`: `red`, `yellow`, `info`. En pantalla dicen «Crítico», «Atención» e «Información».
- `menu.quadrant`: `star`, `plowhorse`, `puzzle`, `dog`, `strategic_dog`, `insufficient`.
- `menu.decision_kind`: `raise_price`, `lower_price`, `reengineer`, `reposition`, `push_in_room`, `retire`, `add`.
- `sales.sync_status`: `queued`, `running`, `done`, `failed`.
- `core.notification_kind`: valores nuevos para cada tipo de aviso del módulo, en una migración aparte (como siempre).

---

## 5. Permisos nuevos y reparto por rol

Código = módulo.acción. El alcance sale de la asignación de cada persona (grupo, marca o local). **El superadmin no recibe permisos de negocio** (como en las Fases 2 y 3). Los módulos nuevos se dan de alta en `core.permission_modules`: «Precios y Carta» (`menu`) y «Ventas» (`sales`).

Leyenda: ✓ = tiene el permiso; L = solo en su local; M = solo en su marca; — = no lo tiene; **S** = sensible.

| Permiso                 |   S   | Dirección | Dir. de Marca |      Gerente      | Chef Ejec. | Jefe de Cocina | Controller | Compras | Cocinero | Auditor |
| ----------------------- | :---: | :-------: | :-----------: | :---------------: | :--------: | :------------: | :--------: | :-----: | :------: | :-----: |
| `menu.view`             |       |     ✓     |       M       |         L         |     ✓      |       —        |     ✓      |    ✓    |    —     |    ✓    |
| `menu.view_margins`     | **S** |     ✓     |       M       |         L         |     ✓      |       —        |     ✓      |    —    |    —     |    ✓    |
| `menu.manage_items`     |       |     ✓     |       M       |         —         |     —      |       —        |     ✓      |    —    |    —     |    —    |
| `menu.propose_prices`   |       |     —     |       M       | L (solo su local) |     —      |       —        |     ✓      |    —    |    —     |    —    |
| `menu.approve_prices`   | **S** |     ✓     |       —       |         —         |     —      |       —        |     —      |    —    |    —     |    —    |
| `menu.publish_menus`    | **S** |     ✓     |       —       |         —         |     —      |       —        |     —      |    —    |    —     |    —    |
| `menu.manage_policies`  | **S** |     ✓     |       —       |         —         |     —      |       —        |     ✓      |    —    |    —     |    —    |
| `menu.manage_alerts`    |       |     ✓     |       M       |         L         |     ✓      |       —        |     ✓      |    —    |    —     |    —    |
| `menu.manage_decisions` |       |     ✓     |       M       |         —         |     —      |       —        |     ✓      |    —    |    —     |    —    |
| `menu.simulate`         |       |     ✓     |       M       |         —         |     ✓      |       —        |     ✓      |    —    |    —     |    —    |
| `sales.view`            |       |     ✓     |       M       |         L         |     ✓      |       —        |     ✓      |    —    |    —     |    ✓    |
| `sales.map_items`       |       |     ✓     |       —       |         L         |     —      |       —        |     ✓      |    —    |    —     |    —    |

Notas:

- **`menu.view_margins` exige además `recipes.view_costs` en el local.** La función del motor lo controla; con uno solo de los dos, no hay márgenes.
- **Compras ve la carta y el precio, sin costos ni márgenes** (como hoy con las recetas).
- **Aprueba Dirección General, nunca quien propuso.** Se valida con `excluded_approvers` en la solicitud y `allow_self_approval = false` en el tipo. La base lo valida, no la pantalla (caso 14).
- **El Gerente propone solo la excepción de su local.** La función rechaza un precio de marca propuesto por alguien con alcance de local. Lo aprueba también Dirección General (pregunta P8).
- **Jefe de Cocina y Cocinero:** nada del módulo (archivo de prompts, «Quién es quién»). El cocinero sigue viendo la receta sin precios desde su vista.
- Todo se carga en `core.role_permissions` y aparece en la matriz de permisos (ADR-0039), donde Soy lo puede cambiar.
- **Después de cada PR con permisos nuevos:** volver a correr «Crear el superadministrador de prueba» en staging.

---

## 6. Pantallas

Todas siguen `.claude/rules/design.md`:

- los 15 criterios de Soy (2026-11-22);
- sin scroll de página en 1440 × 900, 1600 × 900, 1715 × 843 y 1920 × 1080;
- listados con el panel izquierdo de 250 px;
- altas en modal corto;
- encabezado en una línea;
- todo en español.

Se prueban con un rol que edita y con uno que solo lee, y siguen el boceto aprobado.

### En el menú

- **Una sola entrada «Precios y Carta»**, en el grupo **Gestión y análisis**, junto a Costos y Reportes (pregunta P9). Se ve con `menu.view`.
- **El menú está al límite** (`lib/nav.ts`: con la barra contraída, los íconos ya están en el tamaño mínimo). El Prompt 2 mide que siga entrando en 1715 × 843 con el superadmin, abierto y contraído. Si no entra, se avisa y se decide antes de seguir (ADR-0057).
- **Las pestañas van en la ruta** (`/precios-y-carta/platos`, `/precios-y-carta/configuracion`…), con `components/ui/tabs.tsx`. Así «← Volver», los enlaces de Calidad y el selector de local funcionan como en el resto. Las pestañas que todavía no tienen contenido no se muestran.

### Las pestañas

| Pestaña         | Tipo  | Pregunta que responde                                                                                        | Quién la ve                                    | Prompt |
| --------------- | :---: | ------------------------------------------------------------------------------------------------------------ | ---------------------------------------------- | :----: |
| Inicio          |   A   | ¿Cómo está la rentabilidad, qué está fuera de objetivo, dónde están las oportunidades y qué tengo pendiente? | `menu.view` (los márgenes, con `view_margins`) |   3    |
| Platos          |   C   | ¿Qué deja cada plato y qué precio debería tener? Repreciación en planilla (mejora 1)                         | `menu.view`; editar, con `propose_prices`      |   2    |
| Ficha del plato |   B   | ¿Cómo está este plato en cada canal y cómo llegó a su precio?                                                | `menu.view`                                    |   2    |
| Configuración   |   B   | Canales, comisiones, IIBB, políticas por rubro, emblemas y redondeo                                          | `menu.manage_policies`                         |   2    |
| Alarmas         |   C   | ¿Qué tengo que resolver, en qué orden?                                                                       | `menu.manage_alerts`                           |   3    |
| Matriz          |   A   | ¿Qué plato es Estrella, Caballo, Enigma o Perro en cada rubro, y qué hago?                                   | `sales.view` y `view_margins`                  |   6    |
| Cartas          | C / B | ¿Qué carta está publicada, qué cambió y cuánto deja una carta nueva?                                         | `menu.view`; publicar, con `publish_menus`     |   7    |
| Simulador       |   B   | ¿Qué pasa si cambio este precio, este plato o esta comisión?                                                 | `menu.simulate`                                |   8    |
| Decisiones      |   C   | ¿Qué decidimos, quién lo hace y cómo salió a los 30 días?                                                    | `menu.view`; crear, con `manage_decisions`     |   8    |

- **Fuera del módulo:**
  - «Precio y margen» en la ficha de receta de tipo plato (mejora 4), con enlace a la ficha del plato. Si no entra sin sacar algo de la ficha, se avisa y se decide (Prompt 2).
  - Los datos del local por mes y el ID de tienda de TapTapChef, en la ficha del local del Panel de control (Prompts 1 y 5).
- **Alarmas:** llegan también a la campana (`core.notifications`) y por mail (cola de mensajes).
- **Celular:** de consulta. Inicio, alarmas, ficha del plato y **aprobar precios con un toque**. Las tablas pasan a tarjetas y los controles miden 44 px.
- **Aprobación de precios:** se aprueba en `/aprobaciones`, la bandeja de siempre, con «Aprobar todo» para un lote (pregunta P2).

---

## 7. Reglas exactas y casos con la cuenta hecha

### Unidades y precisión

- **Dinero:** `numeric(18,4)` en la base. En pantalla, en pesos sin decimales y con punto de miles ($ 12.100).
- **Porcentajes:** fracción en la base (0,30). En pantalla, con un decimal (30,0 %).
- **Los redondeos se hacen una sola vez, al final**, nunca en los pasos intermedios.

### Las fórmulas (sección 8 del documento de Soy)

```text
precio_neto          = list_value / (1 + vat_rate)                 (responsable inscripto)
                     = list_value                                  (monotributo o exento)
costos_variables     = precio_neto × (iibb_rate + payment_fee_rate + channel_fee_rate) + packaging_amount
MC1                  = precio_neto − costo_porción
MC2 (la que decide)  = precio_neto − costos_variables − costo_porción
food_cost            = costo_porción / precio_neto
markup               = precio_neto / costo_porción                 (informativo, sin alarma)
deriva               = (costo_actual − cost_at_set_amount) / cost_at_set_amount
precio_real_promedio = Σ cobrado con IVA / Σ cantidad              (contra el de lista: fuga por descuentos)
food_cost_ponderado  = Σ (costo × cantidad) / Σ venta neta         (nunca promedio de porcentajes)
cm_objetivo_cubierto = (fixed_costs_amount + target_profit_amount) / expected_covers
```

`costo_porción` es `total_cost / porciones` para un local responsable inscripto y `total_gross_cost / porciones` para uno monotributo o exento (lo que ya da `recipe_cost_current.cost_per_portion` según la razón social).

### Los casos, con la cuenta hecha

**Caso 1 (documento de Soy).**

- Datos: precio de carta $ 12.100, IVA 21 %, costo $ 3.000 y sin otros costos.
- Precio neto: 12.100 / 1,21 = **10.000**.
- Food cost: 3.000 / 10.000 = **0,30**.
- MC2: 10.000 − 0 − 3.000 = **7.000**.

**Caso 2.** El mismo plato en PedidosYa, con comisión 0,28 y packaging $ 400.

- Costos variables: 10.000 × 0,28 + 400 = 3.200.
- MC2: 10.000 − 3.200 − 3.000 = **3.800**.

**Caso 3.** Un rubro de 10 platos: corte de popularidad = (1 / 10) × 0,70 = **7 %**.

**Caso 4.** Un plato dado de alta hace 20 días, con 35 días de gracia, **no entra en la matriz**. Entra desde el día 36.

**Caso 5.** Un plato con la etiqueta emblema que cae en Perro pasa a **`PERRO_ESTRATEGICO`**, sin sugerencia de baja.

**Caso 6.** Dos platos con el mismo precio neto P.

- A vende 1 u. con food cost 20 %: su costo es 0,2 P.
- B vende 9 u. con food cost 40 %: su costo es 0,4 P.
- Ponderado: (0,2 P × 1 + 0,4 P × 9) / (P × 10) = 3,8 / 10 = **38 %**, no 30 % (el promedio de los porcentajes).

**7.1 Monotributo.** El mismo plato en un local cuya razón social es monotributo.

- Precio neto: **12.100** (no hay IVA que restar).
- Costo con IVA: 3.000 × 1,21 = 3.630.
- Food cost: 3.630 / 12.100 = **0,30**.
- MC1: 12.100 − 3.630 = **8.470**.

**7.2 Herencia marca → local.**

- RAGU fija el plato en $ 12.100. El local del shopping tiene su excepción aprobada en $ 13.300.
- Parque Leloir cobra 12.100 y el shopping, 13.300.
- Se resuelve igual que los precios de compra: **local > marca**, y dentro de cada nivel el de vigencia más reciente.

**7.3 Precio con fecha futura (caso 11).**

- Se aprueba el 01/12 un precio con vigencia desde el 10/12.
- Hasta el 09/12 vale el anterior; el motor lo resuelve con `valid_from <= recipes.today()`.
- El plato muestra «Precio nuevo desde el 10/12».

**7.4 Precio por canal.**

- Un plato sin precio propio en PedidosYa usa el de salón (el canal base) con los costos de PedidosYa.
- Si queda por debajo de la política, aparece `CANAL_NO_RENTABLE` con el precio sugerido para ese canal.

**7.5 Redondeo.** Siempre **hacia arriba**, para no perder margen al redondear.

- Un sugerido de $ 12.437 queda en **$ 12.500** con la regla «00» y en **$ 12.450** con la regla «50».

**7.6 Precio sugerido y conflicto de políticas.**

- Datos: costo 3.000; food cost objetivo 0,28; contribución mínima $ 7.500; en salón, IIBB 0,03 + medio de pago 0,02 = 0,05; IVA 21 %; redondeo «00».
- **Por food cost objetivo:**
  - neto = 3.000 / 0,28 = 10.714,29;
  - con IVA, 12.964,29;
  - redondeado, **13.000**.
- **Por contribución mínima.** El neto tiene que cubrir costo + mínimo + los costos variables, que dependen del propio precio:
  - neto = (3.000 + 7.500) / (1 − 0,05) = 11.052,63;
  - con IVA, 13.373,68;
  - redondeado, **13.400**.
- **Recomendado:** el mayor, **13.400**, acotado por el precio mínimo y máximo de la política.
- **Conflicto:** si la política tiene precio máximo $ 13.000, el recomendado no entra. La pantalla muestra «La contribución mínima no entra con el precio máximo» y sugiere el máximo. **No se elige solo.**

**7.7 Deriva (DERIVA_COSTO).**

- Datos: costo al fijar el precio $ 3.000, costo actual $ 3.500 y deriva máxima de la política 0,10.
- Deriva: (3.500 − 3.000) / 3.000 = **0,167**.
- Supera 1,5 × 0,10 = 0,15, así que la alarma es **roja**. Con 3.400 (0,133) sería amarilla.
- **Precio para recuperar margen** (el mismo food cost que al fijarlo, 0,30):
  - neto = 3.500 / 0,30 = 11.666,67;
  - con IVA, 14.116,67;
  - redondeado, **14.200**.

**7.8 Período de gracia.**

- Un plato «En prueba» desde el 01/12 con 35 días de gracia queda fuera de la matriz hasta el 04/01 inclusive.
- También queda fuera un plato disponible menos del 80 % de los días del período.

**7.9 Corte de contribución (promedio ponderado).**

- Un rubro con tres platos:
  - A vende 100 u. con MC2 $ 5.000;
  - B vende 50 u. con $ 8.000;
  - C vende 50 u. con $ 3.000.
- Corte: (500.000 + 400.000 + 150.000) / 200 = **$ 5.250**.
- A queda debajo del corte (contribución baja) aunque es el que más vende.

**7.10 Popularidad.** En un rubro de 10 platos con 1.000 u. vendidas, un plato con 65 u. tiene 6,5 %. Es menor que el corte de 7 %, así que **no es popular**.

**7.11 Venta que llega tarde (TapTapChef, punto 4).**

- Un ticket del 09/08 a las 22:15 sube a la nube el 10/08 a las 09:30.
- La corrida del 10/08 lo trae, porque pide por fecha de llegada «hoy y ayer».
- Cuenta en el 09/08, que es su `ticketdate`.
- Si el período del 09/08 ya tenía matriz guardada, se guarda una **versión nueva** y la anterior queda reemplazada, sin borrarla.

**7.12 Venta anulada (caso 12).**

- Llega por `fiscales` una nota de crédito que anula un ticket.
- Se agregan líneas nuevas que anulan las originales (`voids_id`), sin tocarlas.
- Las métricas descuentan la venta, y queda el rastro de qué la anuló y cuándo.

---

## 8. TapTapChef: los 14 puntos

|   # | Lo que dice la API                                       | Cómo se resuelve                                                                                                                                                                                  |
| --: | -------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
|   1 | Una clave por integrador (`x-api-secret`)                | Una sola Edge Function la usa, con la clave en los secretos de Supabase **de producción**. Nunca en el repo, el navegador, staging ni el chat                                                     |
|   2 | Cada local tiene un ID de tienda                         | `sales.pos_stores`, cargado en la ficha del local con `org.manage`. Sin ID, no sincroniza y lo dice                                                                                               |
|   3 | Rate limit por credencial; un rechazo reinicia la espera | **Una sola cola para el grupo** (`pos_sync_requests`), que manda de a una consulta y respeta el intervalo configurado. Nunca reintenta enseguida                                                  |
|   4 | `fecha` es la de llegada a la nube                       | Cada corrida pide **hoy y ayer** por fecha de llegada. Los tableros usan `ticket_at`; la sincronización, `uploaded_at`                                                                            |
|   5 | Idempotencia por id externo                              | Únicos `(store_id, external_id)` en tickets, líneas, turnos y productos. La misma fecha dos veces no duplica (caso 16)                                                                            |
|   6 | Crudo y calculado, separados                             | `pos_raw_payloads` guarda cada respuesta tal cual; se normaliza desde ahí y se puede reprocesar sin volver a pedir                                                                                |
|   7 | `tickets` trae `comensales` y `tiponame`                 | CM por cubierto desde la 4.2 (mejora 7). `tiponame` → canal por `pos_channel_map`; uno desconocido es un aviso                                                                                    |
|   8 | `turnos` trae su informe                                 | Se compara la suma de los tickets con el informe del turno (mejora 8). Si no cierra, se vuelve a pedir por `turnoid`; si sigue sin cerrar, «Datos incompletos» y `DATO_VENCIDO`                   |
|   9 | `fiscales` trae las notas de crédito                     | Anulaciones con un registro nuevo y trazable (regla 7.12)                                                                                                                                         |
|  10 | `productosweb` es el maestro de la carta digital         | Base del mapeo; sugiere el plato por nombre y el Gerente confirma. El nombre de fantasía se propone desde ahí. Si cambia, aviso `POS_NAME_CHANGED` (mejora 9). **Nunca se escribe en TapTapChef** |
|  11 | `cobros` trae los medios de pago                         | Comisión real por medio de pago, después de la 4.2 (mejora 10). Hasta entonces, la comisión promedio que carga el Controller                                                                      |
|  12 | La estructura de cada tabla no está documentada          | **Antes del Prompt 5**, Joaco consulta cada tabla desde su máquina y anota en el ADR **solo nombres y tipos**. Con eso se arman los JSON inventados para pruebas y staging                        |
|  13 | Errores: HTTP 400 con `msg`                              | Cada error queda en `pos_sync_requests` con tienda, tabla y fecha. La credencial inválida o un local no autorizado avisan a Dirección y al Controller, sin reintento automático                   |
|  14 | Hora argentina (`-03:00`)                                | `timestamptz`. La franja horaria de los tableros, en la zona del local                                                                                                                            |

### Cuántas consultas entran por noche

Por local y por noche:

- `turnos`, `tickets`, `ventas` y `fiscales`, de hoy y de ayer: 8 consultas;
- `productosweb`: 1 consulta;
- total: **9 por local**, más las de cada turno que no cierre (por `turnoid`).

| Locales | Consultas | Con 1 cada 10 s | Con 1 cada 60 s |
| ------: | --------: | --------------: | --------------: |
|       4 |        36 |           6 min |          36 min |
|      10 |        90 |          15 min |      1 h 30 min |
|      20 |       180 |          30 min |             3 h |
|      26 |       234 |          39 min |      3 h 54 min |

- **Con 60 s y una ventana de 4 horas (03:00 a 07:00) entran unos 26 locales.** Con 10 s, más de 150.
- Cuando se sume `cobros` (2 consultas más por local), el tope con 60 s baja a unos 21 locales.
- **Si el grupo pasa de 20 locales con 60 s**, hay que pedirle a TapTapChef un intervalo menor o repartir las consultas en el día. El tablero lo avisa antes de que deje de entrar.
- **Durante el día:** una corrida cada X horas (configurable), solo de `tickets` y `ventas` de hoy.

### Lo que queda para la etapa 4.4 (se diseña, no se construye)

- Los contratos JSON a Salón, Cocina y Compras (C4 del documento de Soy; abajo), que se exponen recién cuando existan esos módulos.
- Teórico contra real, que necesita inventario y producción.
- La afinidad de productos en el ticket.
- La predicción de demanda.
- El asistente de IA: Fase 5 (`agents.md`). Los Anexos A y B quedan como documento.

### Contratos con otros módulos (C4, etapa 4.4)

Se dejan escritos para que los módulos operativos los consuman cuando existan. No se construyen ahora.

- **Salón:** `platos_empujar[]` (plato, motivo, guion), `ticket_objetivo` y `mix_objetivo_categoria{}`.
- **Cocina y producción:** `mix_pronosticado{día: {plato: cantidad}}`, `platos_reingenieria[]` (plato, problema, costo objetivo) y `bajas_programadas[]`.
- **Compras:** `insumos_criticos[]` (insumo, deriva, platos afectados) e `insumos_exclusivos[]` (insumo, plato).

Se exponen como vistas de `reporting` con permiso propio, no como API pública.

---

## 9. Orden de construcción

Cada prompt es un PR, deja algo usable y tiene su compuerta.

| Prompt | PR                                                                | Qué deja usable                                                                | Compuerta                                                                                                   |
| :----: | ----------------------------------------------------------------- | ------------------------------------------------------------------------------ | ----------------------------------------------------------------------------------------------------------- |
|   1    | Base de carta y precios, y el motor                               | Platos de carta, precios con aprobación y el motor de márgenes (sin pantallas) | pgTAP de los casos 7, 8, 9, 11, 13 y 14, y de las reglas 7.1 a 7.7; `explain analyze` de 80 platos < 300 ms |
|   2    | Platos, ficha del plato y Configuración                           | Repreciación en planilla y aprobación de Dirección                             | Playwright con axe, sin scroll en las 4 medidas                                                             |
|   3    | Inicio, alarmas sin ventas, aviso de la factura e informe semanal | El tablero del módulo y las alarmas de la 4.1                                  | pgTAP de cada alarma con números, deduplicación y tope de 5                                                 |
|   4    | Prueba de la 4.1 para Soy en staging                              | Demo Pastas con platos, precios y alarmas inventadas, y la guía                | **Soy recorre la 4.1** antes de seguir                                                                      |
|   5    | TapTapChef y mapeo                                                | Ventas que entran solas, con la cola y el mapeo                                | **Antes:** la consulta de prueba de Joaco. Después: pgTAP de idempotencia, venta tarde y anulada            |
|   6    | Matriz, alarmas con ventas e informe mensual                      | La ingeniería de menú                                                          | Casos 3 a 6; un mes de 80 platos y 20.000 líneas < 300 ms; **Soy recorre la 4.2**                           |
|   7    | Cartas versionadas y carta para imprimir                          | Cartas publicadas e impresas con su versión                                    | pgTAP de versiones inmutables                                                                               |
|   8    | Simulador, decisiones y objetivos                                 | El ciclo completo: medir → decidir → evaluar                                   | Caso 17; **Soy recorre la 4.3**                                                                             |

- **La etapa 4.1 no espera a TapTapChef:** los Prompts 1 a 4 no necesitan ventas.
- **Los datos reales** (políticas, canales, comisiones, IIBB) los carga Soy en Configuración, **después** de su prueba en staging y antes de conectar TapTapChef.

---

## 10. Riesgos

- **Platos sin receta publicada o con el costo `incomplete`:** quedan sin margen y con la alarma `SIN_RECETA`. Si son muchos, el Inicio se llena de alarmas.
  - **Mitigación:** el Inicio las agrupa en una sola fila («N platos sin costo confiable») y el tope de 5 rojas por persona.
- **`core.hide_costs` oculta por nombre de columna:** un precio de carta mal nombrado desaparece para Compras en el historial y la bandeja (pregunta P1).
  - **Mitigación:** una prueba pgTAP lista las columnas del módulo y controla qué se oculta.
- **Dos personas proponen precio para el mismo plato al mismo tiempo:** la segunda solicitud se rechaza mientras haya una pendiente para el mismo plato, local y canal.
- **Un `tiponame` nuevo en TapTapChef:** sus ventas quedan sin canal. Se avisa y no se cuentan en la matriz hasta mapearlo.
- **El rate limit con muchos locales:** ver la cuenta del punto 8.
- **El menú lateral no tiene lugar:** el Prompt 2 lo mide antes de agregar el ítem (ADR-0057).
- **La primera receta de cada marca pasa a ser «plato»:** un plato de carta es uno por receta y marca. Si una marca vende la misma receta con dos nombres (por ejemplo, porción chica y grande), son dos platos sobre la misma receta, con su factor en `menu_item_components`.
- **La matriz con pocos datos:** el estado `INSUFICIENTE` evita conclusiones con poco volumen, pero el primer mes de cada local va a tener muchos rubros así.
- **Elasticidad inventada:** el simulador no la estima. La carga el usuario como hipótesis y el resultado dice «Simulación» (Prompt 8).

---

## 11. Decisiones

### Las de Soy (archivo de prompts, 2026-11-23)

1. **Una entrada «Precios y Carta»** con pestañas adentro.
2. **TapTapChef es la fuente de ventas**, por su API.
3. **El precio lo fija la marca**, con excepción por local.
4. **Proponen Director de Marca o Controller; aprueba Dirección General**, siempre otra persona.
5. **No hay rol «encargada de salón»:** lo hace el Gerente.
6. **Avisos por mail y por el sistema.** WhatsApp, después.

Y las **10 mejoras aprobadas:**

1. repreciación en planilla;
2. aviso al dar conforme una factura;
3. prueba en staging;
4. precio y margen en la ficha de receta;
5. carta para imprimir, con nombre de fantasía y descripción;
6. políticas por rubro que carga Soy;
7. CM por cubierto desde la 4.2;
8. control de cada turno;
9. aviso si cambia el nombre en TapTapChef;
10. comisión real por medio de pago.

### Preguntas nuevas (para Joaco; cada una con mi recomendación)

**P1. Cómo se llama el precio de carta en la base.**

- `core.hide_costs` oculta toda columna que **contenga** `cost`, `price`, `margin` o `amount` a quien no ve costos. Si el precio de carta se llama `menu_price`, Compras no lo ve en el historial ni en la bandeja.
- **Recomiendo:** nombrarlo `list_value`, sin esas palabras, y no tocar `hide_costs`, que usa todo el sistema.

**P2. Aprobar un lote plato por plato.**

- Hoy una solicitud de aprobación se aprueba entera (`workflow.decide_approval`).
- **Recomiendo:** una solicitud por plato, unidas por un `batch_id`. «Aprobar todo» decide las N en una sola transacción, y también se puede aprobar o rechazar una por una. No hace falta cambiar el motor de aprobaciones.

**P3. Sin TACC.**

- No existe en el sistema. Sí existen los alérgenos, con `free_verified` (libre, verificado). Son un catálogo por grupo (`catalog.allergens`; el seed tiene «Cereales con gluten»), así que el sistema no sabe por sí solo cuál es el gluten.
- **Recomiendo:**
  - marcar en el catálogo cuál alérgeno es el TACC (una marca en `catalog.allergens`, que se elige una sola vez en Configuración del catálogo);
  - «Sin TACC» = ese alérgeno en `free_verified` en la versión publicada de la receta. No se carga aparte;
  - si una receta no tiene el gluten verificado, la carta no dice «Sin TACC».

**P4. La foto del plato.**

- `recipe_media` no marca una foto principal.
- **Recomiendo:** la primera foto de tipo «producto final» de la versión publicada. Si hace falta elegir otra, se suma una marca de «principal» en el Recetario.

**P5. Los mails del módulo (alarmas e informes).**

- La cola `purchasing.outbound_messages` es de mensajes a proveedores, y su despacho (ADR-0072) solo manda pedidos de lista.
- **Recomiendo:** usar la misma cola y el mismo despacho, sumando los tipos del módulo, con el destinatario sacado del correo del usuario. Una sola cola de mails para todo el sistema, sin una segunda.

**P6. Los datos del local por mes** (costos fijos, cubiertos esperados, utilidad objetivo).

- **Recomiendo:** la tabla `org.restaurant_month_targets`, en la ficha del local, con historia por mes.
- **¿Quién los carga?** Recomiendo el **Controller** (es un dato de gestión, no de estructura), además de quien tiene `org.manage`.

**P7. La segunda aprobación por variación grande.**

- Los precios de compra piden una segunda aprobación de Dirección si suben más del 15 %.
- **Recomiendo:** no repetirla en el precio de carta, porque siempre aprueba Dirección.

**P8. La excepción de precio que propone el Gerente para su local.**

- **Recomiendo** que también la apruebe Dirección General.
- La otra opción es que la apruebe el Director de Marca, que conoce el local. En ese caso, la decisión 4 de Soy cambia para ese caso.

**P9. Dónde va en el menú.**

- **Recomiendo:** en «Gestión y análisis», junto a Costos y Reportes.
- La otra opción es un grupo propio «Rentabilidad», que suma una fila a un menú que ya está al límite.

**P10. Cuándo sale el informe semanal.**

- **Recomiendo:** los lunes a las 8:00 de la Argentina, con los datos de la semana cerrada (lunes a domingo).

**P11. Un plato de carta por receta y marca.**

- **Recomiendo:** un plato de carta pertenece a una marca. Si dos marcas venden la misma receta, son dos platos, cada uno con su nombre de fantasía y su precio.
- **¿Puede una marca tener dos platos sobre la misma receta**, por ejemplo porción chica y grande? Recomiendo que sí, con el factor de porción en el plato.

**P12. El precio por canal.**

- **Recomiendo:** el precio de salón es la base. Un canal sin precio propio usa el de salón con sus costos (regla 7.4). Así, cargar un plato no obliga a cargar 5 precios.

### Respuestas de Joaco (2026-12-01)

Joaco aceptó las 12 recomendaciones:

- **P1:** el precio de carta es `list_value`, sin `price` ni `amount` en el nombre. `core.hide_costs` no se toca.
- **P2:** una solicitud por plato, unidas por `batch_id`. Se aprueban todas juntas o una por una.
- **P3:** se marca una vez en el catálogo cuál alérgeno es el TACC. «Sin TACC» = ese alérgeno verificado como libre en la versión publicada.
- **P4:** la foto del plato es la primera de tipo «producto final» de la versión publicada.
- **P5:** las alarmas y los informes van por la misma cola de mails y el mismo despacho de ADR-0072.
- **P6:** `org.restaurant_month_targets`, en la ficha del local. La cargan el Controller y quien tiene `org.manage`.
- **P7:** sin segunda aprobación por variación en el precio de carta.
- **P8:** la excepción de precio del Gerente también la aprueba Dirección General.
- **P9:** «Precios y Carta» va en el grupo «Gestión y análisis».
- **P10:** el informe semanal sale los lunes a las 8:00 de la Argentina, con la semana cerrada.
- **P11:** un plato de carta pertenece a una marca, y una marca puede tener dos platos sobre la misma receta, con su factor de porción.
- **P12:** el precio de salón es la base. Un canal sin precio propio usa el de salón con sus costos.

### Las que siguen abiertas (del archivo de prompts)

**Para Soy** (los carga él en Configuración, antes de conectar datos reales):

1. el IIBB de cada local;
2. la comisión promedio de los medios de pago;
3. las comisiones reales y el packaging de PedidosYa, Rappi y el delivery propio;
4. qué canales usa cada local;
5. el redondeo: a $ 100 («00») o a $ 50 («50»).

**Para Joaco** (antes del Prompt 5):

1. el rate limit de la credencial y el ID de tienda de cada local;
2. cómo vienen en `ventas` los combos, el menú ejecutivo, los modificadores y los descuentos;
3. si `tiponame` distingue take away de delivery, y cómo llegan los pedidos de PedidosYa y Rappi.
