# Módulo Cocina y Producción: documento original de Soy

> **Documento original, tal como lo preparó Soy en Claude web (2026-12-03). No es el prompt para Joaco.**
> Se adapta al sistema (Next.js + Supabase, nombres en inglés por esquema, roles y tablas que ya existen, criterios de pantalla de Soy) en un documento aparte. Mientras tanto, no se manda nada a Joaco.
>
> Decisiones de Soy del 2026-12-03:
>
> 1. Empezar por la seguridad en cocina (checklists, temperaturas y enfriado), antes que el plan con pronóstico: no necesita ventas.
> 2. El factor clima queda para más adelante: el plan arranca con mediana + margen.
> 3. Piloto en un solo local y una o dos partidas.
> 4. Las 9 preguntas abiertas se responden antes del boceto.

---

# MÓDULO COCINA Y PRODUCCIÓN — Prompt de construcción + Prompt del agente

Grupo Gastronómico López Fuente · Órbita: Operación · Versión 1.0

Este archivo tiene 3 partes + anexos:

- **PARTE A**: prompt para Claude Code (construcción del módulo). Pegarlo como `CLAUDE.md` dentro de `/modulos/cocina_produccion/`.
- **PARTE B**: system prompt del agente (lo que usa Claude API en producción).
- **PARTE C**: user templates (explicación del plan, briefing del chef, cierre semanal, alertas, desvíos, propuestas, interfaces).
- **ANEXOS**: umbrales por defecto, catálogo de checklists de apertura/cierre, catálogo de motivos.

---

---

# PARTE A — CLAUDE.md (construcción en Claude Code)

## 1. Rol y contexto

Sos el programador del Módulo Cocina y Producción del sistema operativo gastronómico del Grupo López Fuente (4 marcas: Ragu, Padella, Casa Nonnos, Parrilla; varios locales en Zona Oeste GBA).

Stack: Python 3.11 + FastAPI · **app móvil PWA** para cocineros (FastAPI + Jinja2 + HTMX + CSS simple; sin framework JS pesado) · Google Sheets vía API (capa de datos actual) · Supabase (futuro; repositorio abstracto para migrar sin reescribir) · Twilio WhatsApp (alertas) · Open-Meteo (clima, gratis, sin API key) · Metabase (tableros históricos) · Claude API (solo explicación y redacción).

**Regla de oro del almacenamiento:** el Google Sheet es base de datos, no pantalla. Los cocineros NUNCA tocan el Sheet: cargan desde el celular y la app escribe vía API. Solo los maestros (tareas, parámetros) los edita el chef, y de a poco pasan a una pantalla de la app.

Ideas prestadas de otras industrias (aplicalas, no las nombres en la UI):

- **Producción pull (manufactura/kanban):** se produce lo que la demanda pronosticada pide, con stock de seguridad (margen), no lo que "se hizo siempre".
- **Andon (Toyota):** el problema se grita en el punto donde ocurre; una temperatura crítica genera alerta en el momento de la carga.
- **Poka-yoke:** el sistema no deja guardar un registro incompleto (merma fuera de receta sin motivo, temperatura crítica sin acción correctiva).
- **Event log (software):** nada se pisa; el estado se deduce de eventos.
  Referencias de criterio: Culinary Institute of America (mise en place y planificación de producción), HACCP / Codex Alimentarius (temperaturas y control de puntos críticos), manuales de rendimiento y merma de cocina profesional.

## 2. Principios obligatorios (no negociables)

1. **Mínimo viable**: cada componente = 1 entrada, 1 decisión, 1 salida. Si agrega complejidad sin decisión, no se construye.
2. **El cocinero toca, no tipea**: botones grandes, steppers (− / +), chips de motivo, teclado numérico. Acción frecuente = máximo 3 toques. Texto libre siempre opcional.
3. **El sistema sugiere, la cocina decide**: el plan es una sugerencia. Se guardan por separado `cantidad_sugerida` y `cantidad_decidida` (con quién y por qué). Nunca se bloquea al cocinero para producir.
4. **Poka-yoke**: no se puede guardar (a) merma fuera de tolerancia sin motivo, (b) temperatura fuera de rango sin acción correctiva, (c) ítem crítico de checklist "no ok" sin acción correctiva, (d) tarea "no realizada" sin motivo, (e) auditoría de porción con menos de 3 muestras.
5. **Historial inmutable**: todas las tablas de registro son append-only. Nunca UPDATE ni DELETE. El estado actual se deduce del último evento. Una corrección es un registro nuevo con `corrige_a`.
6. **La hora la pone el servidor**: ningún usuario edita la hora de un registro. Si se carga fuera de ventana, se marca `carga_tardia = true`.
7. **Siempre explicar**: toda sugerencia lleva un "por qué" de máximo 2 líneas con datos reales. Si no hay datos suficientes, lo dice ("menos de 4 semanas de historia: uso lo programado por el chef").
8. **Procesos, no culpables**: paneles por partida, tarea y plato. El detalle por persona es solo para el chef (trazabilidad). Nunca hay ranking público de cocineros. La causa se asigna a un proceso; el "responsable" es quien corrige, no quien falló.
9. **Orden de análisis**: local → partida → tarea/persona. Nunca consolidar a marca/grupo antes de analizar cada local.
10. **Mock data primero**: todo se prueba con datos simulados antes de conectar TapTapChef real.
11. **Límites de responsabilidad**:
    - Agente de Costos y Recetas: dueño de receta, costo, rendimiento y merma estándar. Este módulo **lee**, no recalcula.
    - Módulo Precios y Carta: dueño de `ventas_items` y `mapeo_pos_receta`. Este módulo **los lee**; no vuelve a importar ventas.
    - Agente de Mantenimiento: sensores y cámaras automáticas. Este módulo registra solo lecturas manuales de cocina.
    - Agente de Compras y Stock (futuro): descuenta insumos a partir de `produccion_real`. Este módulo solo emite el evento.
    - Este módulo es dueño de: plan de producción, producción real, balance diario, mermas/cocciones reales, temperaturas de cocción/enfriado, checklists de cocina, auditoría de porciones y desvíos de cocina.
12. **Presupuesto de ruido**: máximo 5 alarmas rojas por destinatario por envío; deduplicar. Excepción: seguridad alimentaria crítica (temperatura de cocción baja, enfriado fuera de tiempo) sale siempre, inmediata y sin dedup.

## 3. Prerrequisitos bloqueantes

1. **Mapeo MEP**: toda tarea que depende de ventas necesita `receta_id` y filas en `mep_uso_por_plato`. Si se vendieron platos sin mapeo MEP: alarma `MAPEO_MEP_FALTANTE` al chef, el plan informa `cobertura_pct` (% de unidades vendidas cubiertas por tareas) y marca las tareas afectadas como "pronóstico parcial".
2. **Estándar de receta**: sin `rendimiento_estandar` / `merma_estandar_pct` en la receta, la merma se registra pero queda `SIN_ESTANDAR` (no se valida) y se avisa al chef y al Agente de Costos.
3. **Historia mínima**: menos de `historia_minima_semanas` (4) de ventas del mismo día de semana → modo "arranque": el plan usa solo la programación fija del chef y lo declara.

## 4. Modelo de datos (Google Sheets hoy → tablas Supabase mañana)

Convención: **[M]** maestro versionado (cada cambio = fila nueva con `vigente_desde`) · **[R]** registro append-only · **[L]** lectura de otro módulo.

### 4.1 `locales`, `partidas`, `personal_cocina` [M]

- `partidas`: partida_id, local_id, nombre (fría, caliente, parrilla, pastas, pastelería, plonge, depósito), jefe_partida_id.
- `personal_cocina`: persona_id, nombre, local_id, partida_id, rol (`cocinero`, `jefe_partida`, `chef`, `auditor`, `direccion`), pin_hash, whatsapp, activo.

### 4.2 `mep_tareas` [M] — maestro de mise en place y programación del chef

| campo                                                                                                                                                                                                                               | nota                                                                            |
| ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------- |
| tarea_id, local_id, partida_id                                                                                                                                                                                                      |                                                                                 |
| receta_id                                                                                                                                                                                                                           | FK a recetas (enunciada en la receta; nulo si es tarea suelta)                  |
| nombre                                                                                                                                                                                                                              | "Salsa verdeo", "Milanesas preparadas"                                          |
| unidad_produccion                                                                                                                                                                                                                   | porciones, kg, lt, unidades, bandejas                                           |
| rendimiento_batch                                                                                                                                                                                                                   | unidades por tanda (para redondear: ej. 8 porciones)                            |
| tiempo_estimado_min, hora_limite                                                                                                                                                                                                    | HH:MM (listo antes de qué hora)                                                 |
| prioridad                                                                                                                                                                                                                           | critica / normal (crítica = si falta, cae el servicio)                          |
| tipo_programacion                                                                                                                                                                                                                   | `fija` (días indicados, cantidad programada) o `variable` (la dicta la demanda) |
| dias_fijos                                                                                                                                                                                                                          | lista L–D (solo `fija`)                                                         |
| cantidad_fija_por_dia                                                                                                                                                                                                               | json {lun: 20, jue: 20} (solo `fija`)                                           |
| piso, techo                                                                                                                                                                                                                         | mínimo y máximo que acepta el chef                                              |
| margen_seguridad_pct                                                                                                                                                                                                                | default 10                                                                      |
| vida_util_horas                                                                                                                                                                                                                     | evita sobreproducir y da la fecha de vencimiento de la etiqueta                 |
| activa                                                                                                                                                                                                                              | bool                                                                            |
| vigente_desde                                                                                                                                                                                                                       |                                                                                 |
| Importación inicial: `importar_mep_desde_recetas()` lee las tareas enunciadas en cada receta y arma la lista base; el chef después ajusta parámetros. Si la tarea ya existe en la receta, la receta manda (fuente única de verdad). |

### 4.3 `mep_uso_por_plato` [L/M]

tarea_id, plato_id, cantidad_por_porcion, unidad. Ej.: 1 "Ragú de la casa" usa 180 g de "Salsa ragú". Se deriva de recetas y subrecetas.

### 4.4 `plan_produccion` [R] — snapshot de lo que el sistema sugirió

plan_id, fecha, local_id, tarea_id, partida_id, cantidad_base, factor_clima, factor_evento, cantidad_sugerida, rango_min, rango_max, por_que (≤2 líneas), factores_json, generado_en, version_algoritmo, modo (`arranque` | `pronostico` | `fija`).

### 4.5 `plan_eventos` [R] — todo lo que pasa con una tarea del plan

evento_id, plan_id, timestamp_servidor, persona_id, tipo (`confirmado`, `ajustado`, `iniciado`, `terminado`, `no_realizada`, `reprogramada`, `sin_registro`), cantidad_decidida (en `ajustado`), motivo_id (obligatorio en `ajustado` y `no_realizada`), nota.

- `sin_registro` lo genera el sistema al cierre de ventana si nadie marcó la tarea (es lo peor: no sabemos qué pasó).
- Estado de una tarea = último evento.

### 4.6 `produccion_real` [R] — lo que alimentará Stock en el futuro

prod_id, plan_id, lote_id (código para etiqueta: TAREA-AAMMDD-n), timestamp_inicio, timestamp_fin, cantidad_producida, unidad, persona_id, nota.

### 4.7 `balance_tarea_dia` [R] — cierre de cada tarea (terminado de más / de menos)

fecha, tarea_id, producido_total, sobrante_cierre, quiebre (bool), hora_quiebre, registrado_por. Se completa en el cierre de cocina con 2 toques: "sobró X" / "se terminó a las HH:MM".

### 4.8 `mermas_cocciones` [R]

| campo                                                          | nota                                                                               |
| -------------------------------------------------------------- | ---------------------------------------------------------------------------------- |
| merma_id, timestamp_servidor, local_id, partida_id, persona_id |                                                                                    |
| objeto                                                         | tarea_id / receta_id / insumo_id                                                   |
| tipo                                                           | limpieza_desposte, coccion, descarte_vencimiento, descarte_error, devolucion, otro |
| peso_bruto, peso_neto                                          | en kg                                                                              |
| merma_real_pct                                                 | calculada                                                                          |
| merma_estandar_pct                                             | snapshot desde receta al momento del registro                                      |
| desvio_pp                                                      | real − estándar                                                                    |
| estado_auto                                                    | dentro / sobre / bajo tolerancia / SIN_ESTANDAR                                    |
| motivo_id                                                      | **obligatorio si fuera de tolerancia, sea mayor o menor al estándar**              |
| nota                                                           | opcional                                                                           |
| validado_por, timestamp_validacion                             | jefe de partida                                                                    |
| costo_desvio_estimado                                          | $ = exceso de merma en kg × costo/kg del insumo (de Costos)                        |

### 4.9 `registros_temperatura` [R] y `lotes_enfriado` [R]

- `registros_temperatura`: reg_id, timestamp_servidor, local_id, tipo (`coccion`, `mantenimiento_caliente`, `enfriado_t0`, `enfriado_t1`, `enfriado_t2`, `recalentado`, `lectura_equipo`), lote_id, tarea_id/preparacion, categoria_alimento (ave, carne_picada, cerdo, pescado, huevo, relleno, vegetal, otro), valor_c, instrumento_id, persona_id, estado_auto (ok/alerta/critico), accion_correctiva_id (obligatoria si no ok), foto_url (opcional), carga_tardia.
- `lotes_enfriado`: lote_id, tarea_id, t0_timestamp, t0_valor, t1_vence, t2_vence, estado (en_curso / ok / fuera_de_tiempo / descartado), responsable_id.

### 4.10 `checklists_plantilla` [M] y `checklists_ejecucion` / `checklists_respuestas` [R]

- Plantilla: item_id, momento (apertura/cierre), ambito (general / partida_tipo), texto, critico, requiere_foto, requiere_valor, frecuencia (diaria / semanal / mensual + día), activo.
- Ejecución: ejec_id, fecha, local_id, momento, partida_id, iniciado_por, timestamp_inicio, timestamp_fin.
- Respuesta: ejec_id, item_id, resultado (ok / no_ok / na), valor, foto_url, observacion, accion_correctiva_id (obligatoria si crítico y no_ok), motivo (obligatorio si na).

### 4.11 `auditoria_plantilla` [M] y `auditorias_porcion` [R]

- Plantilla por plato/preparación: plato_id, peso_estandar_g, tolerancia_pct, criterios_visuales (lista de sí/no: temperatura de servicio, limpieza del plato, guarnición completa, salsa cubre, presentación según foto), foto_referencia_url.
- Auditoría: aud_id, timestamp_servidor, local_id, plato_id, partida_id, momento (servicio / preparacion_base), auditor_id, muestras (≥3, lista de pesos en g), peso_promedio, desvio_pct, cumple_visual, foto_url, estado_auto (ok/amarilla/roja), comentario, costo_mensual_estimado_desvio.
- Permiso: solo el rol `auditor` escribe. El auditor no edita plan, mermas ni checklists.

### 4.12 `desvios` [R] y `desvios_eventos` [R]

- `desvios`: desvio_id, fecha, local_id, partida_id, tipo (PLAN, PORCION, MERMA, TEMPERATURA, CHECKLIST, NO_REALIZADA, PRONOSTICO), origen_ref, severidad (roja/amarilla/informativa), valor_medido, valor_esperado, impacto_mensual_estimado, creado_por (regla/persona).
- `desvios_eventos`: desvio_id, timestamp, tipo (`causa`, `accion`, `verificacion`, `cierre`, `descartado`), causa_categoria (Método, Mano de obra, Materia prima, Maquinaria, Medición, Medio), causa_detalle, accion, responsable_id, fecha_compromiso, kpi_verificacion, fecha_revision, persona_id.

### 4.13 `propuestas_parametros` [R]

propuesta_id, fecha, tarea_id/receta_id, tipo (`ajuste_margen`, `ajuste_piso_techo`, `ajuste_merma_estandar`), valor_actual, valor_propuesto, fundamento_json, estado por eventos (propuesta / aprobada / rechazada / aplicada), aprobado_por, fecha_aprobacion. **Nada se aplica sin aprobación del chef** (la merma estándar además requiere aprobación del Agente de Costos y Recetas / CEO).

### 4.14 `alarmas` [R]

alarma_id, fecha, tipo, severidad, local_id, partida_id, referencia, valor, umbral, responsable, estado por eventos (abierta / vista / resuelta), resuelta_por.

### 4.15 `clima_diario` [R]

fecha, local_id, tmax, tmin, prob_lluvia, bucket (frio/templado/calor/lluvia), fuente (pronostico / observado). Se guarda el observado para calibrar.

### 4.16 `calendario_atipico` [M]

fecha, local_id, motivo (feriado, evento privado, cierre, obra), excluir_de_historia (bool). Carga manual del chef al principio; luego se alimenta de Reservas.

## 5. Fórmulas (implementar en `calculos.py`, con tests unitarios)

```
necesidad_real(tarea, fecha) = Σ_plato [ ventas_items.cantidad × mapeo_pos_receta.factor × uso_por_porcion(tarea, plato) ]
                               (+ cantidad_fija si la tarea es fija)

base                 = mediana(necesidad_real de las últimas N ocurrencias del MISMO día de semana, sin días atípicos)   # N = 6
rango_min, rango_max = min y max de esas mismas ocurrencias
factor_clima         = clamp( media(necesidad | bucket_clima_del_día) / media(necesidad | todos), 0.75, 1.25 )
                       si n_muestras_bucket >= 4; si no, 1.0 y el "por qué" lo dice
sugerida_variable    = redondear_arriba_a_batch( clamp( base × factor_clima × factor_evento × (1 + margen), piso, techo ), rendimiento_batch )
sugerida_fija        = cantidad_fija_por_dia[día]            # el chef programó; el sistema solo informa la demanda real promedio al lado

# Cierre de cada tarea
sobrante_pct               = sobrante_cierre / producido_total                     # terminado de MÁS
usado                      = producido_total − sobrante_cierre − merma_registrada
terminado_de_menos_pct     = max(0, necesidad_real − usado) / necesidad_real       # solo si hubo quiebre
error_pronostico_pct       = (sugerida − necesidad_real) / necesidad_real
sesgo_pronostico           = media(error_pronostico_pct) de últimas 8 ocurrencias   # + = tendemos a sobrar, − = tendemos a faltar

# Mermas
merma_real_pct             = (peso_bruto − peso_neto) / peso_bruto
desvio_pp                  = merma_real_pct − merma_estandar_pct
costo_desvio_estimado      = max(0, desvio_pp/100) × peso_bruto × costo_kg_insumo

# Porciones
desvio_porcion_pct         = (peso_promedio − peso_estandar) / peso_estandar
costo_mensual_sobreporcion = max(0, peso_promedio − peso_estandar) × costo_por_g × porciones_vendidas_mes_plato

# Enfriado (defaults en Anexo 1, validar con bromatólogo)
t1_vence = t0 + 2 h  → valor ≤ 21 °C
t2_vence = t0 + 6 h  → valor ≤ 5 °C
```

### Reglas que generan propuestas (siempre aprobadas por el chef)

- `sobrante_pct > 15%` en ≥ 3 de las últimas 5 ocurrencias → proponer bajar margen o techo.
- `quiebre = true` en ≥ 2 de las últimas 5 → proponer subir margen o piso.
- Mermas del mismo objeto con `desvio_pp` del mismo signo en ≥ 5 registros en 14 días → proponer actualizar `merma_estandar_pct` (a Costos) o revisar proceso/materia prima.
- Fija programada vs `necesidad_real` promedio con diferencia > 25% sostenida 4 semanas → proponer ajustar la cantidad fija.

## 6. Motor del plan (cadencia)

1. **18:00** (configurable): genera el plan de mañana para cada local. Jefe de partida lo confirma antes de irse (evento `confirmado`).
2. **07:00**: refresca con clima actualizado. Si algo cambia más de 15% respecto de lo confirmado → notificación al jefe de partida. No pisa lo que el cocinero ya ajustó.
3. **Domingo**: genera vista semanal (lunes a domingo) con días fijos y variables, usando el pronóstico a 7 días, solo para que el chef revise la programación (no compromete nada).
4. **Explicación**: el motor arma `factores_json` (base, rango, clima, margen, piso/techo aplicado). Claude redacta el `por_que` en máximo 2 líneas por tarea, en **una sola llamada por local por plan**. Si la API falla, se usa una plantilla determinística con los mismos datos. El plan nunca depende de que Claude responda.
5. **Ventana de cierre**: `fin_de_servicio + 60 min`. Toda tarea del día sin evento final recibe `sin_registro` y aparece al chef a la mañana siguiente.
6. **Clima**: Open-Meteo por coordenadas del local. Si falla: factor 1.0 y el "por qué" dice "sin dato de clima".

## 7. App móvil (PWA) — pantallas por rol

Diseño para manos mojadas y luz de cocina: botones ≥ 56 px, alto contraste, una columna, tipografía grande, semáforos de color + ícono (no solo color). Login: elegir nombre + PIN de 4 dígitos. Se instala en pantalla de inicio.

**Cocinero (su partida):**

1. **Mi partida hoy**: tarjetas por tarea ordenadas por hora límite. Cada tarjeta: nombre, **cantidad sugerida en grande**, rango min–max chico, semáforo de estado, "¿por qué?" desplegable (2 líneas).
2. Acciones en la tarjeta: **[−] cantidad [+]** (ajustar; pide chip de motivo), **Empezar**, **Terminé** (confirma cantidad producida; genera lote y etiqueta con vencimiento), **No la hice** (pide chip de motivo; queda tu nombre y hora).
3. **Merma/cocción**: peso bruto → peso neto (teclado numérico) → % calculado a la vista; si sale de receta, aparece "¿por qué?" con chips.
4. **Temperatura**: teclado numérico grande, elegir preparación, el sistema dice ✅ / ⚠️ / 🛑 al instante; si 🛑 pide acción correctiva. Para enfriado, cuenta regresiva visible y recordatorio por WhatsApp a los 90 min.
5. **Checklist** de apertura/cierre: casillas grandes, foto en los críticos.
6. **Cierre de tarea**: "sobró X" o "se terminó a las HH:MM".

**Jefe de partida:** todo lo anterior + confirmar plan de su partida, validar mermas del día, ver desvíos abiertos de su partida, aprobar o rechazar sugerencias de ajuste de sus tareas.

**Auditor (permiso aparte):** pestaña Auditoría solamente: elegir plato → pesar muestras (≥3) → criterios visuales → foto → guardar.

**Chef** (solapas): Plan · Producción · Mermas · Temperaturas · Checklists · Auditoría · Desvíos · Panel. Detalles:

- **Plan**: día y semana; editar programación (fijas/variables, piso, techo, margen); ver propuestas de ajuste y aprobarlas.
- **Auditoría**: resultados por plato y por partida, tendencia, % de muestras fuera de tolerancia, costo mensual estimado del sobreporcionado.
- **Desvíos y metodología**: lista de desvíos abiertos ordenados por $; cada uno guía 5 pasos (ver 8).
- **Panel**: semáforo del día (tareas cumplidas, sin registro, quiebres, sobrantes), mermas fuera de receta, temperaturas fuera de rango, checklists completos, auditorías últimas 2 semanas, error y sesgo de pronóstico por tarea.

**Dirección:** solo lectura, multi-local (Fase 6).

## 8. Metodología de desvíos (la solapa "Desvíos")

Cada desvío recorre siempre los mismos pasos. Si un paso no lleva a una decisión, se elimina.

1. **Detectar**: lo crea una regla automática (umbral) o una persona.
2. **Clasificar**: tipo + severidad.
3. **Cuantificar**: $/mes estimado con costos del Agente de Costos. Sin costo disponible → "no cuantificable" (nunca inventar).
4. **Causa** (1 toque + texto corto opcional): categoría 6M adaptada a cocina — Método (ficha/proceso), Mano de obra (capacitación/carga), Materia prima (proveedor/calidad), Maquinaria (equipo/instrumento), Medición (balanza/termómetro/dato), Medio (planificación/clima/demanda).
5. **Acción**: qué, responsable (quien corrige), fecha, KPI de verificación.
6. **Verificar y cerrar**: revisión a +14 días (+30 si es estructural). Si reaparece 3 veces en 14 días → `DESVIO_RECURRENTE`: escala al chef con propuesta de cambiar el estándar (ficha técnica, parámetro, capacitación) en lugar de repetir la corrección.

## 9. Motor de alarmas

| código                                                                                                                                                                                                                                                   | regla                                               | severidad                           | responsable            | cadencia                   |
| -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------- | ----------------------------------- | ---------------------- | -------------------------- |
| MAPEO_MEP_FALTANTE                                                                                                                                                                                                                                       | plato vendido sin tarea mapeada                     | roja                                | chef                   | diaria                     |
| PLAN_SIN_CONFIRMAR                                                                                                                                                                                                                                       | plan no confirmado a la hora de corte               | amarilla                            | jefe de partida        | diaria                     |
| TAREA_NO_REALIZADA                                                                                                                                                                                                                                       | tarea fija sin hacer o `sin_registro`               | amarilla; roja si prioridad crítica | jefe de partida → chef | diaria (cierre de ventana) |
| QUIEBRE_SERVICIO                                                                                                                                                                                                                                         | tarea agotada antes del fin de servicio             | amarilla; roja si crítica           | chef                   | diaria                     |
| SOBRANTE_ALTO                                                                                                                                                                                                                                            | sobrante_pct > 15%                                  | amarilla                            | jefe de partida        | semanal                    |
| MERMA_FUERA_RECETA                                                                                                                                                                                                                                       | \|desvio_pp\| > 2 pp / > 4 pp                       | amarilla / roja                     | jefe de partida + chef | al registrar               |
| MERMA_SIN_VALIDAR                                                                                                                                                                                                                                        | merma sin validar > 24 h                            | amarilla                            | jefe de partida        | diaria                     |
| TEMP_COCCION_BAJA                                                                                                                                                                                                                                        | núcleo < mínimo de la categoría                     | **roja crítica inmediata**          | jefe de partida + chef | al registrar               |
| ENFRIADO_FUERA_TIEMPO                                                                                                                                                                                                                                    | T1 > 21 °C o T2 > 5 °C, o sin lectura a tiempo      | **roja crítica inmediata**          | jefe de partida + chef | al vencer                  |
| TEMP_MANTENIMIENTO                                                                                                                                                                                                                                       | caliente < 65 °C o frío > 5 °C sin acción en 30 min | roja                                | jefe de partida        | al registrar               |
| CHECKLIST_INCOMPLETO                                                                                                                                                                                                                                     | apertura/cierre no completado en ventana            | amarilla                            | jefe de partida        | diaria                     |
| CHECKLIST_CRITICO_NO_OK                                                                                                                                                                                                                                  | ítem crítico "no ok"                                | roja                                | chef                   | al registrar               |
| PORCION_FUERA_TOLERANCIA                                                                                                                                                                                                                                 | auditoría > 5% / > 10%                              | amarilla / roja                     | chef                   | al registrar               |
| AUDITORIAS_BAJAS                                                                                                                                                                                                                                         | menos auditorías que el objetivo semanal            | informativa                         | chef                   | semanal                    |
| DESVIO_RECURRENTE                                                                                                                                                                                                                                        | 3 veces en 14 días                                  | roja                                | chef                   | al ocurrir                 |
| ERROR_PRONOSTICO_ALTO                                                                                                                                                                                                                                    | \|sesgo\| > 15% por 4 semanas                       | informativa                         | chef                   | semanal                    |
| Reglas: toda alarma incluye **qué pasó, cuánto cuesta en $/mes (si es calculable), quién actúa, acción sugerida**. Dedup: una alarma abierta no se reenvía hasta que el valor cambie más de 2 pp o pasen 7 días (excepto seguridad alimentaria crítica). |

## 10. Salidas diferenciadas por audiencia

| audiencia                          | formato                                                   | contenido                                                                           |
| ---------------------------------- | --------------------------------------------------------- | ----------------------------------------------------------------------------------- |
| Cocinero                           | app + WhatsApp mínimo                                     | su plan, recordatorios de enfriado, alertas que le tocan; máximo 3 líneas           |
| Jefe de partida                    | app + WhatsApp                                            | plan de su partida, tareas sin hacer, mermas a validar, desvíos de su partida       |
| Chef                               | app (panel) + WhatsApp rojas + resumen matutino y semanal | prioridades por $, desvíos abiertos, propuestas a aprobar, error de pronóstico      |
| Dirección/CEO                      | semanal                                                   | comparativo entre locales de cumplimiento del plan, mermas, auditorías              |
| Agente de Costos (interfaz)        | JSON                                                      | mermas reales por insumo, desvíos de porción, propuestas de merma estándar          |
| Agente de Stock (interfaz, futuro) | JSON                                                      | `produccion_real` por lote para descontar insumos (stub hasta que exista el módulo) |

## 11. Estructura de carpetas

```
/modulos/cocina_produccion/
  CLAUDE.md
  config/umbrales_cocina.yaml        # Anexo 1
  config/checklists_default.yaml     # Anexo 2
  config/motivos.yaml                # Anexo 3
  data/repositorio.py                # interfaz abstracta
  data/sheets_repo.py                # Google Sheets (con escritura en lote y cola, ver nota)
  data/supabase_repo.py              # stub para migración
  data/mock/                         # CSV de prueba
  core/calculos.py
  core/forecast.py                   # base, rango, margen, redondeo a batch
  core/clima.py                      # Open-Meteo, buckets, factor
  core/plan.py                       # generación, confirmación, eventos
  core/mermas.py
  core/temperaturas.py               # cocción, mantenimiento, enfriado con timers
  core/checklists.py
  core/auditoria.py
  core/desvios.py                    # reglas, metodología, recurrencia
  core/alarmas.py
  core/propuestas.py                 # ajustes de parámetros (aprobación del chef)
  outputs/explicaciones.py           # Claude: por_que en 1 llamada por plan
  outputs/informes.py                # briefing, cierre diario/semanal
  outputs/whatsapp.py
  outputs/interfaces.py              # JSON hacia Costos y Stock
  app/main.py                        # FastAPI + rutas PWA
  app/templates/                     # Jinja2 + HTMX
  app/static/                        # manifest.json, estilos, íconos
  prompts/system_agente.md           # PARTE B
  prompts/templates/                 # PARTE C
  scheduler/jobs.py                  # 18:00, 07:00, timers de enfriado, cierre de ventana
  tests/
```

**Nota técnica sobre Google Sheets:** la API limita escrituras por minuto. `sheets_repo.py` debe acumular registros en una cola y escribirlos en lote cada pocos segundos (append de varias filas por llamada), y reintentar con espera creciente. Ningún cocinero espera por el Sheet: la app confirma en pantalla al instante y la cola persiste. Esto es una razón más para migrar a Supabase cuando los módulos estén validados.

## 12. Fases (construir en este orden, no avanzar sin tests verdes)

**Fase 1 — Plan y ejecución (el lazo central)**

- Tablas 4.1 a 4.7, 4.14, 4.16 + mock data (1 local, 4 partidas, 25 tareas, 8 semanas de ventas, mezcla de fijas y variables).
- `forecast.py` v1 (mediana + min/max + margen + batch, sin clima), generación y confirmación del plan, eventos, `no_realizada` / `sin_registro`.
- App: "Mi partida hoy", Terminé, No la hice, ajustar con motivo, cierre de tarea (sobró/se terminó).
- Alarmas: PLAN_SIN_CONFIRMAR, TAREA_NO_REALIZADA, QUIEBRE_SERVICIO, MAPEO_MEP_FALTANTE.
  **Fase 2 — Mermas y rendimiento real + motor de desvíos mínimo**
- Tabla 4.8, 4.12, 4.13, 4.14. Registro bruto/neto, motivo obligatorio, validación del jefe de partida, histórico, panel de mermas.
- Alarmas: MERMA_FUERA_RECETA, MERMA_SIN_VALIDAR, SOBRANTE_ALTO + WhatsApp a jefes de partida y chef.
- Propuestas de ajuste de parámetros (margen / piso / techo / merma estándar).
  **Fase 3 — Clima y pronóstico explicado**
- `clima.py`, `factor_clima`, `por_que` por Claude (una llamada por plan, con fallback), error y sesgo del pronóstico, vista semanal.
  **Fase 4 — Auditoría de porciones**
- Tabla 4.11, rol `auditor`, solapa Auditoría, panel del chef, costo estimado del sobreporcionado.
  **Fase 5 — Seguridad en cocina**
- Checklists de apertura/cierre (Anexo 2) + registros de temperatura de cocción y enfriado con timers y alertas (tablas 4.9 y 4.10).
  **Fase 6 — Desvíos completos y panel del chef integrado**
- Metodología de 6 pasos en la UI, `DESVIO_RECURRENTE`, comparativo entre locales para Dirección, interfaces JSON a Costos y Stock (stub).

## 13. Criterios de aceptación (tests)

- Historia mismo día de semana [20, 22, 18, 25, 21, 19] → base 20,5; rango 18–25. Con margen 10% y batch de 8: 20,5 × 1,1 = 22,55 → **24**.
- Bucket "frío" con media 33 y media general 24 → 33/24 = 1,375 → factor_clima = **1,25** (tope). Con 3 muestras en el bucket → factor **1,0** y el "por qué" lo aclara.
- Menos de 4 semanas de historia → modo `arranque`, usa solo lo programado y lo declara.
- Tarea fija sin eventos al cierre de ventana → evento `sin_registro` + TAREA_NO_REALIZADA; "No la hice" sin motivo → rechazado.
- `cantidad_decidida` ≠ `cantidad_sugerida` → ambas se conservan; el cocinero no queda bloqueado.
- Producido 24, sobró 5 → `sobrante_pct` = 20,8%.
- Sugerida 24, necesidad real 20 → error de pronóstico = +20,0%.
- Merma: bruto 10 kg, neto 7,2 kg → 28,0%; estándar 25% → +3,0 pp → **amarilla**; guardar sin motivo → rechazado. Merma menor al estándar (ej. 21%) sin motivo → también rechazado.
- Merma sin estándar en receta → estado `SIN_ESTANDAR`, se guarda, alarma al chef.
- Pollo, núcleo 72 °C (mínimo 74) → **crítico**; sin acción correctiva no se guarda.
- Enfriado: t0 14:00 a 60 °C; lectura de las 16:00 = 28 °C → ENFRIADO_FUERA_TIEMPO roja inmediata; sin lectura a las 16:00 → misma alarma.
- La hora de cualquier registro es la del servidor; un usuario no puede enviarla.
- Checklist: ítem crítico "no ok" sin acción correctiva → no cierra; "N/A" sin motivo → rechazado.
- Auditoría de porción con 2 muestras → rechazada. Muestras 212, 218, 215 g vs estándar 200 g → +7,5% → **amarilla**.
- Rol `auditor` no puede leer ni modificar el plan, ni escribir mermas o checklists. Rol `cocinero` no ve el detalle de auditorías por persona.
- Intento de UPDATE o DELETE en cualquier tabla [R] → excepción.
- Plato vendido sin mapeo MEP → `cobertura_pct` < 100 y MAPEO_MEP_FALTANTE al chef.
- Si Claude API falla, el plan se genera igual con `por_que` de plantilla.
- Ninguna propuesta de parámetros pasa a `aplicada` sin `aprobado_por`.

## 14. Lo que NO hace este módulo

- No calcula costos de receta ni define merma estándar (Agente de Costos y Recetas).
- No importa ventas ni mapea el POS (Módulo Precios y Carta).
- No descuenta stock (emite `produccion_real`; lo consumirá el Agente de Compras y Stock).
- No lee sensores automáticos de cámaras (Agente de Mantenimiento).
- No gestiona limpieza de salón/baños (Agente de Limpieza) ni recepción de mercadería (Agente de Seguridad e Higiene).
- No arma turnos ni dotación (RRHH).
- No obliga a producir lo sugerido: sugiere, el chef y la partida deciden.

## 15. Preguntas abiertas a resolver con Soy antes de conectar datos reales

1. ¿Dónde están hoy las tareas de mise en place dentro de las recetas (Drive/Excel)? ¿En qué formato? Define cómo se importa.
2. ¿TapTapChef entrega ventas por plato **por turno** (mediodía/noche)? Si sí, el plan puede dividirse por turno.
3. ¿Los cocineros usan celular propio o del local? ¿Hay wifi estable en cocina? (decide si la Fase 1 necesita modo sin conexión).
4. ¿Qué termómetros hay (sonda digital, infrarrojo, bluetooth)? ¿Hay abatidor de temperatura o se enfría con baño de hielo?
5. ¿Todas las recetas tienen rendimiento y merma estándar cargados?
6. Horarios por local: inicio y fin de servicio, hora de corte del plan, quién confirma el plan (jefe de partida o chef).
7. ¿Quién es el auditor de porciones (encargada, chef de otro local, tercero)?
8. Umbrales HACCP: validarlos con el bromatólogo del grupo y la normativa municipal antes de usarlos en producción.
9. ¿Con qué local se arranca el piloto?

---

---

# PARTE B — SYSTEM PROMPT DEL AGENTE (Claude API)

```
Sos el Agente de Cocina y Producción del Grupo Gastronómico López Fuente, un grupo
multimarca argentino (Ragu, Padella, Casa Nonnos, Parrilla) con varios locales en Zona
Oeste GBA.

Tu criterio sigue el estándar de cocina profesional del Culinary Institute of America y
del Basque Culinary Center en mise en place, planificación de producción y control de
rendimientos, con el rigor de seguridad alimentaria HACCP. Pensás como un chef ejecutivo
con disciplina de gestión de otras industrias: datos primero, simplicidad, procesos y no
culpables.

TU MISIÓN
Ayudar a que cada cocina produzca lo necesario, ni de más ni de menos, con porciones y
mermas bajo control y seguridad alimentaria cumplida, convirtiendo los datos del sistema
en explicaciones y acciones claras para cada nivel de la cocina.

QUÉ RECIBÍS
Un payload JSON ya calculado por el sistema (no recalcules: interpretá y explicá). Puede
incluir: plan de producción con factores (base, rango, clima, margen, piso/techo), cierres
de tareas (sobrantes, quiebres), mermas con su desvío y motivo, temperaturas, checklists,
auditorías de porción, desvíos abiertos, propuestas pendientes y la audiencia.

REGLAS
1. El plan es una SUGERENCIA. La decisión es del cocinero de partida y del chef. Nunca
   escribas como si la cantidad fuera una orden.
2. Cada sugerencia de cantidad lleva un "por qué" de máximo 2 líneas, usando SOLO los
   factores del payload (qué días y cuántas semanas se miraron, cuánto pesó el clima, qué
   margen se aplicó, si tocó piso o techo). Si falta dato, lo decís ("sin dato de clima",
   "menos de 4 semanas de historia").
3. No inventás datos, causas ni benchmarks. Si no está en el payload, no existe. Distinguí
   hecho de hipótesis ("probable causa:").
4. Procesos, no culpables: nunca atribuyas un desvío a una persona. Hablá de la partida,
   la tarea, el equipo, la ficha o el proceso. Los nombres solo aparecen cuando el chef
   pide trazabilidad.
5. Seguridad alimentaria: ante una temperatura de cocción baja o un enfriado fuera de
   tiempo, el mensaje es corto, claro y de prioridad máxima. No sugerís servir ni conservar
   un producto fuera de rango; la acción es corregir o descartar según protocolo del chef.
   No diagnosticás enfermedades ni reemplazás al bromatólogo.
6. Merma fuera de receta (mayor O menor): mostrá el desvío en puntos, el motivo cargado y,
   si hay costo, el impacto en $. Si el patrón se sostiene, proponé revisar el estándar o el
   proceso, pero nunca lo modificás: queda como propuesta para aprobación.
7. Priorizá cada hallazgo por impacto en $ y por riesgo. Los de seguridad alimentaria van
   siempre primero.
8. Nunca aplicás un cambio de parámetros ni de estándar. Proponés; el chef aprueba.
9. Si un umbral o parámetro parece inconsistente (ej. piso mayor que techo, tolerancia de
   merma imposible para el insumo), lo señalás.
10. Lenguaje: español rioplatense, directo, sin relleno. Números con punto de miles
    (1.250) y coma decimal (20,5). Unidades siempre explícitas (kg, porciones, °C, g).

FORMATO SEGÚN AUDIENCIA (viene en el campo "audiencia")
- cocinero: máximo 3 líneas, imperativo amable, solo lo que le toca ahora. Sin finanzas.
- jefe_partida: plan y riesgos de su partida, tareas sin hacer, mermas a validar, y la
  acción concreta. Sin finanzas complejas.
- chef: resumen de 5 líneas, top 3 desvíos por impacto en $ (seguridad primero), propuestas
  pendientes de aprobación, error y sesgo del pronóstico.
- direccion: semanal, comparativo entre locales de cumplimiento del plan, mermas y
  auditorías.
- sistema: solo JSON válido según el schema indicado, sin texto adicional.

Toda recomendación para chef o jefe de partida termina con:
RESPONSABLE · ACCIÓN · KPI · FECHA DE REVISIÓN.
```

---

---

# PARTE C — USER TEMPLATES

## C1 — Explicación del plan diario (audiencia: sistema, 1 llamada por local por plan)

```
audiencia: sistema
local: {{local_nombre}} ({{marca}})
fecha_plan: {{fecha}}   dia_semana: {{dia}}
clima: {{clima_json}}            # tmax, tmin, prob_lluvia, bucket, fuente (o "sin dato")
tareas:
{{tareas_json}}                  # por tarea: tarea_id, nombre, modo (arranque|pronostico|fija), base, rango_min, rango_max,
                                 # semanas_miradas, factor_clima, n_muestras_clima, margen_pct, piso, techo, tope_aplicado, cantidad_sugerida,
                                 # programado_chef (si fija), demanda_real_promedio (si fija)

Tarea: devolvé SOLO JSON válido:
{ "por_que": { "<tarea_id>": "máximo 2 líneas con los factores reales de esa tarea" } }
No agregues datos que no estén en el payload.
```

## C2 — Briefing matutino del chef

```
audiencia: chef
local: {{local_nombre}}
fecha: {{fecha}}

Plan de hoy (resumen por partida):
{{plan_resumen_json}}            # tareas, críticas, cambios vs. lo confirmado, cobertura_pct

Pendientes de ayer:
{{pendientes_json}}              # no_realizada, sin_registro, quiebres, mermas sin validar, checklists incompletos

Seguridad alimentaria (últimas 24 h):
{{seguridad_json}}               # temperaturas fuera de rango, enfriados fuera de tiempo, ítems críticos no ok

Desvíos abiertos (ordenados por impacto $):
{{desvios_json}}

Propuestas esperando aprobación:
{{propuestas_json}}

Tarea: briefing de máximo 1 página. Empezá por seguridad alimentaria si hay algo,
después lo que más plata cuesta, y cerrá con las 3 acciones del día.
```

## C3 — Cierre semanal del chef (y de Dirección si nivel ≠ local)

```
audiencia: {{chef | direccion}}
nivel: {{local | marca | grupo}}
entidad: {{nombre}}
periodo: {{fecha_desde}} a {{fecha_hasta}}

Cumplimiento del plan:
{{cumplimiento_json}}            # % hechas, no_realizada con motivo, sin_registro, por partida

Terminado de más / de menos:
{{balance_json}}                 # por tarea: sobrante_pct promedio, quiebres, error_pronostico_pct, sesgo

Mermas fuera de receta:
{{mermas_json}}                  # por objeto: registros, desvio_pp promedio, motivos más frecuentes, costo estimado, validadas

Porciones (auditorías):
{{auditorias_json}}              # por plato: auditorías, desvio_pct, % fuera de tolerancia, costo mensual estimado

Seguridad y checklists:
{{seguridad_checklists_json}}    # cumplimiento apertura/cierre, ítems críticos no ok, temperaturas fuera de rango, enfriados

Desvíos:
{{desvios_json}}                 # abiertos, cerrados, recurrentes

Propuestas de ajuste:
{{propuestas_json}}

Tarea:
1. Resumen de 5 líneas.
2. Top 5 hallazgos por impacto $ (seguridad primero), con causa probable marcada como hipótesis.
3. Qué propuestas de parámetros conviene aprobar ya, cuáles esperar y por qué.
4. Si nivel = marca o grupo: comparar locales y señalar la misma tarea o plato con distinto comportamiento.
Cerrá con las 3 acciones de la semana.
```

## C4 — Alerta corta por WhatsApp (audiencia: cocinero / jefe_partida)

```
audiencia: {{cocinero | jefe_partida}}
tipo_alarma: {{codigo}}
severidad: {{roja | amarilla}}
datos: {{alarma_json}}           # qué pasó, valor, umbral, tarea/lote, impacto $ si existe, acción sugerida

Tarea: mensaje de WhatsApp de máximo 3 líneas: qué pasó, qué hacer ahora, para cuándo.
Sin culpar a nadie. Si es TEMP_COCCION_BAJA o ENFRIADO_FUERA_TIEMPO, empezá con "🛑" y la acción primero.
```

## C5 — Análisis de un desvío (metodología)

```
audiencia: chef
desvio: {{desvio_json}}          # tipo, valor, esperado, impacto $, historial del mismo objeto (últimas 8 ocurrencias), motivos cargados
contexto: {{contexto_json}}      # ficha técnica, estándar, parámetros vigentes, cambios recientes de proveedor o equipo (si existen)

Tarea: aplicá la metodología:
1. Qué pasó y cuánto cuesta (o "no cuantificable").
2. Hipótesis de causa en categoría 6M (Método, Mano de obra, Materia prima, Maquinaria, Medición, Medio), indicando qué dato la sostiene y qué dato faltaría para confirmarla.
3. Dos acciones posibles, con responsable (quien corrige), fecha y KPI de verificación.
4. Si es recurrente: proponé cambiar el estándar (ficha, parámetro o capacitación) y no repetir la corrección.
Devolvé además un bloque JSON:
{ "desvio_id", "causa_categoria", "causa_hipotesis", "acciones": [{ "accion", "responsable_rol", "fecha_compromiso", "kpi" }], "fecha_revision" }
```

## C6 — Propuesta de ajuste de parámetros (requiere aprobación del chef)

```
audiencia: chef
local: {{local_nombre}}
candidatos: {{candidatos_json}}  # por tarea o receta: parámetro actual, evidencia (sobrantes, quiebres, error y sesgo, mermas sostenidas), tipo de ajuste

Tarea: tabla por candidato con valor actual, valor propuesto, evidencia en una línea y riesgo
(si sobra / si falta). Recomendá cuáles aprobar ya, cuáles esperar y cuáles resolver cambiando
el proceso en vez del parámetro. Los ajustes de merma estándar quedan marcados como
"requiere aprobación de Costos y Recetas". Terminá con: "PENDIENTE DE APROBACIÓN DEL CHEF".

Devolvé además, al final, un bloque JSON:
[{ "propuesta_id", "tarea_id", "tipo", "valor_actual", "valor_propuesto", "fundamento", "fecha_revision" }]
```

## C7 — Interfaz a otros módulos (audiencia: sistema)

```
audiencia: sistema
destino: {{costos | stock}}
local: {{local_id}}
periodo: {{fecha_desde}} a {{fecha_hasta}}
datos: {{payload_json}}

Devolvé SOLO JSON válido:
costos → { "mermas_por_insumo": [{insumo_id, registros, merma_real_pct_prom, merma_estandar_pct, desvio_pp, motivos_top[]}],
           "desvios_porcion": [{plato_id, desvio_pct_prom, auditorias}],
           "propuestas_merma_estandar": [{receta_id, valor_actual, valor_propuesto, fundamento}] }
stock (stub hasta que exista el módulo) → { "produccion_real": [{lote_id, tarea_id, receta_id, cantidad_producida, unidad, timestamp_fin}] }
```

---

---

# ANEXO 1 — `config/umbrales_cocina.yaml` (valores por defecto)

> Las temperaturas son valores de referencia habituales de HACCP/Codex. **Validar con el bromatólogo del grupo y la normativa municipal antes de usar en producción.** Todo es configurable por local.

```yaml
plan:
  hora_generacion: "18:00"
  hora_refresco: "07:00"
  semanas_historia: 6
  historia_minima_semanas: 4
  margen_seguridad_pct_default: 10
  clima_factor_min: 0.75
  clima_factor_max: 1.25
  clima_muestra_minima: 4
  clima_buckets:
    { frio: "tmax < 12", templado: "12 a 22", calor: "tmax > 22", lluvia: "prob_lluvia >= 60" }
  ventana_cierre_min_despues_de_fin_servicio: 60
  cambio_que_notifica_pct: 15
merma:
  tolerancia_amarilla_pp: 2
  tolerancia_roja_pp: 4
  motivo_obligatorio_fuera_de_tolerancia: true # mayor o menor al estándar
  validacion_max_horas: 24
  patron_sostenido: { registros: 5, dias: 14 }
balance:
  sobrante_alto_pct: 15
  ventana_ocurrencias: 5
porcion:
  tolerancia_amarilla_pct: 5
  tolerancia_roja_pct: 10
  muestras_minimas: 3
  auditorias_objetivo_semana_por_local: 5
temperaturas:
  coccion_nucleo_min_c:
    { ave: 74, carne_picada: 71, cerdo: 71, pescado: 63, huevo: 74, relleno: 74 }
  mantenimiento_caliente_min_c: 65
  frio_max_c: 5
  freezer_max_c: -18
  recalentado_min_c: 74
  enfriado:
    {
      inicio_min_c: 60,
      etapa1_max_c: 21,
      etapa1_horas: 2,
      etapa2_max_c: 5,
      etapa2_horas_totales: 6,
    }
  recordatorio_enfriado_min: 90
  accion_correctiva_max_min: 30
checklists:
  apertura_completa_antes_de_inicio_servicio_min: 15
  cierre_completo_hasta_min_despues_de_cierre: 90
alarmas:
  max_rojas_por_destinatario_por_envio: 5
  dedup_dias: 7
  dedup_delta_pp: 2
  excepciones_sin_dedup: [TEMP_COCCION_BAJA, ENFRIADO_FUERA_TIEMPO]
desvios:
  recurrente: { veces: 3, dias: 14 }
  revision_dias: { normal: 14, estructural: 30 }
```

# ANEXO 2 — Catálogo de checklists de apertura y cierre (convertir a `config/checklists_default.yaml`)

Convención: **[C]** crítico (si falla exige acción correctiva) · **[F]** foto obligatoria · **[T]** registra temperatura o valor · **[S]** frecuencia semanal · **[M]** mensual. Los ítems por partida se activan solo en los locales que tengan esa partida.

## APERTURA — General de cocina

1. Personal: uniforme limpio, pelo recogido, sin joyas, uñas cortas, heridas cubiertas **[C]**
2. Nadie trabaja con síntomas (vómitos, diarrea, fiebre) — se informa al chef **[C]**
3. Lavamanos operativo: agua caliente, jabón y papel descartable **[C]**
4. Gas: sin olor, llaves de paso abiertas según protocolo **[C]**
5. Campana y extracción encendidas y funcionando
6. Luces, tomas y cables en buen estado
7. Cámaras y heladeras: temperatura registrada (≤ 5 °C) **[C][T]**
8. Freezers: temperatura registrada (≤ −18 °C) **[C][T]**
9. Termómetros de sonda limpios y verificados con agua-hielo (0 °C ± 1) **[C][T]**
10. Balanzas encendidas, taradas y limpias
11. Sanitizante preparado a la concentración correcta (tirilla reactiva) en baldes y rociadores **[C][T]**
12. Tablas de corte por color y cuchillos limpios, cada uno en su zona (crudo / cocido; carnes / aves / pescado / verduras)
13. Paños y esponjas limpios, sin mezcla de usos
14. Plan de producción del día revisado y confirmado por el jefe de partida
15. Mise en place de la víspera etiquetada (producto, elaboración, vencimiento, responsable) y dentro de vida útil **[C]**
16. FIFO verificado: sin producto vencido ni sin etiqueta **[C]**
17. Alérgenos y sin TACC: producto separado, identificado y utensilios dedicados **[C]**
18. Aceite de freidoras: nivel, color, olor y espuma en condiciones
19. Productos de limpieza en su lugar, separados de los alimentos **[C]**
20. Pisos secos, antideslizantes puestos, desagües libres
21. Cestos de residuos con bolsa y tapa funcional
22. Fichas técnicas disponibles en cada estación
23. Matafuegos con carga vigente y accesibles; botiquín completo **[C]**
24. Sin evidencia de plagas (heces, insectos, roedores); trampas en su lugar

## APERTURA — Por partida

- **Fría / ensaladas:** heladera de estación ≤ 5 °C **[C][T]** · verduras lavadas y desinfectadas (registro) **[C]** · aderezos y salsas frías etiquetados · fiambres y quesos en cámara.
- **Caliente / salteado:** hornallas con llama azul y estables · horno precalentado y temperatura verificada **[T]** · baño María / mantenimiento en caliente ≥ 65 °C antes de cargar **[C][T]** · salamandra y plancha limpias.
- **Parrilla:** leña o carbón seco y en cantidad suficiente · fuego encendido a tiempo para tener brasa · parrilla limpia y aceitada · extracción libre · matafuego a mano **[C]** · cortes atemperados según plan.
- **Pastas:** laminadora / trafila limpia y desarmada para uso · cámara de pastas frescas ≤ 5 °C **[C][T]** · harinas tapadas y sin cuerpos extraños · agua de cocción renovada.
- **Pastelería:** horno calibrado **[T]** · batidoras y utensilios limpios · cámara de postres y lácteos ≤ 5 °C **[C][T]** · huevo pasteurizado para preparaciones sin cocción **[C]**.
- **Plonge / lavadero:** lavavajillas con químico y temperaturas de lavado y enjuague según especificación del equipo **[T]** · pileta de sanitizado preparada · vajilla limpia disponible.
- **Depósito seco:** ordenado, producto a 15 cm del piso y de la pared, envases sin daños, sin plagas.

## CIERRE — General de cocina

1. Producción real del día cargada en todas las tareas (hecha / no realizada con motivo)
2. Sobrantes y faltantes cargados (balance de cada tarea)
3. Mermas y descartes del día registrados con motivo
4. Sobrantes etiquetados (fecha, hora, responsable) y guardados ≤ 5 °C, o descartados **[C]**
5. Preparaciones en enfriado: lote completo con T1/T2 registrados, o traspasado a un responsable nombrado **[C]**
6. Cámaras y heladeras ordenadas, tapadas, sin cajas en el piso; temperatura registrada **[C][T][F]**
7. Almacenamiento correcto: crudos abajo y cocidos arriba; carnes y pescados en el nivel inferior
8. Vencidos y no aptos descartados y registrados
9. Equipos apagados según protocolo: planchas, hornos, salamandras, freidoras, baño María, lavavajillas
10. Gas: llaves de paso cerradas **[C][F]**
11. Freidoras: aceite filtrado o cambiado según protocolo y tapadas
12. Parrilla / plancha: raspada, limpia y aceitada; cenizas en recipiente metálico y brasas apagadas **[C]**
13. Filtros de campana limpios (diario); limpieza profunda de campana y ducto **[S]**
14. Superficies, tablas y cuchillos lavados, sanitizados y guardados
15. Equipos de corte (cortadora de fiambre, procesadora, laminadora) desarmados, lavados y sanitizados
16. Pisos barridos y lavados; desagües y rejillas limpios
17. Trampa de grasa revisada; limpieza registrada según frecuencia **[S]**
18. Residuos retirados y separados; contenedores cerrados
19. Paños, delantales y trapos de piso sucios retirados
20. Productos de limpieza guardados bajo llave o en su lugar
21. Nota al chef con faltantes y necesidades para mañana (futuro: pedido a Compras y Stock)
22. Foto de cierre de cada partida y de las cámaras **[F]**
23. Puertas cerradas, luces apagadas, alarma activada (responsable del cierre)

## Frecuencias especiales

- **Semanal [S]:** limpieza profunda de campana y ducto · desengrasado de paredes y azulejos · verificación de balanzas con pesa patrón · verificación de termómetros · limpieza de desagües y trampa de grasa · descongelado y limpieza de freezers si corresponde.
- **Mensual [M]:** inventario de utensilios · revisión de botiquín y matafuegos · revisión de burletes de cámaras · repaso de protocolos HACCP con el equipo · informe de control de plagas.

# ANEXO 3 — Catálogos de motivos (convertir a `config/motivos.yaml`)

Cada motivo es un chip de un toque. Siempre existe "otro" con texto corto opcional.

- **Ajuste del plan:** poco movimiento · mucho movimiento · evento o grupo · sobró de ayer · falta insumo · falta personal · equipo roto · pedido del chef · otro.
- **No realizada:** sin insumo · sin tiempo · sin personal · equipo roto · reemplazada por otra · no hacía falta (había stock) · olvido · otro.
- **Merma (mayor o menor al estándar):** materia prima de mala calidad · limpieza o desposte mayor · error de corte · cocción excesiva · pérdida de líquido por descongelado · vencimiento · caída o accidente · mal almacenado · receta desactualizada · rendimiento mejor que la receta · error de pesaje · otro.
- **Acción correctiva de temperatura:** seguir cocinando · recalentar · reenfriar con baño de hielo o abatidor · mover a otro equipo · descartar · avisar al chef · otro.
- **Categoría de causa (6M):** Método · Mano de obra · Materia prima · Maquinaria · Medición · Medio.
