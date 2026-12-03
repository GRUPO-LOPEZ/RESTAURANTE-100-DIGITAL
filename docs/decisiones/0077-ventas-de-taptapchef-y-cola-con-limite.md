# ADR-0077: Ventas de TapTapChef, cola con límite de consultas (parte A)

- **Fecha:** 2026-12-03
- **Estado:** plan aprobado por Joaco (2026-12-03).
- **Pedido:** Fase 4, Prompt 5 (`docs/prompts/2026-11-23-precios-y-carta-modulo-3.md`), con la API documentada en `docs/fases/fase-4-taptapchef-api.md`. Sigue a ADR-0072 (despacho de mails), ADR-0074, ADR-0075 y ADR-0076.
- **Migraciones:**
  - `20261226110000_sales_kinds.sql`: los tipos de aviso nuevos, aparte porque los valores de un enum no se pueden usar en la misma transacción en que se crean;
  - `20261226120000_sales_base.sql`.
- **Edge Function:** `supabase/functions/sync-sales/` (`index.ts`, `source.ts` y `file.ts`). `guard.ts` pasa a `supabase/functions/_shared/`, compartido con `dispatch-messages`.
- **Pruebas:**
  - pgTAP 440 (cola y sincronización) y 441 (permisos y pantalla), más la 050, la 040 y la 425 actualizadas;
  - Vitest `tests/unit/sync-sales.test.ts` y `tests/unit/sales.test.ts`;
  - Playwright `tests/e2e/ventas.spec.ts`.

## Contexto

El Prompt 5 pide traer las ventas de TapTapChef. Los pedidos son:

- una cola única que respete el límite de consultas de la credencial;
- guardar lo crudo y normalizarlo;
- mapear los productos a los platos;
- dos alarmas: MAPEO_FALTANTE y DATO_VENCIDO.

Solo está documentada la tabla `tickets`. Falta la estructura de `turnos`, `ventas`, `fiscales`, `productosweb` y `cobros`: para eso hay que consultar la API con la clave de producción. Esa consulta la hace Joaco; Claude Code nunca toca esa clave ni producción.

## Decisiones de Joaco (2026-12-03)

1. **Partir en 5A y 5B.**
   - **5A (este ADR)** es todo lo que no depende de la estructura:
     - las tiendas;
     - la cola;
     - la función;
     - lo crudo de todas las tablas;
     - los tickets normalizados;
     - las equivalencias de canal;
     - el aviso de dato vencido;
     - la pestaña Ventas.
   - **5B** llega cuando Joaco pase la estructura:
     - normaliza `turnos`, `ventas`, `fiscales` y `productosweb` **desde lo guardado**, sin volver a pedir;
     - suma el mapeo de platos, MAPEO_FALTANTE y la cobertura.
2. **Lo importado no se audita fila por fila.** Serían miles de filas por noche, cada una copiada en `audit`.
   - La traza es lo crudo, que es solo de inserción e inalterable, y la consulta que lo trajo. Cada ticket apunta a su crudo.
   - La configuración sí se audita: tiendas, equivalencias y ajustes.
   - Es una excepción documentada a «auditoría en cada tabla de negocio».
3. **Se piden todas las tablas desde ahora** y se guardan crudas. Así 5B ya tiene historia para reprocesar.
4. **DATO_VENCIDO es un aviso, no una alarma de la carta.**
   - Un local está vencido cuando pasan las horas configuradas (24 por defecto) **sin ningún ticket nuevo**, aunque TapTapChef responda bien con la lista vacía (decisión de Joaco del 2026-12-03). Se mide por cuándo llegó el ticket a la base (`pos_tickets.created_at`), no por la respuesta.
   - La campana y un mail van a Dirección y al Controller, una vez. Se vuelve a avisar si el local se vence otra vez después de recuperarse: se rearma solo cuando entra un ticket nuevo.
   - El local queda con el estado «Vencido» en la pestaña Ventas.
   - Las alarmas sin plato (`menu.alerts` sin `menu_item_id`) quedan para 5B, junto con MAPEO_FALTANTE. Hacerlo ahora tocaba unas 18 consultas del Prompt 3.

## Decisiones de diseño

- **El ID de tienda se carga en la pestaña Ventas,** no en la ficha del local.
  - Lo cambia **solo Dirección** (decisión de Joaco del 2026-12-03), con el permiso nuevo `sales.manage_stores` (sensible), que tienen Dirección General y el superadmin para todo el grupo. Gerente y Director de Marca lo ven, pero no lo cambian: un ID equivocado trae las ventas de otro local.
  - Se evita reescribir `org.save_restaurant_sheet`, que tiene control de concurrencia por sello.
  - Además, queda al lado del estado de la sincronización, que es donde se necesita.
- **Permisos:**
  - `sales.view` (módulo «Ventas»): Dirección General, Director de Marca, Gerente, Chef Ejecutivo, Controller, Auditor y superadmin (regla G2);
  - la sincronización y las equivalencias las cambia quien tiene `menu.manage_policies` (Dirección y Controller);
  - el ID de tienda, quien tiene `sales.manage_stores` en el grupo (Dirección).
- **La base decide qué y cuándo; la función solo hace la consulta.**
  - Hay **un reloj por credencial** (`sales.sync_clocks`, una fila por fuente: `taptapchef` y `file`), porque el límite es de la credencial del integrador y no del grupo. Las ventas de prueba no gastan el turno de TapTapChef.
  - `sales.next_sync_request()` toma el reloj de cada fuente con `for update`.
  - Si no pasó el intervalo desde `last_request_at` (el mayor de los grupos con consultas en cola), devuelve cuánto esperar.
  - Si pasó, marca la consulta «pedida» y pone el reloj en ahora **antes** de llamar. Así, un rechazo por límite también reinicia la espera (punto 3 de la API).
  - Un solo consumidor por credencial: aunque el disparador de cada minuto arranque una función nueva mientras la anterior sigue, no salen dos consultas dentro del intervalo.
- **Resultados (`sales.record_sync_result`):**

  | Resultado                        | Qué hace                                                                      |
  | -------------------------------- | ----------------------------------------------------------------------------- |
  | `ok`                             | Guarda lo crudo y normaliza los tickets                                       |
  | `rate_limited`                   | Vuelve a la cola, sin contar como falla                                       |
  | `unauthorized` o `no_credential` | Falla sin reintento y avisa (campana y mail), una vez cada 20 horas por local |
  | Otro error                       | Reintenta a los 5 min, 30 min y 2 h; al cuarto, falla y avisa                 |

  Antes de tomar de la cola, `sales.tidy_queue()` la ordena: lo que quedó «pedido» más de 10 minutos (la función se cortó) vuelve a la cola, y lo pendiente de una tienda dada de baja o pausada, o de un local cerrado, queda fallado con el motivo, sin pedirse.

- **Tickets:** uno por tienda e id externo (`ticketid`). Pedir la misma fecha dos veces no duplica (caso 16); si un ticket cambió, se actualiza. El que llega tarde entra con su fecha de venta (`ticketdate`).
- **Canal:** sale de la equivalencia (`pos_channel_map`). Un tipo de venta nuevo entra sin canal y avisa una vez. Nunca crea un canal.
- **Trabajos programados** (pg_cron):

  | Trabajo                    | Cuándo                          | Qué hace                                                                                                           |
  | -------------------------- | ------------------------------- | ------------------------------------------------------------------------------------------------------------------ |
  | `grupo-lf-ventas-noche`    | 6:00 UTC (3:00 en la Argentina) | 9 consultas por local: turnos, tickets, ventas y fiscales de hoy y de ayer, y productosweb                         |
  | `grupo-lf-ventas-dia`      | Cada hora                       | Tickets y ventas de hoy, cada 2, 4 o 6 horas según la configuración, fuera de 2 a 7. También controla los vencidos |
  | `grupo-lf-ventas-disparar` | Cada minuto                     | Llama a la función si hay algo en cola                                                                             |

- **Mails:** los avisos van por el despacho de ADR-0072, con el `source_table` nuevo `sales_notices`. Se cancelan a las 48 horas o si la cuenta ya no está activa, como los mails de la carta.
- **La fuente es intercambiable.** `SalesSource` tiene dos implementaciones:
  - TapTapChef;
  - «archivo»: ventas inventadas y siempre iguales para la misma tienda y fecha, para las pruebas y staging.

  Cambiar de POS es sumar otra implementación, sin tocar la cola ni la base.

- **Guardado de la pestaña:** `sales.save_sync_settings` revisa todos los permisos antes de cambiar nada, con `core.deny`, que deja el rechazo en seguridad. Un dato inválido rechaza el lote entero.

## Secretos y ambientes

| Dónde                                       | Nombre                  | Para qué                                               | Quién lo carga            |
| ------------------------------------------- | ----------------------- | ------------------------------------------------------ | ------------------------- |
| Vault de cada ambiente                      | `sales_sync_url`        | La dirección de la función `sync-sales`                | Soy (como `dispatch_url`) |
| Vault de cada ambiente                      | `sales_sync_secret`     | La clave que manda el disparador (32 caracteres o más) | Soy                       |
| Secretos de la función                      | `SYNC_SECRET`           | La misma clave, del lado de la función                 | Soy                       |
| Secretos de la función, **solo producción** | `TAPTAPCHEF_API_SECRET` | La clave del integrador (`x-api-secret`)               | Soy                       |

- Sin los dos de Vault, el disparador no hace nada; la pestaña muestra lo que hay en cola.
- Sin `TAPTAPCHEF_API_SECRET`, toda consulta a TapTapChef falla con «Sin credencial del POS cargada» y avisa, sin llamar a nada.
- `sales_sync_secret` es **distinta en cada ambiente** y distinta de `dispatch_secret` (ADR-0072): si una se filtra, no sirve para disparar la otra función.
- La clave nunca va al repositorio, al navegador, a staging, a los errores guardados ni al chat. Los errores pasan por `safeError` y la fuente reemplaza la clave por «[oculto]» antes de cortar el mensaje. Una respuesta buena que trajera la clave no se guarda, y la consulta no sigue redirecciones (la clave no viaja a otro servidor).
- Con `TAPTAPCHEF_API_SECRET` cargada, la función no ofrece la fuente «archivo».
- **Staging nunca llama a la API real:** no tiene la clave, y su prueba usa tiendas «archivo». Una tienda que se cargue en staging desde la pantalla es de TapTapChef, así que falla con «Sin credencial» y avisa. Es lo esperado.
- En la máquina local vale la clave de prueba `solo-para-desarrollo-local`, solo con la base local (`kong:8000`).

## Riesgos

- **Los nombres de los campos de `tickets`** salen del ejemplo de la documentación. Si la consulta real de Joaco muestra otros, se ajusta en 5B y se reprocesa desde lo crudo (`sales.reprocess_raw`).
- **El límite real de la credencial y los ID de tienda** los confirma Joaco con TapTapChef. Hasta entonces, 60 s por defecto.
- **Duración de la función:** se corta a los 50 s; lo que queda sigue en el minuto siguiente. Con 60 s hace 1 consulta por disparo, y con 10 s, unas 5. Con 4 locales, la noche lleva 36 minutos a 60 s y 6 minutos a 10 s.
- **Permisos de pg_net:** los da Supabase y no se pueden quitar (riesgo aceptado en ADR-0072). Solo los dos disparadores llaman a la red (pgTAP 425), y ningún rol de la API los ejecuta (pgTAP 440).
