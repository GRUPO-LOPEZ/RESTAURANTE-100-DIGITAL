# Módulo «Cocina y Producción»: seguridad en cocina primero (pedido de Soy, 2026-12-03)

> **Va a Joaco** (Soy, 2026-12-28). Actualizado contra `main` del 2026-12-19 (último merge, #196). No frena lo que está abierto (lector de facturas, Prompt 8 de Precios y Carta): el Prompt 0 es solo documentos.

Cinco prompts, en orden, **un PR cada uno**. Cubren la **etapa C1 (base)** y la **etapa C2 (seguridad en cocina)**. El plan de producción con pronóstico, las mermas reales y la auditoría de porciones se escriben después, cuando estén las ventas de TapTapChef.

## Lo que cambió desde el borrador del 2026-12-09

- **La semana en papel (M8) se da por hecha** (decisión de Soy, 2026-12-28: «presuponelo»). No se espera ninguna foto ni resultado para construir. Las plantillas de checklist y la hoja de temperaturas salen **tal cual** de `docs/prompts/2026-12-09-planillas-papel-cocina/planillas.html`. Si el piloto en papel deja cambios, se ajustan después desde Configuración (las plantillas son editables, con versión y motivo), sin migración nueva.
- **Esquema:** ya existe `production` («Producción: planes y lotes de producción», `supabase/migrations/20261020143230_init_schemas.sql:33`), creado vacío para este módulo. Se usa ese y **no** se crea `kitchen`. Los permisos van con el prefijo `production.` (los confirma el plan).
- **Recetas de Joaco que se usan:** skill `nuevo-modulo` (método de 6 pasos), `nueva-tabla` (cada tabla), `nueva-pantalla` (lista de control antes del PR de pantallas, Prompt 3) y `salida-a-produccion` (los puntos que este módulo suma a `docs/salida-a-produccion.md`).
- **Lo que hoy es obligatorio en cada PR:** las 6 comprobaciones de CI en verde, incluidos los controles de seguridad (ADR-0094); el control de migraciones en orden (ADR-0092: el número tiene que ser mayor que el último de `main`); cada spec nuevo anotado en `tests/e2e/tandas.json`; y las pantallas nuevas sumadas a `tests/e2e/velocidad.spec.ts` (tope de 1 s).
- **Próximos números libres** (al 2026-12-28): migración mayor que `20270127120000`, pgTAP desde 507, ADR desde 0099 (el 0096 lo tiene la rama `docs/taptapchef-en-staging`). Revisarlos al abrir cada PR: pueden haber avanzado.

Antes del Prompt 0 hay que leer enteros:

- el documento original de Soy: `docs/fases/cocina-y-produccion-original.md`;
- las decisiones y el alcance adaptado: `docs/fases/cocina-y-produccion.md`;
- el boceto aprobado: `docs/prompts/2026-12-04-boceto-cocina/`.

**Donde el documento original y este archivo digan cosas distintas, manda este archivo.** El original se escribió en Claude web, sin ver el repositorio: propone Python, FastAPI, Google Sheets como base, Twilio, ingreso con PIN propio, tablas en español e IA en el plan diario. Nada de eso entra. El sistema es el de siempre: Supabase, Next.js, RLS con `core.has_permission`, auditoría y las reglas de `.claude/rules/`.

## Decisiones de Soy

Están completas en `docs/fases/cocina-y-produccion.md`. En corto:

1. **Primero la seguridad en cocina** (checklists, temperaturas, enfriado y etiqueta del lote). El plan con pronóstico va después.
2. **Clima, para más adelante.**
3. **Piloto en RAGU Parque Leloir.**
4. **Tablet o celular del local, fijo en cada partida.** Es una excepción a ADR-0036, solo para la carga de cocina. Ya está prevista en `design.md` («Carga en cocina: un paso por vez, botones grandes»).
5. **Rol nuevo «Usuario de carga»**, que se reusa en los próximos módulos para la gente que solo carga datos. Cada persona tiene su usuario, con nombre. Nada de usuarios compartidos.
6. **Todas las partidas de una cocina cargadas**, y se habilitan o deshabilitan por local.
7. **El jefe de cocina** (`head_chef`) confirma, valida y recibe los avisos de su local. No se crea «jefe de partida».
8. **Rol nuevo «Auditor de procesos»**, que puede ser alguien externo con usuario del sistema. No es el `auditor` de administración. En C1 y C2 solo se crea el rol; su pantalla (auditoría de porciones) viene después.
9. **Turnos del piloto:** mediodía de 12 a 16 y noche de 19 a 02. La noche cruza la medianoche: el «día de cocina» termina a las 02 y el control de pendientes corre a las 03.
10. **Temperaturas del Anexo 1 del original, marcadas «a validar»** hasta que las confirme un bromatólogo.
11. **Avisos:** lo crítico, al instante en la pantalla de la cocina y en el celular del jefe de cocina y del chef. Lo demás, por la campana y por mail. WhatsApp, después.
12. **Cada subreceta es una tarea de producción.** Se usa en la etapa del plan; en C1 y C2 el lote nace de una subreceta.

## Mejoras aprobadas por Soy

- **M5, etiqueta impresa del lote** (producto, cantidad, número de lote, elaborado, vence, quién lo hizo, conservación), con impresora térmica.
- **M6, checklists del piloto solo con los ítems críticos** del Anexo 2 (alrededor de 15). El resto queda cargado, pero apagado.
- **M7, sin conexión:**
  - cartel rojo «Sin conexión»;
  - **la tablet no guarda sin conexión** (es la opción simple);
  - se usa la **planilla de papel del día**, impresa desde el sistema;
  - lo anotado en papel se pasa después y queda como **«carga tardía»**.
- **Regla de Soy (M7): no puede haber un lote sin registros, y el lote se termina con la etiqueta.** La etiqueta definitiva solo se imprime cuando el lote tiene todos sus registros obligatorios. Sin etiqueta, el lote figura como pendiente para el jefe de cocina.
- **M8, una semana en papel antes de construir pantallas:** checklist crítico y hoja de temperaturas impresos, en RAGU Parque Leloir. **Se da por hecha (Soy, 2026-12-28)**: no frena ningún prompt. Lo que deje se ajusta después desde Configuración.
- **Lote correlativo** (2026-12-09): número automático por local que no cambia nunca, `L-000124` (criterio 10, `catalog.code_series`).
- **M10, vida útil en la subreceta:** dato nuevo en la receta (horas). El vencimiento de la etiqueta sale de ahí. Una subreceta sin vida útil no puede imprimir etiqueta: lo dice y pide que la cargue quien edita recetas.
- **M11, la tablet se cierra sola a los 15 minutos sin uso** y vuelve a «¿Quién está cargando?».
- **M9, descartar también termina el lote:** con motivo obligatorio (catálogo de motivos) y aviso al jefe de cocina. Un lote termina etiquetado o descartado; nunca queda pendiente para siempre.
- **M12, planillas de la semana en papel:** ya están hechas (`docs/prompts/2026-12-09-planillas-papel-cocina/`). Son la base de la planilla de papel del día del Prompt 3.

## Lo que ya existe y se reutiliza (no se duplica nada)

- **Partidas y sectores** = `catalog.kitchen_stations` y `catalog.kitchen_sectors` (`supabase/migrations/20261214120000_catalog_lists.sql`, listas del catálogo, del grupo). Falta la **habilitación por local**, que se agrega con una tabla de relación; no se crean partidas por local.
- **Roles** = `cook` (Cocinera), `head_chef` (Jefe de Cocina) y `executive_chef` (Chef) ya existen. Se suman los dos nuevos.
- **Recetas y subrecetas** = `recipes`. El punto de control de un paso (`recipes.recipe_steps.control_point`) dice qué temperatura se toma: la pantalla de temperatura ofrece las preparaciones de la partida que tienen punto de control.
- **Códigos** = `catalog.code_series` (ADR-0041, `supabase/migrations/20261127120000_auto_codes.sql`) para el número de lote. **Ojo:** hoy el contador es por grupo y prefijo (`unique (group_id, prefix)`), y el lote es correlativo **por local**. El plan decide cómo (un prefijo por local o una columna de local en el contador); lo que se ve es `L-000124`.
- **Avisos** = `core.notifications` (tipos nuevos del enum) y mail por la cola de mensajes que ya existe (ADR-0072).
- **Tareas programadas** = `pg_cron`, como en Compras y Precios y Carta.
- **Hora del local** = `org.time_zones`.
- **Pantallas** = componentes de `components/ui/`. La tablet usa una disposición propia de cocina (un paso por vez, botones de 56 a 64 px), no la de la computadora.

## Nombres

Esquema **`production`** (ya existe, vacío), nombres en inglés, plural y con las columnas de control de `database.md`. Propuesta (la confirma o corrige el plan):

- `restaurant_stations` (partidas habilitadas por local);
- `restaurant_shifts` (turnos del local, con cruce de medianoche);
- `safety_settings` (umbrales por local, con vigencia y la marca «a validar»);
- `checklist_templates` y `checklist_template_items`;
- `checklist_runs` y `checklist_answers`;
- `batches` (lotes, con número correlativo y estado);
- `temperature_readings`;
- `cooling_logs` (enfriados) y `labels` (etiquetas impresas);
- `alerts` (con estado: abierta, vista, resuelta).

Además:

- **Solo de inserción:** lecturas, respuestas, etiquetas y eventos de alertas. Una corrección es un registro nuevo que anula al anterior; un trigger rechaza `update` y `delete`.
- **La hora la pone el servidor** (`now()`), nunca el usuario. Lo que se carga fuera de su ventana queda con `late_entry = true` y el motivo «planilla de papel».
- **Vida útil** = columna nueva en la versión de receta, en horas (por ejemplo, `shelf_life_hours`). Solo tiene sentido en subrecetas y platos que se guardan.

## Quién es quién

- **Usuario de carga** (rol nuevo; código propuesto `data_entry`): carga checklists, temperaturas, enfriados e imprime etiquetas **de las partidas de su local**. No ve costos ni nada fuera de su local.
- **Jefe de Cocina** (`head_chef`): lo mismo, más ver y resolver los pendientes y las alertas de su local, y deshabilitar ítems de checklist.
- **Chef** (`executive_chef`): ve todos sus locales, recibe los avisos críticos y edita plantillas y umbrales (con auditoría y motivo).
- **Gerente** (`restaurant_manager`): ve el estado de seguridad de su local; no carga.
- **Auditor de procesos** (rol nuevo; código propuesto `process_auditor`): en C1 y C2 solo lectura de los registros de seguridad. Su escritura llega con la auditoría de porciones.
- **Cocinera** (`cook`): el plan decide si pasa a ser Usuario de carga o si conviven (pregunta para Joaco).
- `superadmin` y `superadmin_test` como siempre.

Permisos nuevos (el plan cierra la lista y la matriz):

- `production.view`
- `production.record` (cargar)
- `production.resolve_alerts`
- `production.manage_templates`
- `production.manage_settings`
- `production.print_labels`

## Preguntas que el plan tiene que responder

1. **Ingreso en la tablet compartida:** cómo entra cada usuario con nombre + PIN de 4 números, sin escribir una contraseña larga y sin perder la auditoría ni la seguridad. Por ejemplo, el dispositivo queda registrado para el local y el PIN abre una sesión corta de esa persona. Incluye el cierre a los 15 minutos (M11) y el bloqueo después de varios PIN mal puestos.
2. **Avisos al celular al instante:** la campana no alcanza para una temperatura crítica. ¿Notificaciones push del navegador o la app instalada en el celular? Es tecnología nueva, y la decide Joaco.
3. **Impresora térmica de etiquetas:** modelo y cómo imprime desde la tablet (impresión del navegador o conexión directa). Tecnología nueva, la decide Joaco.
4. **`cook` y «Usuario de carga»:** ¿se reemplaza uno por el otro o conviven?

## Lo que no entra todavía

- **Plan de producción con pronóstico, mermas reales, balance de sobrantes y auditoría de porciones:** van en etapas siguientes, con prompts propios. Necesitan las ventas de TapTapChef (Precios y Carta 4.2).
- **Clima, WhatsApp y explicaciones con IA** (los agentes van en la Fase 5, `agents.md`).
- **Guardar sin conexión en la tablet** (M7: se usa papel).
- **Sensores automáticos de cámaras.**

## Orden

| Prompt | Qué                                                     | Rama                         | Toca la base  |
| ------ | ------------------------------------------------------- | ---------------------------- | ------------- |
| 0      | Plan del módulo y ADR                                   | `docs/cocina-plan`           | No            |
| 1      | Roles, partidas por local, turnos, umbrales, PIN        | `feat/cocina-base`           | Sí            |
| 2      | Checklists, temperaturas, lotes, enfriado, alertas      | `feat/cocina-seguridad-base` | Sí            |
| 3      | Pantallas de la tablet, del celular y de la computadora | `feat/cocina-pantallas`      | No (o mínima) |
| 4      | Prueba para Soy en staging                              | `chore/cocina-staging`       | Solo datos    |

### Prompt 0: plan del módulo (solo documentos)

**Rama:** `docs/cocina-plan`. **Skill:** `nuevo-modulo`, pasos 1 y 2.

En modo plan:

- leer los tres documentos de arriba y explorar lo que ya existe;
- escribir `docs/fases/cocina-plan.md` y un ADR (desde el 0099) con el alcance de C1 y C2;
- incluir las tablas, los permisos y la matriz por rol, las pantallas, las pruebas y los riesgos;
- responder las preguntas 1 a 4 con una recomendación cada una;
- decir qué suma este módulo a `docs/salida-a-produccion.md` (skill `salida-a-produccion`): por ejemplo, la validación del bromatólogo de las temperaturas «a validar», el registro de las tablets del local y la impresora.

**Riesgos:** las preguntas 2 y 3 traen tecnología nueva (push e impresora). Cada una va en su ADR y la aprueba Joaco; si no se resuelven, el módulo sigue con la campana y la impresión del navegador.

Joaco aprueba antes del Prompt 1. **No se escribe código.**

### Prompt 1: base (etapa C1)

**Rama:** `feat/cocina-base`. **Skill:** `nueva-tabla` en cada tabla.

- **Roles y permisos:** «Usuario de carga» y «Auditor de procesos», los permisos de `kitchen` y la matriz.
- **Partidas habilitadas por local:** toggles en la ficha del local del Panel de control. Se cargan todas las partidas del Anexo 2: fría, caliente, parrilla, pastas, pastelería, plonge y depósito.
- **Turnos del local:** en la misma ficha, con el cruce de medianoche. El seed tiene los de RAGU Parque Leloir con nombres de prueba.
- **Umbrales de seguridad por local,** precargados con el Anexo 1 y marcados «a validar». Se cargan en la pestaña Configuración del módulo.
- **Vida útil en la receta (M10):** se ve y se edita en la ficha de receta.
- **Serie de códigos de lote por local.**
- **Ingreso con PIN y cierre a los 15 minutos,** según lo que apruebe el plan.
- **Pruebas:** pgTAP de RLS por rol (incluido que un Usuario de carga no vea otro local ni costos), de auditoría y del PIN.
- **Riesgos:**
  - el PIN es el punto más delicado de seguridad: nunca se guarda en texto, se bloquea tras varios intentos y la sesión que abre no puede salir del local ni de la partida. Lo revisa el subagente `security-auditor` antes del PR;
  - los dos roles nuevos tocan la matriz de permisos y `core.my_menu_permissions` (la pgTAP 463 controla que las listas coincidan);
  - un rol nuevo en staging obliga a volver a correr `test-superadmin.sql`, como pasó con el lector de facturas.

### Prompt 2: seguridad en cocina, la base (etapa C2)

**Rama:** `feat/cocina-seguridad-base`. **Skill:** `nueva-tabla`.

- **Checklists:**
  - plantillas con los ítems del Anexo 2 cargados, y los críticos prendidos para el piloto (M6), los mismos de `docs/prompts/2026-12-09-planillas-papel-cocina/planillas.html` (M8 se da por hecha);
  - una corrida (apertura o cierre) por partida y turno;
  - **no se cierra** con un crítico en «Mal» sin acción correctiva, ni con un «N/A» sin motivo.
- **Temperaturas:**
  - tipos: cocción, mantenimiento en caliente, heladera o freezer, y recalentado;
  - el estado (bien, atención, crítico) lo calcula la base con los umbrales vigentes y queda guardado en el registro;
  - un crítico sin acción correctiva **no se guarda**.
- **Lotes:**
  - número correlativo;
  - nacen de una subreceta y una partida;
  - estado: en curso, completo, etiquetado o descartado (M9: con motivo y aviso al jefe de cocina).
- **La regla de Soy en la base:** una función decide qué registros obligatorios le faltan a un lote (cocción; si se enfría, inicio, 2 h y 6 h) y **la etiqueta no se puede crear si falta alguno**.
- **Enfriado:**
  - inicio con 60 °C o más;
  - a las 2 h, 21 °C o menos; a las 6 h, 5 °C o menos (umbrales del local);
  - vencimientos calculados por la base.
- **Alertas:**
  - críticas al instante: temperatura de cocción baja y enfriado fuera de tiempo, sin agrupar ni demorar;
  - `pg_cron`:
    - recordatorio a los 90 minutos de empezado un enfriado;
    - aviso si se pasa la hora de una lectura;
    - checklist incompleto al fin de su ventana;
    - pendientes del día a las 03 (por el turno noche);
  - se entregan por la campana, al celular (según el plan) y por mail.
- **Carga tardía:** marca `late_entry` con motivo.
- **Pruebas:** pgTAP de cada regla. Los casos del original, sección 13, que aplican a C2:
  - pollo a 72 °C con mínimo de 74 → crítico, y no se guarda sin acción;
  - enfriado sin lectura a las 16:00 → alerta;
  - crítico en «Mal» sin acción → no cierra;
  - «N/A» sin motivo → rechazado;
  - `update` o `delete` en un registro → error;
  - la hora no la manda el usuario.
- **Riesgos:**
  - las tareas de `pg_cron` del turno noche cruzan la medianoche: probar los bordes (01:59, 02:00 y 03:00) y los del mes, como pide `nueva-pantalla` para las pruebas con fecha;
  - las tablas solo de inserción crecen rápido (una lectura cada pocas horas por partida y local): índices por local y fecha desde el principio, y `explain analyze` del pendiente del día por debajo de 300 ms.

### Prompt 3: pantallas de la tablet y del jefe de cocina

**Rama:** `feat/cocina-pantallas`. **Skill:** `nueva-pantalla` antes de abrir el PR (con la tablet como quinta medida).

- **Las 6 pantallas del boceto, tal cual:**
  1. inicio de la partida;
  2. cambiar de persona;
  3. checklist;
  4. temperatura;
  5. enfriado;
  6. terminar el lote con la etiqueta.
- **Tablet:** 1280 × 800 apaisada, botones de 56 a 64 px, semáforo con ícono y palabra, sin scroll de página, y el cartel «Sin conexión» (M7).
- **Etiqueta:** impresión según lo que apruebe el plan.
- **Planilla de papel del día,** imprimible desde el sistema: checklist crítico y hoja de temperaturas por partida, con la versión de la plantilla (criterio 14).
- **Celular del jefe de cocina y del chef:** alertas abiertas, lotes sin etiqueta y checklists incompletos, con «Resolver».
- **Computadora:** pestaña Configuración (umbrales y plantillas) e historial de registros por local, partida y fecha. Pantallas de tipo B y C de `design.md`.
- **Pruebas:** Playwright con axe en la tablet (1280 × 800), en el celular y en la computadora (las 4 medidas de `DESK_SIZES`, `tests/e2e/helpers.ts:281`, y `noPageScroll`), con un rol que carga y otro que solo lee. Los specs nuevos van en `tests/e2e/tandas.json` y las pantallas principales en `tests/e2e/velocidad.spec.ts` (menos de 1 s).
- **Carga:** cada pantalla con su `<Loading kind="…" />` (la Vitest `skeleton` avisa si falta).
- **Capturas:** en `docs/capturas/cocina/`, con los nombres de `nueva-pantalla`, más `<pantalla>-tablet-<rol>.png`.
- **Riesgos:**
  - `design.md` hoy describe la carga en cocina como «Celular (a futuro)»; la decisión 4 la pone en tablet. El PR actualiza esa fila de `design.md` (y nombra la excepción a ADR-0036);
  - las manos ocupadas: los botones de 56 a 64 px no pueden quedar más chicos en ninguna medida.

### Prompt 4: prueba para Soy en staging

**Rama:** `chore/cocina-staging`.

Cumple la regla de las tres pruebas por módulo (Soy, 2026-12-08):

1. **Datos inventados:** se prueba al terminar cada prompt.
2. **Datos reales disfrazados:** con el módulo completo, las subrecetas, las partidas y los turnos reales de RAGU Parque Leloir que pase Soy, con los nombres de personas cambiados. Nunca van al repositorio.
3. **Entrega a Soy en staging con datos cargados**, nunca con pantallas vacías:
   - RAGU Parque Leloir de prueba con sus partidas, turnos, usuarios de carga y subrecetas con vida útil;
   - una semana de registros, que incluya un crítico, un enfriado fuera de tiempo y un lote sin etiqueta;
   - la guía de recorrido para Soy;
   - las capturas en `docs/capturas/cocina/`.

## Al terminar cada prompt

- La definición de terminado de `CLAUDE.md`, con las revisiones de `db-reviewer` y `security-auditor` (Prompts 1 y 2) y de `ui-reviewer` (Prompt 3).
- `docs/estado.md` actualizado, en la sección «Cocina y Producción».
- Un resumen en simple para Soy: qué se nota en la pantalla (o, si es base, qué ya queda protegido).
