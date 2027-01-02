# Estado del proyecto

_Última actualización: 2027-01-02._ Este archivo dice solo **lo vigente**. Tiene que quedar por debajo de 200 líneas: lo terminado pasa a la historia ([docs/historia/estado-hasta-2026-12.md](historia/estado-hasta-2026-12.md), con todo lo anterior sin cambios).

## Dónde estamos

- **Fases 1 a 3 cerradas** (identidad, catálogo, recetario, costos, compras, facturas y pagos). **Fase 4 «Precios y Carta»:** Prompts 0 a 7 fusionados; el 8 (simulador, decisiones y objetivos) no empezó.
- Hay tres listas de trabajo, cada una con su archivo de prompts:
  1. **Revisión de staging de Soy** (`docs/prompts/2026-12-08-revision-staging-soy.md`), en PRs chicos.
  2. **Mejoras del sistema** (`docs/prompts/2026-12-09-mejoras-del-sistema.md`, en la rama `docs/prompts-mejoras-sistema`). Soy aprobó las 16 el 2026-12-09.
  3. **Módulo Cocina y Producción** (`docs/prompts/2026-12-09-cocina-y-produccion.md`, rama `docs/cocina-y-produccion`, Soy lo manda el 2026-12-28). 5 prompts en orden (0 → 4); el 0 es solo documentos y no frena lo abierto. La semana en papel se da por hecha.
- `main` está protegida con un ruleset: pide PR, pruebas en verde y aprobación.

## Facturas: qué está mal y cómo se corrige (ADR-0107)

- **En el PR `feat/factura-errores`:** aviso en las líneas de la ficha y panel con cada problema y cómo se corrige.
- **Pendiente (pedidos de Joaco, 2027-01-02):** botón «Asignar proveedor» en la materia prima; que Salud del sistema diga por qué no salen los mails.

## Cocina y Producción

- **Prompt 0 hecho (2026-12-28):** [plan](fases/cocina-plan.md) y ADR-0100 a 0103 (#198).
- **Prompt 1 fusionado (#209):** base, temperaturas, cocina en la ficha del local, vida útil y PIN ([cambios](modulos/41-cocina-base-lista-de-cambios.md)). Sin probar en local: las funciones `kitchen` y `kitchen-pin`.
- **Prompt 2A fusionado (#210):** checklists, temperaturas y alertas ([módulo](modulos/42-cocina-seguridad.md), ADR-0106).
- **Prompt 2B (`feat/cocina-lotes-base`):** lotes, enfriado, etiquetas, tarea programada y avisos ([módulo](modulos/43-cocina-lotes.md)). Sigue el Prompt 3: pantallas.
- **Para publicar:** cargar `PIN_PEPPER` en staging y correr de nuevo `test-superadmin.sql`.
- **Contarle a Soy:** las decisiones 1 a 6 del ADR-0106.

## Mejoras del sistema

Orden: 0 → 1 → 2 → 8 → 3 → 4; antes de producción, 5 → 6 → 7.

| Prompt | Qué                                                                                                                | Estado             |
| ------ | ------------------------------------------------------------------------------------------------------------------ | ------------------ |
| 0      | La app y la base en la misma región                                                                                | Hecho (2026-12-10) |
| 1      | El menú en una consulta y la campana sin falso cero                                                                | Fusionado (#139)   |
| 2      | Esqueletos de carga con la forma de cada pantalla                                                                  | Fusionado (#144)   |
| 8      | Estado corto y skills `nueva-pantalla` y `prompt-para-joaco`                                                       | Este PR            |
| 3      | Guardar en memoria lo que casi no cambia                                                                           | Fusionado (#149)   |
| 4      | Tope de 1 s por pantalla en las pruebas                                                                            | Sigue              |
| 5      | «Salud del sistema» (5.2) en este PR (ADR-0093); aviso de errores con Sentry (5.1) va en otro PR, con ADR          | En curso           |
| 6      | Controles de seguridad automáticos en GitHub (ADR-0094)                                                            | Este PR            |
| 7      | Lista de «antes de producción» (`docs/salida-a-produccion.md`), prueba de ataque y guía de restauración (ADR-0095) | Este PR            |

- **Regiones (Prompt 0):** la base de staging está en `us-west-2` (Oregón) y no se puede mover. La app pasó de `iad1` a `pdx1` el 2026-12-10. **Producción se crea en San Pablo: `sa-east-1` y `gru1`.** Mover staging implicaría un proyecto nuevo, así que queda para cuando se arme producción.
- **Prompt 1:** `core.my_menu_permissions` responde los permisos del menú en una llamada. Por dentro usa las mismas `has_permission_anywhere` y `permitted_group_ids`, con un tope de 100 por lista. Si falla, no se muestra ningún menú. Si no se pudieron leer los avisos, la campana, la barra lateral y el celular muestran «—». Las pgTAP 463 y la Vitest `menu-and-unread` controlan que las listas de `session.ts` y de la 463 sean las mismas.
- **Prompt 2:** las pantallas ya tenían carga (`Suspense` y armazón preparado por `cacheComponents` + `partialPrefetching`). Un `loading.tsx` habría vuelto a dibujar la barra lateral en cada clic, así que no se usó. `Loading kind=` admite panel, sheet, list, table o form (`components/ui/skeleton.tsx`). La Vitest `skeleton` avisa si una pantalla nueva no elige su forma. Los 4 `revalidatePath("/", "layout")` se dejan, con su motivo.
- **Prompt 3 (ADR-0090):** `"use cache: private"` de 60 s en el menú, los locales, el local activo, las medidas y los rubros. Nunca se comparte entre personas; quien cambia algo lo renueva con `updateTag` (`lib/cache-tags.ts`). Lo guardado lee la base con `createPrivateCacheClient` (Next prohíbe `connection()` ahí). Riesgo aceptado: a quien le quitan un permiso, el menú le puede mostrar la opción hasta 60 s; la base lo frena igual. Vitest `guardado-por-persona` y e2e del mismo nombre.
- **Falta medir el antes y el después** (Prompts 1 a 3) (Inicio y Recetas, con la red frenada) con la base local libre. Va en el resumen para Soy: «lo que se nota en la pantalla».

## Errores y avisos de la receta (pedido de Joaco, 2026-12-15)

- **Qué es (ADR-0097):** la ficha y el listado de Recetas dicen qué impide publicar (error rojo: sin ingredientes, sin pasos, sin rendimiento o una línea que ya no sirve) y qué deja el costo sin calcular (aviso amarillo), con un enlace a donde se arregla. «Enviar a revisión» con errores no envía: abre la lista.
- **Base:** `recipes.version_errors` es la regla única; `publish_issues` (ficha) e `issue_summary` (listado) la leen. pgTAP 504 y 050.
- **Falta:** una pestaña «Con problemas» en el listado (hay que calcularlo para todas las recetas, no solo las de la página) y revisar los textos con Soy.

## Revisión de staging de Soy

- **Fusionados:**
  - #128 y #129: semáforo y banda amarilla;
  - #130: Compras simulada (A1);
  - #131: PDF de facturas y listas (A2 y A3);
  - #132: sin permiso, rol con vencimiento y bloqueo a las 8 h (A4 y A5);
  - #133: S1 a S6;
  - #134: Panel, P1 a P4;
  - #135: correo por local (P5);
  - #136: rubros de Recetas en el panel izquierdo;
  - #137 a #142: M1 a M4;
  - #146: la migración del IVA del rubro pasó a `20270107120000`, porque chocaba con la del menú (ADR-0088 de migraciones);
  - #145, M5: las materias primas del rubro a la vista;
  - #147: pagar una factura observada solo con un permiso mayor (migración renumerada a `20270111120000`);
  - M6: los artículos sin mapear en el Inicio del chef y con recordatorio a los 2 días (migración `20270110120000`).
- **Abiertos:**
  - #143: regla 3, menos pantallas y más botones (ADR-0089; antes 0088, que tomó el de migraciones);
  - #154, M8: «Imprimir varias» en Recetas (hasta 20, la ficha elegida, una por hoja o juntas), sin base. M7 ya estaba hecho (#136).
- **Siguen:**
  - M9. M10 (importar el recetario con precios, ADR-0098) está hecho en la rama `feat/importar-precios-del-recetario` y falta ver el PR; queda pendiente «enseñarle las columnas» con los Excel de Ragú y Padella;
  - C2 a C7 y PC1 a PC3;
  - C1, facturas con IA: publicado en staging (ADR-0087). Desde el 2026-12-29 completa la factura entera: renglones, percepciones e importes, y cada falla dice su motivo (ADR-0105, rama `feat/lector-factura-entera`). Falta: probar en staging con las facturas inventadas y, en otro PR, el alta de proveedor desde un CUIT nuevo.
- **Después de publicar,** Soy repite e05 y e08 en staging (prueba 3 de la regla 1).

## Bloqueado o esperando a alguien

- **Producción no está publicada.** No tiene funciones ni proceso de publicación (solo existe `deploy-staging.yml`), y Supabase la pausó por estar en el plan gratis. **Decisión de Soy (2026-12-14): no se resuelve ahora.** El plan de Supabase y de Vercel y quién aprueba cada publicación se encaran con Imanol cuando haga falta (Prompt 7), **y Soy participa cuando llegue el momento.**
- **TapTapChef (A6):** la clave y `SYNC_SECRET` están cargadas en producción. Falta Vault (`sales_sync_secret`, `sales_sync_url`) cuando se publique.
- **Correo por local (P5):** al publicar, Soy carga el correo principal. Después se borran los secretos `SMTP_*` y se publica `mail-check`.
- **Correo de salida en staging (contraseña de aplicación de Gmail):** lo resuelve **Joaco con Soy**, no Soy solo. Hasta que se cargue (SMTP y Vault de ADR-0072), los pedidos de lista quedan «en cola» en staging.
- **Facturas con IA (C1):** en `main` desde el 2026-12-18: base (#191), función `leer-factura` (#192) y pantalla (#194: «Leer con la IA» en el alta, chip «La leyó la IA» en la ficha). Hoy anda solo con la lectura de mentira (sin clave, local y CI); en staging contesta «no configurado». **Faltan de otras personas:** Soy abre la cuenta de la API con límite mensual; Joaco carga `ANTHROPIC_API_KEY` en los secretos de staging (nunca por el chat) y vuelve a correr `test-superadmin.sql` (permiso nuevo); medir 20 a 30 facturas **inventadas** con `scripts/medir-lector.ts` (Sonnet y Haiku); Soy consulta con su contador si pueden ir facturas reales. **Sin hacer:** capturas en las 4 resoluciones y medirlo con datos reales. ARCA queda afuera hasta que Imanol pase lo suyo.

## Respuestas de Soy (2026-12-14)

- **Prueba 2 (datos reales disfrazados):** Soy ya mandó por WhatsApp las facturas y las listas de precios; el recetario también está. Falta ver cómo los interpreta el sistema. Se hace en una sola carga y es la segunda prueba de la regla 1; **Soy no tiene que juntar nada más por ahora.** Nada de esos datos entra al repositorio.
- **IIBB y comisión de medios de pago:** IIBB **3,5 %** y comisión de los medios de pago **3 %**. Ya no están pendientes del lado de Soy. Se cargan en **Precios y Carta → Configuración**, por local y canal (`menu.channel_terms`: `iibb_rate` y `payment_fee_rate`), con motivo y auditoría. Hasta que se cargan, la carta avisa «Faltan IIBB y comisiones del canal en el local».
- Producción, correo de salida y facturas con IA: ver arriba.

## Riesgos conocidos

- **Varias sesiones comparten la base local:** un `db:reset` de otra copia (`wt-…`) invalida una corrida de pgTAP o Playwright en curso. Antes de una corrida larga, mirar los procesos. Si no se puede, que la corra GitHub Actions.
- **La máquina tiene 7,7 GB de RAM:** el build tarda de 7 a 9 minutos y aparecen fallas por tiempo que no son reales. Repetir la prueba sola antes de buscar la causa.
- **pgTAP 432** (alarmas de la carta < 300 ms): en esta máquina da entre 300 y 600 ms. En GitHub pasa.
- **Pruebas que dependen de la fecha:** la 460 fallaba del 11 a fin de cada mes y se corrigió en el #141. Al escribir una prueba con `recipes.today() - N`, revisar qué pasa en los bordes del mes.
- **Menores anotados para después:**
  - el tooltip de la campana (hoy usa `title`) y un aviso en Aprobaciones cuando no se pudieron leer los avisos;
  - el aviso HEIC en las fotos de recetas y materias primas;
  - el tooltip que no abre con un toque en el celular.

## Respaldos

- Todavía no se hizo ninguna prueba de restauración. La guía está lista (`docs/guias/restaurar-un-respaldo.md`) y la primera la hace Joaco en staging; pide un plan pago de Supabase. Cada prueba mensual se anota acá, una línea por prueba: fecha, respaldo usado, minutos que tardó, tablas y sellos de auditoría.
