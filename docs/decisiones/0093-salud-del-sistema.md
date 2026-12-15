# ADR-0093: «Salud del sistema», para enterarse cuando una tarea automática deja de andar

- **Fecha:** 2026-12-13
- **Estado:** aceptada por Joaco (plan aprobado el 2026-12-13).
- **Pedido:** Prompt 5.2 de las mejoras del sistema (`docs/prompts/2026-12-09-mejoras-del-sistema.md`), aprobado por Soy el 2026-12-09. El aviso de errores (5.1, Sentry) va en un PR aparte, con su propia ADR.

## El problema

El sistema trabaja solo: trae las ventas del POS, recalcula costos, calcula la matriz de la carta, manda informes y mails. Son 20 trabajos de `pg_cron`. Si uno deja de correr, **nadie se entera hasta que alguien avisa**: un costo viejo, un informe que no llegó, ventas que no entran.

## Qué averiguamos

1. `cron.job_run_details` dice si el cron corrió, pero **`grupo-lf-limpiar-corridas` lo borra a los 7 días**. Un informe mensual quedaría para siempre en «Sin datos».
2. Que el cron haya corrido no dice que el trabajo se hizo. Las ventas y los mails se disparan con `net.http_post`, que no espera la respuesta: la función (`sync-sales`, `dispatch-messages`) puede estar caída y el cron sigue en verde.
3. La API (PostgREST) solo abre los esquemas de la lista de `config.toml`; `reporting` no está.

## Decisión

**Dos tablas en un esquema nuevo `ops`, una sola regla y una función de lectura.**

| Pieza                       | Qué hace                                                                                                                                                                                    |
| --------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `ops.scheduled_tasks`       | El registro: cada tarea, cada cuánto corre y cuánta tolerancia tiene. Una prueba de la base falla si existe un trabajo de `pg_cron` sin anotar.                                             |
| `ops.task_health`           | La última vez que anduvo bien, la última que falló y lo que quedó sin hacer. **Se guarda acá y no se pierde** cuando el cron borra sus corridas.                                            |
| `ops.refresh_task_health()` | Cada 5 minutos. Lee el cron y, para ventas y mails, lo que de verdad pasó (consultas al POS terminadas; mails listos que no salen). Avisa **una sola vez** cuando una tarea pasa a crítica. |
| `ops.task_state(...)`       | **La única regla del estado.** Ninguna pantalla la repite.                                                                                                                                  |
| `core.system_health()`      | Lo que lee la pantalla. Pide el permiso nuevo `ops.view_health` (Superadministrador y Dirección).                                                                                           |

**La regla** (`ops.task_state`, con el ciclo y la tolerancia de cada tarea):

| Estado    | Cuándo                                                                              |
| --------- | ----------------------------------------------------------------------------------- |
| Sin datos | Nunca anduvo bien ni falló. **Nunca «Al día» sin datos.**                           |
| Crítico   | La última corrida falló, o pasaron más de 2 ciclos más la tolerancia sin una buena. |
| Atención  | Pasó más de 1 ciclo más la tolerancia.                                              |
| Al día    | Dentro de su plazo.                                                                 |

Los mails listos que no salen cuentan igual, desde que empezaron a esperar.

**El aviso:** cuando una tarea pasa a «Crítico», llega a la campana y por mail a quienes tienen `ops.view_health` para todo el grupo. Una sola vez: queda marcada (`critical_notified_at`) hasta que se recupera; si se vuelve a atrasar, avisa de nuevo. Los mails salen por el despacho de siempre (ADR-0072), con el tipo nuevo `system_health_notices`.

### Lo que decidimos distinto del prompt

- **La función de lectura vive en `core`, no en `reporting`**, porque la API no abre `reporting` (punto 3). Es la misma idea: la pantalla nunca lee `cron.*` ni las tablas de `ops`.
- **Las tablas de `ops` no llevan `group_id` ni auditoría fila por fila.** El cron es de toda la base, no de un grupo, y `task_health` se actualiza cada 5 minutos: serían miles de filas de auditoría por día. Nadie las escribe desde la app: no tienen permisos para `authenticated` y la RLS está activa sin políticas. El registro cambia solo con migraciones, que quedan en git.
- **Ventas y mails se miden por lo que hacen**, no solo por el cron:
  - ventas: la última consulta al POS que terminó bien o mal (`sales.pos_sync_requests`); el ciclo es de un día porque la corrida de la noche es diaria;
  - mails: el cron del despacho más el mail listo que espera más de 2 ciclos. Que no haya mails para mandar no es una falla.
- **Un trabajo de `pg_cron` que nadie anotó** se ve en la pantalla, en gris y sin plazo, y una prueba de la base falla hasta que se anote.

## Limitaciones

- La pantalla se actualiza cada 5 minutos, así que las tareas «de cada minuto» llevan 10 minutos de tolerancia.
- Un mail que falla definitivamente (`failed`) no cuenta como «sin salir»: ese error se ve en cada pedido (ADR-0072). Lo que se vigila acá es que el despacho **ande**.
- Las tareas mensuales muestran «Sin datos» hasta su primera corrida en un ambiente nuevo: es lo correcto (no hay dato), no una falla.
- `ops.refresh_task_health()` se vigila a sí misma en la pantalla, pero si deja de correr no puede avisar: lo ve quien mire la pantalla.

- **Un solo grupo por ahora.** `ops.view_health` es un permiso de toda la plataforma (se marcó sensible) y la pantalla muestra todas las tareas, con el último mensaje de error recortado a 300 caracteres. Mientras haya un solo grupo no hay cruce de datos; si se suma otro, hay que filtrar por grupo o dejar el permiso solo al Superadministrador. El mail de aviso no lleva el mensaje de error, solo manda a la pantalla.
- Una tarea anotada cuyo trabajo se borró de `pg_cron` se ve «Crítica» en la pantalla pero no avisa; una prueba de la base frena ese caso.
- Mails esperando en un ambiente donde el despacho nunca anduvo quedan en «Sin datos», no en «Crítico»: no hay dato para afirmar otra cosa.

## Pruebas

pgTAP `499_system_health` (la regla, los permisos, que lo guardado sobreviva a la limpieza del cron, que el aviso salga una sola vez y que ningún trabajo quede sin anotar), Vitest `system-health` y Playwright `salud-del-sistema` (con dos tareas de prueba del seed: una atrasada a propósito y una que nunca corrió).
