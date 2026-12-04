# ADR-0079: Ventas ordenadas, tope diario y mapeo de platos (parte B)

- **Fecha:** 2026-12-04
- **Estado:** plan aprobado por Joaco (2026-12-04).
- **Pedido:** Fase 4, Prompt 5 (`docs/prompts/2026-11-23-precios-y-carta-modulo-3.md:323-355`), parte B. Sigue a ADR-0077 (parte A), con la estructura real de `docs/fases/fase-4-taptapchef-estructura.md`.
- **Migraciones:**
  - `20261228110000_sales_mapping_kinds.sql`: el aviso nuevo `sales_mapping_missing` (aparte, porque un valor de enum no se usa en la misma transacción en que se crea);
  - `20261228120000_sales_mapping.sql`: todo lo demás.
- **Pruebas:**
  - pgTAP 442 (ordenar lo crudo, notas de crédito, turnos, tope y prioridad) y 443 (mapeo, permisos, cobertura, avisos), más la 440 y la 050 actualizadas;
  - Vitest `tests/unit/sync-sales.test.ts`, `tests/unit/sales.test.ts` y `tests/unit/table-labels.test.ts`;
  - Playwright `tests/e2e/mapeo.spec.ts` y `tests/e2e/ventas.spec.ts`.

## Contexto

La parte A trae todas las tablas de TapTapChef y las guarda crudas, pero solo ordena los tickets. El 2026-12-04 se supo:

- la estructura real de `turnos`, `ventas`, `fiscales`, `productosweb` y `cobros`;
- el límite de la clave: **10 s entre consultas y 50 por día**;
- qué local es cada tienda (`ragu`, `italica`, `nonos`).

Con 3 locales, la parte A hacía 57 consultas por día: pasaba el tope. Además, `productosweb` llega bajo la clave `productos`, y la parte A la contaba en 0.

## Decisiones de Joaco (2026-12-04)

1. **MAPEO_FALTANTE es un aviso aparte**, no una alarma de la carta (las alarmas del Prompt 3 exigen un plato).
   - Campana y un mail por día al Gerente que mapea en ese local (`sales.map_items`), si ayer se vendió algo sin plato.
   - Además, el panel «Sin mapear en TapTapChef» de Platos y la tarjeta de cobertura.
2. **Solo de noche por defecto.** La noche pide lo de ayer. La consulta de día queda como opción en Ventas (cada 2, 4 o 6 horas) y siempre dentro del tope.
3. **La cobertura es la quinta tarjeta** del Inicio de Precios y Carta.

## Decisiones de diseño

- **Permiso nuevo `sales.map_items`** (módulo Ventas): Gerente en su local, Dirección General, Controller y superadmin.
- **Tope diario en la base.** `sync_clocks.daily_limit` (50 para TapTapChef, vacío para «archivo»).
  - `sales.next_sync_request()` cuenta las consultas de las **últimas 24 horas** en `sales.pos_request_log` (una fila por consulta que salió). Con el tope lleno, devuelve cuánto esperar hasta que salga la más vieja.
  - La ventana móvil cumple con cualquier hora de reinicio de TapTapChef y cuenta también las rechazadas, así que es segura sin saber cómo cuenta TapTapChef.
  - El registro guarda dos días y se poda solo.
- **Prioridad en la cola** (`pos_sync_requests.priority`): 1 la noche, 2 un turno que se vuelve a pedir, 3 el día. Lo de día solo sale si sobra más que la **reserva de la noche** (`sales.night_reserve`): 5 consultas por tienda activa, más 5 para los turnos que se vuelven a pedir, y nunca menos de 10 (20 con 3 locales). Así la noche entera entra aunque el día haya consultado.
- **Rechazo por límite (`rate_limited`):** vuelve a la cola sin contar como falla, pero espera **15 minutos**. Si TapTapChef cuenta distinto y corta antes, no se gastan las consultas que quedan insistiendo.
- **Moneda:** los importes de productos, renglones, comprobantes y turnos llevan su moneda (`currency`, por ahora solo pesos), como los tickets.
- **Un renglón se anula una sola vez:** índice único en `voids_id`, y las notas de crédito de una tienda se aplican de a una (bloqueo de la tienda).
- **La noche hace 5 consultas por local:** turnos, tickets, ventas y fiscales de ayer, más los productos. Con 3 locales son 15 de 50. Lo subido después de medianoche entra con la fecha de hoy y se pide la noche siguiente.
- **`day_every_hours` pasa a 0** (solo de noche), también en la fila que ya existe, con motivo.
- **Cobros no se piden.** No los usa la 5B ni el Prompt 6.
- **Lo importado sigue la excepción de ADR-0077:** RLS y `reject_truncate`, sin auditoría fila por fila; la traza es lo crudo. El mapeo es configuración y **sí se audita**.

| Tabla              | Qué guarda                                                                                               | Única por                 |
| ------------------ | -------------------------------------------------------------------------------------------------------- | ------------------------- |
| `pos_products`     | Producto: código, nombre, rubro, precios, habilitado, nombre anterior y fecha del cambio                 | tienda y código           |
| `pos_ticket_lines` | Renglón de venta, **solo de inserción**. Un precio negativo es un ajuste (descuento)                     | tienda y `bodyid`         |
| `pos_fiscal_docs`  | Comprobante. **El CUIT y la razón social del cliente no se ordenan:** quedan solo en lo crudo            | tienda, número y tipo     |
| `pos_shifts`       | Turno: el total del informe, el de sus tickets y el control (ok, re-pedido, no cierra)                   | tienda y `turnoid`        |
| `pos_mappings`     | Producto → plato, con el nombre de TapTapChef confirmado. Un activo por producto. Con auditoría y motivo | producto (si está activo) |

- **Notas de crédito (caso 12).** Un comprobante `NC…` que cubre su ticket entero inserta renglones que anulan los originales (`voids_id`), sin tocarlos. Uno parcial inserta un ajuste en el producto `__NC__`. Si el ticket todavía no llegó, la nota espera y se aplica cuando llega.
- **Turnos.** `sales.check_shifts()` compara el informe de cada turno con la suma de sus tickets (tolerancia de 1 peso). Si no cierra, se vuelven a pedir tickets y ventas **una sola vez** (prioridad 2); si sigue sin cerrar, Ventas muestra «N turnos no cierran».
- **Idempotencia (caso 16).** Pedir lo mismo dos veces no duplica renglones, turnos, productos ni comprobantes.
- **Mapeo por local.** Los platos son de la marca, pero cada local mapea sus productos (`menu.sold_in`). Las sugerencias (hasta 3) son primero el plato al que ya está mapeado el mismo código en otro local de la marca, y después los parecidos por nombre (`similarity` mayor a 0,45).
- **`sales.create_item_from_product`** crea el plato con `menu.create_menu_item_with_price` y lo mapea en la misma transacción. Pide `menu.manage_items` y `sales.map_items`.
- **Cobertura (`sales.coverage`)**: venta mapeada sobre venta total de los últimos 7 días cerrados. Al día desde el 98 %, Atención desde el 90 %, Crítico por debajo, y «Sin ventas todavía» si no hay ventas (nunca 100 %). Cada rubro con un producto sin mapear queda **bloqueado** (caso 15): el Prompt 6 no arma su matriz.
- **Cambio de nombre.** Si TapTapChef renombra un producto mapeado, `menu.alert_findings` abre `pos_name_changed` (Atención) sobre el plato. Se resuelve cuando el Gerente confirma «Sigue siendo este plato» en la ficha.
- **Trabajos programados:** `grupo-lf-ventas-mapeo` a las 10:00 UTC (7:00 en la Argentina) corre `sales.check_unmapped()`; `grupo-lf-ventas-dia` suma el control de turnos.

## Excepciones aceptadas (revisiones del 2026-12-04)

- **Cinco indicadores en el Inicio** de Precios y Carta (la regla general es una fila de 4): decisión 3 de Joaco. Se midió sin scroll en las 4 medidas.
- **El motivo de un plato creado desde TapTapChef** se arma solo («Plato nuevo «X» desde TapTapChef»), como en el alta normal de platos: el alta es un modal corto y el mapeo es su consecuencia directa.
- **La sugerencia «así está en otro local de la marca»** puede mostrar el plato al que se mapeó un código en un local que la persona no ve. Muestra solo un plato de la carta de su propia marca, sin montos.
- **El uso del tope en Ventas** (`daily_used`) cuenta las consultas de todos los grupos, porque la clave de TapTapChef es una sola. Con un solo grupo da lo mismo; se revisa si llega un segundo grupo.
- **La tarjeta de cobertura cuenta 7 días** («N productos sin plato en 7 días») y el panel «Sin mapear» muestra **30 días**, porque un producto que se vendió hace 3 semanas también hay que mapearlo. Los dos lo dicen en su texto. El panel trae los 200 que más vendieron y avisa si hay más.

## Riesgos y preguntas abiertas

- **`price2`** se guarda pero no se usa hasta que TapTapChef diga qué es.
- **Cómo cuenta TapTapChef las 50:** hora de reinicio, si cuenta las rechazadas y si el tope es por clave o por tienda. La ventana de 24 h es segura en cualquier caso; si el tope fuera por tienda, se puede aflojar.
- **Las consultas de prueba de Joaco también gastan las 50 del día.**
- **Staging** carga ventas inventadas (`supabase/staging/demo-sales.sql`) con las mismas funciones de la sincronización. Nunca llama a TapTapChef.

## Menores de la revisión que quedan para después

- Los estados de turno (`check_status`) y de nota aplicada (`apply_result`) son texto con `check`, no enum.
- `pos_mappings` no obliga en la base a que el local sea el del producto ni que el plato sea de su marca: lo controla `save_mappings`, la única que escribe.
- `check_unmapped` mira lo vendido ayer: lo subido después de medianoche avisa recién con el panel, no con el mail.
- Una nota de crédito cuyo ticket nunca llega queda pendiente sin mostrarse; conviene contarlas en Ventas.
- Un producto que no está en la carta web toma el nombre de los renglones: si TapTapChef cambia ese nombre, puede abrir avisos de cambio de nombre de más.
- Reprocesar un crudo viejo de turnos lo vuelve a controlar (no compara `uploaded_at`).
