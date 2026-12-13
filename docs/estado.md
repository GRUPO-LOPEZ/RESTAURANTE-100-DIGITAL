# Estado del proyecto

_Última actualización: 2026-12-11._ Este archivo dice solo **lo vigente**. Tiene que quedar por debajo de 200 líneas: lo terminado pasa a la historia ([docs/historia/estado-hasta-2026-12.md](historia/estado-hasta-2026-12.md), con todo lo anterior sin cambios).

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
| 4      | Tope de 1 s por pantalla en las pruebas                                      | Fusionado (#153)    |
| 5      | Aviso de errores (Sentry: ADR con aprobación de Joaco) y «Salud del sistema» | Antes de producción |
| 6      | Controles de seguridad automáticos en GitHub                                 | Antes de producción |
| 7      | Lista de «antes de producción», respaldo restaurado y prueba de ataque       | Antes de producción |

- **Regiones (Prompt 0):** la base de staging está en `us-west-2` (Oregón) y no se puede mover. La app pasó de `iad1` a `pdx1` el 2026-12-10. **Producción se crea en San Pablo: `sa-east-1` y `gru1`.** Mover staging implicaría un proyecto nuevo, así que queda para cuando se arme producción.
- **Prompt 1:** `core.my_menu_permissions` responde los permisos del menú en una llamada. Por dentro usa las mismas `has_permission_anywhere` y `permitted_group_ids`, con un tope de 100 por lista. Si falla, no se muestra ningún menú. Si no se pudieron leer los avisos, la campana, la barra lateral y el celular muestran «—». Las pgTAP 463 y la Vitest `menu-and-unread` controlan que las listas de `session.ts` y de la 463 sean las mismas.
- **Prompt 2:** las pantallas ya tenían carga (`Suspense` y armazón preparado por `cacheComponents` + `partialPrefetching`). Un `loading.tsx` habría vuelto a dibujar la barra lateral en cada clic, así que no se usó. `Loading kind=` admite panel, sheet, list, table o form (`components/ui/skeleton.tsx`). La Vitest `skeleton` avisa si una pantalla nueva no elige su forma. Los 4 `revalidatePath("/", "layout")` se dejan, con su motivo.
- **Prompt 3 (ADR-0090):** `"use cache: private"` de 60 s en el menú, los locales, el local activo, las medidas y los rubros. Nunca se comparte entre personas; quien cambia algo lo renueva con `updateTag` (`lib/cache-tags.ts`). Lo guardado lee la base con `createPrivateCacheClient` (Next prohíbe `connection()` ahí). Riesgo aceptado: a quien le quitan un permiso, el menú le puede mostrar la opción hasta 60 s; la base lo frena igual. Vitest `guardado-por-persona` y e2e del mismo nombre.
- **Prompt 4 (#153):** `tests/e2e/velocidad.spec.ts` mide, en la computadora y con un clic en el menú, desde el clic hasta ver el título y ningún esqueleto de carga. Una vuelta para calentar y otra que se mide; tope de 1000 ms por pantalla (`expect.soft`: un error lista todas las que se pasan). Los tiempos quedan como anotaciones del reporte. **El tope no se sube: si una pantalla lo pasa, se arregla o se anota con `test.fail()` y su causa.** Primera medición en GitHub: entre 236 y 648 ms por pantalla; picos de 993 ms (Recetas) y 1381 ms (Proveedores) en un intento, que en el reintento bajaron a 548 y 397 ms (pico de la máquina, no de la pantalla). Se probó con 8 pantallas: Recetas, ficha de receta, Materias primas, Costos, Proveedores, Facturas, Precios y Carta e Inicio.
- **Medido antes y después (Prompts 1 a 3), base local, 2026-12-11:** las preguntas a la base por clic bajaron de 68 a 20 (Recetas), de 65 a 15 (Materias primas), de 68 a 17 (volver a Recetas) y de 57 a 7 (Inicio). Los segundos locales fueron parecidos (cerca de 1 s, con ruido). **Falta la medición en staging** con la red frenada: la corre Joaco con `docs/guias/medir-velocidad-en-staging.md` (antes: el deployment de Vercel del commit `32985b2`; después: staging) y se anota acá para Soy.
- **Pruebas de CI que aparecieron en el camino:** el bloqueo a las 8 horas fallaba seguido (la prueba dejaba pedidos viejos que renovaban la marca de actividad; la app estaba bien) y se arregló en la prueba. La de la matriz (`matriz.spec.ts:28`, el botón «en curso») falla a veces: toca el canal y enseguida el mes sin esperar el cambio; sigue sin arreglar.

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
  - M9 y M10. M10 empieza por evaluar el recetario, que hay que pedírselo a Soy;
  - C2 a C7 y PC1 a PC3;
  - C1, facturas con IA: el ADR-0087 (rama `docs/ia-facturas-adr`) espera la charla con Imanol.
- **Después de publicar,** Soy repite e05 y e08 en staging (prueba 3 de la regla 1).

## Bloqueado o esperando a alguien

- **Producción no está publicada.** No tiene funciones ni proceso de publicación (solo existe `deploy-staging.yml`), y Supabase la pausó por estar en el plan gratis. Hay que decidir con Soy e Imanol el plan de Supabase y de Vercel y la publicación con aprobación de Soy. Va en el Prompt 7.
- **TapTapChef (A6):** la clave y `SYNC_SECRET` están cargadas en producción. Falta Vault (`sales_sync_secret`, `sales_sync_url`) cuando se publique.
- **Correo por local (P5):** al publicar, Soy carga el correo principal. Después se borran los secretos `SMTP_*` y se publica `mail-check`.
- **Prueba 2 de Soy** (sus datos reales disfrazados) para el semáforo y la banda: pedírselos.
- **Para Joaco:** si el SMTP y Vault de ADR-0072 están cargados en staging.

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

- Todavía no se hizo ninguna prueba de restauración. La primera, en staging, va en el Prompt 7. Cada prueba mensual se anota acá.
