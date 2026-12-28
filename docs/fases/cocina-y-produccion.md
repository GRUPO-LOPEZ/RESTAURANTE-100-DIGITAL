# Módulo Cocina y Producción: decisiones y alcance adaptado

> Decisiones del 2026-12-04 al 2026-12-09. **Va a Joaco desde el 2026-12-28**, con los prompts de `docs/prompts/2026-12-09-cocina-y-produccion.md`.
> El documento original de Soy está en [cocina-y-produccion-original.md](cocina-y-produccion-original.md). Este archivo lo adapta al sistema real: Next.js + Supabase, nombres en inglés por esquema, roles y tablas que ya existen, criterios de pantalla de Soy y ADR-0036.

## Decisiones de Soy

**2026-12-03**

1. Primero la seguridad en cocina (checklists, temperaturas y enfriado). El plan con pronóstico va después, porque necesita las ventas de TapTapChef.
2. El factor clima queda para más adelante. El plan arranca con la mediana del mismo día de la semana más un margen.
3. Piloto en un solo local.
4. Las preguntas abiertas se responden antes del boceto.

**2026-12-04 (cuestionario)**

| #   | Tema                   | Decisión                                                                                                                                                                                                          |
| --- | ---------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | Dispositivo            | **Tablet o celular del local, fijo en cada partida.** Es una excepción a ADR-0036 («computadora para operar»), solo para las pantallas de carga de cocina.                                                        |
| 2   | Identidad              | **Rol nuevo «Usuario de carga»**, que se va a reusar en los próximos módulos para la gente que solo carga datos. Cada persona tiene su usuario propio, con nombre y rol. Nada de usuarios compartidos sin nombre. |
| 3   | Conexión               | Hay wifi. **Si se corta, la pantalla lo avisa** y hay una alternativa sencilla (ver la mejora 7).                                                                                                                 |
| 4   | Equipamiento           | Hay de todo: termómetros de sonda e infrarrojo, y abatidor.                                                                                                                                                       |
| 5   | Piloto                 | **RAGU Parque Leloir.**                                                                                                                                                                                           |
| 6   | Partidas               | **Se cargan todas las partidas de una cocina** y se habilitan o deshabilitan por local. Para el piloto se habilitan las que use RAGU Parque Leloir.                                                               |
| 7   | Confirmar y validar    | **El jefe de cocina** confirma el plan y valida las mermas. No se crea el rol «jefe de partida».                                                                                                                  |
| 8   | Auditoría de porciones | **Rol nuevo «Auditor de procesos»**, que puede ser una persona externa con usuario del sistema. Es distinto del «Auditor» de administración.                                                                      |
| 9   | Horarios del piloto    | Mediodía de **12 a 16** y noche de **19 a 02**. La noche cruza la medianoche: el «día de cocina» termina a las 02 y la ventana de cierre a las 03.                                                                |
| 10  | Temperaturas           | Se usan los valores del Anexo 1, marcados **«a validar»**, hasta que los confirme un bromatólogo.                                                                                                                 |
| 11  | Avisos                 | **Aviso inmediato en la pantalla de la cocina y en el celular del jefe de cocina y del chef.** Mail y avisos del sistema para lo que no es urgente. WhatsApp, después.                                            |
| 12  | Mise en place          | **Cada subreceta (salsa, masa, relleno) es una tarea de producción.** No se arma una lista aparte. Las tareas sueltas que no están en ninguna receta se cargan a mano.                                            |
| M5  | Etiquetas              | **Etiqueta de lote impresa** (producto, elaboración, vencimiento, quién lo hizo) al tocar «Terminé» y al cerrar un enfriado. Con impresora térmica chica en la cocina.                                            |
| M6  | Checklists del piloto  | **Solo los ítems críticos [C]** de apertura y de cierre (alrededor de 15). El resto se suma cuando el equipo los use todos los días.                                                                              |

**2026-12-04 (mejoras 7 y 8)**

- **M7, sin conexión:** cartel rojo «Sin conexión» en la pantalla de cocina. Planilla de papel de respaldo impresa desde el sistema (temperaturas y checklist del día). Lo anotado en papel se pasa a la tablet al volver la conexión y queda como «carga tardía».
- **M7, regla de Soy:** **no puede haber un lote sin registros, y el lote se termina con la etiqueta.** La etiqueta definitiva del lote solo se imprime cuando el lote tiene todos sus registros obligatorios (temperatura de cocción; si se enfría, las lecturas a las 2 h y a las 6 h). Sin etiqueta, el lote no está terminado y aparece como pendiente al jefe de cocina.
- **M8, prueba en papel:** antes de construir pantallas, una semana en RAGU Parque Leloir con el checklist crítico y la hoja de temperaturas impresos, para ver qué ítems sobran.
  - **Se da por hecha** (Soy, 2026-12-28): no frena la construcción. Lo que deje se ajusta desde Configuración.

**2026-12-09 (boceto)**

- **Pantallas del boceto aprobadas** (`docs/prompts/2026-12-04-boceto-cocina/`).
- **Lote con número correlativo** por local, automático y que no cambia nunca (criterio 10): `L-000124`. La fecha de elaboración va en la etiqueta, no en el código.
- **M10, vida útil:** cada subreceta lleva su «vida útil» en horas; el vencimiento de la etiqueta sale de ahí.
- **M11, cierre de la tablet:** a los 15 minutos sin uso vuelve a «¿Quién está cargando?».
- **M9, descartar también termina el lote** (aprobada el 2026-12-09): con motivo obligatorio y aviso al jefe de cocina. Ningún lote queda pendiente para siempre.
- **M12, planillas para la semana en papel** (aprobada el 2026-12-09): las preparo yo, listas para imprimir, en `docs/prompts/2026-12-09-planillas-papel-cocina/`.

## Qué ya existe en el sistema y se reutiliza

- Partidas `catalog.kitchen_stations` y sectores `catalog.kitchen_sectors`, que hoy son del grupo. Falta la habilitación por local.
- Roles `cook`, `head_chef` y `auditor`.
- Pasos de receta `recipes.recipe_steps`, con sector, equipo y `control_point`. El punto de control de la receta puede indicar qué temperatura se toma.
- Subrecetas, rendimientos (`yield_*`), pruebas de rendimiento (`catalog.ingredient_yield_tests`) y alertas de rendimiento. La merma estándar sale de ahí y este módulo no la recalcula.
- Costo de receta (`costing`), para pasar los desvíos a pesos.
- Ventas por turno de TapTapChef (`turnoid`), que llegan en la Etapa 4.2 de Precios y Carta.
- `inventory.stock_movements`: hoy solo registra recepciones. La producción real lo alimentará más adelante.

## Cómo se traduce el documento original

| Original                                | En el sistema                                                                                         |
| --------------------------------------- | ----------------------------------------------------------------------------------------------------- |
| Python + FastAPI + HTMX + Google Sheets | Next.js + Supabase (esquema `production`, que ya existe vacío), RLS y auditoría como el resto              |
| PWA con login de nombre + PIN           | Pantalla de cocina para tablet dentro de la misma app, con usuarios reales del rol «Usuario de carga» |
| Tablas en español                       | Tablas y columnas en inglés snake_case; todo lo visible, en español                                   |
| Twilio WhatsApp                         | Avisos del sistema y mail; WhatsApp más adelante                                                      |
| Claude API para el «por qué»            | Plantilla fija con los datos reales; la IA va con los agentes, al final del orden de módulos          |
| Open-Meteo, Metabase                    | Fuera por ahora (decisión 2 y tableros propios del sistema)                                           |
| Tablas append-only y hora del servidor  | Se mantiene: ya es regla del sistema (nada se borra, todo se versiona)                                |
| Umbrales y catálogos en YAML            | Configuración por local en pantalla, con los valores del Anexo 1 precargados                          |

## Etapas propuestas (borrador)

1. **Base:** rol «Usuario de carga», rol «Auditor de procesos», partidas habilitadas por local, horarios por turno, pantalla de cocina para tablet y configuración de umbrales.
2. **Seguridad en cocina:** checklists críticos de apertura y cierre; temperaturas de cocción, mantenimiento y equipos con acción correctiva obligatoria; enfriado con cuenta regresiva y avisos inmediatos; etiqueta del lote enfriado.
3. **Plan y ejecución** (cuando estén las ventas de TapTapChef): subrecetas como tareas; plan con mediana, rango, margen y redondeo a tanda; «Terminé» con etiqueta, «No la hice» con motivo, ajuste con motivo y cierre (sobró o se terminó).
4. **Mermas reales y propuestas:** registro bruto y neto, motivo obligatorio fuera de tolerancia, validación del jefe de cocina y propuestas de ajuste que aprueba el chef.
5. **Auditoría de porciones:** pantalla del Auditor de procesos, con 3 muestras como mínimo, criterios visuales, foto y costo del sobreporcionado.
6. **Más adelante:** clima, explicaciones con IA, WhatsApp, metodología completa de desvíos, comparativo entre locales para Dirección.

## Puntos para Joaco (cuando le llegue)

- La tecnología nueva necesita su aprobación: impresora térmica de etiquetas y avisos al celular (notificaciones push).
- ¿El rol «Usuario de carga» reemplaza a `cook` o convive con él?
- ¿Cómo entra cada usuario en una tablet compartida, sin escribir una contraseña larga y sin perder la auditoría?
- Las partidas hoy son del grupo; hay que sumar la habilitación por local.
