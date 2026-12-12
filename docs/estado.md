# Estado del proyecto

_Última actualización: 2026-12-12._ Este archivo dice solo **lo vigente**. Tiene que quedar por debajo de 200 líneas: lo terminado pasa a la historia ([docs/historia/estado-hasta-2026-12.md](historia/estado-hasta-2026-12.md), con todo lo anterior sin cambios).

## Dónde estamos

- **Fases 1 a 3 cerradas** (identidad, catálogo, recetario, costos, compras, facturas y pagos). **Fase 4 «Precios y Carta»:** Prompts 0 a 7 fusionados; el 8 (simulador, decisiones y objetivos) no empezó.
- Hay dos listas de trabajo, cada una con su archivo de prompts:
  1. **Revisión de staging de Soy** (`docs/prompts/2026-12-08-revision-staging-soy.md`), en PRs chicos.
  2. **Mejoras del sistema** (`docs/prompts/2026-12-09-mejoras-del-sistema.md`, en la rama `docs/prompts-mejoras-sistema`). Soy aprobó las 16 el 2026-12-09.
- `main` está protegida con un ruleset: pide PR, pruebas en verde y aprobación.

## Mejoras del sistema

Orden: 0 → 1 → 2 → 8 → 3 → 4; antes de producción, 5 → 6 → 7.

| Prompt | Qué                                                                          | Estado              |
| ------ | ---------------------------------------------------------------------------- | ------------------- |
| 0      | La app y la base en la misma región                                          | Hecho (2026-12-10)  |
| 1      | El menú en una consulta y la campana sin falso cero                          | Fusionado (#139)    |
| 2      | Esqueletos de carga con la forma de cada pantalla                            | Fusionado (#144)    |
| 8      | Estado corto y skills `nueva-pantalla` y `prompt-para-joaco`                 | Este PR             |
| 3      | Guardar en memoria lo que casi no cambia                                     | Fusionado (#149)    |
| 4      | Tope de 1 s por pantalla en las pruebas                                      | Sigue               |
| 5      | Aviso de errores (Sentry: ADR con aprobación de Joaco) y «Salud del sistema» | Antes de producción |
| 6      | Controles de seguridad automáticos en GitHub                                 | Antes de producción |
| 7      | Lista de «antes de producción», respaldo restaurado y prueba de ataque       | Antes de producción |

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
- **Fusionados el 2026-12-12:** #154 (M8), #155 (migraciones fuera de orden, ADR-0092), #157 (C3, aumentos de listas), #158 (C4, orden de compra en PDF), #161 (tope de 75 min por tanda) y #162 (tandas de Playwright parejas por duración).
- **Abiertos, para fusionar en este orden** (el control de CI rechaza una migración menor que la última de `main`; cada uno solo con sus 6 comprobaciones en verde):
  1. #159, C7: razón social en mayúsculas (migración `20270115120000`). Corrida 49036721219 en curso.
  2. #163, sección 8 puntos 1 y 8: «Vencen esta semana» sin vencidas y sin la insignia del boceto (migración `20270116120000`, pgTAP 498). Sus pruebas hay que relanzarlas.
  3. #156, M9: Servicio con capacidad y hasta 5 fotos (migración renumerada a `20270117120000`, pgTAP 494). **Va último.**
  - Sin migración, en cualquier momento: #160 (PC1, «+ Nuevo plato» siempre visible), #164 (sección 8 puntos 3, 6 y 9: Aprobaciones sin scroll de página, comprobante entero en Facturas, órdenes por recibir en el Inicio del cocinero), #165 (C6, cuenta de Jessica), #153 (Prompt 4, tope de 1 s por pantalla; su tanda 2/4 había fallado, causa sin mirar) y #143 (regla 3, ADR-0089).
- **C6:** antes de lanzar el #165, Joaco carga el secreto `STAGING_JESSICA_PASSWORD`; Jessica activa la doble verificación en su primer ingreso (`docs/guias/staging.md`). Falta su guía de prueba, que se arma con Soy.
- **PC1 a PC3:** PC2 ya estaba hecho («Suba del costo», en rojo al pasar el límite); PC3 lo cubre `docs/guias/prueba-fase-4-soy.md`; PC1 es el #160.
- **Sección 8 del archivo de prompts («Lo del 2/12»):** revisados con la app local: 1, 2, 3, 4, 6, 7, 8 y 9 resueltos o en los PRs de arriba. **Punto 5** (facturas en $ 0,00 que vencen el mismo día, sin aviso) sin revisar: el seed no tiene ese caso.
- **Siguen:**
  - M10, que espera los recetarios de Ragú y Padella de Soy;
  - C2 y C5, que tiene la otra sesión;
  - C1, P4 y el punto 6 de M3, que esperan a Imanol (C1 con el ADR-0087, rama `docs/ia-facturas-adr`).
- **Después de publicar,** Soy repite e05 y e08 en staging (prueba 3 de la regla 1).

## Bloqueado o esperando a alguien

- **Producción no está publicada.** No tiene funciones ni proceso de publicación (solo existe `deploy-staging.yml`), y Supabase la pausó por estar en el plan gratis. Hay que decidir con Soy e Imanol el plan de Supabase y de Vercel y la publicación con aprobación de Soy. Va en el Prompt 7.
- **TapTapChef (A6):** la clave y `SYNC_SECRET` están cargadas en producción. Falta Vault (`sales_sync_secret`, `sales_sync_url`) cuando se publique.
- **Correo por local (P5):** al publicar, Soy carga el correo principal. Después se borran los secretos `SMTP_*` y se publica `mail-check`.
- **Prueba 2 de Soy** (sus datos reales disfrazados) para el semáforo y la banda: pedírselos.
- **Para Joaco:** si el SMTP y Vault de ADR-0072 están cargados en staging.

## Riesgos conocidos

- **Tandas de Playwright (ADR-0092 y #162):** el reparto está en `tests/e2e/tandas.json`. Un spec nuevo hay que anotarlo ahí (la Vitest `tandas-e2e` avisa). `rubro-materias-primas` va en la tanda 4: cuenta 11 materias en Verduras y falla si corre después de las specs que crean materias primas. Cada tanda dura unos 45 min; el tope es 75.
- **Próximos números libres:** migración ≥ `20270118120000`, pgTAP 499, ADR 0093.
- **Varias sesiones comparten la base local:** un `db:reset` de otra copia (`wt-…`) invalida una corrida de pgTAP o Playwright en curso. Antes de una corrida larga, mirar los procesos. Si no se puede, que la corra GitHub Actions.
- **La máquina tiene 7,7 GB de RAM:** el build tarda de 7 a 9 minutos y aparecen fallas por tiempo que no son reales. Repetir la prueba sola antes de buscar la causa.
- **pgTAP 432** (alarmas de la carta < 300 ms): en esta máquina da entre 300 y 600 ms. En GitHub pasa.
- **Pruebas que dependen de la fecha:** la 460 fallaba del 11 a fin de cada mes y se corrigió en el #141. Al escribir una prueba con `recipes.today() - N`, revisar qué pasa en los bordes del mes.
- **Menores anotados para después:**
  - el tooltip de la campana (hoy usa `title`) y un aviso en Aprobaciones cuando no se pudieron leer los avisos;
  - el aviso HEIC en las fotos de recetas y materias primas;
  - el tooltip que no abre con un toque en el celular.

## Respaldos

- Todavía no se hizo ninguna prueba de restauración. La primera, en staging, va en el Prompt 7. Cada prueba mensual se anota acá.
