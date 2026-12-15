# Estado del proyecto

_Última actualización: 2026-12-15._ Este archivo dice solo **lo vigente**. Tiene que quedar por debajo de 200 líneas: lo terminado pasa a la historia ([docs/historia/estado-hasta-2026-12.md](historia/estado-hasta-2026-12.md), con todo lo anterior sin cambios).

## Dónde estamos

- **Fases 1 a 3 cerradas** (identidad, catálogo, recetario, costos, compras, facturas y pagos). **Fase 4 «Precios y Carta»:** Prompts 0 a 7 fusionados; el 8 (simulador, decisiones y objetivos) no empezó.
- Hay dos listas de trabajo, cada una con su archivo de prompts:
  1. **Revisión de staging de Soy** (`docs/prompts/2026-12-08-revision-staging-soy.md`), en PRs chicos.
  2. **Mejoras del sistema** (`docs/prompts/2026-12-09-mejoras-del-sistema.md`, en la rama `docs/prompts-mejoras-sistema`). Soy aprobó las 16 el 2026-12-09.
- `main` está protegida con un ruleset: pide PR, pruebas en verde y aprobación.

## Mejoras del sistema

Orden: 0 → 1 → 2 → 8 → 3 → 4; antes de producción, 5 → 6 → 7.

| Prompt | Qué                                                                                                                | Estado             |
| ------ | ------------------------------------------------------------------------------------------------------------------ | ------------------ |
| 0      | La app y la base en la misma región                                                                                | Hecho (2026-12-10) |
| 1      | El menú en una consulta y la campana sin falso cero                                                                | Fusionado (#139)   |
| 2      | Esqueletos de carga con la forma de cada pantalla                                                                  | Fusionado (#144)   |
| 8      | Estado corto y skills `nueva-pantalla` y `prompt-para-joaco`                                                       | Hecho              |
| 3      | Guardar en memoria lo que casi no cambia                                                                           | Fusionado (#149)   |
| 4      | Tope de 1 s por pantalla en las pruebas (ver «Velocidad de Recetas» en riesgos)                                    | Fusionado (#153)   |
| 5      | «Salud del sistema» (5.2, ADR-0093) fusionada (#171); aviso de errores con Sentry (5.1) va en otro PR, con ADR     | Parte 5.2 hecha    |
| 6      | Controles de seguridad automáticos en GitHub (ADR-0094)                                                            | Fusionado (#173)   |
| 7      | Lista de «antes de producción» (`docs/salida-a-produccion.md`), prueba de ataque y guía de restauración (ADR-0095) | Fusionado (#174)   |

- **Regiones (Prompt 0):** la base de staging está en `us-west-2` (Oregón) y no se puede mover. La app pasó de `iad1` a `pdx1` el 2026-12-10. **Producción se crea en San Pablo: `sa-east-1` y `gru1`.** Mover staging implicaría un proyecto nuevo, así que queda para cuando se arme producción.
- **Prompt 1:** `core.my_menu_permissions` responde los permisos del menú en una llamada. Por dentro usa las mismas `has_permission_anywhere` y `permitted_group_ids`, con un tope de 100 por lista. Si falla, no se muestra ningún menú. Si no se pudieron leer los avisos, la campana, la barra lateral y el celular muestran «—». Las pgTAP 463 y la Vitest `menu-and-unread` controlan que las listas de `session.ts` y de la 463 sean las mismas.
- **Prompt 2:** las pantallas ya tenían carga (`Suspense` y armazón preparado por `cacheComponents` + `partialPrefetching`). Un `loading.tsx` habría vuelto a dibujar la barra lateral en cada clic, así que no se usó. `Loading kind=` admite panel, sheet, list, table o form (`components/ui/skeleton.tsx`). La Vitest `skeleton` avisa si una pantalla nueva no elige su forma. Los 4 `revalidatePath("/", "layout")` se dejan, con su motivo.
- **Prompt 3 (ADR-0090):** `"use cache: private"` de 60 s en el menú, los locales, el local activo, las medidas y los rubros. Nunca se comparte entre personas; quien cambia algo lo renueva con `updateTag` (`lib/cache-tags.ts`). Lo guardado lee la base con `createPrivateCacheClient` (Next prohíbe `connection()` ahí). Riesgo aceptado: a quien le quitan un permiso, el menú le puede mostrar la opción hasta 60 s; la base lo frena igual. Vitest `guardado-por-persona` y e2e del mismo nombre.
- **Falta medir el antes y el después** (Prompts 1 a 3) (Inicio y Recetas, con la red frenada) con la base local libre. Va en el resumen para Soy: «lo que se nota en la pantalla».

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
- **Fusionados el 12 y 13/12:** #153 (velocidad), #154 (M8, «Imprimir varias»), #155, #156 (M9, fotos y medida del servicio), #157 (C3), #158 (C4), #159 (C7, razón social en mayúsculas), #160 (PC1, «+ Nuevo plato» siempre visible), #161 y #162 (tope de 75 min y tandas de Playwright en `tests/e2e/tandas.json`), #163 (vencen esta semana), #164 (Aprobaciones sin scroll, Facturas con el comprobante entero, «Órdenes por recibir» en el Inicio del cocinero), #167 a #172 (pruebas por fecha de Argentina y velocidad de Recetas).
- **Fusionados el 14/12:** #165 (cuenta de Jessica, C6: falta cargar `STAGING_JESSICA_PASSWORD` y lanzar el flujo en Actions), #175 y #182 (Recetas más rápida), #176 y #177 vía #183 (Facturas con la acción en el renglón y la factura abierta con la foto grande), #179 (respuestas de Soy), #180 (la prueba de velocidad imprime todos los tiempos), #181 (el precio «para todos los locales»), #173, #174 y #171. Staging recibió todo en verde.
- **Abiertos:**
  - #143: regla 3, menos pantallas y más botones (ADR-0089), a la espera de la decisión de Joaco;
  - los de `docs/estado.md` (#166, #169, #95) se cierran: este archivo los reemplaza;
  - dependabot #115 a #118 (el #116 y el #118 son saltos de versión mayor).
- **Siguen:**
  - M10 (importar el recetario): el lector `lib/imports/recipe-book.ts` solo entiende el formato de Casa Nonnos (solapas INSUMOS, pre-elaborado y PLATOS, columnas por título) y no aprende columnas. Con `RECETARIO nonos.xlsx` lee 963 filas, pero deja el proveedor vacío en los 161 insumos y 74 platos sin porciones. Falta probar Ragú y Padella; si no entran tal cual, hace falta el paso de «enseñarle una vez qué columna es cuál» (base y pantalla, con plan);
  - punto 5 de la sección 8 (facturas en $ 0,00 que vencen el mismo día, sin aviso): sin revisar, no se reproduce con el seed;
  - C2 y C5 (otra sesión), PC2 y PC3;
  - C1, facturas con IA: el ADR-0087 (rama `docs/ia-facturas-adr`) espera la charla con Imanol;
  - probar en celular Aprobaciones, Facturas, Inicio del cocinero y «+ Nuevo plato».
- **Staging ya tiene todo lo fusionado:** Soy repite e05 y e08 (prueba 3 de la regla 1) y se hace la prueba 2 con sus datos disfrazados.

## Bloqueado o esperando a alguien

- **Producción no está publicada.** No tiene funciones ni proceso de publicación (solo existe `deploy-staging.yml`), y Supabase la pausó por estar en el plan gratis. **Decisión de Soy (2026-12-14): no se resuelve ahora.** El plan de Supabase y de Vercel y quién aprueba cada publicación se encaran con Imanol cuando haga falta (Prompt 7), **y Soy participa cuando llegue el momento.**
- **TapTapChef (A6):** la clave y `SYNC_SECRET` están cargadas en producción. Falta Vault (`sales_sync_secret`, `sales_sync_url`) cuando se publique.
- **Correo por local (P5):** al publicar, Soy carga el correo principal. Después se borran los secretos `SMTP_*` y se publica `mail-check`.
- **Correo de salida en staging (contraseña de aplicación de Gmail):** lo resuelve **Joaco con Soy**, no Soy solo. Hasta que se cargue (SMTP y Vault de ADR-0072), los pedidos de lista quedan «en cola» en staging.
- **Facturas con IA (C1, P4, punto 6 de M3):** la charla con **Imanol** tiene que hacerse **el lunes**. Soy quiere saber qué modelo, cuánto sale por factura y adónde viajan los datos. **No se escribe código de esto hasta esa charla** (ADR-0087, rama `docs/ia-facturas-adr`).

## Respuestas de Soy (2026-12-14)

- **Prueba 2 (datos reales disfrazados):** Soy ya mandó por WhatsApp las facturas y las listas de precios; el recetario también está. Falta ver cómo los interpreta el sistema. Se hace en una sola carga y es la segunda prueba de la regla 1; **Soy no tiene que juntar nada más por ahora.** Nada de esos datos entra al repositorio.
- **IIBB y comisión de medios de pago:** IIBB **3,5 %** y comisión de los medios de pago **3 %**. Ya no están pendientes del lado de Soy. Se cargan en **Precios y Carta → Configuración**, por local y canal (`menu.channel_terms`: `iibb_rate` y `payment_fee_rate`), con motivo y auditoría. Hasta que se cargan, la carta avisa «Faltan IIBB y comisiones del canal en el local».
- Producción, correo de salida y facturas con IA: ver arriba.

## Riesgos conocidos

- **Varias sesiones comparten la base local:** un `db:reset` de otra copia (`wt-…`) invalida una corrida de pgTAP o Playwright en curso. Antes de una corrida larga, mirar los procesos. Si no se puede, que la corra GitHub Actions.
- **La máquina tiene 7,7 GB de RAM:** el build tarda de 7 a 9 minutos y aparecen fallas por tiempo que no son reales. Repetir la prueba sola antes de buscar la causa.
- **Velocidad de Recetas:** la prueba `velocidad.spec.ts` (tope de 1000 ms, no se sube) da en CI unos 520 ms o unos 1040 ms según la vuelta, con el título siempre a ~190 ms y una sola navegación y un solo pedido. Está descartado: la base (con 231 recetas las lecturas tardan de 7 a 12 ms), «Imprimir varias» y un filtro que navegue dos veces. Sin causa conocida. Si falla solo eso, relanzar el job Playwright 3/4; el registro imprime todos los tiempos.
- **Un PR apilado se fusiona en su base:** el #177 tenía como base otra rama y no llegó a `main` hasta el #183. Mirar `baseRefName` antes de fusionar.
- **pgTAP 432** (alarmas de la carta < 300 ms): en esta máquina da entre 300 y 600 ms. En GitHub pasa.
- **Pruebas que dependen de la fecha:** la 460 fallaba del 11 a fin de cada mes y se corrigió en el #141. Al escribir una prueba con `recipes.today() - N`, revisar qué pasa en los bordes del mes.
- **Menores anotados para después:**
  - el tooltip de la campana (hoy usa `title`) y un aviso en Aprobaciones cuando no se pudieron leer los avisos;
  - el aviso HEIC en las fotos de recetas y materias primas;
  - el tooltip que no abre con un toque en el celular.

## Respaldos

- Todavía no se hizo ninguna prueba de restauración. La guía está lista (`docs/guias/restaurar-un-respaldo.md`) y la primera la hace Joaco en staging; pide un plan pago de Supabase. Cada prueba mensual se anota acá, una línea por prueba: fecha, respaldo usado, minutos que tardó, tablas y sellos de auditoría.
