# Cocina y Producción: plan de las etapas C1 y C2 (Prompt 0)

- **Fecha:** 2026-12-28
- **Estado:** plan aprobado por Joaco. No hay código todavía. El Prompt 1 se aprueba aparte.
- **Pedido y alcance:** [prompts](../prompts/2026-12-09-cocina-y-produccion.md), [decisiones de Soy](cocina-y-produccion.md), [boceto](../prompts/2026-12-04-boceto-cocina/) y [planillas en papel](../prompts/2026-12-09-planillas-papel-cocina/).
- **Decisiones:** [ADR-0100](../decisiones/0100-cocina-y-produccion.md) (módulo), [ADR-0101](../decisiones/0101-ingreso-con-pin-en-la-tablet.md) (PIN), [ADR-0102](../decisiones/0102-avisos-push-al-celular.md) (avisos) y [ADR-0103](../decisiones/0103-etiquetas-impresas-desde-el-navegador.md) (etiquetas).

## Objetivo

Que cada control de seguridad de la cocina quede registrado con nombre y hora, que lo grave avise en el momento y que ningún lote se guarde sin sus controles y su etiqueta.

## Orden de entrega

| Prompt | Qué                                                                   | Rama                         |
| ------ | --------------------------------------------------------------------- | ---------------------------- |
| 1      | Roles, permisos, partidas por local, turnos, umbrales, vida útil, PIN | `feat/cocina-base`           |
| 2      | Checklists, temperaturas, lotes, enfriado y alertas, en la base       | `feat/cocina-seguridad-base` |
| 3      | Pantallas de tablet, celular y computadora                            | `feat/cocina-pantallas`      |
| 4      | Prueba de Soy en staging, con datos cargados                          | `chore/cocina-staging`       |

Los avisos push se construyen así: la suscripción y la cola en el Prompt 2, y el botón «Activar avisos» y el service worker en el Prompt 3.

## Tablas (esquema `production`)

| Prompt | Tablas                                                                                                                                                                                                |
| ------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1      | `restaurant_stations`, `restaurant_shifts`, `safety_settings` (con vigencia y marca «a validar»), `devices`, `user_pins`, `device_sessions`                                                           |
| 2      | `checklist_templates`, `checklist_template_items`, `checklist_runs`, `checklist_answers`, `batches`, `temperature_readings`, `cooling_logs`, `labels`, `alerts`, `alert_events`, `push_subscriptions` |

- **Recetas (Prompt 1):** dos datos nuevos en la versión de la receta, `shelf_life_hours` (vida útil) y `food_safety_category` (ave, carne picada, cerdo, pescado, huevo, relleno, vegetal u otro). El segundo no estaba en el prompt: el punto de control de la receta es texto libre y no alcanza para saber si el mínimo es 74, 71 o 63 °C.
- **Número de lote:** `catalog.code_series` con el prefijo `LOTE-<código del local>-`, como hace `purchasing.next_order_number` con las órdenes de compra. Se ve `L-000124` y es único por local. La tabla no cambia.
- **Partidas:** se suman las que faltan a `catalog.kitchen_stations` (fría, caliente, parrilla, pastas, pastelería, plonge y depósito). Las que ya hay, como Salsas, no se borran. Lo nuevo es la habilitación por local.
- **Solo inserción:** lecturas, respuestas, etiquetas y eventos de alertas. Una corrección es un registro nuevo que anula al anterior. La hora la pone la base.
- **Día de cocina:** una sola función lo calcula con la zona horaria del local. La noche del 4 termina el 5 a las 02:00 y sigue siendo del 4.
- **Horarios:** la apertura vence 15 minutos antes del servicio (11:45 y 18:45) y el cierre, una hora después (17:00 y 03:00).

## Permisos

| Permiso                       | Usuario de carga | Cocinero | Jefe de Cocina | Chef | Gerente | Auditor de procesos |
| ----------------------------- | ---------------- | -------- | -------------- | ---- | ------- | ------------------- |
| `production.view` (historial) | —                | —        | Sí             | Sí   | Sí      | Sí                  |
| `production.record`           | Sí               | Sí       | Sí             | Sí   | —       | —                   |
| `production.print_labels`     | Sí               | Sí       | Sí             | Sí   | —       | —                   |
| `production.resolve_alerts`   | —                | —        | Sí             | Sí   | —       | —                   |
| `production.toggle_items`     | —                | —        | Sí             | Sí   | —       | —                   |
| `production.manage_templates` | —                | —        | —              | Sí   | —       | —                   |
| `production.manage_settings`  | —                | —        | —              | Sí   | —       | —                   |
| `production.manage_devices`   | —                | —        | Sí             | —    | Sí      | —                   |

- Roles nuevos: `data_entry` (Usuario de carga) y `process_auditor` (Auditor de procesos). `cook` sigue igual y suma la carga.
- `toggle_items` (el jefe apaga ítems sin editar plantillas) y `manage_devices` (registrar tablets y borrar un PIN) se suman a la lista del prompt.
- Quien carga ve en la tablet lo pendiente de su partida, sin historial ni costos.
- Dirección General y Director de Marca reciben `production.view`. `superadmin`, como en los demás módulos.

## Pantallas (Prompt 3)

| Dónde                 | Pantalla                               | Pregunta que responde                 |
| --------------------- | -------------------------------------- | ------------------------------------- |
| Tablet (1280 × 800)   | Inicio de la partida                   | ¿Qué me falta en este turno?          |
| Tablet                | Cambiar de persona                     | ¿Quién está cargando?                 |
| Tablet                | Checklist (general y de la partida)    | ¿Está todo en condiciones para abrir? |
| Tablet                | Temperatura                            | ¿Este valor está bien?                |
| Tablet                | Enfriados en curso                     | ¿Qué lectura vence ahora?             |
| Tablet                | Terminar lote y etiqueta               | ¿Qué le falta al lote para terminar?  |
| Celular (jefe y chef) | Pendientes, con «Resolver»             | ¿Qué está mal ahora?                  |
| Computadora           | Configuración (umbrales y plantillas)  | ¿Con qué reglas se controla?          |
| Computadora           | Historial por local, partida y fecha   | ¿Qué pasó tal día?                    |
| Ficha del local       | Partidas, turnos y tablets registradas | ¿Cómo está armada la cocina?          |

Más la planilla de papel del día, imprimible, con la versión de la plantilla.

Ajustes al boceto:

- **Checklist:** los ítems generales (gas, lavamanos, uniforme) pasan a un checklist propio, uno por turno, a cargo del jefe de cocina y desde cualquier tablet. El de la partida queda con los suyos, como en las planillas en papel.
- **Botones de respuesta:** están dibujados de 44 px y suben a 56 px, el mínimo que pide Soy. Si 13 ítems no entran, la lista se desplaza dentro de su tarjeta.

## Pruebas

- **pgTAP desde la 507:** RLS por rol y local, PIN y bloqueo, sesión de cocina fuera de su local o módulo (rechazada), numeración, solo inserción, auditoría, los bordes 01:59, 02:00 y 03:00 y el fin de mes, y los casos de la sección 13 del [documento original](cocina-y-produccion-original.md) que aplican a C2. Las funciones nuevas van en la lista de la pgTAP 050 y los permisos del menú, en la 463.
- **Playwright con axe:** tablet, celular y las 4 medidas de computadora, con un rol que carga y otro que solo lee. Los specs van en `tests/e2e/tandas.json` y las pantallas principales en `tests/e2e/velocidad.spec.ts`.
- **Prompt 4:** staging con una semana de datos, con un crítico, un enfriado fuera de tiempo y un lote sin etiqueta, más la guía para Soy.

## Riesgos

- El PIN toca `core.current_session_ok`, que usan todos los permisos. El Prompt 1 pide la revisión de `security-auditor` y correr todas las pgTAP de permisos.
- Todo lo de la tablet pasa por una función intermedia: hay que medirlo contra el tope de 1 s.
- Cada subreceta ya publicada necesita una versión nueva aprobada para poder imprimir su etiqueta. Hay que cargarlas antes del piloto.
- Cada persona necesita un mail para la invitación, también quien solo carga.
- La Edge Function nueva se suma a `deploy-staging.yml` en el mismo PR que la crea.
- Los permisos nuevos obligan a volver a correr `test-superadmin.sql` en staging.
- Las temperaturas están «a validar»: no se usan en producción hasta que las confirme un bromatólogo.

## Preguntas para Soy

No frenan el Prompt 1. Las dos se cierran antes del Prompt 2.

1. **Enfriado fuera de rango.** El prompt dice que dispara una alerta, pero no si el lote puede terminar con etiqueta.
   - Si a las 2 h está en más de 21 °C: ¿se recalienta una vez y se reinicia el enfriado, o se descarta?
   - ¿El jefe de cocina puede liberar un lote fuera de rango?
   - Si la lectura de las 6 h se tomó tarde pero dio bien, ¿lleva etiqueta? El boceto dice que sí.
   - Como referencia, varias guías sanitarias de Estados Unidos permiten recalentar una sola vez si falla a las 2 h, y descartan si falla a las 6 h. Lo valida el bromatólogo.
2. **Cantidad de ítems.** La mejora 6 habla de unos 15 críticos y las planillas tienen 26 (13 generales, 7 por partida y 6 de cierre). Se cargan los 26 salvo que digas otra cosa.
