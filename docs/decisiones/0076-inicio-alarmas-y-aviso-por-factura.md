# ADR-0076: Inicio de la carta, alarmas sin ventas, aviso por factura e informe semanal

- **Fecha:** 2026-12-02
- **Estado:** plan aprobado por Joaco (2026-12-02).
- **Pedido:** Fase 4, Prompt 3 (`docs/prompts/2026-11-23-precios-y-carta-modulo-3.md`), con el boceto aprobado (`Inicio.dc.html`). Sigue a ADR-0073, ADR-0074 y ADR-0075.
- **Migraciones:**
  - `20261224110000_menu_alert_kinds.sql`: los tipos de aviso nuevos, aparte porque los valores de un enum no se pueden usar en la misma transacción en que se crean;
  - `20261224120000_menu_alerts.sql`.
- **Pruebas:**
  - pgTAP 434 (alarmas), 435 (aviso de la factura), 436 (informe semanal) y 432 (rendimiento);
  - Vitest `tests/unit/menu.test.ts`;
  - Playwright `tests/e2e/precios-y-carta-inicio.spec.ts`.

## Contexto

El Prompt 2 dejó Platos, la ficha y Configuración. Faltaban tres cosas:

- el tablero del módulo (Inicio, con las 4 preguntas de Soy);
- las alarmas con estado y quién actúa;
- el aviso al dar conforme una factura que deja platos sobre la deriva máxima (mejora 2), y el informe semanal por mail.

Todavía no hay ventas (TapTapChef llega en la etapa 4.2). Todo lo que necesita ventas dice «Sin ventas todavía».

## Decisiones de Joaco (2026-12-02)

1. **La plata, por plato vendido:**
   - cada alarma dice cuánto se pierde por plato («$ 820 por plato»);
   - el $ por mes (`monthly_impact_amount`) queda vacío hasta tener ventas;
   - la prioridad sale de la severidad y de la plata por plato. En la 4.2 se suma el volumen.
2. **Cadencia:**
   - se controla todas las noches y cada vez que cambia algo;
   - la campana avisa en el momento las rojas nuevas, hasta 5 por persona y por control;
   - sale un mail por persona a las 8:00, solo si hay algo nuevo, con tope de 5 rojas;
   - una alarma no se repite hasta que su valor cambie más de 2 puntos o pasen 7 días.
3. **Quién actúa:**
   - «Dirección» = Dirección General + el Director de Marca;
   - «Chef» = Chef Ejecutivo;
   - «Gerencia» = el Gerente del local;
   - el Controller las ve y las gestiona en la pestaña, sin mail.
4. **Precio inconsistente:** la política por rubro suma «Diferencia máxima entre canales» (`max_channel_spread_rate`). Sin ese dato no hay alarma.

## Decisiones de diseño

1. **Una sola alarma abierta por plato, local, tipo y canal** (índice único parcial). El estado cambia en `menu.alerts`; la historia va en `menu.alert_events`, solo de inserción.
2. **Reglas** (`menu.alert_findings`, con el motor de márgenes de siempre, sin cuentas nuevas). Las severidades de esta tabla las reemplaza el [ADR-0082](0082-semaforo-de-los-indicadores.md): todo lo que pasa su parámetro (deriva, food cost alto, canal no rentable, precio inconsistente) es Crítico, sin «1,5 ×» ni «5 puntos».

   | Tipo                             | Regla                                                                | Severidad                                | Actúa           |
   | -------------------------------- | -------------------------------------------------------------------- | ---------------------------------------- | --------------- |
   | Sin costo confiable / Sin precio | Plato activo sin receta publicada, con costo incompleto o sin precio | Crítico                                  | Chef y Gerencia |
   | Perdió margen                    | Deriva > máxima                                                      | Crítico si supera 1,5 × la máxima        | Dirección       |
   | Food cost alto                   | Food cost > máximo                                                   | Atención; Crítico si supera por 5 puntos | Chef            |
   | Contribución bajo el mínimo      | Contribución de salón < mínima                                       | Crítico                                  | Dirección       |
   | Canal no rentable                | Cumple en salón y no en otro canal                                   | Atención                                 | Dirección       |
   | Precio inconsistente             | Diferencia entre canales > máxima                                    | Atención                                 | Gerencia        |
   - Sin política no hay alarma de margen.
   - Un plato «En prueba» dentro de su período de gracia no dispara alarmas de margen.
   - Con el costo desactualizado, la alarma sale igual y lo dice.
   - Si el salón no tiene precio, no se evalúan los canales que lo toman del salón (ya avisa «Sin precio»).

3. **Cierre y vuelta:**
   - una alarma se resuelve sola cuando la regla deja de fallar, o cuando el plato deja de venderse en el local;
   - cerrada a mano, vuelve a abrirse si la regla sigue fallando a los 7 días;
   - pospuesta, vuelve a abrirse en la fecha elegida (hasta 90 días);
   - **quién puede** (decisión de Joaco, 2026-12-02, a partir de la revisión de seguridad): cualquiera que gestiona alarmas en el local pospone o cierra, con motivo; si no es de quien actúa en ese tipo (por ejemplo, el Gerente una de Dirección), a quienes actúan les llega a la campana, con el motivo.
4. **Una cola propia** (`menu.alert_queue`): los cambios de costo, precio, política, condiciones de canal y estado del plato anotan qué mirar, y `menu.process_alert_queue` lo evalúa cada minuto, una sola vez por grupo.
   - Si anotar falla, el cambio sigue igual (`exception` con aviso): el recálculo de costos y la aprobación de precios nunca se frenan por las alarmas. El control de la noche lo vuelve a mirar.
   - **Diferencia con el plan de la Fase 4:** el plan decía sumar `price_record_id` al evento `cost.changed`. No hizo falta: la cola de costos ya guarda `price_record_id`, y de ahí se llega a la factura. El evento queda como estaba.
5. **Aviso de la factura** (`menu.notify_invoice_drift`):
   - cuenta solo los platos que **pasaron** la deriva máxima con esa factura (los que ya tenían la alarma abierta no se repiten);
   - dice qué subió y cuánto, contra el precio anterior en uso (local, marca o grupo);
   - uno solo por factura (`menu.invoice_drift_notices`), del **local de la factura**: el precio que trae una factura vale solo en su local, así que el aviso, su RLS y su texto hablan de un solo local (nunca muestra márgenes de otro);
   - a Dirección, con la campana y un mail;
   - el enlace va a Platos con `?factura=`, que filtra los platos del aviso con una etiqueta que se puede quitar. Se llama `factura` y no `aviso`, porque `aviso` ya es el mensaje de «guardado» de las pantallas.
   - Se manda antes del control, en la misma tanda de la cola.
   - Si la tanda de un grupo falla 3 veces, ese aviso no sale: el control de la noche recupera las alarmas (incluida la de deriva), pero no el aviso. Queda el error en `menu.alert_queue`.
6. **Mails:** van por el despacho de ADR-0072 (`purchasing.outbound_messages`), que suma las fuentes de la carta. Los pedidos de lista de precios salen primero. El texto es una plantilla fija en SQL. Un mail de la carta con más de 48 horas en la cola se cancela: es un resumen del día o de la semana, y la persona pudo dejar de ver ese local mientras esperaba (por ejemplo, hasta que se configure el Gmail).
7. **Informe semanal** (sin IA): un mail por persona, con una sección por local (Gerente, Director de Marca y Dirección General). Cada sección trae:
   - la cobertura de datos;
   - el food cost teórico;
   - los platos fuera de política;
   - las alarmas abiertas, las 5 más urgentes;
   - las 3 acciones de la semana (de 3 platos distintos).

   Sale una sola vez por persona y semana (`menu.weekly_report_deliveries`).

8. **Permiso nuevo** `menu.manage_alerts`: Dirección General, Director de Marca, Gerente, Chef Ejecutivo, Controller y superadmin. Las alarmas las ve quien ve márgenes y costos en el local; el Auditor las lee sin gestionarlas.
9. **Tareas programadas** (hora de la Argentina):
   - cada minuto, la cola (`grupo-lf-carta-cola-alarmas`);
   - 6:45, el control de todos los platos, después del recálculo diario de costos de las 3:30 (`grupo-lf-carta-alarmas`);
   - 8:00, el mail de alarmas (`grupo-lf-carta-mail-alarmas`);
   - lunes 8:00, el informe semanal (`grupo-lf-carta-informe-semanal`).
10. **Pantallas:**
    - **Inicio** (tipo A, sin scroll): «Requiere atención» con el aviso de la factura, 4 indicadores (food cost teórico, platos fuera de política, alarmas abiertas, decisiones pendientes) y 4 tarjetas con las preguntas de Soy. Sin un local elegido, la comparación entre locales.
    - **Alarmas** (tipo C): panel izquierdo de tipos, pestañas de estado (Abiertas, Asignadas, Pospuestas, Resueltas), tabla por prioridad y «Gestionar» en un panel corto con 4 opciones y motivo obligatorio. Al guardar, va a la pestaña donde quedó la alarma, con el aviso.
    - Las pestañas del módulo pasan a ser Inicio, Platos, Alarmas (con su número) y Configuración.

11. **Concurrencia:** un control por grupo a la vez (`pg_advisory_xact_lock`), para que la cola y el control de la noche no abran dos veces la misma alarma. El mail diario y el informe semanal se arman por persona: si falla el de una, los demás salen igual.
12. **Textos con `check`:** `value_unit`, `resolution` y el motivo de la cola son `text` con `check` de valores fijos, como en las colas de costos y de mensajes; no son estados de negocio que se elijan en pantalla.

## Rendimiento

Con el seed (4 locales):

- el primer control abre 166 alarmas en alrededor de 1 s;
- un control sin cambios tarda unos 150 ms (la mediana de 3 corridas se prueba por debajo de 300 ms);
- la bandeja (`menu.alerts_list`) responde por debajo de 300 ms.

## Consecuencias

- **El Gmail del grupo:** los mails dependen de la contraseña que carga Soy (ADR-0072). Hasta entonces quedan en cola y la campana funciona igual.
- **Staging:** después de fusionar, hay que volver a correr el script del superadmin de prueba, por el permiso nuevo.
- **La 4.2:** con ventas, la prioridad pasa a $ por mes y aparecen las alarmas que hoy no se evalúan (popularidad, matriz, descuentos, teórico contra real).
