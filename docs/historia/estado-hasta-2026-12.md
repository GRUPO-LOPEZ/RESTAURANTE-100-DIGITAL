# Estado del proyecto

_Última actualización: 2026-12-08._ **Revisión de staging de Soy (2026-12-07 y 2026-12-08): `docs/prompts/2026-12-08-revision-staging-soy.md`, todo decidido por él. Se trabaja en PRs chicos, en el orden de abajo. PR 1 (reglas 1 y 2, ADR-0081 y ADR-0082) en el #128 y PR 1b (banda amarilla, ADR-0083) en curso. Fase 4 «Precios y Carta»: Prompts 0 a 7 fusionados (el 6 en el #127). `main` protegida con un ruleset de GitHub desde el 2026-12-02.**

## Mejoras del sistema (aprobadas por Soy el 2026-12-09)

- Plan: `docs/prompts/2026-12-09-mejoras-del-sistema.md` (rama `docs/prompts-mejoras-sistema`). Orden: 0 → 1 → 2 → 8 → 3 → 4; antes de producción, 5 → 6 → 7.
- **Prompt 0 (hecho, 2026-12-10):** staging tiene la base en `us-west-2` y la app pasó de `iad1` a `pdx1`. Producción se crea en San Pablo (`sa-east-1` y `gru1`). El detalle está en la rama del PR #132.
- **Prompt 1 (PR abierto, rama `perf/menu-en-una-consulta`):** `core.my_menu_permissions` responde los 49 permisos del menú en una llamada (por dentro, las mismas `has_permission_anywhere` y `permitted_group_ids`; tope de 100 por lista). Si falla, ningún menú. La campana muestra «—» si no se pudieron leer los avisos. pgTAP 463 (igualdad por persona y valores fijos por rol) y Vitest `menu-and-unread`. Revisores de base y seguridad sin graves.
  - Playwright local no se pudo completar: otras sesiones (`wt-m2`, `wt-m3`) resetearon la misma base en medio de la corrida. Queda en manos de GitHub Actions. Falta medir el antes y el después con la base libre.

## Revisión de staging de Soy (2026-12-08)

- **Plan de PRs (aprobado por Joaco el 2026-12-08):**
  1. reglas 1 y 2 (tres pruebas y semáforo): **fusionado** (#128);
     - 1b: la banda amarilla configurable («Atención desde» junto a cada parámetro): **fusionado** (#129);
  2. A1: datos simulados de todo Compras en staging, con aprobaciones pendientes de otras personas: **fusionado** (#130);
  3. A2 y A3: lectura del PDF de facturas y listas: **fusionado** (#131);
     - A3 (comprobado): el worker de pdfjs no entraba en el rastro del build y Vercel no lo publicaba; ahora se carga con un import literal;
     - A2 (causa probable): el PDF sin tipo del navegador se trataba como foto; los comprobantes se reconocen por su contenido (`lib/document-file.ts`), en el navegador y en el servidor, y una foto HEIC del iPhone avisa su motivo;
     - **prueba 2 de la regla 1 (2026-12-09), con dos listas de vinos y una factura reales que mandó Soy** (probadas en local, nunca en el repositorio): las dos listas abrían pero el lector no encontraba los encabezados y pedía cargarlas a mano. Ahora reconoce «Variedad» como nombre, toma como nombre la columna sin título conocido que sigue al código (Santa Julia la titula con la línea), suma la presentación al nombre («MALBEC 12 X 375 CC») y arma los títulos partidos en varios renglones desde las columnas de los datos (Domaine Nico). Resultado: 7 de 7 y 55 de 55 renglones, con el precio de la caja sin IVA. Las pruebas usan PDF inventados con esos formatos. La factura real es un PDF válido de 100 KB: con el cambio se reconoce por su contenido;
     - revisores de seguridad («apto») y de pantalla (medios corregidos), pgTAP completa, build con `pdf.worker.mjs` en el rastro, e2e de facturas y listas en verde. Queda para otro PR: el aviso HEIC en las fotos de recetas y materias primas;
     - después de publicar, Soy repite e05 y e08 en staging (prueba 3);
  4. A4 y A5: pantalla sin permiso, rol con vencimiento y bloqueo de la sesión: **PR #132**, rama `feat/sin-permiso-y-sesion` (ADR-0084);
     - A4: «No tenés acceso a **Pagos**. Necesitás el permiso **Ver pagos**. Pedíselo a tu jefe» en las 81 pantallas (`lib/auth/menu-access.ts`, `/sin-permiso`); en la ficha de la persona, el rol «Para siempre | Hasta una fecha», con «Vence pronto» a 7 días;
     - A5, decisión de Joaco (2026-12-09): la sesión **no se cierra**; a las **8 horas sin uso** se bloquea y se desbloquea **solo con la contraseña, sin el código** (`/bloqueada`). «Salir» sí pide los dos al volver. Riesgos aceptados en el ADR;
     - pgTAP 411 (17), Vitest y Playwright `sin-permiso-y-sesion.spec.ts` en verde; revisores de base, seguridad (el desbloqueo roto, corregido) y pantalla, sin graves abiertos;
     - la pgTAP 432 (rendimiento de alarmas de la carta) falla en esta máquina también sin los cambios: a mirar en GitHub;
  5. y 6. S1 a S6 y P1 a P5;
     - S1 a S6 (ADR-0085), en su PR: títulos de 28 px (pantalla) y 20 px (tarjeta); paneles y ventanas con datos al doble de ancho; tablas con su propio scroll; selector de local más ancho y sin «Aplicado» a la vista; búsqueda por el código del proveedor; motivos con letras reales en todo el sistema (la base lo controla en `set_change_context`, y las pantallas usan la misma regla) y «Comentar» en las aprobaciones, que avisa solo a quien pidió (decisión de Joaco);
     - pruebas: pgTAP 470 y 17 pgTAP viejas con motivos reales; Vitest 748; e2e `todo-el-sistema.spec.ts` y las de pantallas sin scroll en verde. La pgTAP 432 falla en esta máquina, también sin el cambio;
     - quedan las validaciones de servidor con «al menos 3 letras» (Compras, listas, sin mapear): dejan pasar un motivo corto y lo frena la base con el mensaje nuevo;
     - P1 a P4 (rama `feat/panel-de-control`, ADR-0061 actualizado): solapas en el Panel, un solo nombre para la configuración del catálogo, «Ver en Google Maps» (Georef respondía 521), teléfonos con +54 al guardar y el dígito del CUIT también en el navegador. De P4 quedan la IA (C1) y el padrón de ARCA (Imanol);
     - P5 (correo de cada local, con Vault, ADR-0086): **PR 7**, rama `feat/correo-por-local` (sale de `feat/panel-de-control`);
       - cuentas en `org.mail_accounts` con la contraseña en Vault; un correo principal del grupo; las administran el Superadministrador y Dirección (permiso nuevo `org.mail_accounts`); el correo del local lo elige quien edita el local;
       - `dispatch-messages` manda por la cuenta de cada mensaje; `mail-check` (nueva) prueba la conexión sin mandar;
       - pantallas: solapa «Correos» del Panel y «Correo de salida» en la ficha del local (aparte del guardado de la ficha, por el PR 5);
       - probado: envío real contra Mailpit desde la cuenta cargada, pgTAP 480 (33) y completa, Vitest, Playwright `correos.spec.ts` y las del Panel;
       - guía de Soy: `docs/guias/correo-de-salida-soy.md`. Al publicar: Soy carga el principal y después se borran los secretos `SMTP_*`; publicar `mail-check`;
  - **Para un PR aparte (decisión de Joaco del 2026-12-09):** los rubros de Recetas, al panel fijo de la izquierda (criterio 7 de Soy). Hoy son tarjetas: 15 rubros ocupan 3 filas y, para que la tabla no quede en 0 px, el PR 5 le dio un mínimo de 24 rem, así que el listado puede necesitar scroll de página;
  6. y 8. M1 a M10 (M10 empieza por evaluar el recetario: pedírselo a Soy);
  7. C2 a C7 y PC1 a PC3 (incluye cambiar «deriva» por «suba del costo» en el aviso por factura);
  8. C1, facturas con IA: primero el ADR y la charla con Imanol;
  - en paralelo, A6 (TapTapChef); la sección 8 (lo del 2/12) se verifica en staging y se suma al PR que corresponda.
- **PR 1, hecho:**
  - `thresholdState` (`lib/metrics.ts`) y `policy` en `Metric`/`Kpi`;
  - migración `20261230120000_menu_alerts_red_out_of_policy.sql`: las alarmas de la carta que pasan su límite, rojas;
  - Platos en rojo («Perdió margen» y food cost teórico) y con tooltips;
  - «N alarmas críticas de la carta» en «Requiere atención» del Inicio, con su propio enlace a las alarmas; lo cuenta la base (`menu.critical_alert_count`, con la RLS de las alarmas);
  - migración `20261230130000_menu_alerts_sales_recipients.sql`: las alarmas de ventas (la fuga por descuentos, ahora roja) avisan en la campana solo a quien tiene `sales.view` (hallazgo medio de la auditoría de seguridad);
  - «Deriva» pasa a «Suba del costo» en la planilla, en Configuración y en la guía de Soy de la Fase 4;
  - pgTAP 434 y 461 actualizadas a la regla nueva, con el paso de amarilla a roja y el aviso sin `sales.view`; 050 con la función nueva; Vitest `threshold.test.ts`.
  - Pruebas: Vitest 813, pgTAP 4698 (la 432 en verde en la corrida completa), Playwright completa 414 bien y 4 fallas por tiempo que pasaron solas. Revisores de base, seguridad y pantalla sin graves; los medios, corregidos. Capturas en las 4 pantallas y en el celular, con quien edita y quien solo lee.
  - Staging: no hace falta otro plato; el Tagliatelle y el Peceto ya pasan su parámetro y quedan en rojo con la migración.
  - Quedan para otro PR: el tooltip no abre con un toque en el celular.
- **PR 1b, hecho (decisiones de Joaco del 2026-12-08, ADR-0083):**
  - migración `20261231120000_menu_warn_bands.sql`: 4 columnas «Atención desde» en `menu.pricing_policies` (food cost, contribución, suba del costo y diferencia entre canales), con su control de rango y de lado (la banda va antes del límite); `menu.band_severity`, gemela de `thresholdState`;
  - un plato dentro de la banda abre una alarma **amarilla, sin campana**: va a la bandeja y al mail de las 8:00 («Para mirar»); al pasar el límite, roja y con campana;
  - una alarma pospuesta que pasa a roja **no avisa** en la campana;
  - Configuración: el «Atención desde» va debajo de cada límite, en la misma celda (cuatro columnas más no entraban en 1440), opcional y validado en el navegador y en la base;
  - Platos: estado «Cerca del límite», el indicador «Fuera de política» en Atención si hay platos cerca, y los tooltips con la banda; la ficha del plato usa `thresholdState` en vez de comparar a mano;
  - staging: `supabase/staging/demo-menu-bands.sql` (lo incluye `demo-menu.sql`) carga bandas al grupo y a 4 rubros; en el ensayo sin seed dejó 7 alarmas amarillas y el Fettuccine pomodoro «Cerca del límite»;
  - una roja pospuesta suena cuando vence la posposición (si no, nunca sonaba: hallazgo medio de la revisión de base); `evaluate_alerts` recreada en la misma migración;
  - Platos: «Fuera de política» se pone en Atención solo por food cost o contribución cerca del límite; la suba del costo cerca de su máximo va a «Perdieron margen por costo»;
  - Configuración en 1440 y 1600: el «desde» se muestra como «≥»/«≤» (la palabra cortaba la última columna); desde 1700, la palabra. Una banda del lado equivocado marca su casilla y dice qué límite falló;
  - pruebas: pgTAP 437 nueva (21: también la roja al vencer, la auditoría con motivo y el rango), Vitest `threshold` y `menu`, Playwright del Controller cargando la banda y la tabla de políticas sin cortarse a lo ancho en las 4 pantallas;
  - corridas (2026-12-08): pgTAP 437, 434, 461, 433 y 050 en verde; la 432 entre 306 y 624 ms en esta máquina (la versión vieja, entre 295 y 723 en la misma base); Playwright de Precios y Carta y del Inicio, 30 bien y 1 falla del inicio de sesión en el celular (el login tardó más de 5 s; sola pasó); revisores de base, seguridad y pantalla sin graves, medios corregidos;
  - quedan menores para después: el orden «Cerca del límite» contra «Costo desactualizado», un filtro «cerca del límite» en Platos, el «Atención desde» del grupo (hoy solo por rubro) y `band_severity` sin validar la dirección;
  - Pendiente: la prueba 2 de Soy (sus datos reales disfrazados): pedírselos.
- **Riesgo anotado:** la pgTAP 432 (control de alarmas sin cambios < 300 ms) dio 343 ms en la corrida completa y 257 a 259 ms sola, en esta máquina con poca memoria. Está cerca del límite. Con el 1b dio entre 300 y 540 ms, igual que la versión anterior medida en la misma base y a la misma hora: es ruido de la máquina, no el cambio.
- **PR 2 (A1), hecho:** `supabase/staging/demo-purchasing-more.sql`, que incluye `demo-purchasing.sql` y corre también con la Fase 3 ya cargada (el caso de staging):
  - órdenes en borrador, pendiente de aprobación, con novedad y cancelada; facturas cargada, cancelada, observada, X, nota a mano y pagada; orden de pago con 3 medios, e-cheq, tarjeta, pago con código y un pago anulado;
  - para Dirección (Soy), dos aprobaciones pedidas por otros: el aceite un 30 % más caro (con la firma de la Controller) y la Distribuidora sin aprobación de OC; la Distribuidora pasa a requerir aprobación;
  - ensayado en una copia sin seed: desde cero, sobre las Fases 3 y 4 de `main` ya cargadas, dos veces seguidas y con DRY_RUN; la bandeja de Dirección muestra los 2 pedidos (y la carta de la Fase 4) que puede decidir;
  - guía: «Compras completa (A1)» en `docs/guias/prueba-fase-3-soy.md`, con las tareas de Soy (las dos aprobaciones e imprimir la orden de pago, punto 14 de lo del 2/12);
  - para cargarlo en staging, Joaco corre «Publicar en staging» con «Cargar compras, facturas y pagos de prueba» tildada, después de fusionar.
- **TapTapChef (A6), 2026-12-08:**
  - Joaco probó la clave (tienda `ragu`, autorizada) y la cargó, junto con `SYNC_SECRET`, en los secretos de Edge Functions del proyecto de producción;
  - **producción no está publicada:** no tiene funciones ni existe un proceso de publicación (solo `deploy-staging.yml`), y Supabase la había pausado (plan gratis);
  - Vault (`sales_sync_secret`, `sales_sync_url` → `/functions/v1/sync-sales`) queda para cuando se publique;
  - decidir con Soy e Imanol el plan de Supabase y el proceso de publicación con aprobación de Soy.
- **Sección 9, respuestas pendientes de Joaco:** si el SMTP y Vault de ADR-0072 están cargados en staging, y la fecha para A1.

## Fase 4: precios y carta (Módulo 3, órbita Rentabilidad)

- **Pedido de Soy (2026-11-23, documentos fusionados en el PR #112):**
  - el documento original: `docs/fases/fase-4-precios-y-carta.md`;
  - la API de TapTapChef;
  - los 9 prompts con sus decisiones y las 10 mejoras: `docs/prompts/2026-11-23-precios-y-carta-modulo-3.md`. **Manda este archivo**;
  - el boceto aprobado.
- **Prompt 0 (rama `docs/plan-fase-4-precios-y-carta`):** el plan está en `docs/fases/fase-4-plan.md` y la decisión de alcance en ADR-0073. Joaco aprobó el índice y el plan el 2026-12-01, y aceptó las recomendaciones de P1 a P12.
- **Orden de los PRs:**
  - **Etapa 4.1** (sin ventas):
    1. base de carta y precios, y el motor;
    2. Platos, ficha del plato y Configuración;
    3. Inicio, alarmas, aviso de la factura e informe semanal;
    4. prueba para Soy en staging.
  - **Etapa 4.2:** 5. TapTapChef y mapeo; 6. matriz, alarmas con ventas e informe mensual.
  - **Etapa 4.3:** 7. cartas versionadas; 8. simulador, decisiones y objetivos.
- **Pendiente:**
  - **Prompt 6 (ADR-0080): matriz de ingeniería de menú, alarmas con ventas e informe mensual, PR #127 abierto, esperando GitHub para fusionar.**
    - **decisiones de Joaco (2026-12-05):**
      - un solo PR;
      - disponible = días en carta (afuera si no llega al 80 %); un rubro con menos de 30 unidades queda «Pocos datos»; los dos, en Configuración;
      - los descuentos del ticket se reparten entre sus platos;
      - CM_CUBIERTO_BAJO es un aviso aparte (campana y mail semanal a Dirección; solo con los datos del mes cargados);
    - **hecho:**
      - migraciones `20261229110000_menu_matrix_kinds.sql` y `20261229120000_menu_matrix.sql`: 4 tablas, la matriz guardada con versiones (`menu.compute_matrix`, trabajo `grupo-lf-carta-matriz` a las 9:30 UTC), las lecturas (`menu.matrix`, `matrix_compare`, `sales_kpis`, `item_sales_summary`), 4 alarmas con ventas en `menu.alert_findings`, el aviso del cubierto (lunes) y el informe mensual (día 2);
      - la pestaña Matriz, la franja «Ventas de {mes}» del Inicio, «Cómo se vende» en la ficha y «Metodología de la matriz» en Configuración;
      - el seed suma dos meses de ventas de Pastas Centro (las 4 clases, un Perro estratégico, uno en gracia, PedidosYa con pocos datos y una fuga por descuentos). Las pgTAP 434, 440 y 441 arrancan sin esa historia;
      - staging: dos meses de historia en `demo-sales.sql`, ensayada en una copia sin seed (los 4 cuadrantes en el mes cerrado), y la etapa 4.2 en la guía de Soy;
      - pruebas: pgTAP 460, 461 y 462 (80 platos y 22.772 renglones: el cálculo en 374 ms, las lecturas en menos de 300 ms), Vitest `matrix.test.ts` y Playwright `matriz.spec.ts`;
    - **después de fusionar (Joaco, en staging):** «Crear el superadministrador de prueba» y «Cargar platos y precios de prueba».
  - **Prompt 7 (ADR-0078): fusionado (#124, 2026-12-04), con GitHub Actions en verde.** Se adelantó porque el 5B y el 6 esperaban la estructura de TapTapChef.
    - **después de fusionar (Joaco, en staging):** «Crear el superadministrador de prueba» (permiso `menu.publish_menus`) y «Cargar platos y precios de prueba»;
    - **decisiones de Joaco (2026-12-04):**
      - aprobación en un paso: Dirección General aprueba y queda publicada (nunca la suya);
      - se congelan precio, nombre, descripción y alérgenos al publicar, con el aviso «Hay precios nuevos»;
      - el horario sale de una lista del catálogo;
      - se imprime con el navegador y el impacto es sin mix de ventas;
    - **hecho:**
      - migraciones `20261227110000_menu_cards_kinds.sql` (aviso `menu_published`) y `20261227120000_menu_cards.sql` (4 tablas, permiso `menu.publish_menus`, workflow `menu.publish_menu`, funciones de escritura y lectura);
      - la pestaña Cartas (listado, alta en modal, ficha sin scroll, carta para imprimir), la tarjeta «Horarios de carta» en Configuración y la carta en Aprobaciones;
      - el seed suma la «Carta de salón» publicada de Pastas y la «Carta de mediodía» de Centro en borrador (las arma la Controller; el Director de Marca no hace nada en el seed, por las pruebas del Historial);
      - staging: `supabase/staging/demo-menu-cards.sql`, incluido por `demo-menu.sql` (también cuando la prueba ya estaba cargada), y la guía de Soy;
      - velocidad: los alérgenos del borrador en una sola consulta (`menu.versions_allergens`, igual a `recipes.version_allergens` en las 20 recetas del seed): la ficha pasó de 3 s a 83 ms;
    - **revisiones** (`db-reviewer`, `security-auditor`, `ui-reviewer`), corregido todo lo grave y medio:
      - alérgenos de combos (suma de sus partes; sin receta publicada, «sin verificar»);
      - el congelado no depende de lo que ve quien aprueba;
      - no aprueba quien armó o cambió el borrador;
      - en revisión no se toca ni desde la base;
      - los platos dados de baja o que el local dejó de vender no pasan a la versión nueva ni se publican;
      - secciones de una lista;
      - el aviso de publicación va a quien ve la carta en el local donde vale;
      - la carta impresa sin avisos internos;
      - el contraste de las filas pastel;
      - «Mandar a aprobar» frena con cambios sin guardar;
      - el desplegable de platos agrega con botón;
      - indicadores sin estado falso (sin la tarjeta Impacto, que los repetía);
      - el código no se reutiliza;
    - **pruebas:**
      - pgTAP 450 (53), 451 (32) y 452 (18, las reglas de las revisiones); 050 y 430 actualizadas; toda la pgTAP en verde (96 archivos, 4520);
      - Vitest `menus.test.ts`;
      - Playwright `cartas.spec.ts` en verde (sin scroll en las 4 medidas, con quien edita y con quien lee; axe con una fila quitada);
      - corrida completa en local (2026-12-04, 2,5 h con la base reiniciada a mitad): 381 en verde y 27 caídas por tiempo, casi todas en el login; repetidas, quedan 2 fuera de las cartas (`respuestas` del último acceso en el celular y `listas-de-precios`), que vuelven a pasarse de tiempo en esta máquina: las juzga GitHub Actions;
    - **para decidir con Joaco** (ADR-0078):
      - descartar un borrador y dar de baja una carta (hoy no hay forma);
      - si se excluye de aprobar también a quien cambió la ficha de un plato mientras la carta esperaba;
      - qué se imprime con alérgenos sin verificar (hoy «Consultá los alérgenos con el personal»).
  - **Prompt 5B:** ya está la estructura real de las 6 tablas (consulta de Joaco del 2026-12-04, solo nombres y tipos: [fase-4-taptapchef-estructura.md](fases/fase-4-taptapchef-estructura.md)).
    - la clave y la tienda `ragu` funcionan; los campos de `tickets` que usa la 5A están todos;
    - tiendas de la clave (Joaco, 2026-12-04): `ragu` = Ragú Bodegón, `italica` = Trattoria Padella y `nonos` = Casa Nonnos. Se cargan en producción, en Precios y Carta → Ventas, en el local de cada marca;
    - **límite de la clave (TapTapChef, 2026-12-04):** `ratelimitSecs: 10` y `ratelimitDia: 50`. La 5A no tiene tope diario y con 3 locales hace 57 por día (27 de noche y 30 de día cada 4 h): la 5B suma un tope diario en la cola (primero la noche) y menos consultas de día;
    - **falta (Joaco):** qué es `price2` en `productosweb` y, de TapTapChef, a qué hora se reinician las 50, si una consulta rechazada cuenta y si son por clave o por local;
    - **plan aprobado por Joaco (2026-12-04), ADR-0079, rama `feat/ventas-mapeo`:**
      - decisiones: MAPEO_FALTANTE es un aviso aparte (campana y un mail por día al Gerente); solo de noche por defecto; la cobertura es la quinta tarjeta del Inicio;
      - hecho: migraciones `20261228110000_sales_mapping_kinds.sql` y `20261228120000_sales_mapping.sql` (5 tablas, permiso `sales.map_items`, tope de 50 en 24 h con prioridad, noche de 5 consultas por local, notas de crédito, control de turnos, mapeo, cobertura, aviso diario y cambio de nombre); el panel «Sin mapear en TapTapChef» en Platos, la quinta tarjeta, la línea de TapTapChef en la ficha y el uso del tope en Ventas; el seed y `supabase/staging/demo-sales.sql` (incluido por `demo-menu.sql`); la fuente «archivo» con la estructura real;
      - **revisiones** (`db-reviewer`, `security-auditor`, `ui-reviewer`), corregido todo lo grave y medio:
        - las pruebas de ventas arrancan sin las ventas del seed (se sacan dentro de su transacción);
        - la reserva de la noche crece con los locales (5 por local más 5; nunca menos de 10);
        - un rechazo por límite espera 15 minutos;
        - moneda en los importes importados, y un renglón se anula una sola vez;
        - el motivo de los mapeos del seed y de staging;
        - el celular no confirma mapeos (no tiene dónde guardarlos);
        - el panel «Sin mapear» cuenta el total aunque traiga los 200 que más vendieron;
        - «Sin tope» no se ve en verde, y controles de 36 px;
        - los menores que quedan están en el ADR;
      - pruebas: pgTAP 442 (50) y 443 (47), 440, 441 y 050 actualizadas; toda la pgTAP en verde (98 archivos, 4618); Vitest; Playwright `mapeo.spec.ts` y `ventas.spec.ts`; velocidad con un mes de ventas: cobertura 48 ms, «Sin mapear» 124 ms, Inicio 40 ms;
      - **después de fusionar (Joaco, en staging):** «Crear el superadministrador de prueba» (permiso `sales.map_items`) y «Cargar platos y precios de prueba» (ahora suma las ventas);
    - el Prompt 6 (matriz) va después: lee los rubros bloqueados de `sales.coverage`.
  - **Prompt 5A (ADR-0077): fusionado (#123, 2026-12-03).**
    - **para 5B (Joaco):** la estructura, el límite y las tiendas ya están (arriba);
    - **después de fusionar:**
      - volver a correr «Crear el superadministrador de prueba» en staging (permisos `sales.view` y `sales.manage_stores`);
      - Soy elige una `sales_sync_secret` distinta en cada ambiente y distinta de `dispatch_secret`, y la carga en Vault con `sales_sync_url`;
      - Soy carga `SYNC_SECRET` en la función y, solo en producción, `TAPTAPCHEF_API_SECRET`.
  - **Prompt 4 (rama `feat/prueba-carta-soy`): fusionado (#122, 2026-12-03, con las 7 pruebas en verde en GitHub).**
    - **retomado el 2026-12-03:** el script con el corte por cola ocupada, ensayado de nuevo en la copia de staging (ensayo y carga real en verde); las 19 de Playwright repetidas pasaron (la de admin, sola: con la del celular antes encuentra el pedido ya hecho);
    - **corrido:** pgTAP completo en verde (91 archivos, 4288), Vitest 741 de 742 (`sync-repo` por tiempo, sola pasa), lint, tipos y formato; Playwright 376 en verde y las otras 19 al repetirlas;
    - **revisiones:** seguridad apta y base sin graves. Atendido: el comentario de las colas y el corte por la cola ocupada. Queda para después: `items_for_recipes` recorre todos los platos (medir antes de crecer) y más casos pgTAP (variante, combo, dos niveles de preparación). `\o :'files_out'` con comillas no funciona en psql: queda sin comillas (la ruta la fija el workflow);
    - **hecho:** `supabase/staging/demo-menu.sql` (canal PedidosYa, datos de Centro, políticas de los 4 rubros de plato, 9 platos, precios de marca, uno de PedidosYa y una excepción de Centro, y una factura del Frigorífico que sube el osobuco 35 %); las opciones «Cargar platos y precios de prueba» y «solo ensayar» en «Publicar en staging», con su propio paso de fotos; la guía `docs/guias/prueba-fase-4-soy.md`, con las cuentas a mano;
    - **corrección del Prompt 3:** `20261225120000_menu_alerts_sub_recipes.sql`: las alarmas y el aviso de la factura no veían el plato que lleva una preparación (el osobuco del ragú) hasta el control de la noche. pgTAP 435 suma el caso (falla con la función vieja);
    - **corrección de la Fase 3:** en `demo-purchasing.sql`, el alias «r» pisaba la variable del recorrido y la guarda del CBU fallaba al volver a correr el script;
    - **ensayo en una copia local de staging** (sin seed: `demo-data`, rubros, `demo-recipes` con las fechas 13 días antes, como en staging, y `demo-purchasing`): «solo ensayar» no deja nada; la carga deja 5 alarmas en Centro y un aviso de factura a Dirección; volver a correr no cambia nada; sin la Fase 3 frena con su mensaje. La pantalla, con el superadmin de prueba, muestra los números de la guía sin scroll en 1440 × 900 y 1715 × 843, y las 3 tareas funcionan (repreciar, aprobar con Dirección y que se cierre la alarma, posponer);
    - **después de fusionar (lo lanza Joaco):** «Publicar en staging» con «Cargar platos y precios de prueba» y «solo ensayar»; después sin ensayar; después «Crear el superadministrador de prueba» (permiso `menu.manage_alerts`). Comparar las tablas del paso con la guía y pasarle el recorrido a Soy.
  - **Prompt 3 (rama `feat/carta-inicio-y-alarmas`, ADR-0076): fusionado (#120, 2026-12-02, con las 6 pruebas obligatorias en verde en GitHub).**
    - **decisiones de Joaco (2026-12-02):** plata por plato vendido (sin $ por mes hasta tener ventas); control cada noche y con cada cambio, campana en el momento y mail a las 8:00 con tope de 5 rojas; Dirección = Dirección General + Director de Marca; «Diferencia máxima entre canales» en la política;
    - **hecho:** migraciones `20261224110000_menu_alert_kinds.sql` y `20261224120000_menu_alerts.sql` (alarmas, cola de reevaluación, aviso por factura, mails de la carta en el despacho de ADR-0072, informe semanal de los lunes, permiso `menu.manage_alerts`); el Inicio del módulo; la pestaña Alarmas con «Gestionar»; Platos filtrada desde el aviso (`?factura=`); la columna nueva en Configuración;
    - **pruebas:** pgTAP 434, 435 y 436 (y 432 con el control de alarmas; la 382 cuenta la factura 4568 que suma el seed para el aviso en Pastas Centro), Vitest `menu.test.ts`, Playwright `precios-y-carta-inicio.spec.ts`;
    - **revisiones de base, seguridad y diseño:** corregidas; el aviso de la factura pasa a ser de un solo local; quien pospone o cierra una alarma que no es suya avisa a quienes actúan (decisión de Joaco);
    - **corrido en local:** pgTAP completo (91 archivos, 4286), lint, tipos, formato, Vitest (738 de 739: `sync-repo` falla por tiempo con todo en paralelo y pasa sola) y Playwright completo (387; las 8 que fallaron por carga o arranque en frío pasaron al repetirlas); capturas de Inicio, Alarmas y Configuración en `docs/capturas/precios-y-carta/`;
    - **queda para después:** la fecha de los datos en el encabezado; paginar las alarmas en el celular; ocultar montos dentro de los textos de la historia de auditoría a quien no ve costos; más pruebas de la cola;
    - **después de fusionar (pendiente, lo lanza Joaco):** volver a correr el superadmin de prueba en staging (permiso nuevo `menu.manage_alerts`);
    - **para Soy:** lista de cambios en `docs/modulos/36-precios-y-carta-alarmas-lista-de-cambios.md`; cargar la «Diferencia máxima entre canales» en Configuración.
  - **Prompt 2 (rama `feat/carta-pantallas`, ADR-0075): fusionado (#119, 2026-12-02).**
    - **hecho:** migración `20261223120000_menu_screens.sql` (volver al precio de la marca, canal en uso, sin TACC, lecturas y escrituras de pantalla); las pestañas Platos (repreciación en planilla) y Configuración; la ficha del plato; el alta en modal; el lote en Aprobaciones; «Precio y margen» en la ficha de receta; «Datos del mes» en la ficha del local;
    - **pruebas:** pgTAP 433, Vitest `menu.test.ts` y Playwright `precios-y-carta.spec.ts`;
    - **revisiones de base, seguridad y diseño:** corregidas en `20261223120100_menu_screens_fixes.sql` y en las pantallas;
    - **corrido en local:** pgTAP completo (88 archivos, 4208), Vitest (734), lint, tipos, formato y el Playwright del módulo (8 pruebas, sin scroll en las 4 medidas y sin desborde a lo ancho de la tabla); capturas en `docs/capturas/precios-y-carta/`;
    - **después de fusionar:** marcar «Cereales con gluten» como gluten en staging y producción (hoy solo lo hace el seed); volver a correr el superadmin de prueba en staging, por las dudas (no hay permisos nuevos);
  - **Prompt 1 (rama `feat/carta-base`, ADR-0074): fusionado (#114).**
    - **hecho:** migración `20261222120000_menu_base.sql`, motor de márgenes, aprobación en lote, seed y pgTAP 430, 431 y 432;
    - **rendimiento:** 80 platos en 167 ms;
    - **revisiones de base y seguridad:** corregidas en `20261222120100`; queda para decidir cómo vuelve un local al precio de la marca (ADR-0074);
    - **pruebas:** pgTAP completo (87 archivos, 4175), Vitest (724), lint, tipos y formato;
    - **después de fusionar:** volver a correr el superadmin de prueba en staging.
  - **Joaco:** pedirle a TapTapChef la credencial, el rate limit y el ID de tienda de cada local, y hacer la consulta de prueba antes del Prompt 5 (solo nombres y tipos de campos);
  - **Soy:** cargar en Configuración el IIBB, las comisiones, los canales y el redondeo, después de su prueba en staging.

## Correcciones de Compras, PR E (pedido de la lista nueva por mail y por WhatsApp, ADR-0072): fusionado (#111, 2026-12-01)

- **Decisiones de Joaco:** el mail sale del Gmail de la empresa (SMTP con contraseña de aplicación). Solo sale el pedido de lista; las OC y OP siguen en cola.
- **Hecho:**
  - migraciones `20261221120000` (cola, despacho, disparador con `pg_net` + Vault + `pg_cron` cada 10 minutos) y `20261221120100` (correcciones de las revisiones);
  - la función `dispatch-messages` (`nodemailer`, tecnología nueva);
  - «Pedir por WhatsApp» en la ficha del proveedor y en la de la lista vencida, con el estado del mail en la de la lista.
- **Pruebas:**
  - pgTAP completo (84 archivos, 4083), con la 424 (22) y la 425 (25);
  - Vitest (713);
  - Playwright de pedido, proveedores y listas en verde con `next start`;
  - envío completo contra Mailpit: 2 mails enviados y auditados como `edge_function` con la clave de servidor.
- **Arreglado de paso:** la 391 fallaba el 1 y el 2 de cada mes (el seed emite las facturas ayer). La 000 ahora admite `service_role` en `purchasing`, a propósito.
- **Revisiones:** base, seguridad y diseño. Los hallazgos están corregidos y se anotaron dos riesgos aceptados en ADR-0072:
  - los permisos de `pg_net`, que la plataforma da y una migración no puede quitar;
  - el texto de un proveedor dentro del mail.
- **Falta:**
  - que Soy cree la contraseña de aplicación y cargue los secretos y Vault en staging, con los pasos en ADR-0072 y `docs/modulos/33`. Hasta entonces los pedidos quedan «en cola».
- **Para Soy:** `docs/modulos/33-pedido-de-lista-lista-de-cambios.md`.

## Correcciones de Compras, PR D (listas de precios: importar, controles, versiones, ADR-0071): fusionado (#110, 2026-12-01)

- **Decisiones de Joaco:** se parte en D y E; el mail será Gmail (SMTP de Google) y solo saldrá el pedido de lista (las OC y OP siguen en cola).
- **Hecho:** migraciones `20261220120000` y `20261220120100`; lectura de Excel, CSV y PDF (`pdfjs-dist`, tecnología nueva); planilla modelo; carga con pantalla dividida; ficha con versiones, Corregir y Anular.
- **Decisión de Joaco (revisión de seguridad):** lo que Compras elige a mano («Es…») entra a la cola de mapeo con la sugerencia y lo confirma el chef; recién ahí se recuerda.
- **Pruebas:** pgTAP completo (82 archivos, 4036, con la 423 de 50); Vitest (703); Playwright de listas, proveedores e importar en verde con `next start`.
- **Revisiones:** base, seguridad y diseño, sin graves abiertos (el grave de diseño, el error del renglón solo con color, corregido). Pendientes anotados en ADR-0071.
- **Fusionado** el 2026-12-01, con la suite de GitHub en verde.
- **Para Soy:** `docs/modulos/32-listas-de-precios-lista-de-cambios.md`.

## Correcciones de Compras, PR C (facturas y orden de pago, ADR-0070): fusionado (#109, 2026-11-27)

- **Decisiones de Joaco:** un solo PR; la orden de pago se numera por razón social; las cajas y cuentas las carga quien administra el grupo, en la ficha de la razón social; «Para dar conforme» son las observadas que la persona puede decidir y no cargó; cheques solo con sus datos en el pago, sin cartera.
- **Hecho:**
  - base: `org.legal_entity_accounts`, `purchasing.payment_orders`, `register_payment_order`, `void_payment_order`, el detalle y la lista, el CAE al controlar y los filtros `to_approve` y `overdue`;
  - pantallas: «Registrar pago» en dos columnas, la orden de pago imprimible, la pestaña «Órdenes de pago», el listado de facturas con los filtros nuevos, el alta corta sin CAE y la tarjeta «Cajas y cuentas»;
  - seed y staging con cajas y cuentas ficticias.
- **Revisiones:** las tres hechas. Dos graves corregidos (orden a nombre de otra razón social; anular suelto un medio de una orden) y los medios de base y diseño. Para decidir con Joaco: si gerente y auditor ven el CBU de las cuentas propias, el CBU en la auditoría y el prefijo de la numeración (ADR-0070).
- **Pruebas:** pgTAP completo en verde (81 archivos, 3986); Vitest (688), tipos, lint y formato en verde; Playwright de Compras (orden de pago, pagos, facturas, criterios y órdenes de compra) en verde con la base limpia, en local. La de órdenes de compra ahora elige su local en la dirección (tomaba el que guardó otra prueba).
- **Fusionado** (#109). Al pasar a staging, volver a correr `test-superadmin.sql` (lo lanza Joaco desde Actions).
- **Para Soy:** `docs/modulos/31-orden-de-pago-lista-de-cambios.md`.

## Correcciones de Compras, PR B (orden de compra en una pantalla, ADR-0069): fusionado (#108, 2026-11-26)

- **Decisiones de Joaco:**
  - el precio, el subtotal y el total, solo para quien ve listas de precios;
  - el pedido mínimo en la orden (ya existía en la condición de pago y se ve con su misma regla);
  - la aprobación sigue siendo por proveedor.
- **Base:** migración `20261219130000_order_one_screen`:
  - `order_catalog`: recientes de 60 días y precio de la lista vigente;
  - `order_supplier_info`;
  - `save_order_draft` solo con artículos del proveedor. La de antes pasó a ser `save_order_draft_internal`.

  pgTAP 420 (28). Se ajustaron la 340, la 370 y la 371 (las OC viejas con materia prima se siguen recibiendo) y la 050.

- **Pantalla:** `/compras/ordenes/nueva` en una pantalla:
  - en la computadora, tres columnas; en el celular, una, con la barra fija;
  - sin elegir el local antes;
  - la cantidad arranca en 0;
  - «Enviar orden».
- **Pruebas:** pgTAP completo (79), Vitest (673), `ordenes-de-compra` y `recepcion` (11) en local.
- **Revisiones:** seguridad apta; base (un grave: proveedor sin días de entrega) y diseño (7 medios), corregidos.
- **Suite en GitHub:** en verde (con la espera del desplegable del proveedor en el celular, que en GitHub medía antes de que estuviera).
- **Fusionado** (#108, 2026-11-26).
- **Para Soy:** `docs/modulos/30-orden-de-compra-lista-de-cambios.md`.

## Correcciones de Compras, PR A (criterios de Soy en todo Compras, ADR-0068): en curso (2026-11-26)

- **Plan aprobado por Joaco.** Decidió que el título baje a 20 px en todo el sistema y que la fecha sea un campo propio con el calendario del navegador, sin librerías nuevas.
- **Base:** migración `20261219120000_purchasing_group_counts`, con 5 conteos para el panel izquierdo. pgTAP 419 (36 pruebas) compara cada conteo con su lista para Compras, el gerente, la gerente de dos locales y el chef, con cada filtro, y nunca sin datos.
- **Pantallas:**
  - panel izquierdo en Órdenes, Facturas, Pagos, Listas y Proveedores;
  - `DateInput` y `FormDate` (dd/mm/aaaa) en los 22 campos de fecha de la app;
  - `FileUpload` en los 8 campos de archivo;
  - título de 20 px y acciones en fila;
  - ficha de la OC con 4 indicadores;
  - ficha de factura con los datos sin scroll;
  - nombres sin «…».
- **Pruebas:**
  - Vitest: `date-input`, `group-counts`, `order-indicators` y `no-native-inputs`;
  - Playwright: `compras-criterios.spec.ts`, con axe, sin scroll en los 4 tamaños con Compras y con el Auditor, y con Chrome en inglés para las fechas.
- **Revisiones:**
  - seguridad: apta;
  - base: medios corregidos (la prueba 419, reescrita);
  - diseño: el grave (`FormDate` sin etiqueta) y los medios, corregidos;
  - lo anotado está en el ADR.
- **Para Soy:** `docs/modulos/29-compras-criterios-lista-de-cambios.md`.
- **Falta:**
  - capturas en `docs/capturas/compras-criterios/`;
  - suite completa en GitHub;
  - el PR.

_Antes (2026-11-14): Soy aprobó la Fase 1 (ADR-0019). Joaco aprobó el plan de la Fase 2 (ADR-0020). Staging funciona. Fusionados: 2.1 A y 2.1 B (PR #19 y #20), configuración del catálogo (#21) y la base de recetas (#22). **Llegaron las respuestas de Soy a las decisiones de la Fase 2 (ADR-0024).** Fusionado el rediseño completo (PR #52). Fusionado Rubros (PR #53), el arreglo del CI más la sincronización al abrir (PR #54) y la matriz de permisos (PR #56). Fusionado medidas, mermas y rendimientos (PR #57) y los prompts de las fichas únicas (PR #58). Fusionado códigos automáticos y listados por rubro (PR #59) y la ficha única de receta (PR #60). Fusionada la ficha única de materia prima (PR #61, ADR-0043): están los 3 prompts de fichas únicas. Fusionados los prompts del Inicio (PR #63) y rubro con precios y producto de compra (PR #64, ADR-0044). Fusionados los prompts de las fichas sin scroll (PR #66). Fusionado el Inicio sin scroll (PR #65, ADR-0045; publicado en staging). Fusionada la ficha de materia prima sin scroll (PR #67, ADR-0046). Fusionada la ficha de receta sin scroll (PR #68, ADR-0047). Fusionados los prompts de Costos (PR #69). Fusionado Costos sin scroll y selector de local (PR #70, ADR-0048). **Próximo: el Módulo 2 «Facturas» (Fase 3, compras): documento de Soy, 7 prompts y 7 decisiones respondidas (2026-11-14).**_

## Tanda 2, PR D2 («Proponer precio» simple y subpantallas de la ficha): fusionado el 2026-11-26 (PR #105)

- **Rama `feat/proponer-precio`, ADR-0067, lista para Soy en `docs/modulos/28-proponer-precio-lista-de-cambios.md`, capturas en `docs/capturas/proponer-precio/`.** Plan aprobado por Joaco el 2026-11-25. Última entrega de la Tanda 2. Lo fusiona Joaco (o yo, si lo pide).
- **Base:** `20261218110000_price_preview.sql` (`costing.preview_price`, `costing.propose_price` partida en controles e importes que usan las dos, sin cambiar lo que guarda; `catalog.next_product_code`, código del producto automático, que también usa `purchasing.resolve_article` y ya no se traba en 100) y `20261218120000_price_not_nan.sql` (un precio `NaN` se rechaza). Sin tablas ni permisos nuevos.
- **Pantalla:** cinco datos y el resultado a la vista («Queda $ … por kg sin IVA: sube … %. Lo aprueba…»), el resto en «Más datos» con su resumen. «26.000» ahora son veintiséis mil (antes, $ 26). Mermas, rendimientos, ensayos y productos, con el mismo criterio.
- **Decisiones de Joaco (2026-11-25):** la alícuota, del último precio aprobado del producto (si no, 21 %); el origen arranca en «Carga manual»; se dice quién aprueba; el código del producto es automático.
- **Pruebas:** pgTAP 418 (67) y completo (3.859), Vitest (629), lint, tipos y formato en verde. Playwright de lo tocado (precios, costos, mermas, rendimientos y ficha de materia prima), versión final: 48 bien, 11 salteadas y 1 falla del ingreso en celular (tardó en pasar a la doble verificación), que solo no se repite (costos, 18 de 18). La suite completa la corre GitHub Actions.
- **Revisiones:** las tres. Base y seguridad, sin graves (compararon la propuesta vieja y la nueva en más de 5.000 casos, sin diferencias). Pantallas: 1 grave («26.000») y medios, corregidos; segunda pasada sin graves, sus medios corregidos. Lo no aplicado, anotado en el ADR.
- **Medido** sin scroll de página en 1440 × 900, 1600 × 900, 1715 × 843 y 1920 × 1080 con el panel abierto.
- **Sigue:** con el D2 fusionado se cierra la Tanda 2. Falta que Joaco corra `test-superadmin.sql` en staging.

## Tanda 2, PR D1 (rubros, materias primas en una pantalla y foto): fusionado el 2026-11-25 (PR #104, `bd562d9`), publicado en staging

- **Rama `feat/materias-primas-y-rubros`, ADR-0066, lista para Soy en `docs/modulos/27-rubros-y-materias-primas-lista-de-cambios.md`, capturas en `docs/capturas/rubros-y-materias-primas/`.** Plan aprobado por Joaco el 2026-11-25. Lo fusioné con su autorización; `main` en verde y publicado en staging.
- **Base:** `20261217110000_rubro_sheet.sql` (ícono y descripción del rubro, ficha que se guarda junta, «con precio al día») y `20261217120000_ingredient_media.sql` (foto de la materia prima). Sin permisos nuevos. Se quitan `recipes.rename_top_category` y `recipes.set_category_used_in_recipes`, que la ficha reemplaza.
- **Decisiones de Joaco (2026-11-25):** dos PR; la lista de Recetas no cambia; la foto la cambia quien edita la materia prima; el precio vigente en la lista y «Con precio al día», solo quien ve precios, según el local; en D2, la alícuota sale del último precio aprobado del producto (si no, 21 %) y el código de producto es automático.
- **Pruebas:** pgTAP completo (3.792) y Vitest (616) en verde; Playwright de lo tocado, sin fallas abiertas. La suite completa la corre GitHub Actions. Con 500 materias primas: 41, 30 y 45 ms.
- **Revisiones:** las tres. Base y seguridad, sin graves; pantallas, 2 graves (lo escrito se perdía al buscar u ordenar; con zoom la tabla quedaba en 0 px), corregidos, y segunda pasada sin graves. Todo corregido o anotado en el ADR.
- **Sigue:** D2 (`Proponer precio` con 5 datos y las subpantallas de la ficha), con su plan.

## Tanda 2, PR C (hacer varias recetas y fichas técnicas): fusionado por Joaco el 2026-11-25 (PR #103, `43b346e`), publicado en staging

- **Rama `feat/fichas-tecnicas`, ADR-0065, lista para Soy en `docs/modulos/26-fichas-tecnicas-lista-de-cambios.md`.** Plan aprobado por Joaco el 2026-11-24.
- **Por qué pedía densidad:** la planilla multiplicaba los gramos de cada línea, no su cantidad. La base no tenía el problema.
- **Base:** `20261216110000_recipe_cards.sql` (la ficha trae sector, partida y quién aprobó; se multiplica por recetas, con medidas prácticas). Sin tablas ni permisos nuevos.
- **Pantallas:** «Hacer varias recetas», las 4 fichas en `/recetas/[id]/fichas` (`/cocina` redirige), las columnas «Hacer» de la planilla y el punto crítico por paso.
- **Pruebas:** pgTAP 415 (51, en verde). Joaco pidió correr la suite completa en GitHub Actions (2026-11-25); en local, Playwright de escalado, fichas, recetas y subrecetas.
- **Revisiones:** las tres, sin graves; los medios, corregidos o anotados en el ADR.
- **Medido y con capturas** (`docs/capturas/fichas-tecnicas/`): sin scroll de página en los 4 tamaños; celular y papel, con una receta larga simulada (84 filas en 3 hojas, completa).
- **En el papel, el nombre y la versión van en todas las hojas** (pedido de Joaco, 2026-11-25).
- **Decisión de Joaco (2026-11-25):** en la ficha de Servicio, si la medida no da entera («0,42 taza»), el gramaje va en grande.
- **Trampa:** `next build` lanzado desde Bash en segundo plano falló con `0xc0000142` (Windows no abrió un proceso); desde PowerShell armó bien.

## Tanda 2, PR B (ficha de receta): fusionado el 2026-11-24 (PR #102)

- **Rama `feat/receta-planilla`, ADR-0064, lista para Soy en `docs/modulos/25-ficha-de-receta-lista-de-cambios.md`, capturas en `docs/capturas/receta-planilla/`.** Plan aprobado por Joaco el 2026-11-24.
- **Base:** migraciones `20261215110000` a `20261215140000`: aviso `ingredient_created`, permiso `catalog.create_ingredients`, medida práctica por línea, y sector, partida y equipo por id.
- **Decisiones de Joaco (2026-11-24):** el permiso nuevo es de Compras, Superadministrador y Chef Ejecutivo (la Directora de Marca lo tiene por la regla G2); la versión publicada queda congelada; la suite completa de Playwright de este PR la corre GitHub Actions (la máquina local no tenía memoria).
- **Publicado en staging el 2026-11-25. Falta** volver a correr `test-superadmin.sql` para que el superadmin de prueba vea el permiso nuevo (lo lanza Joaco).
- **Sigue:** PR C (`feat/fichas-tecnicas`): hacer varias recetas y las 4 fichas técnicas, con su plan.
- **Trampa:** después de fusionar el #101, la corrida de `main` falló porque el runner no pudo levantar un contenedor de Supabase («failed to set up container networking»). Se relanzó solo ese job y la publicación en staging salió.

## Tanda 2, PR A (Configuración del catálogo): fusionado el 2026-11-24 (PR #101)

- **Rama `feat/catalogo-listas`, ADR-0063, lista para Soy en `docs/modulos/24-catalogo-listas-lista-de-cambios.md`, capturas en `docs/capturas/catalogo-listas/`.** Plan aprobado por Joaco el 2026-11-24.
- **Base:** migraciones `20261214120000` (4 listas de la cocina), `20261214130000` (el texto de las recetas pasa a las listas, sin tocar lo que no es borrador) y `20261214140000` (leer y guardar las 8 listas).
- **Pantalla:** las 8 listas a la izquierda y la elegida en una tabla que se edita en el lugar. En el celular, de consulta.
- **Pruebas:** pgTAP 411 (111) y 412 (41); pgTAP completo, 3.500; Vitest, 575; `configuracion-catalogo.spec.ts` rehecha, y ajustadas `mermas` y `recetas`.
  - Corrida completa local (394): 325 bien, 67 salteadas y 2 fallas. Una, de la prueba nueva (medía antes de que se viera), corregida; la otra, `reportes.spec.ts` (tardó más de 5 s en pasar de página), no se repite en 5 intentos. Los dos archivos, en verde después.
- **Revisiones:** las tres, con los graves y los medios corregidos. Lo pendiente está anotado en el ADR.
- **Sigue:** PR B (`feat/receta-planilla`): planilla, medida práctica, sector, partida y equipo de lista, con su plan.

## Usuarios en una pantalla (cierra la Tanda 1): fusionado el 2026-11-24 (PR #100)

- **Rama `feat/usuarios-en-una-pantalla`, ADR-0062, lista para Soy en `docs/modulos/23-usuarios-lista-de-cambios.md`, capturas en `docs/capturas/usuarios/`. PR abierto; lo fusiona Joaco.**
- **Base:** migraciones `20261213110000` (eventos y aviso nuevos) y `20261213120000`: `core.save_user_sheet` (guardado en lote con sello), `core.user_sheet_state`, `core.close_user_sessions`, `core.cannot_place_user` y el control del nombre.
- **Pantallas:** ficha de persona, invitar en un modal, tablero y lista sin scroll; en Mi cuenta, los avisos de la propia cuenta (`account_changed`) y su número en el perfil.
- **Decisiones de Joaco (2026-11-24):** otro Superadministrador queda como está (no se edita sin Dirección). El puesto y el área no dan permisos: cambiarlos pide `users.manage` en todos los lugares de la persona, sin tener todos sus permisos. Darle `users.manage` a Dirección no resolvía nada (editaría solo a los Auditores).
- **Pruebas:** pgTAP 410 (87), Vitest `user-sheet` y `table-labels`, Playwright `usuarios.spec.ts`; ajustados `admin`, `fase1` y `respuestas`.
  - Corrida completa local: pgTAP y Vitest (560) en verde; Playwright 322 bien, 59 salteadas y 3 fallas. Dos eran de la prueba ajustada (no cerraba el modal antes de salir) y una, lentitud de la ficha de receta al volver de «Enviar a revisión» (el envío se guardó). Corregida la prueba, `respuestas.spec.ts` pasa entero (10 de 10); la suite completa no se repitió en local.
- **Revisiones:** `db-reviewer` (1 grave), `ui-reviewer` y `security-auditor` (dos pasadas, sin graves), corregidas.
- **Pendiente, chico:** el control del nombre en la invitación (Edge Function `invite-user`) y que las demás pantallas lean `?aviso=` con `own`.
- **Sigue:** la Tanda 2 (Base de conocimiento): 4 PR, cada uno con su plan.

## Para retomar (2026-11-22): correcciones del Módulo 1, Tanda 1 (Panel de control y Usuarios)

- **Pedido:** Soy mandó las correcciones del Módulo 1 en tandas (`docs/prompts/2026-11-22-correcciones-modulo-1.md`, bocetos en `docs/prompts/2026-11-22-boceto-*`). Los prompts se fusionaron en el PR #97. **Hasta terminar todas las tandas no se arranca un módulo nuevo.**
- **Plan de la Tanda 1, aprobado por Joaco el 2026-11-22:**
  - 3 PR al principio; después Joaco eligió juntar la base y las pantallas del Panel en uno;
  - Usuarios va aparte.
- **PR del Panel: PR #98, fusionado el 2026-11-22 con GitHub Actions en verde** (rama `feat/panel-y-usuarios-en-una-pantalla`, ADR-0061, lista para Soy en `docs/modulos/22-panel-de-control-lista-de-cambios.md`):
  - **Base:** migraciones `20261212120000` a `20261212160000`.
    - Códigos `NN-PALABRA` y `PALABRA-NNN`; nombre corto y zona.
    - «En apertura» con la columna `opening`; 7 obligatorios para abrir (la razón social es opcional).
    - Provincias, ubicación de Georef, razón social con los datos de ARCA, actividades, historial por local y constancia en PDF.
    - Guardado en lote de las dos fichas; cerrar y reabrir.
  - **Pantallas:**
    - `/configuracion` (tipo A, con mapa de Leaflet y OpenStreetMap);
    - ficha del local y alta en un modal;
    - ficha de razón social;
    - la ficha de marca es un panel lateral;
    - las direcciones viejas redirigen.
  - **Pruebas:**
    - pgTAP nuevas: 400, 401 y 402. Se ajustaron 030, 050, 210, 220, 239, 242 y 380: CUIT del seed válidos, firmas nuevas y conteos.
    - Vitest: `org-codes` y `org-sheet`.
    - Playwright: `panel-estructura.spec.ts` rehecho, con Georef de mentira (`tests/e2e/georef-stub.mjs`, segundo `webServer` en el 3190) y sin scroll en los 4 tamaños, con Superadministrador y con Dirección General.
  - **Revisiones:**
    - `db-reviewer`: 2 graves (el código se cambiaba pasando por vacío; dos marcas con la misma palabra) y 6 medios, corregidos.
    - `security-auditor`: 1 grave (HTML en el mapa) y 1 medio (datos de ARCA visibles para cualquiera con precios), corregidos.
    - `ui-reviewer`: sin graves; los 7 medios corregidos.
  - **Tecnología nueva:** `leaflet` 1.9.4, justificada en el ADR.
- **Decisiones de Joaco (2026-11-22):** los datos de ARCA de `org.legal_entities` no se restringen (los ve quien ve precios, como el nombre y el CUIT); la razón social es opcional para abrir un local.
- **Trampas de hoy:**
  - Docker Desktop se cayó en medio de las pruebas; al abrirlo, Edge Functions vuelve a quedar apagado (`docker start supabase_edge_runtime_grupo-lf`).
  - El build tarda unos 7 minutos y el `webServer` de Playwright espera 4: correr `npm run build` y `next start -p 3100` a mano (con `GEOREF_URL=http://127.0.0.1:3190` y el stub levantado) antes de Playwright.
- **Corrida completa local antes del PR:**
  - lint, tipos y Vitest (554) en verde; pgTAP (3261) en verde;
  - Playwright: 312 pasan y 4 fallaron, todas resueltas en el PR: `inicio.spec` (2), adaptada al Panel nuevo; `calidad.spec` (1), que elegía otro local mientras el `?local=` se aplicaba; `fase1.spec` (1), intermitente, pasa sola.
- **Sigue (sesión del 2026-11-22 cerrada acá):**
  1. **El PR de Usuarios**, que cierra la Tanda 1: ficha de persona en una pantalla, invitar en un modal, y el tablero y la lista sin scroll. Ya está en el plan aprobado (rama `feat/usuarios-en-una-pantalla`, ADR-0062).
     - Base: `core.close_user_sessions`, `core.save_user_sheet` (roles sensibles a aprobación) y los cambios de 30 días en `core.user_detail`.
     - Pruebas que se ajustan: `admin.spec`, `fase1.spec`, `respuestas.spec` y `cuenta.spec`.
  2. **La Tanda 2** (Base de conocimiento): 4 PR, cada uno con su plan (`docs/prompts/2026-11-22-correcciones-modulo-1.md`).
- **Pendiente para Joaco:** borrar en GitHub la rama `feat/panel-y-usuarios-en-una-pantalla` (ya fusionada).

## Para retomar (2026-11-19)

- **Prompt 6, pagos, cuenta corriente y tablero de compras** (rama `feat/pagos-y-tablero-de-compras`, ADR-0060, lista para Soy en `docs/modulos/21-pagos-y-tablero-lista-de-cambios.md`). **Terminado, con el PR abierto.**
  - **Base:** migraciones `20261211110000` a `20261211170000` (pagos, aplicaciones, saldo calculado, efectivo al recibir, avisos de vencimiento, cuenta corriente y lecturas del tablero). La 170000 corrige las revisiones: un solo orden de bloqueo (facturas y después el pago), un solo umbral de saldada (0,005), el orden de la cuenta corriente y la nota de crédito que deja saldo a favor sin pagos.
  - **Pantallas:** `/compras` (Tablero de compras, sin scroll en los 4 tamaños; el chef sin importes), `/compras/pagos` con «Registrar pago» y «Para confirmar», la cuenta corriente en la ficha del proveedor y «Saldo y pagos» en la ficha de la factura.
  - **Pruebas:** pgTAP 390 (61) y 391 (con el caso 34: el tablero en 16 a 18 ms con 500 facturas), Vitest del tablero y del reparto, Playwright `pagos.spec.ts` con axe. Suite completa en verde en local.
  - **Revisiones:** base y seguridad (apta) corregidas; diseño: el grave (menú con dos actuales) y los 7 medios corregidos. Anotado sin cambio: comparación entre locales, paginar «Para confirmar», «Ver los N» en pagos próximos y sin mapear.
- **Compuerta de la Fase 3:** antes de cargar proveedores reales, Soy prueba en staging con los datos de prueba los 3 pasos de la lista de cambios (pagar una factura en dos partes, el efectivo al recibir y el tablero como Compras y como chef). Recién con su visto bueno se cargan proveedores reales en producción.
- **Prueba de la Fase 3 para Soy en staging** (rama `feat/prueba-compras-soy`, pedido de Joaco del 2026-11-19): `supabase/staging/demo-purchasing.sql` y la opción «Cargar compras, facturas y pagos de prueba» de **Publicar en staging**. Guía y recorrido: `docs/guias/prueba-fase-3-soy.md`.
  - Se apoya en la prueba de la Fase 2: sus 3 proveedores ficticios y sus materias primas, en Demo Pastas Centro. Carga 5 listas, 8 OC, 7 recepciones, 6 facturas, una nota de crédito y 2 pagos, con las funciones de la app y la sesión de cada persona de prueba.
  - Deja las 3 tareas de la compuerta para Soy: pagar en dos partes, confirmar el efectivo y dar conforme la factura de ese efectivo.
  - Fotos: la imagen «FACTURA DE PRUEBA» (`supabase/staging/factura-de-prueba.jpg`). El script deja el registro vacío en Storage y el paso «Subir las fotos de prueba» lo reemplaza con la CLI (`storage rm` y `storage cp`, sin claves nuevas).
  - Ensayada en local imitando staging: sin código de local, sin razón social y sin Almacén. Las 3 tareas de Soy, probadas con la sesión de la Superadministradora.
  - **Falta:** que Joaco fusione y la lance (con la Fase 2 ya cargada).
- **Dependencias (#89):** en verde en GitHub. Falta fusionarlo (reemplaza a #79, #8, #4, #3 y #2, que se cierran).
- **Para Joaco:**
  - después de fusionar, volver a correr «Crear el superadministrador de prueba» en staging (Actions → Publicar en staging): el rol `superadmin_test` copia los permisos al correrse y no tiene los de pagos ni del tablero;
  - borrar en GitHub las ramas `feat/facturas-base`, `feat/facturas-pantallas`, `ci/playwright-en-paralelo`, `chore/dependencias` y `fix/facturas-pruebas-en-tandas`;
  - pedirle a Soy que active la protección de `main` (hoy no tiene ninguna).

## En curso, en paralelo: prueba de la Fase 2 para Soy en staging (rama `feat/prueba-fase-2-soy`)

- **Pedido:** Joaco, 2026-11-19: «con Soy queremos hacer una prueba: que inventes y cargues materias primas, recetas y costos, para que vea que todo funciona». Elegido: en staging, vía Actions, tamaño mediano.
- **Hecho:** `supabase/staging/demo-recipes.sql` y la opción «Cargar materias primas, precios y recetas de prueba» de **Publicar en staging**. Carga, con las funciones de la app y la sesión de cada persona de prueba, 3 proveedores ficticios, 28 materias primas, 54 precios aprobados (grupo y Demo Pastas Centro) y 13 recetas de Demo Pastas publicadas y asignadas. A propósito: los Ñoquis salen desactualizados y el Risotto incompleto. Guía y recorrido para Soy: `docs/guias/prueba-fase-2-soy.md`.
- **Pruebas:** ensayo en la base local con `DRY_RUN=1` (todo y rollback, sin dejar datos): los costos coinciden con las cuentas a mano de la guía; las guardas de «ya cargado» y de nombres repetidos frenan sin tocar nada. `staging-config.test.ts` suma 2 controles (25 en verde en ese archivo).
- **Revisiones:** `db-reviewer` y `security-auditor` sin hallazgos graves. Se aplicaron sus medios y menores: cada aprobación tiene que dar «aprobada» y lleva el motivo con el número de corrida; antes de confirmar, un control exige 28 materias primas, 54 precios, 13 recetas y el estado esperado de cada costo (si no, deshace todo; probado forzando un error); la salvia se ajusta al plazo de vencimiento del grupo; guardas de personas activas, locales y rubros por tabla; CUIT en el rango ficticio del seed.
- **PR #91 fusionado (2026-11-19).** La primera corrida en staging frenó en la guarda, sin cargar nada: «Faltan estos rubros activos en el grupo: MP-ALM». El arroz arborio estaba en Almacén, que existe en la base local por el seed pero no es un rubro de Soy. Pasa a MP-HAR (Harinas, cereales y legumbres). Ensayo local con Almacén desactivado, como en staging: carga todo y los costos no cambian.
- **PR #92 fusionado.** La segunda corrida llegó al final pero el control deshizo todo: las 13 recetas salían «incompletas» porque los locales de staging no tienen razón social (el seed la carga, `demo-data.sql` no) y el motor no sabe si el costo va con o sin IVA (`missing_legal_entity`). Arreglo (rama `fix/prueba-soy-razon-social`): si a un local de Demo Pastas le falta, la Superadministradora de prueba crea «Demo Pastas S.R.L. (ficticia)», responsable inscripta, y se la asigna. Ensayo local imitando staging (sin razón social y sin Almacén): carga todo con los números de la guía.
- **Falta:** fusionar el arreglo, volver a correr **Publicar en staging** con la opción tildada y el recorrido con Soy.

## Fusionado: Prompt 5B, pantallas de facturas (PR #88, 2026-11-19)

- **Pantallas:**
  - `/compras/facturas` (listado con pestañas y filtros);
  - «Nueva factura» (modal y página);
  - `/compras/facturas/[id]`: ficha sin scroll, con 4 indicadores, datos y pie, líneas con su control, «Todo junto» y barra de guardado;
  - «Facturas» en el grupo Compras del menú.
- **Origen del precio:** «Factura A 0003-00012345 · Proveedor» en la ficha de la materia prima y en el impacto de un precio.
- **Migraciones:**
  - `20261210120000_invoice_screens`: lecturas;
  - `20261210130000_invoice_texts`: la plata como se lee acá en los textos del control;
  - `20261210140000_invoice_screens_fixes`: correcciones de las revisiones.
- **Pruebas:**
  - pgTAP 382 (33) y ajustes en 050 y 380 (dos textos esperados, siguen exactos);
  - Vitest `invoice-screens.test.ts` (20);
  - Playwright `facturas.spec.ts` (4): el circuito completo (cancelar, cargar, ajustar, controlar, nota con foto, conforme del Controller y el precio en la materia prima), el listado, sin scroll en las 4 pantallas con quien edita y quien lee, y el celular.
- **Revisiones:**
  - `security-auditor`: apto;
  - `db-reviewer`: sin graves (se corrigió el medio);
  - `ui-reviewer`: un grave («Contra la lista» decía «igual» sin lista) y los medios, corregidos.
- **Capturas:** `docs/capturas/facturas/`.
- **Menú contraído (decisión de Joaco, 2026-11-18):** con «Facturas», el superadmin tiene 18 accesos y contraído se pasaba 27 px en 1715 × 843. Ahora, si no entran, los íconos van de 32 px (`collapsedFits`, ADR-0057 y design.md).
- **Suite completa (2026-11-18, base recién recreada):** lint, tipos, Vitest (516) y pgTAP en verde. En Playwright pasaron 305, se saltearon 46 y fallaron 7:
  - la del menú contraído, que se arregló;
  - 6 que pasaron solas, 12 de 12 en el celular y la computadora: el ingreso lento de la corrida larga (`cuenta`, `precios` ×2, `costos` ×2) y `escenarios`, ya anotada como inestable.
- **Falta:** el PR (contra `main`, que ya tiene el #86). Después se puede borrar la rama `feat/facturas-base`.

## Fusionado: Prompt 5A, base de facturas (PR #86, 2026-11-18, ADR-0058)

- **Plan aprobado por Joaco (2026-11-18):** dos PRs, 5A la base y 5B las pantallas. Lo que va por peso se compara y se costea por kilo.
- **Hecho:**
  - **Migraciones:** `20261209110000_invoice_kinds`, `20261209120000_invoices`, `20261209130000_invoice_costs`, `20261209140000_invoice_functions`, `20261209150000_invoice_review_fixes` y `20261209160000_invoice_review_fixes_2` (segunda pasada);
  - **6 tablas:** facturas, OC que cubre, líneas, percepciones, controles (solo de inserción) y notas de crédito y débito;
  - **el control de 3 vías:** cantidad, precio contra la lista vigente a la fecha, mapeo, totales, razón social, OC y notas;
  - **costos:** el precio de cada línea de una factura conforme pasa a `costing.price_records` (origen `invoice`, del local, neto en A y final en las demás, por kilo en lo que va por peso). Las alícuotas de 2,5 % y 5 % se suman también al precio cargado a mano (P5);
  - **seed:** 9 facturas inventadas en Demo Parrilla Centro y Pastas Norte (las 4 de Soy, una nota de crédito y una de cada forma de papel). Los avisos que dejan quedan leídos.
- **Revisiones:** `db-reviewer` y `security-auditor` encontraron 3 graves, que `security-auditor` reprodujo. Están corregidos en la migración de correcciones, con pruebas:
  - facturar dos veces lo mismo;
  - quien corrige la factura después la daba por conforme;
  - una sola persona de Compras podía fijar un costo.
- **Decisiones de Joaco en la revisión (2026-11-18):**
  - el conforme automático no vale si quien controla cargó o aceptó la lista vigente («doble firma»);
  - **Compras exige doble verificación**, como el Controller (`.claude/rules/security.md` actualizado; Playwright ingresa como Compras con `mfa: true`).
- **Pruebas:**
  - pgTAP 380 (97) y 381 (8);
  - ajustes en 040, 050, 210, 211, 320 y 330: las listas suman lo nuevo y los números del seed cambian; ninguna se debilitó (lo controló `db-reviewer`);
  - Vitest de `lib/invoices.ts`;
  - **suite completa (2026-11-18, base recién recreada):** lint, tipos, formato, Vitest (496) y pgTAP en verde. En Playwright pasaron 306, 42 se saltearon y fallaron 2 en el celular, que no tocan facturas y pasaron al repetirlas (4 de 4):
    - `admin.spec` («Dirección ve los 4 locales»), la primera de la corrida: el ingreso tardó más de 5 s;
    - `recepcion.spec` («Compras recibe sin OC»): la pantalla tenía dos selectores «Proveedor» a la vez (la pantalla anterior todavía montada). Queda para el PR de pruebas inestables.

## Para retomar

- **`chore/dependencias`** (worktree `.claude/worktrees/dependencias`, con `main` del 2026-11-18): la suite completa dio Vitest y pgTAP en verde, y 5 fallas en Playwright: 3 de ingreso (no llegó a «Hola»), Calidad (dos títulos «Cómo está cada local», la pantalla anterior oculta) y la ficha de receta (no apareció el aviso «enviados a revisión»). **Falta ver** si alguna la causa la actualización (Playwright 1.65.1, React y Next). Reemplaza a #79, #8, #4, #3 y #2.
- **Pruebas inestables para un PR aparte:** `escenarios.spec` («un precio inválido se explica») y `roles.spec` (el tooltip del permiso) fallaron también corridas solas; `recepcion.spec` («Compras recibe sin OC») vio dos selectores «Proveedor»; `sync-repo.test.ts` tarda 3 a 4 s por caso (el límite es 5 s).
- Mirar la recepción en un celular real.

## Fusionado: menú con grupos plegados y grupo Compras (PR #85, 2026-11-18, ADR-0057)

- **Qué es:** si el menú no entra abierto en 843 de alto, queda abierto solo el grupo de la pantalla actual; un grupo cerrado muestra sus avisos en el título. Grupo nuevo «Compras» (Proveedores, Listas de precios, Órdenes de compra, Recepción e Inventario; ahí van Facturas y Pagos).
- **Medido en 1715 × 843:** ningún rol tiene scroll en el menú. `layout.spec.ts` lo cuida.
- **Va en el mismo PR:** `costos.spec` y `rubros.spec` repiten el clic si llegó antes de que la página cargara.

## Fusionado: Prompt 4, recepción y stock (PR #83, y el botón del Inicio, PR #84, 2026-11-18, ADR-0056)

- **Qué es:** «pedido → recepción». Lo que llega se valida renglón por renglón contra la OC, con la foto del papel como llegó y la del papel firmado, y entra al stock (D8: todavía nada descuenta). Se recibe también sin OC.
- **Hecho:**
  - **Base:**
    - las tablas `purchasing.receipts`, `purchasing.receipt_lines` e `inventory.stock_movements` (esquema nuevo en la API);
    - los permisos `purchasing.receive` e `inventory.view`;
    - `close_receipt`, en una sola transacción;
    - fotos en `purchasing-documents`;
    - el efectivo protegido por columna;
    - el seed con dos recepciones inventadas en Demo Parrilla Centro.
  - **Pantallas:**
    - `/compras/recepcion`, con cuatro pasos en el celular;
    - el informe en la ficha de la OC;
    - `/inventario`, con filtro por lote;
    - «Buscar un lote» en Calidad.
  - **Decisiones de Joaco (2026-11-17):**
    - los títulos de grupo de la barra lateral pasan a 28 px;
    - lo vencido no suma stock;
    - toda recepción sin OC avisa a Compras;
    - un peso que se aleja más de un 20 % de lo estimado se observa.
- **Pruebas:**
  - pgTAP `370_receipts` (82) y `371_stock_movements` (30). Se actualizaron las listas de 000, 040, 050 y 320;
  - Vitest de `lib/receipts.ts` y `lib/photos.ts`;
  - Playwright `recepcion.spec.ts` con axe: la compuerta (el Gerente recibe en el celular una OC con un faltante y la cocinera ve el aviso), «Recibir sin OC», el informe y el inventario sin scroll en las cuatro pantallas.
- **Revisiones:** `db-reviewer`, `security-auditor` y `ui-reviewer`, sin graves. Lo corregido y lo anotado está en ADR-0056.
- **Capturas:** `docs/capturas/recepcion/`.
- **Suite completa (2026-11-17):** lint, tipos, Vitest (466), pgTAP y Playwright (302 pasaron). Una sola falla, en `costos.spec` («un precio nuevo muestra a qué recetas les pegó»): el clic en «Proponer precio» llegó antes de que la página terminara de cargar. Corrida sola pasa, en celular y computadora. No toca recepción.
- **Ojo:** `npm run test` corre pgTAP sobre la base como está. Después de correr Playwright o sacar capturas, hacer `npm run db:reset` antes, o fallan la 100 y la 340 por datos que quedaron (como PCE-0005).
- **Botón «Recibir mercadería» en el Inicio (rama `feat/recibir-en-inicio`, sale de `feat/recepcion`):** en el encabezado, para quien recibe; secundario al lado de «Ver qué falta corregir», principal en el Inicio simple. `inicio.spec.ts` (14 de 14) prueba la cocinera, el Jefe de Cocina (sin scroll en 1440 × 900 y 1715 × 843) y que el Controller no lo ve. Capturas en `docs/capturas/inicio-recibir/`. `ui-reviewer` sin graves: se igualó el ancho de los botones en el celular y se rehízo una captura en 1440 × 900. Se fusiona después del PR #83.
- **Falta:** mirarlo en un celular real.

## Fusionado: importar proveedores desde planilla (PR #82, 2026-11-18, ADR-0055)

- **Qué es:** la P1 de la Fase 3 (ADR-0050): cargar de una vez los ~30 proveedores reales en producción, desde la app y por Compras. La planilla real nunca entra al repositorio: todo se probó con planillas inventadas.
- **Hecho:**
  - **Pantalla `/proveedores/importar`:** bajar la plantilla, subir el Excel, ver qué pasa con cada fila (se crea, se omite o tiene error) y confirmar con motivo. Si una fila tiene error, no se crea ninguno. En el celular, un aviso: se hace en la computadora.
  - **Base:** `purchasing.import_suppliers`, con vista previa que hace todo y lo deshace. El alta y la ficha pasaron a internas con envoltorios: un solo camino de escritura, con origen `import` o `manual`. No entran las cuentas de pago ni los números de cliente.
  - **Un CUIT por proveedor (decisión de Joaco, 2026-11-17):** índice único sobre el CUIT normalizado, en `20261207130000_supplier_tax_id_unique.sql`. Vale para el alta, la ficha y la importación.
  - **Tope real del zip:** se mide lo descomprimido de verdad, no lo que dice el índice del archivo. Vale también para el recetario.
- **Pruebas:**
  - pgTAP `350_supplier_import`: 41 controles;
  - `320` (77) y `050` (73) en verde. La `320` y `proveedores.spec.ts` usaban un CUIT repetido o fijo: ahora usan uno inventado y distinto, y controlan lo mismo;
  - Vitest: 27 del lector y del zip (466 en total);
  - Playwright `importar-proveedores.spec.ts` con axe: sin scroll en 1440 × 900, 1600 × 900, 1715 × 843 y 1920 × 1080; también el aviso en el celular.
- **Revisiones:**
  - `db-reviewer` y `security-auditor`: sin graves. Medios corregidos: la base limita las claves de cada fila y los envoltorios prueban su origen `manual`; el tope del zip ahora es real;
  - `ui-reviewer`: un grave corregido (si fallaba «Crear» no se veía el aviso) y sus medios.
- **Capturas:** `docs/capturas/importar-proveedores/`.
- **Suite completa con `main` (ya tiene el #81), 2026-11-17:** en verde. Playwright: 302 pasaron, 36 salteadas (las de un solo proyecto), ninguna falló.

## Fusionado: la Chef ve el costo neto (PR #81, 2026-11-17, ADR-0054)

- **Pedido:** Joaco, 2026-11-16: «sí, que la Chef vea el costo neto, en otro PR». Hallazgo menor de `security-auditor` en el PR #80.
- **Problema:** la Chef tiene `recipes.view_costs` y no `prices.view`. El costo neto de la ficha de materia prima salía de `costing.ingredient_line_cost`, que pide `prices.view`, y el indicador decía «No ves los costos de este local».
- **Hecho:** migración `20261206120000_ingredient_net_cost.sql`:
  - el cálculo pasa a `costing.ingredient_line_cost_internal`, sin `execute` para nadie;
  - `ingredient_line_cost` queda igual, como envoltorio con `prices.view`;
  - la nueva `costing.ingredient_net_cost` pide `recipes.view_costs` y devuelve solo lo que la ficha muestra, sin producto, proveedor ni registro de precio.
  - `getIngredientNetCost` hace una sola llamada.
- **Pruebas:**
  - pgTAP `360_ingredient_net_cost`: 20 controles en verde, y `050`, `211`, `230`, `232`, `270` y `290` siguen en verde;
  - Playwright: la Chef, con Demo Pastas Centro, ve «Costo neto por kg» con el motivo real, sin precios y sin scroll en 1440 × 900 y 1715 × 843, con axe.
- **Límite:** en el seed ninguna materia prima tiene la limpieza aprobada, así que en la pantalla el neto dice «Falta el rendimiento». El monto lo controla pgTAP.
- **Revisiones:** `db-reviewer` y `security-auditor` sin hallazgos graves ni medios. Se aplicaron sus menores: rechaza materia prima o local borrados, la fecha del precio se busca aparte, y la prueba fija las columnas y usa un segundo grupo de verdad.
- **Suite completa:** lint, tipos, Vitest y formato en verde; pgTAP en verde (las dos de rendimiento que fallaron por carga de la máquina pasan solas, 34 y 96 ms); Playwright 298 pasan y 1 falla de login en el celular (admin), que pasa sola.
- **Actions:** en verde (1 h 14 min). Fusionado por pedido de Joaco.

## Compras ve el precio del local elegido (PR #80, fusionado el 2026-11-17)

- **Pedido:** Soy respondió el 2026-11-16 la pregunta que estaba en «Para preguntar a Joaco» (ficha de materia prima): **Compras tiene que ver el precio del local que elige arriba, sin ver los costos de las recetas.** Quedó anotada en ADR-0052 y en el plan de la Fase 3 (llegó con el Prompt 2 ya fusionado).
- **Hecho:** la ficha toma el local de los precios (`resolvePricePlace`, `prices.view`) y el de los costos (`resolveCostPlace`, `recipes.view_costs`) por separado. Si el local de arriba no deja ver precios, dice «No ves los precios de…» y las filas, «Sin acceso». Sin migración: la base ya controlaba `prices.view` por local.
- **Pruebas:** `ficha-materia-prima.spec.ts` suma a Compras con un local elegido (monto a la vista, sin «Costo neto», sin scroll en 1440 × 900, 1600 × 900 y 1715 × 843, axe), y vuelve a «Todos mis locales» al final. Suite completa en verde: formato, Vitest 452, pgTAP 2755 y Playwright 298 (33 salteadas; un login del celular en rubros falló y pasó al repetirlo).
- **Revisiones:** `security-auditor` sin hallazgos graves ni medios; `ui-reviewer`, tres medios corregidos.
- **Estado al cerrar la sesión (2026-11-16):** PR #80 abierto, con GitHub Actions corriendo. **Falta:** que Actions dé verde y que Joaco apruebe la fusión. Después, el costo neto para la Chef (plan todavía no armado) y la importación de proveedores (plan aprobado).
- **Actions (2026-11-17):** la primera corrida falló en `330_price_lists` (13 de 81) por la hora, no por el arreglo: la prueba usaba `current_date` (UTC) y a las 21 h de la Argentina las listas «llegaban mañana». Ahora usa `pg_temp.today_ar()`. Se comprobó corriéndola en una zona donde ya es mañana: la vieja falla 13 y la nueva pasa las 81. pgTAP entero en verde.
- **Sigue (orden de Joaco):**
  1. **La Chef ve el costo neto de la materia prima** (decisión de Joaco, 2026-11-16). Hoy no lo ve: `costing.ingredient_line_cost` y `resolve_price` piden `prices.view`, y la Chef tiene costos sin precios. PR aparte, con migración y pgTAP.
  2. La importación de proveedores desde planilla (P1; plan aprobado).

## Antes: pantalla real de 1715 × 843 (rama `feat/pantalla-1715x843`, ADR-0051, PR #75 fusionado el 2026-11-16)

- **Qué hace:** las pantallas sin scroll también se prueban en 1715 × 843, la que midió Soy: Inicio, ficha de materia prima, ficha de receta y lista y detalle de Costos, con un rol que edita y uno que solo lee. Los tamaños de antes siguen.
- **Si algo no entra, la página queda quieta y la tarjeta se desplaza adentro** (`Tile scroll`). Mientras se desplaza, se llega con Tab y se recorre con las flechas.
- **Se arregló:** la ficha de materia prima con Compras (se pasaba por 31 px) y el Inicio (por 14 px).
- **Pruebas:** axe en 1715 × 843 y controles de que «Ver los N», «Ver cuáles», los alérgenos y «Ver los números» queden a la vista.
- **Queda escrito** en `.claude/rules/design.md`. No se diseña para menos de 843 de alto hasta medir la computadora de un local.
- **La ficha de proveedor** (PR #74) ya nace así y se prueba en 1715 × 843.
- **Pruebas:** Inicio, fichas, Costos, Reportes y Proveedores en verde (68 y 16 salteadas); Actions en verde (1 h 16 min).

## Fase 3: compras y facturas (Módulo 2 «Facturas»)

- **Prompt 0, plan de la Fase 3** (rama `docs/plan-fase-3-compras`, ADR-0049, solo documentos). Escrito el 2026-11-15:
  - `docs/fases/fase-3-plan.md`: resumen para Soy, qué se reutiliza y qué se agrega, diagrama, diccionario, permisos por rol, las 9 pantallas, 34 casos con la cuenta hecha, orden, riesgos, decisiones y lo que muestran las facturas reales;
  - ADR-0049, «Módulo de compras y facturas: alcance y reutilización».
- **Plan aprobado por Joaco y PR #72 fusionado (2026-11-15).** Sus respuestas:
  - P1: la importación de los proveedores reales desde planilla va en un PR aparte, justo después del Prompt 1;
  - P10: el pago con código electrónico es un medio más;
  - P2 a P9: valen las recomendaciones del plan. Se aplican en el prompt que usa cada una.
- **Respuestas de Soy (2026-11-15, PR #73):** P3, P4, P5, P6, P8 y P9 como recomienda el plan (detalle en `docs/fases/fase-3-plan.md`). P9 con énfasis: el lote tiene que poder seguirse desde Calidad (Prompt 4).
- **Facturas reales:** se miraron las 33 páginas, fuera del repo. El plan suma 14 hallazgos a los 12 del archivo de prompts, sin nombres, CUIT ni importes. Las imágenes sacadas de los PDF se borraron de la carpeta temporal el 2026-11-15, a pedido de Joaco.

### Prompt 1: ficha de proveedor (rama `feat/proveedores`, ADR-0050), PR #74 fusionado el 2026-11-16

- **Base** (`20261202110000_supplier_account_kind.sql` y `20261202120000_suppliers.sql`):
  - `catalog.suppliers` completo, con CUIT de dígito verificador (trigger: solo controla un CUIT nuevo o cambiado);
  - esquema `purchasing` con operativa, pago, cuentas, rubros y números de cliente;
  - el pago con RLS propia y solo para todo el grupo: el cocinero, el gerente, el Auditor y el Director de Marca no lo ven;
  - los números de cliente, por local;
  - funciones de alta (PROV-0001), ficha en una transacción, desactivar y listado;
  - permisos `purchasing.view_suppliers`, `manage_suppliers` y `view_payment_terms`;
  - el Historial oculta el pago a quien no lo ve (`core.hide_payment`);
  - cada cambio de cuenta avisa al Controller y a Dirección (`supplier_account_changed`).
- **Decisiones de Joaco (2026-11-15):**
  - el pago solo para todo el grupo;
  - aviso al Controller por cada cambio de cuenta (la aprobación previa llega con el Prompt 6);
  - el superadmin ve el pago (regla G2, aceptado y documentado);
  - el Historial oculta el pago.
- **Pantallas:**
  - `/proveedores`: listado con búsqueda, rubro, «Pedidos por» como botones, y pestañas Activos / Inactivos;
  - `/proveedores/[id]`: ficha sin scroll de página en 1440 × 900, 1600 × 900, **1715 × 843** (la pantalla de Soy) y 1920 × 1080, con Compras y con la cocinera. Lo que no entra se desplaza dentro de su tarjeta.
- **Revisiones:**
  - `db-reviewer`, `security-auditor` y `ui-reviewer`: los dos graves (el Historial mostraba el pago; el día elegido se veía solo por color) y los medios, corregidos. El detalle está en el ADR-0050.
  - Quedan menores anotados: el dígito verificador del CBU, el aviso de los rubros con lector de pantalla y probar 6 a 8 rubros.
- **Corrida completa (2026-11-15, base recién recreada):**
  - formato, lint y tipos: en verde;
  - Vitest: 424 de 424;
  - pgTAP: 2617 de 2617 (la `320` tiene 77);
  - Playwright: 288 en verde, 25 salteadas y 1 falla, «quién ve qué» de `admin.spec.ts` (el ingreso con doble verificación). No la toca este cambio y pasó sola, 4 de 4.
- **Pendiente:**
  1. El PR de la importación de proveedores desde planilla (P1).
- **Orden de los PRs:**

  | PR  | Rama                                 | Qué hace                                       |
  | --- | ------------------------------------ | ---------------------------------------------- |
  | 0   | `docs/plan-fase-3-compras`           | Plan (este)                                    |
  | 1   | `feat/proveedores`                   | Ficha completa de proveedor                    |
  | 2   | `feat/articulos-y-listas-de-precios` | Artículos de proveedor, cola de mapeo y listas |
  | 3   | `feat/ordenes-de-compra`             | OC con numeración por local, aprobación y cola |
  | 4   | `feat/recepcion`                     | Recepción con fotos y stock                    |
  | 5   | `feat/facturas`                      | Facturas, control de 3 vías y costos           |
  | 6   | `feat/pagos-y-tablero-de-compras`    | Pagos, cuenta corriente y tablero              |

  Cada uno con su plan aprobado antes de tocar nada.

### Prompt 2: artículos de proveedor, cola de mapeo y listas de precios (rama `feat/articulos-y-listas-de-precios`, ADR-0052)

- **Base** (`20261203110000_price_list_kinds.sql` y `20261203120000_price_lists.sql`):
  - el artículo de proveedor es el producto de compra, con el código del proveedor, si se factura por peso y el peso estimado;
  - se reconoce por código o por nombre normalizado, también con otros nombres (`article_aliases`);
  - lo que no se reconoce va a la cola (`unmapped_articles`). Se resuelve una vez: materia prima con su envase, «es el mismo que…» o descartar;
  - listas recibidas, aceptadas y reemplazadas, con una sola aceptada por proveedor;
  - neto con dos bonificaciones y bonificación en pesos (P6), IVA de 2,5 % y 5 % (P5);
  - «vencida» según la frecuencia de la ficha y un aviso diario a Compras (`grupo-lf-compras-diario`, 06:45);
  - archivos en el bucket privado `purchasing-documents` (`attachments`, solo de inserción);
  - Limpieza y Descartables «no van a recetas» (P2): la base rechaza líneas nuevas y el buscador no las ofrece;
  - **los precios de lista no tocan costos** (caso 10, probado).
- **Decisión de Joaco (2026-11-16):** la cola la resuelven también los chefs de una marca y de un local. Por la regla G2, también el Director de Marca y el Gerente.
- **Pantallas:**
  - `/listas-de-precios` (listado);
  - `/listas-de-precios/[id]` (detalle con «Aceptar», «Ver el archivo» y «Adjuntar archivo»);
  - `/listas-de-precios/nueva` (grilla con barra fija y aviso de cambios sin guardar);
  - `/materias-primas/sin-mapear` (la cola);
  - «Recetas» de un clic en Rubros;
  - el indicador «Lista de precios vigente» en la ficha de proveedor.
- **Revisiones:**
  - `db-reviewer` y `security-auditor`: sin graves; los medios (variantes, descartados que volvían, contador, rechazos sin registrar, historial con precios de lista) y casi todos los menores, corregidos. El detalle está en el ADR-0052;
  - `ui-reviewer`: un grave (un archivo pesado o un corte de red borraban la grilla) y los medios, corregidos.
- **Pruebas (2026-11-16, base recién recreada):**
  - tipos y lint: en verde;
  - Vitest: 442 de 442;
  - pgTAP: 2698 de 2698 (la `330` tiene 81);
  - Playwright (suite completa): 294 en verde, 29 salteadas y 1 falla, «un local sin recetas» de `inicio.spec.ts` (el ingreso, antes de llegar a la pantalla). No la toca este cambio y pasó sola, 2 de 2.
  - Vitest desde PowerShell rompe `sync-repo` (no encuentra `sh`): la suite se corre desde Bash.
- **Pendiente:**
  - el PR y el verde de Actions;
  - decidido por Joaco (2026-11-16): una lista con vigencia futura se acepta y queda vigente al instante, como está.

### Prompt 3: órdenes de compra (rama `feat/ordenes-de-compra`, ADR-0053)

- **Base** (`20261204110000_order_news_kind.sql` y `20261204120000_purchase_orders.sql`):
  - `purchase_orders`, `purchase_order_lines` (artículo del proveedor o materia prima «sin nombre de factura»), `purchase_order_events` y `outbound_messages` (la cola de envío);
  - numeración por local («PCE-0001»), con un contador propio y sin saltos ni repetidos; un local sin código no pide (P3);
  - fecha esperada con los días de entrega del proveedor, y un ranking de lo que más pide cada local;
  - aprobación `purchasing.approve_order`: la da Compras y nunca quien la pidió (decisión 3). Si se rechaza o se retira, la OC vuelve a borrador;
  - el mensaje queda en cola (decisión 9), con el número visible, el número de cliente y los kg estimados;
  - novedades con aviso a quien la pidió, y cancelación;
  - sin precios: `unit_price` queda vacío y protegido por columna.
- **Decisiones de Joaco (2026-11-16):**
  - desmarcar «requiere aprobación» de un proveedor pide el OK de Dirección (`purchasing.lower_po_approval`): si no, Compras podía saltear la aprobación de su propia OC;
  - una OC la cancela quien la pidió o Compras.
- **Pantallas:**
  - `/compras/ordenes/nueva` (celular primero, botones − / + de 44 px);
  - `/compras/ordenes` (listado, con las novedades sin leer arriba);
  - `/compras/ordenes/[id]` (ficha con el mensaje y «Copiar mensaje»);
  - la OC con sus líneas en Aprobaciones;
  - «Pedir que deje de requerir» en la ficha de proveedor.
- **Avisos de compras:** los de los Prompts 1, 2 y 3 ahora se ven en la sección «Avisos» de Aprobaciones. Antes se contaban en la campana, pero no se veían en ninguna pantalla.
- **Revisiones:**
  - `db-reviewer`: un grave (una OC quedaba trabada si se retiraba la aprobación) y los medios, corregidos;
  - `security-auditor`: un grave (Compras podía apagar «requiere aprobación» para mandar su propia OC) y los medios, corregidos;
  - `ui-reviewer`: dos graves (la barra de «Mandar OC» quedaba tapada en el celular; un mensaje fallido se veía en verde) y los medios, corregidos.
- **Pruebas (2026-11-16):**
  - tipos y lint en verde;
  - Vitest: 452 de 452;
  - pgTAP: 2755 de 2755 (la `340` tiene 57);
  - formato en verde;
  - Playwright, suite completa: 294 de 299. Las 5 que fallaron se corrigieron y pasan (42 de 42 en sus archivos):
    - el menú del controller se pasaba por 1 px en 900 de alto con «Órdenes de compra»: el espacio entre grupos bajó de 8 a 4 px;
    - la ficha de proveedor y Subrecetas esperaban la pantalla anterior (el interruptor guardado en Sí y el título «Avisos de recetas»);
    - Calidad en el celular: falla intermitente (título doble un instante), pasó al repetirla.
- **Aviso de Next.js:** el build avisaba de una vulnerabilidad moderada en 16.4.2 (GHSA-mfr8-8qww-v76h). Actualizado a 16.4.6 en el PR #78, fusionado.
- **Fusionado:** PR #77, el 2026-11-16, con Actions en verde.

## Antes: Módulo 2 «Facturas», compras (pedido de Soy, 2026-11-14)

- **Documento de Soy:** `docs/fases/fase-3-facturas.md` (completo, tal como llegó). Soy lo llama Módulo 2: Facturas; en la hoja de ruta es la Fase 3 (compras).
- **Prompts:** `docs/prompts/2026-11-14-facturas-modulo-2.md`, siete en orden, un PR cada uno: 0) plan de la Fase 3 (solo docs, `docs/fases/fase-3-plan.md`); 1) proveedores, ficha completa; 2) artículos de proveedor, cola de mapeo y listas de precios; 3) orden de compra; 4) recepción y stock; 5) facturas, control de 3 vías y costos; 6) pagos, cuenta corriente y tablero de compras.
- **Qué se reutiliza** (no se duplica): `catalog.suppliers` (proveedor), `catalog.purchase_products` (artículo de proveedor, el envase es el factor), `costing.price_records` con origen `invoice` (costos; `resolve_prices` es la vista de costos vigentes), `workflow.*` (aprobación de OC), `core.notifications` (alarmas), `catalog.code_series` (numeración RAG-0001), Storage con el patrón de `recipe-media`. Esquemas nuevos: `purchasing` e `inventory` (solo `stock_movements`).
- **Tres decisiones más de Soy (2026-11-14), ya respondidas** y escritas en el archivo de prompts: 1) la factura conforme es la aprobación del precio; una variación grande entra igual y avisa a Dirección (cambia el paso bloqueante del ADR-0029 para los precios de factura); 2) el conforme a mano lo da otra persona distinta de quien cargó la factura, validado por la base; 3) una OC que requiere aprobación la aprueba Compras, nunca quien la pidió.
- **Facturas reales de Soy (2026-11-14):** dos PDF con 33 comprobantes de unos 30 proveedores reales de los tres locales. **No se commitean** (CUIT, precios y firmas reales; el repo es público): Joaco los recibe aparte. El archivo de prompts resume, sin nombres ni importes, lo que cambian: seis clases de papel (factura A, factura/remito, remito R, remito harinero, comprobante X, nota manuscrita), facturación por peso, dos bonificaciones por línea, impuestos internos y percepciones, fletes, artículos que no son comida, un local que recibe a nombre de otro, CAE/CAI/CAEA y una factura con datos de emisor de ejemplo. Cada prompt tiene su sección «FACTURAS REALES».
- **Cuatro decisiones más de Soy (2026-11-14):** 4) ni los impuestos internos ni las percepciones suman al costo (se guardan aparte); 5) fletes y servicios no se reparten, quedan como gasto de la factura; 6) limpieza, descartables y bebidas de reventa van como materias primas en rubros que no van a recetas; 7) en la recepción se marca el pago en efectivo y Compras lo confirma. Ya no queda ninguna decisión pendiente para arrancar.
- **Carga real:** los proveedores reales se cargan en producción desde la ficha (o con una importación desde planilla, a decidir en el plan del Prompt 1), nunca por el seed.
- **Orden:** Costos sin scroll ya está fusionado (PR #70). Sigue el Prompt 0 y después los seis PRs en orden.
- **Sin verificar desde la máquina de Soy:** el formato (`npm run format:check`) de estos archivos de docs.

## Antes: Costos sin scroll y selector de local (rama `feat/costos-sin-scroll`, ADR-0048, PR #70 fusionado)

- **Pedido:** `docs/prompts/2026-11-14-costos-sin-scroll.md`; boceto en `docs/prompts/2026-11-14-boceto-costos/`. Plan aprobado por Joaco el 2026-11-14. **Sin cambios en la base.**
- **La causa del selector, reproducida con Playwright antes de cambiar nada** (Controller, base recién recreada):
  - (a) **se reprodujo:** elegir un local en la barra sin apretar «Cambiar» lo mostraba arriba y Costos seguía pidiendo uno. Es lo que vio Soy;
  - (b) una pantalla guardada por Next con un valor viejo: **no se reprodujo**;
  - (c) el local aplicado sin permiso de costos: descartada para Soy;
  - (d) **se reprodujo:** un enlace con `?local=` mostraba ese local y arriba decía otro.
- **Decisión de Joaco (2026-11-14):** un `?local=` se aplica arriba al llegar.
- **Hecho:**
  - selector controlado, con chip «Aplicado / Sin aplicar / Aplicando…»; con mouse o dedo aplica al elegir, con el teclado pide «Aplicar»; `?local=` se aplica al llegar y sale de la dirección;
  - `PlacePrompt` (Costos, Calidad, Reportes, Escenarios): «{Pantalla} se ve de a un local» y botones que aplican el local; dice si el local aplicado no deja ver costos;
  - lista `/costos` en una pantalla: 4 indicadores con la regla única, confiabilidad como botones con `aria-pressed`, `DataTable scroll` (nuevo) con encabezado fijo;
  - detalle `/costos/[id]` en una pantalla: franja de lo que falta, 4 indicadores, línea por línea de mayor a menor con barra (lo que falta, al final), historia con panel y «Para bajar el costo»;
  - `lib/costs.ts`: `costListMetrics`, `costTip`, `missingSummary`, `sortCostLines` (lo que falta al final), `resolveCostPlace` con `blockedActive`;
  - `design.md` (selector y listados en una pantalla), ADR-0048 y `docs/modulos/13-costos-sin-scroll-lista-de-cambios.md`.
- **Medido con `next start` (Controller, seed):** lista y detalle sin scroll de página en 1440 × 900, 1600 × 900 y 1920 × 1080, y la tabla entra entera de ancho en 1440. Celular revisado en capturas.
- **Aprendido:**
  - un contenedor con `overflow: auto` sin `relative` deja escapar el `sr-only` (absoluto) del título de la tabla y la página crece (1104 px en 1440);
  - las pruebas eligen el local antes de la hidratación y React vuelve al valor anterior: `chooseLocal()` espera `data-ready` y `data-applied` del formulario;
  - como un `?local=` ahora cambia el local de la persona, las pruebas que esperan «Todos mis locales» lo eligen primero;
  - sacar el `?local=` con `router.replace` navegaba: pisaba un clic rápido (ordenar una columna) y dejaba la pestaña sin título un momento (axe fallaba). Se saca con `window.history.replaceState`, que Next sincroniza sin navegar;
  - el selector semitransparente mientras aplica no llegaba al contraste: ya no se aclara, el chip dice «Aplicando…»;
  - un script que espera «Aplicado» después de un `?local=` lo encuentra antes de tiempo (el chip de «Todos mis locales»): hay que esperar `data-applied`.
- **Capturas** (`docs/capturas/costos-sin-scroll/`, base recién recreada): lista, detalle completo (Ravioles de ricota) e incompleto (Lasaña bolognesa) en 1440, 1600, 1920 y celular. En el seed ninguna receta está «Completo»: Ravioles tiene todas sus líneas pero está «Desactualizado».
- **Pruebas:** primera corrida completa: Vitest 407/407 y pgTAP 2540/2540 (con la base limpia); Playwright con 11 fallas. Arregladas de raíz: contraste del selector, `?local=` con `replaceState`, pruebas que esperaban el comportamiento de antes (`local=` en la dirección, «Todos mis locales» de entrada) y el localizador del 404 (el anunciador de rutas repite el texto). Mermas, roles y tres ingresos que quedaron en «Cargando…» pasaron al repetirlas (lentitud de la corrida larga). Las 7 pruebas que usan `?local=`: 98 pasan, 4 omitidas.
- **Corrida final (2026-11-15):** lint, tipos y Vitest 407/407; pgTAP 2540/2540 (base recién recreada); Playwright 282 pasan, 21 omitidas y 1 falla: roles en el celular, por tiempo. El ingreso esperó 19 s el código de doble verificación siguiente (no se repite uno usado) y a la prueba le quedaron 11 s. Arreglado en `freshTotp` (`tests/e2e/helpers.ts`): esa espera se suma al límite de la prueba. Con la base recreada, roles pasa 10/10.
- **Aprendido:** con la computadora cargada (68 % de CPU en reposo, Docker con 3,7 GB), pgTAP tardó 12 minutos en vez de 3 y fallaron por tiempo pruebas de rendimiento distintas en cada corrida. Antes de medir, cerrar lo pesado.

## Antes: Inicio sin scroll (rama `feat/inicio-sin-scroll`, ADR-0045, PR #65 fusionado)

- **Qué se hizo** (pedido de Soy, `docs/prompts/2026-11-13-inicio-sin-scroll.md`; boceto aprobado):
  - el Inicio entra entero en 1440 × 900, 1600 × 900 y 1920 × 1080, sin scroll (en 1440 termina en 889 px);
  - encabezado «Hola, {nombre} · {local}» con la línea de datos; solo «Ver qué falta corregir» (sin «+ Nueva receta»);
  - aviso «Requiere atención» en una franja de 44 px (suma las revisiones y el recálculo);
  - 4 KPIs compactos; tres tarjetas: confiabilidad (5 filas), cada local (hasta 5) y tareas;
  - un solo ranking con botones (`aria-pressed`, formulario GET `?ranking=`) y 6 accesos con su número del momento;
  - Usuarios, Roles e Historial salen del Inicio; la Cocinera sigue con el Inicio simple;
  - celular: aviso, KPIs de a 2, «Para decidir» y locales, sin ranking ni accesos grandes.
  - Lista para Soy: `docs/modulos/10-inicio-sin-scroll-lista-de-cambios.md`.
- **Regla única de lo que falta** (decisión de Soy): `missingState` en `lib/metrics.ts`. Más de la mitad = Crítico; la mitad o menos = Atención. La usan el Inicio, Calidad (la lista de indicadores antes era siempre amarilla) y los accesos.
- **Sin cambios en la base.** Se borró `components/reliability-chart.tsx` (Recharts), que ya no usaba nadie.
- **Pruebas:** Vitest nueva `home-shortcuts.test.ts` (10); Playwright `inicio.spec.ts` reescrita (7 por proyecto, con axe); el ingreso de las pruebas ahora espera el h1 «Hola, …» en lugar de «Inicio» (10 lugares, misma exigencia).
- **Mi cuenta** suma «Tus roles» (los roles salieron del Inicio y no se veían en ningún otro lado).
- **Revisores (2026-11-13):** seguridad apta (3 menores, corregido «Este local» en Tareas); diseño aprobable con cambios: corregidos los 2 medios (rol ARIA del formulario del ranking y la fila del medio que no ocupaba el alto en 1920) y casi todos los menores. La excepción de 28 y 32 px en este panel la aprobó Joaco y quedó en `design.md` (ADR-0045).
- **Aprendido:**
  - En una corrida completa, las pruebas anteriores cambian los números del seed y crean recetas para todo el grupo (llegan a cualquier local nuevo). Las pruebas del Inicio controlan la regla con los números de la pantalla, no números fijos.
  - `lf-main` con `flex-1` ignora su alto: para que una pantalla ocupe la ventana hace falta `min-h-dvh` y `flex-none`.
  - El 1440 × 900 de la prueba es la ventana entera; en un monitor real quedan unos 790 px útiles y ahí la página hace scroll (no encima nada).
- **Corridas (2026-11-13, base recién recreada):**
  - formato, lint, tipos, Vitest 375 de 375 y pgTAP 2534 de 2534 (incluida la `100`, que antes había fallado por velocidad con la máquina cargada);
  - Playwright, primera corrida completa: 8 fallas, todas de pruebas de este cambio con números fijos o del rol en el Inicio. Se cambiaron para que controlen la regla y para buscar el rol en Mi cuenta;
  - segunda corrida completa: 267 en verde, 15 salteadas y 2 fallas. (1) Con datos reales (importaciones y 26 recetas) el Inicio medía 923 px en 1440 × 900: se ajustaron la línea de importación (un renglón), la separación interna de las tarjetas y la línea de datos, y la prueba ahora controla también las 4 listas del ranking. (2) `recetas` «las fotos van con la versión»: «Salir» no navegó; no la toca este cambio y pasó al repetirla;
  - después del ajuste, `inicio` + `recetas` sobre la base que dejó la corrida completa: 20 en verde y 2 salteadas. **No se repitió la corrida completa entera después de ese último ajuste:** la confirma GitHub Actions en el PR.
- **Capturas** (seed limpio, antes del último ajuste de 2 px): 1440, 1600, 1920 y celular.
- **PR #65 fusionado (2026-11-13)** con las pruebas en verde en el PR.

## En curso: fichas sin scroll — Prompt 1, ficha de materia prima (rama `feat/ficha-materia-prima-sin-scroll`, ADR-0046)

- **Pedido:** `docs/prompts/2026-11-13-fichas-sin-scroll.md` (dos prompts en orden; el 2, ficha de receta, va en `feat/ficha-receta-sin-scroll`, que sale de esta rama). Plan aprobado por Joaco el 2026-11-13.
- **La rama sale de `feat/inicio-sin-scroll`** (usa su regla de colores y `AppShell fill`). El #65 ya está fusionado: al retomar, actualizar con `main` antes del PR.
- **Hecho:**
  - piezas comunes: `components/ui/tile.tsx`, `components/ui/short-list.tsx`, `components/focus-target.tsx`; `AppShell`/`PageHeader` con `back` y `meta`; `Kpi`/`Metric` con `action`; `ActionModal` con `variant="link"`, `icon="none"` y `size="sm"`; `BackLink` con `label`. El Inicio ya usa `Tile` y `ShortList`;
  - la ficha (`app/materias-primas/[id]/page.tsx`, `components/ingredient-sheet/sheet-editor.tsx`, `components/ingredient-prices.tsx` con `part`): encabezado en una línea con «Desactivar» como botón, 4 indicadores, columnas 4 : 5 : 4, precios unidos con «Ver los N productos», mermas con su motivo, conversiones con panel sobre el borrador, alérgenos con un botón que cambia en cada clic y un solo «Origen de estos cambios»;
  - **decisión de Joaco (2026-11-13):** «Dónde se usa» sale como tarjeta y pasa al indicador «Recetas que la usan» con «Ver cuáles» (con 14 alérgenos la tercera columna no entraba; el boceto tampoco);
  - «Proponer precio» sigue en el celular (ADR-0044);
  - `.claude/rules/design.md`: sección «Pantallas de carga sin scroll»; ADR-0046; lista para Soy en `docs/modulos/11-ficha-materia-prima-sin-scroll-lista-de-cambios.md`;
  - Vitest: ciclo de alérgenos y origen común (`ingredient-sheet.test.ts`), `short-list.test.ts`; formato, lint y tipos en verde;
  - Playwright ajustadas: `ficha-materia-prima` (más una prueba nueva de una pantalla y foco en la tarjeta), `materias-primas`, `mermas`, `rendimientos`, `precios`, `costos` y `openSection` en `helpers.ts`.
- **Medido con el servidor de desarrollo (Cebolla, seed):** sin scroll en 1440 × 900, 1600 × 900 y 1920 × 1080.
- **Revisiones (2026-11-14):** seguridad apta (corregido `FocusTarget` con un `#` mal armado; el Chef vuelve a ver el costo neto). Diseño: un grave (los montos se salían de la tarjeta) y varios medios, **todos corregidos** (detalle en el ADR-0046, «Después de las revisiones»). `design.md`: la excepción de 28 y 32 px se amplió a las pantallas sin scroll, con aclaraciones del patrón.
- **El aviso de guardado** va en la barra de abajo en la computadora (con 5 productos, arriba hacía scroll); en el celular y para quien no edita, arriba. El helper `notice()` de las pruebas mira solo los avisos visibles.
- **Últimos ajustes (2026-11-14):** el número del indicador compacto sin aire extra (`leading-none`), la ayuda de la unidad en una línea («Fija: tiene precios. Se calcula en gramos (g).») y el botón «+ Producto» (nombre accesible «Agregar producto de compra»).
- **Corridas (2026-11-14), con la base recién recreada:**
  - suite completa (`npm run test`): formato, lint y tipos en verde; Vitest 382 de 382; pgTAP en verde; Playwright 269 en verde, 16 salteadas y 1 falla;
  - la falla fue `rubros` («un rubro con insumos pide el destino…», en la computadora). Esta rama no toca rubros, y en el celular pasó en la misma corrida. Corrida sola, 3 veces seguidas: 24 de 24 en verde. Es una prueba inestable: el panel no llegó a abrirse;
  - la ficha entra sin scroll en 1440 × 900, 1600 × 900 y 1920 × 1080, con Compras (edita) y con la Chef (solo lee).
- **Capturas:** `docs/capturas/ficha-materia-prima-sin-scroll/`. Compras editando la Cebolla en 1440, 1600 y 1920, el Gerente con precio de su local en 1440 y el celular.
- **Respondida por Soy (2026-11-16):** Compras ve el precio del local elegido arriba, sin ver costos de recetas. Se resolvió en `fix/precio-local-compras`.
- **Pendiente:**
  1. PR «feat(materias-primas): ficha en una pantalla sin scroll». Esperar el verde de Actions antes de fusionar.
  2. **Con 14 alérgenos no está probado** (el seed tiene 8): mirarlo en staging.
  3. Después, el Prompt 2 (receta), con su plan detallado.
- **Queda para después:** entre 800 y 1279 px las tres columnas son angostas (no es un ancho objetivo).

## En curso (en paralelo): fichas sin scroll — Prompt 2, ficha de receta (rama `feat/ficha-receta-sin-scroll`, ADR-0047)

- **Plan aprobado por Joaco (2026-11-14).** Se trabaja en un git worktree aparte (`.claude/worktrees/ficha-receta-sin-scroll`), porque otro chat cierra el Prompt 1 en la carpeta principal. Sale del commit `765b875` del Prompt 1.
- **Hecho:**
  - `app/recetas/[id]/page.tsx`:
    - encabezado en una línea (`AppShell fill/back/meta/actions`);
    - franja «En revisión» con quién pidió la versión, cuándo y el motivo (de `getInbox`);
    - resumen con los paneles de Alérgenos, Dónde se usa y Versiones;
    - `FocusTarget` para los enlaces de antes;
    - se fue el índice de secciones.
  - `components/recipe-sheet/sheet-editor.tsx`:
    - 4 indicadores (`sheetKpis`);
    - la planilla con scroll propio, con el encabezado y el total fijos;
    - columna derecha de 300 px;
    - paneles de datos y de pasos sobre el mismo borrador;
    - la barra con el aviso de guardado.
  - `ReviewBox` como barra (computadora) o tarjeta (celular); `PhotoCarousel compact`; `Notice status="review"`.
  - Vitest nueva `recipe-sheet-kpis.test.ts` (12).
  - Playwright: `ficha-receta.spec.ts` reescrita (25 ingredientes con el teclado y 12 pasos en 3 tamaños, enlaces de antes, panel de datos, 44 px en el celular). Ajustadas `helpers.ts` (`openSection` y `closePanels`), `recetas`, `respuestas`, `mermas` y `costos`.
  - ADR-0047 y `docs/modulos/12-ficha-receta-sin-scroll-lista-de-cambios.md`.
- **Medido con la pantalla real (`next start`, 2026-11-14):** sin scroll de página en 1440 × 900, 1600 × 900 y 1920 × 1080, con el chef y con el director con local.
  - Para entrar hizo falta:
    - que la planilla tenga base `0px` (no `0%`);
    - que la columna derecha vaya en una capa `absolute`;
    - tarjetas de 12 px de margen;
    - pasos de una línea que se cortan solos.
  - Con dinero, la planilla se desplaza de costado en 1440 y 1600, con Código e Ingrediente fijos (decisión de Joaco).
- **Decisión de Joaco (2026-11-14): optimizar la grilla.**
  - Migración `20261201120000_preview_sheet_fast.sql`: `preview_sheet_lines` bajó de 4,3 s a 73 ms con 25 filas. El join de la preparación evaluaba los permisos de todas las recetas por fila.
  - La búsqueda va por la ruta GET `/recetas/buscar-componentes`: no hace cola detrás de las acciones.
  - pgTAP `290` con 6 pruebas nuevas (54 en total, en verde). `db-reviewer`: sin graves ni medios.
- **Confirmado por Joaco (2026-11-14):** quien no ve costos ve «Tiempo total» e «Ingredientes con peso» en lugar de los indicadores de plata.
- **Corregido al probar:**
  - la búsqueda que se reiniciaba con cada desplazamiento;
  - controles de 40 px que debían ser de 32;
  - medida y código cortados;
  - el enlace «Variante de …» que se había perdido;
  - «Editar el paso» en singular;
  - el contraste de la sugerencia marcada;
  - la columna derecha en pantallas bajas.
- **Corrido (2026-11-14):**
  - `db:reset` y pgTAP completo: 2538 de 2538.
  - Lint y tipos en verde.
  - Playwright en verde: `ficha-receta`, `recetas`, `subrecetas`, `respuestas`, `escalado`, `mermas` y `calidad`; `costos`, 14 de 14 con la base recién recreada.
  - Con la base ya usada por otras corridas, `costos` falló 3 veces por datos cambiados por las pruebas anteriores.
  - Un cálculo con una preparación (Salsa bolognesa) tarda 1,3 s en el motor de costos: no es de esta pantalla, queda anotado.
- **Pendiente:**
  1. Capturas hechas en `docs/capturas/ficha-receta-sin-scroll/`: plato en edición, plato en revisión y preparación en edición, en 1440, 1600 y 1920 (sin scroll de página), y plato en el celular.
  2. Revisiones hechas (`db-reviewer`, `security-auditor` y `ui-reviewer`): los graves y los medios están corregidos. El detalle y los menores que quedan están en el ADR-0047, «Revisiones».
  3. Actualizar con el Prompt 1 terminado (su rama ya tiene `28ff920` y `1d54fda`; solo choca `docs/estado.md`) (y con `main`, cuando se fusione el PR 1). Después, la suite completa y el PR «feat(recetas): ficha en una pantalla con planilla con scroll propio».

## Antes: rubro con precios y edición de productos de compra (rama `feat/rubro-y-producto-de-compra`, PR #64 fusionado)

- **Qué se hizo** (ADR-0044, decisiones de Joaco del 2026-11-13):
  - Compras cambia el rubro de una materia prima con precios desde la ficha, con motivo y auditoría. La unidad de recetas sigue fija.
  - Cada producto de compra tiene «Editar» en la computadora. Con precios, el envase y el contenido no cambian (lo hace cumplir la base, por cualquier camino); lo demás sí.
  - «Ya no se compran (N)»: los productos desactivados se ven debajo de la tabla y se pueden volver a activar.
  - «Proponer precio» sigue en el celular.
  - Lista para Soy: `docs/modulos/09-rubro-con-precios-y-producto-de-compra-lista-de-cambios.md`.
- **Base** (`20261130120000_rubro_y_producto.sql`): `guard_priced_ingredient` redefinida (solo la unidad), `category_locked_by_prices` borrada, trigger nuevo `guard_priced_product`, `ingredient_sheet_state` con `priced_products` y `price_record_defaults` con `for share` (la carrera entre cambiar el envase y cargar el primer precio).
- **Pruebas:** pgTAP nueva `310_rubro_y_producto` (29) y ajustadas `211`, `250` y `300`, sin borrar ninguna; Vitest nueva `purchase-product.test.ts`; Playwright `ficha-materia-prima.spec.ts` ampliada.
- **Revisores (2026-11-13):** base sin graves ni medios, seguridad apta y diseño aprobable. Lo corregido y lo que queda está en el ADR-0044.
- **Corrida (2026-11-13):**
  - suite completa (con la versión previa a las correcciones de los revisores): Playwright 265 en verde y 15 salteadas; pgTAP con 1 falla de rendimiento en `100_features` (bandeja de aprobaciones, 842 ms con la máquina cargada; no la toca este cambio);
  - con la versión final, sobre la base recién recreada: pgTAP completo en verde (incluida la `100`), formato, lint, tipos, Vitest 365 de 365, y `ficha-materia-prima` + `codigos` 14 en verde y 4 salteadas.
- **PR #64 fusionado (2026-11-13).** Las pruebas del PR fallaron por la máquina de GitHub (el puerto 54324 de Mailpit ya estaba ocupado al levantar Supabase), no por el código: las migraciones se aplicaron bien. Se fusionó sin esperar el resultado; la corrida sobre `main` es la que vale. **Conviene esperar el verde antes de fusionar.**

## Antes: ficha única de materia prima (rama `feat/ficha-unica-materia-prima`, PR #61 fusionado)

- **Qué se hizo** (ADR-0043, Prompt 3 de Soy): las 6 pestañas de la materia prima pasan a una sola ficha con índice, con la misma forma que la receta.
  - Se editan donde se ven, con una barra que guarda todo junto con un motivo: datos generales, otros nombres, congelada, conversiones y alérgenos.
  - Las altas y las propuestas van en un panel al costado: producto, proveedor, merma o rendimiento, ensayo y precio.
  - En el celular, la ficha es de consulta.
  - Lista para Soy: `docs/modulos/08-ficha-unica-materia-prima-lista-de-cambios.md`.
- **Base** (`20261129120000_ingredient_sheet.sql`): `catalog.save_ingredient_sheet` (guardado en lote), `catalog.ingredient_sheet_state` (sello, precios y rubro trabado), `catalog.category_locked_by_prices` (la regla del rubro, que comparte con el trigger, redefinido) y `costing.ingredient_product_prices` (la tabla de productos con su precio).
- **Pruebas:** pgTAP nueva `300_ingredient_sheet` (49) y `050` ajustada; Vitest nueva `ingredient-sheet.test.ts`; Playwright nueva `ficha-materia-prima.spec.ts` y ajustadas `materias-primas`, `mermas`, `rendimientos` y `precios`.
- **Revisores (2026-11-12):** seguridad apta, base sin graves (3 medios corregidos) y diseño aprobable con cambios (los medios y casi todos los menores corregidos). Lo que queda está en el ADR-0043, «Lo que queda».
- **Para decidir con Soy:** hoy ningún rol puede cambiar el rubro de una materia prima con precios (hacen falta `catalog.manage` y `prices.configure` juntos). Y «Proponer precio» sigue en el celular.
- **Aprendido:** no recrear la base (`db:reset`) mientras corre Playwright, y no lanzar revisores que corran pruebas en paralelo a una corrida propia: se pisan y la corrida no sirve.
- **Retomado el 2026-11-13:**
  - La falla era la prevista: Compras no tiene `yields.record`, así que no ve «Proponer merma o rendimiento» (es lo correcto: lo decide la base). La prueba ahora controla que Compras no vea el botón y la merma la propone la Chef en la misma ficha.
  - Arreglado en el camino:
    - la ficha ya no se rearma al guardar (se perdían cambios hechos enseguida);
    - un pedido para dejar de comprarla congelada muestra lo vigente;
    - un solo aviso de guardado y la etiqueta del motivo;
    - la marca ✓ de los botones segmentados salía en todas las opciones (también en otras pantallas que usan `SegmentedField`): ahora solo en la elegida;
    - los alérgenos entran en una línea a 1440.
  - Las capturas de la ficha se toman como Compras (con la barra), en 1440, 1600 y 1920.
  - **Corrida completa (2026-11-13):**
    - formato, lint y tipos: en verde;
    - pgTAP sobre la base recién recreada: 2503 de 2503 (52 archivos);
    - Playwright: 263 en verde, 15 salteadas y 2 fallas, en `codigos.spec` (celular y computadora). Buscaba «código · rubro» juntos y el encabezado nuevo los separa. Ahora controla el código, el rubro y que la unidad quedó en gramos: 11 en verde y 1 salteada.
  - Capturas mirando la pantalla real: 1440, 1600, 1920 y celular, en `test-results/ficha-materia-prima-*`.
- **PR #61 fusionado (2026-11-13):** GitHub Actions en verde y publicado en staging.
- **Decisiones de Joaco (2026-11-13), sobre lo que quedaba:**
  - el rubro de una materia prima con precios **se tiene que poder cambiar** (falta definir quién);
  - «Proponer precio» **sigue disponible en el celular**;
  - **se arma la pantalla** para editar un producto de compra.
  - Las tres van en una rama nueva, con su plan.
- **Revisión de consumo de la nube (2026-11-13):**
  - Se paga **USD 40 por mes, todo en Vercel**: plan Pro con 2 lugares en el equipo. Se gastaron USD 0,77 de los USD 20 de crédito.
  - GitHub es gratis: el repo es público, y los ~3.350 minutos de pruebas de noviembre no se cobran.
  - Supabase es gratis y está lejos de los límites: la base va por 48 MB de 500.
  - Lo que puede decidir el dueño:
    - pasar la clave de publicación de GitHub Actions a una del dueño y después sacar a Joaco del equipo de Vercel (de USD 40 a USD 20);
    - activar la verificación en dos pasos en Vercel;
    - decidir si el repo sigue público (privado, los minutos de pruebas costarían);
    - el staging de Supabase gratis se pausa solo si pasa alrededor de una semana sin uso.

## Ficha única de receta (rama `feat/ficha-unica-receta`, PR #60 fusionado)

- **Qué se hizo** (Prompt 2; ADR-0042; lista para Soy en `docs/modulos/07-ficha-unica-receta-lista-de-cambios.md`):
  - **Base** (`20261128120000_recipe_sheet.sql`):
    - `recipes.save_sheet`: datos, rendimiento, líneas y pasos en una transacción con un motivo; crea el borrador si se edita la vigente; con `p_submit` pide la revisión; en un plato con peso de porción calcula las porciones;
    - `costing.preview_sheet_lines`: la grilla con el mismo motor (`recipe_line_costs_internal` acepta `p_memo.lines`); pesos para quien trabaja la receta, costos con `recipes.view_costs`, precio solo con `prices.view`;
    - `catalog.ingredient_unit_options` (medidas que admite cada materia prima);
    - `recipe_versions.target_yield_ratio`, congelado al pedir la revisión de una preparación (para el control de lotes).
  - **Pantalla:** `/recetas/[id]` es una sola ficha con índice de anclas (`?seccion=` redirige), carrusel de fotos, grilla tipo planilla (`components/recipe-sheet/`), rendimiento de plato o preparación, pasos, barra fija con contador, motivo, Descartar, Guardar y Enviar a revisión. Quien revisa decide desde la ficha. En el celular, consulta.
  - Se borraron los editores viejos (`recipe-lines-editor`, `recipe-steps-editor`) y sus acciones.
- **Decisiones de Joaco (2026-11-12):** precio por kg solo con `prices.view`; los platos viejos conservan sus porciones hasta cargar el peso de la porción; el costo de filas sin guardar solo para quien edita o publica; un plato sin gramos se guarda igual y avisa.
- **Pruebas:** pgTAP nueva `290_recipe_sheet` (48) y `050` ajustada; Vitest nueva `recipe-sheet.test.ts` (347 en total); Playwright nueva `ficha-receta.spec.ts` y ajustadas recetas, subrecetas, escalado, respuestas, costos, mermas y calidad. La carga de la ficha se prueba en la computadora; en el celular, la consulta.
- **Revisores (2026-11-12):** base sin graves; seguridad «no apto» por un grave (la grilla dejaba deducir precios) y diseño con 4 graves. Todo lo grave y lo medio, corregido; Joaco decidió el costo de la grilla y las porciones (ADR-0042, decisiones 3 y 4). Los menores que quedan están en el ADR.
- **Corrida completa (2026-11-12):**
  - formato ✅; pgTAP 2.454 en 51 archivos ✅, desde una base recién creada;
  - Playwright: 238 en verde, 10 omitidas a propósito y 26 en rojo;
  - **causa de casi todas:** la página le pasaba una función (`anchor`) a un componente de cliente, y en la versión armada para producción la ficha no cargaba («Functions cannot be passed directly to Client Components»). Ahora pasa un texto (`anchorSuffix`);
  - otras dos se corrigieron en la prueba, sin aflojarlas:
    - `calidad`: el Controller solo lee recetas y la ficha lo manda a la vista de cocina, igual que en `main`. La prueba vieja miraba la dirección intermedia; ahora controla el enlace (`?seccion=fotos`) y la llegada a la cocina;
    - `recetas`: el carrusel buscaba la flecha antes de que se viera la única foto;
  - las 9 specs afectadas se corrieron de nuevo: 82 en verde y 3 en rojo (las dos de arriba). Corregidas, pasaron solas (3 de 3).
  - pgTAP falló en la corrida completa porque corrió sobre la base que dejaron las pruebas de Playwright, sin recrearla. Recreada, pasó todo.
- **Sigue:** el PR. Después, el Prompt 3 (ficha única de materia prima).

## Antes: códigos automáticos y listados por rubro (fusionado, PR #59)

- **Qué se hizo** (Prompt 1 de `docs/prompts/2026-11-12-fichas-unicas-recetas-y-materias-primas.md`; ADR-0041; lista para Soy en `docs/modulos/06-codigos-y-listados-lista-de-cambios.md`):
  - **Base** (`20261127120000_auto_codes.sql`):
    - el código lo arma la base: `PLA-CAF-0001`, `PRE-SAL-0001`, `MPR-CAR-0001` y, en las variantes, `<maestra>-V01`;
    - contador `catalog.code_series` con bloqueo, sin reutilizar números;
    - vista previa sin consumir (`recipes.preview_code`, `catalog.preview_ingredient_code`);
    - las altas ya no reciben código y avisan si salió otro;
    - el código de una materia prima ya no cambia (`catalog.guard_code`).
  - **Pantallas:**
    - alta de receta en el orden de Soy, con Plato | Preparación, el rubro obligatorio y el código en solo lectura;
    - alta de materia prima con todas las unidades (se guarda la base);
    - `/recetas` y `/materias-primas` con tarjetas de rubros que filtran la tabla, y Platos | Preparaciones con su cantidad.
- **Decisiones de Joaco (2026-11-12):**
  - 9999 pasa a 5 dígitos;
  - variantes con -V01;
  - la importación conserva el código del Excel;
  - «Se usa en recetas en» con todas las unidades, guardando g, ml o unidad.
- **Pruebas (2026-11-12):**
  - db reset desde cero y tipos regenerados; lint, tipos y formato;
  - Vitest 322 (nueva `codes.test.ts`);
  - pgTAP 2.406 en 50 archivos (nueva `280_auto_codes`, con 51; ajustadas `050`, `140`, `160`, `170`, `190`, `238` y `250`);
  - Playwright: nueva `codigos.spec.ts` (11 en verde, 1 omitida a propósito), en celular y computadora (1440, 1600 y 1920), con axe;
  - las specs relacionadas dieron 111 en verde y 4 en rojo. Las 4 eran 2 pruebas que buscaban preparaciones en la pestaña Platos, y se ajustaron;
  - Playwright completo (2026-11-12): 261 en verde, 4 omitidas a propósito y 1 caída por tiempo en `roles.spec` (celular), que no toca este cambio; corrida sola, pasaron sus 5 pruebas.
- **Revisores:**
  - base: sin graves; los 2 medios (prueba de auditoría y RLS para anónimo o sin membresía) corregidos;
  - seguridad: apto; 2 de los 3 menores corregidos y el tercero (la numeración del grupo deja intuir cantidades) documentado;
  - diseño: sin graves; los 2 medios (código duplicado en el celular, búsqueda en la pestaña equivocada) y los menores de una línea, corregidos.
- **Quedó** (ADR-0041, «Lo que queda»):
  - las tarjetas no dependen del buscador;
  - «insumos» o «materias primas»: falta unificar el término con Soy;
  - reservar los prefijos PLA, PRE y MPR en la importación.
- **Sigue:** el PR de este Prompt 1. Después, el Prompt 2 (ficha única de receta) y el Prompt 3 (ficha única de materia prima).

## Antes: medidas, mermas y rendimientos (fusionado, PR #57)

- **Qué se hizo** (pedido de Soy; ADR-0040; lista para Soy en `docs/modulos/05-mermas-y-rendimientos-lista-de-cambios.md`):
  - **Base** (`20261126120000_units_and_waste.sql`):
    - unidades con nombre largo y abreviatura, y 10 medidas de recetario;
    - alta y baja de unidades;
    - «se compra congelada» (`requires_thawing`) y el proceso DESCONGELADO, que el motor suma al rendimiento (`catalog.costing_yield` y `catalog.thawing_factor`, también en escenarios);
    - mermas en % con aprobación (`catalog.propose_waste`);
    - merma de cocción informativa (`recipes.cooking_loss`).
  - **Pantallas:**
    - en la ficha de la materia prima, la tarjeta «Mermas y rendimiento neto»: 4 indicadores, interruptor de congelada y propuesta con vista previa;
    - en la ficha de la receta, el rendimiento final, el costo por kg y la merma de cocción;
    - Unidades en la configuración del catálogo;
    - desplegables «Kilogramo (kg)».
  - **Respaldo** de la base local antes de empezar: el archivo `respaldo-antes-mermas-2026-11-11.sql` de la carpeta temporal de la sesión.
- **Decisiones de Joaco (2026-11-11):**
  - mermas sobre el estándar aprobado;
  - nunca suponer;
  - rendimiento final obligatorio;
  - después de las revisiones: dejar de comprar congelada pide aprobación (marcar es directo), y las unidades las crea Compras, con baja para las cargadas a mano que nada usó.
- **El costo de lo cargado no cambia:** las 198 líneas del seed dan igual antes y después de la migración, y 270 lo prueba.
- **Pruebas (2026-11-11):**
  - db reset desde cero; tipos regenerados; lint, tipos y formato;
  - Vitest 306;
  - pgTAP 2.355 en 49 archivos (nueva `270_units_and_waste`, con 68; ajustadas `050` y `140`);
  - Playwright `mermas.spec.ts` (8) en celular y computadora, con axe WCAG 2.2;
  - Playwright completo: 246 pasaron, 3 omitidas y 5 fallaron en la primera vuelta. Cuatro eran pruebas viejas que chocaban con lo nuevo: «Limpieza (%)» ahora coincide con «Merma de limpieza (%)» en `rendimientos.spec`, y la lista de unidades de peso en `subrecetas.spec` tiene nombres largos y 6 opciones. Se ajustó el localizador y la lista esperada, y siguen controlando lo mismo (solo unidades de peso). La quinta, `precios.spec` en computadora, falló por tiempo. Las tres specs se corrieron de nuevo: 26 de 26.
- **Revisores:** seguridad apto; base y diseño sin graves. Los medios están resueltos o documentados en el ADR-0040.
- **Quedó:**
  - las unidades de las recetas siguen en `lib/recipe-format.ts`: una unidad nueva llega a las recetas con una actualización;
  - la foto del costo no guarda el perfil de descongelado aparte;
  - el costo neto de la ficha se muestra con `menus.costs` y la base pide `prices.view`.
- **Aprendido:**
  - una función `security invoker` nueva tiene que probarse con la sesión de un usuario: `recipes.cooking_loss` usaba `recipes.unit_to_base` (interna) y solo andaba como superusuario;
  - en los scripts de Node, `split/join` en vez de `replace`: un `$$` del texto nuevo se convierte en `$`.

## Antes: matriz de permisos (fusionado, PR #56)

- **Qué se hizo** (prompt de Soy «Rediseño Roles y permisos → Matriz de permisos»; ADR-0039; lista para Soy en `docs/modulos/04-matriz-de-permisos-lista-de-cambios.md`):
  - **Base** (`20261125120000_permission_matrix.sql`):
    - nombre corto y orden para los 40 permisos y la tabla `core.permission_modules`;
    - `core.apply_permission_matrix`: guarda un lote todo o nada. Aplica en el momento las quitas y los permisos comunes, y deja pedidas para Dirección las altas de permisos sensibles. Con bloqueos de la matriz y de las asignaciones de roles, sin tocar roles propios, con la separación de funciones y con auditoría y motivo.
  - **Pantalla `/roles`:** matriz con toggles de un clic, contador, motivo, Guardar/Descartar, confirmación de sensibles, celdas «pendiente», tooltip con mouse y teclado, primera columna y encabezado fijos y celular.
  - **CLAUDE.md:** sección «Edición directa» para todo el sistema.
- **Decisiones de Joaco (2026-11-11):**
  - la matriz se aplica directo;
  - después de la revisión de seguridad, «Mixto»: los permisos sensibles los aprueba Dirección. Se implementó con un pedido por permiso (el camino que ya existía). Una sola tarjeta por lote queda para otro PR, si se quiere.
- **Pruebas (2026-11-11):**
  - db reset desde cero; lint, tipos y formato; Vitest 288;
  - pgTAP 2.287 en 48 archivos (nueva `260_permission_matrix`, con 38; ajustadas `040`, `050` y `060`);
  - Playwright `roles.spec.ts` y `admin.spec.ts` (la prueba 12 del Módulo 0 ahora usa la aprobación de un rol) en celular y computadora, con axe y WCAG 2.2;
  - capturas en 1440, 1600, 1920 y celular;
  - la corrida completa de Playwright: 243 en verde y 3 omitidas a propósito, sin fallas (1,1 h).
- **Revisores:**
  - `security-auditor` no apto en la primera versión (permisos sensibles sin aprobación): resuelto con «Mixto», más las carreras, los bloqueos y los menores;
  - `db-reviewer`: grave (`040` y `060` sin nombre en sus permisos de prueba) corregido, más los medios;
  - `ui-reviewer`: sin graves de código; corregidos los medios y casi todos los menores.
- **Quedó:**
  - «Superadministrador» se corta en tres líneas en el encabezado;
  - el código técnico en el tooltip y el rojo para «No lo tiene» (los pidió Soy);
  - la matriz es una sola para todo el sistema (revisar si se suma otro grupo);
  - solo entra quien tiene `permissions.manage`.
- **Aprendido:** `next build` revisa los tipos también de `tests/e2e`. Un archivo de prueba temporal con errores de tipos hace fallar el servidor de Playwright con «webServer was not able to start».
- **Sigue:** el PR de la matriz y después **medidas, mermas y rendimientos** (plan aprobado en `C:\Users\julym\.claude\plans\streamed-giggling-snowflake.md`, PR 2).

## Antes: bajar cambios al abrir (fusionado, PR #54)

- **Qué se hizo (2026-11-11):** hook `SessionStart` (`.claude/hooks/sync-repo.sh`) que, al abrir Claude Code en VS Code, consulta GitHub y baja los cambios nuevos de la rama actual. Nunca pisa trabajo: si hay archivos modificados sin commitear o la rama se separó de la remota, no baja nada y avisa. Sin internet, avisa y sigue.
- **Por qué en `sh` y no en Node:** en la compu donde se armó (`E:\Luciano\...`) no hay Node ni `node_modules`. El hook solo necesita git. **Ojo:** por lo mismo, los otros hooks del proyecto (`guard`, `protect-migrations`, `pre-commit`, `format`) hoy no corren en esa compu, y tampoco `npm run test`.
- **Pruebas:** 5 casos probados a mano con un remoto de mentira (al día, baja cambios, archivos sin commitear, ramas separadas, sin conexión) y salida JSON válida. `tests/hooks/sync-repo.test.ts` cubre lo mismo en Vitest; no se pudo correr acá por falta de Node: corre en GitHub Actions.

## Antes: Rubros del recetario (fusionado, PR #53)

- **Qué se hizo** (pedido de Soy, `instrucciones-rubros-claude-code.md`; ADR-0038; lista para Soy en `docs/modulos/03-rubros-lista-de-cambios.md`):
  - **Base** (`20261124120000_rubros.sql`, solo aditiva): código (`MP-`, `SR-`, `PL-`) e `is_active` en las dos tablas de categorías, `kind` (sub-recetas o menú) en las de recetas, los 46 rubros de Soy por grupo, la vista `recipes.top_categories`, los conteos en una sola consulta agrupada (`recipes.category_overview`) y funciones para dar de alta, renombrar, dar de baja con destino y reactivar.
  - **Reglas en la base:** un plato va en un rubro de menú; una preparación o un componente, en uno de sub-recetas. Un rubro dado de baja no recibe nada nuevo. Una baja con usos exige un destino.
  - **Datos actuales:** `recipes.map_legacy_categories` empareja las categorías vigentes con los rubros de Soy (por equivalencia, por nombre o por la primera palabra) y deja un código propio en el resto. Lo borrado queda como estaba.
  - **Panel `/rubros`** (Base de conocimiento): pestañas, buscador, orden por cantidad o A-Z, resumen (total, activos, dados de baja, sin uso) y tarjetas de 88 px (5 columnas en la computadora, 2 en el celular) con nombre editable en el lugar, contador, % y barra.
  - **Otras pantallas:** el alta y la ficha de receta ofrecen solo los rubros de su clase; las materias primas no ofrecen los dados de baja; en Configuración del catálogo se crean solo subcategorías.
- **Respaldo:** volcado de la base local antes de empezar (carpeta temporal de la sesión).
- **Pruebas (2026-11-11, todas en verde, con las decisiones de Joaco y de Soy):** db reset desde cero; tipos regenerados sin diferencias; lint, tipos y formato; Vitest 280 en 21 archivos; pgTAP 2.249 en 47 archivos (nueva `250_rubros`, con 114); Playwright 233 en celular y computadora, con axe (3 omitidas a propósito), corrida completa sin fallas.
  - Playwright: la corrida completa dio 224 en verde y 7 en rojo. Las 7 volvieron a correr sobre una base limpia: 5 eran por la carga de una corrida de 1,1 h y pasan solas, y la de cuenta fallaba porque el correo local (Mailpit) dejó de responder; pasó después de reiniciarlo.
  - La de «sin scroll» de Rubros fallaba de verdad: dependía de cuántos rubros de compra agregaban otras pruebas. Ahora mide que entren 5 filas (hasta 25 tarjetas) y, si hay 25 o menos, que no haya scroll.
  - Se ajustaron, sin debilitarlas, las pruebas que usaban los datos de prueba viejos: 050, 170, 230 a 242, `configuracion-catalogo` y `design-system`.
- **Revisores:** security-auditor apto (4 menores, corregidos); db-reviewer (1 grave en el mapeo de datos viejos y 3 medios, corregidos); ui-reviewer (1 grave y 5 medios, corregidos, y casi todos los menores).
- **Quedó para después:** `catalog.create_category` sin madre todavía crea rubros (la pantalla ya no la usa; la importación sí); la importación no avisa por fila si nombra un rubro dado de baja; los selectores dicen «Categoría» y no muestran el código.
- **Decisiones de Joaco (2026-11-10), ya aplicadas y probadas:**
  - **Materias primas con precio:** al dar de baja un rubro de compra, las pasa Compras o Dirección, cada uno por su cuenta. La baja marca el rubro como inactivo antes del pase, y `catalog.guard_priced_ingredient` acepta el cambio de `catalog.manage` solo si la materia prima sale de un rubro dado de baja. Fuera de una baja, sigue la regla de ADR-0029. Los rubros de compra los administran `catalog.manage` o `prices.configure`.
  - **Permiso propio** `recipes.manage_categories` para los rubros de sub-recetas y menú. Arranca en los roles que tenían `recipes.draft`, y Soy se lo puede dar a otro rol desde Roles.
  - Pruebas: 14 más en `250_rubros` (109 en total) y una de pantalla para Dirección. `140_catalog` cuenta el permiso nuevo (22 del recetario).
  - Revisión de seguridad de estos cambios: apta, sin graves. Corregido: las funciones de antes (`recipes.rename_category` y `archive_category`) ya no esquivan el permiso nuevo, gracias al trigger `recipes.guard_top_category`. Agregadas las pruebas que faltaban.
- **Decisión de Joaco (2026-11-10):** se acepta que Compras pueda dar de baja un rubro de compra y reactivarlo, aunque así cambie cuándo vencen los precios del rubro sin Dirección. Queda auditado.
- **Equivalencias de nombres (aprobadas por Soy, 2026-11-11), cargadas y probadas.** A partir de las 7 categorías de staging, que Joaco sacó con una consulta de solo lectura: Carne → MP-CAR Carnes y aves, QUESOS → MP-LAC Lácteos y quesos, Verdura → MP-VER Verduras y hortalizas, CARNES (su receta es un plato) → PL-CAR Principales de carne y PESCADOS → PL-PES Principales de pescado. PASTAS y POSTRES se emparejan solas.
  - Por decisión de Soy, las emparejadas toman también el nombre de su lista, salvo que otro rubro del grupo ya se llame así.
  - `250_rubros` (114 pruebas) simula staging y comprueba que quedan exactamente los 46 rubros de Soy.
  - Antes de producción: correr la misma consulta allá. Las categorías que staging no tenga quedarían con código propio.
- **Sigue:** PR a `main`. Después, la lista de cambios a Soy antes de producción.

## Antes: rediseño de la interfaz, PR 4 de 4 (fusionado, PR #52)

- **Qué se hizo** (ADR-0036, adenda del PR 4; sin cambios en la base). Con este PR **termina el rediseño**: todas las pantallas usan el sistema nuevo.
  - **Usuarios:** tablero con 4 tarjetas confiables (cada una lleva a sus registros; «Sin permiso» y «Sin comparación» cuando corresponde), tablas por local y por rol, y cambios críticos con «Ver todos» al Historial. Lista de personas con filtros que se aplican solos, pestañas de estado, tabla y paginación con cursor. Ficha en pestañas (Datos y cuenta, Roles, Actividad), con el nombre como título y «← Volver a personas» que conserva los filtros. Invitar con ancho limitado.
  - **Historial:** filtros que se aplican solos (fechas, persona, módulo, marca y registro), tabla y paginación con cursor («Más antiguos»), exportar en la tarjeta.
  - **Aprobaciones** sin pestañas (pendientes, avisos y resueltas en la misma página, para que el aviso de una decisión se vea en la tarjeta resuelta), con «Marcar avisos como leídos» arriba. **Roles:** el rol se elige con un filtro que se aplica solo. **Mi cuenta** en pestañas (Mis datos, Contraseña y doble verificación, Sesiones) con aviso de cambios sin guardar. **Panel de control** en grilla, con aviso si no hay nada para administrar.
  - **Pendientes de los PR anteriores, cerrados:** «Salir» del celular dentro de «Menú»; el título de las fichas de receta y de materia prima es el nombre del registro; Importaciones con la tabla y la paginación nuevas; un único «← Volver» (`components/back-link.tsx`) en todas las pantallas; se borraron `FiltersPanel` y `UsersTable`.
  - **Arreglado de paso:** la barra inferior del celular tapaba el final del menú; las tablas anchas con scroll no se podían recorrer con teclado (axe).
- **Decisiones de Joaco (2026-11-10):** el local de Usuarios e Historial es el de arriba, y «Todos mis locales» muestra todo el alcance (la Marca aparece como filtro solo en ese caso); paginación con cursor con el estilo nuevo, sin total ni número de página y sin ordenar columnas (el orden lo fija la base).
- **Pruebas (2026-11-10, todas en verde):** db reset desde cero; lint, tipos y formato; Vitest 265; pgTAP 2.133 en 46 archivos; Playwright 217 de 217 en celular y computadora, con axe. Pruebas nuevas: cursor, pestañas y local de arriba en Personas; pestañas de la ficha y «Volver a personas»; cursor y local en Historial; «Salir» dentro de «Menú» en el celular. Capturas en 1440, 1600, 1920, tablet y celular.
- **Revisores:** security-auditor apto, sin graves ni medios; los 4 menores corregidos (el título y los botones del encabezado repiten el control de permisos; un local fuera del alcance se dice; un cursor a medias vuelve al principio; Mi cuenta confirma la sesión antes de leer). ui-reviewer: los 5 medios corregidos (tarjetas que decían «Operando» con 0, tarjetas sin enlace, título de la ficha de persona, enlace al Historial que forzaba «todos», «la otra sesión» en singular) y casi todos los menores.
- **Quedó para después (menores):** una parada de teclado de más en las tablas que no se desplazan (el precio de cumplir axe en las que sí); el selector de persona del Historial lista hasta 100 (falta un buscador); los cambios críticos se ven como tarjetas en el tablero y como tabla en el Historial; la fila de 4 tarjetas aprieta entre 800 y 1200 px (también en Inicio y Calidad); en el celular, la pestaña «Sesiones» de Mi cuenta queda cortada en el borde (la misma pista de «hay más pestañas» que falta en Recetas).
- **Decisión de Joaco (2026-11-10): TanStack Table sale del stack.** Ya no la usaba ninguna pantalla (la tabla común ordena y pagina en el servidor). Se quitó la dependencia y se actualizaron CLAUDE.md y ADR-0036.
- **Sigue:** volver a la Fase 2 (pendientes de «Antes: aviso de rendimiento»).

## Antes: rediseño, PR 3 de 4 (fusionado, PR #51)

- **Qué se hizo** (ADR-0036, adenda del PR 3; sin cambios en la base):
  - **Materias primas:** lista con filtros que se aplican solos, pestañas de estado, orden por nombre o código y 15 por página; alta en un modal (el mismo formulario de `/materias-primas/nueva`); ficha en 6 pestañas (`?seccion=`) con «← Volver» que conserva los filtros.
  - **Reportes:** sin selector de local propio (usa el de arriba y, con «Todos mis locales», pide uno); período y búsqueda de receta que se aplican solos; paginación común; exportaciones en tabla. La tabla del reporte sigue propia por la impresión (encabezado repetido en cada hoja).
  - **Calidad:** panel con «Requiere atención», 4 tarjetas con `Metric` (las mismas de Inicio, ahora en `components/quality-board.tsx`), barras de avance y comparación entre locales en tabla; la lista de un indicador con tabla, paginación y «Ir» directo a la pestaña donde se corrige.
  - El aviso de rendimiento desviado abre la ficha en «Rendimientos» (`lib/notices.ts`).
- **Pruebas (2026-11-10, todas en verde):** db reset desde cero; lint, tipos y formato; Vitest 262; pgTAP 2.133 en 46 archivos; Playwright 210 de 210 en celular y computadora, con axe. Pruebas nuevas: orden, paginación y pestañas de Materias primas; pestañas de la ficha y volver con filtros; foco del modal; Reportes y Calidad con el local de arriba (también cambiándolo con un reporte o una lista abiertos). Capturas en 1440, 1600, 1920, tablet y celular.
- **Revisores:** security-auditor apto, sin graves ni medios. ui-reviewer: 1 grave (cambiar el local arriba con un reporte o una lista de Calidad abiertos daba «no encontrado») y 4 medios (foco al cerrar el modal, nombre de los enlaces de Calidad, la comparación que tumbaba la pantalla, filtros sin JavaScript), todos corregidos y probados, más varios menores.
- **Quedó para después (menores de la revisión):** la fila de 4 tarjetas aprieta entre 800 y 1200 px (también en Inicio); una pista de que hay más pestañas en el celular (también en Recetas); el aviso de alérgenos sin validar armado a mano; si fallan las «Últimas exportaciones», la tarjeta desaparece sin aviso; quien propone precios sin `catalogManage` ve vacío el desplegable de proveedor (ya pasaba antes).
- **Para Joaco:** Reportes y Calidad pasan de 50 a 15 filas por página, como el resto (se puede elegir 10, 25 o 50).
- **Siguió:** PR 4, Aprobaciones, Usuarios, Historial, Roles, Mi cuenta y Panel de control.

## Antes: superadministrador de prueba sin MFA (TEMPORAL; fusionado, PR #49)

- **Qué se hizo** (ADR-0037, pedido de Joaco del 2026-11-10): un rol `superadmin_test` con los permisos del Superadministrador y sin doble verificación, y la persona `superadmin.prueba@ejemplo.test`. Va en un script aparte, `supabase/dev/test-superadmin.sql`, no en migraciones ni en el seed: la regla de MFA no cambia para nadie más.
- **Cómo se usa:** en local, `npm run db:test-admin` después de cada `npm run db:reset`, con la contraseña local del seed. En staging, Actions → «Publicar en staging» → «Crear el superadministrador de prueba», con el secreto `STAGING_TEST_ADMIN_PASSWORD`, que tiene que crear Joaco.
- **Probado:** en local el script corre dos veces sin duplicar nada y deja la auditoría; en el navegador entra sin código y ve Usuarios, Roles y permisos e Historial; el Superadministrador de siempre sigue pidiendo el código.
- **Ojo:** con el script corrido, `040` y `050` fallan en local (11 roles). Antes de las pruebas, `npm run db:reset`.
- **Revisión de seguridad:** apto, sin graves. Corregido: la contraseña viaja solo en una consulta con hash de costo 10; el script corre solo si el único grupo es el ficticio; la auditoría lleva el número de corrida; una prueba de Vitest vigila que no aparezca en otro flujo, en migraciones ni en el seed.
- **Mientras exista (ADR-0037):** no cargar un segundo Superadministrador en staging (el de prueba lo podría suspender sin Dirección) y no aprobar pedidos de «Superadministrador de prueba» para otras personas.
- **Pendiente:** **quitarlo antes de la Fase de producción**: el script, la opción de Actions y el secreto; en staging, quitarle el rol, desactivar la cuenta y dar de baja los permisos del rol y el rol (desactivar solo no alcanza).
- **Sigue:** PR 3 del rediseño, Materias primas, Reportes y Calidad.

## Antes: rediseño, PR 2 de 4 (fusionado, PR #48)

- **Qué se hizo** (ADR-0036, adenda del PR 2):
  - **Inicio** como panel: aviso «Requiere atención», 4 KPIs, comparación entre locales y tareas pendientes.
  - **Costos** como listado: KPIs confiables («Sin recetas con costo calculado»), pestañas por confiabilidad, tabla ordenable en la base (`p_order`, migración autorizada) y paginación.
  - **Recetas:** listado con filtros, pestañas y orden; alta en un modal; ficha en 9 pestañas con barra Guardar / Cancelar fija y aviso de cambios sin guardar.
  - **Sin selectores de local propios** en Inicio, Costos y Escenarios.
- **Decisiones de Joaco (2026-11-09):** un solo PR; la migración del orden; «Crítico» gana; la ficha por pestañas.
- **Pruebas (2026-11-10):** db reset desde cero; lint, tipos y build; Vitest 258; pgTAP 2.133 en 46 archivos (245_cost_order con 25). Playwright en la corrida completa: 196 de 198. Las 2 que fallaron se corrigieron y pasan solas, con la base recreada (18 de 18): `materias-primas.spec` contaba también la búsqueda global de la barra superior (ahora mira solo el contenido) y `admin.spec` en celular, donde el ingreso con doble verificación terminó en el Inicio una vez (intermitente; ya se había visto en costos). Capturas en 1440, 1600, 1920, tablet y celular.
- **Revisores:** db-reviewer, security-auditor y ui-reviewer sin graves. Corregido: la prueba del orden ahora puede fallar de verdad (25 aserciones, las 12 combinaciones); la pestaña Costos sin versión; volver sin perder filtros; la barra fija arriba de la barra inferior del celular; el aviso de cambios sin guardar en los formularios de la ficha; nombres, «—» cuando falta un dato, página máxima 1.000.
- **Arreglado de paso:** `234_cost_screens` fallaba entre las 21 y las 24 de la Argentina (usaba la fecha UTC). Ahora usa `recipes.today()`.
- **Quedó para después:** el título de la ficha dice «Receta» y no el nombre (el nombre está en el encabezado de la tarjeta); la lista de Importaciones todavía sin la tabla nueva (va con el PR 4).

## Antes: rediseño, PR 1 de 4 (fusionado, PR #47)

- **Qué se hizo** (ADR-0036, prompt de rediseño de Joaco del 2026-11-09): paleta y tipografía nuevas; layout global (barra lateral fija de 240/68 px que se recuerda en una cookie, barra superior con ruta, selector global de local, búsqueda, avisos y perfil, área fluida, barra inferior en el celular); biblioteca de componentes (tabla con orden y paginación en el servidor, filtros que se aplican solos, paginación de 15, pestañas, barra de avance, modal, panel lateral, confirmación, estados, métrica confiable); búsqueda global en /buscar. Reglas actualizadas: design.md y CLAUDE.md («computadora para operar, celular para supervisar»).
- **Decisiones de Joaco (2026-11-09):** 4 PR por fases; la barra se recuerda en el navegador; se conservan «En revisión» y «Borrador»; la búsqueda trae recetas y materias primas.
- **Pruebas (2026-11-09, todas en verde):** db reset desde cero; lint, tipos y build; Vitest 257 (contraste de la paleta, navegación, listados, métricas y enlaces internos); pgTAP 2.108 en 45 archivos; Playwright 194 en celular y computadora, con axe (layout.spec nuevo: barra lateral en 1440, 1600 y 1920 px, sin desborde en 800 y 1024 px, barra inferior, selector global y búsqueda). Se actualizaron pruebas por cambios buscados: diseno.spec (paleta nueva y 40 px en la computadora), el helper del menú (botón «Menú» visible). Capturas en 1440, 1600, 1920, tablet y celular.
- **Revisores:** security-auditor apto, sin graves ni medios (menores corregidos: enlaces solo internos y cookie Secure en https). ui-reviewer sin graves; los 8 medios corregidos (foco en la barra oscura, activo del celular no solo por color, barra superior sin desborde entre 800 y 1280 px, un solo h1 con acciones, comparación en la métrica, contraste del texto de ejemplo, campo en /buscar, anuncio de la paginación) y casi todos los menores.
- **Mientras no se migren los módulos:** las tablas viejas van dentro de un contenedor con scroll propio (con la barra lateral el contenido es más angosto que la ventana). Se reemplazan por DataTable en los PR 2 a 4.
- **Quedó para después:** «Salir» del celular dentro de «Menú» (cambia cómo cierran sesión todas las pruebas; va con Mi cuenta); el salto inicial cuando la barra está contraída; un borde más marcado para los campos. **Para Joaco:** si un dato vencido además es «Crítico», hoy gana «Desactualizado» (como dice la tabla de design.md).
- **Sigue:** PR 2, Inicio, Recetas y Costos.

## Antes: aviso de rendimiento (fusionado, PR #46)

- **Qué se hizo** (ADR-0035): si un ensayo de rendimiento se desvía del estándar que usa el costo más que un umbral (10 % de fábrica), llega un aviso en /aprobaciones a quien tiene `yields.alerts` en ese local: Chef, Controller, Director de marca y Dirección General. El umbral se cambia en /configuracion/precios. La ficha de la materia prima marca cuando el promedio de los ensayos pasa el umbral.
- **Decisiones de Joaco (2026-11-09):** umbral de 10 %; permiso nuevo; lo cambia quien tiene `prices.configure`; también lo tienen el Director y Dirección (nadie da un permiso que no tiene); se compara contra el estándar del costo.
- **Pruebas (2026-11-09):** db reset desde cero; lint y tipos; Vitest 238; pgTAP 2.108 en 45 archivos (244_yield_alerts con 40), con una salvedad: en la corrida completa, la prueba de rendimiento 175 dio 475 ms en «la Cocinera cuenta sus recetas» (tope 300 ms); la rama no toca recetas, antes había pasado y corrida sola pasó 3 de 3. Playwright 184 de 184 en celular y computadora, con axe. Capturas del aviso, la ficha y la configuración.
- **Revisores:** db-reviewer, security-auditor y ui-reviewer sin graves. Corregidos: el estándar del costo, las pruebas de corte y de proveedor, que cambiar el umbral no pise el resto (`costing.update_yield_alert`), `catalog.view` para recibir el aviso, el texto del aviso en palabras de cocina y la etiqueta en celulares angostos.
- **Para Joaco:** el Controller figura como «nunca gramajes», pero puede leer los gramos de los ensayos desde la 2.1 B. Si eso no va, se cierra en un PR aparte.
- **Falta después:** `recipes.approve_costs`, huecos de recetas, aprobación en varios pasos (Chef → Compras → Gerente, con su plan), las compuertas con datos reales y el informe de cierre para Soy.

## Antes: fichas por receta (etapa 2.5; fusionado, PR #45)

- **Qué se hizo** (ADR-0034): ficha técnica y ficha de costeo de una receta, en PDF, Excel y CSV. Con esto están los siete reportes de la sección 18, y queda construido lo que pide Soy para la Fase 2.
- **Pruebas (2026-11-08, todas en verde):** db reset desde cero; lint y tipos; Vitest 235; pgTAP 2.068 en 44 archivos (243_recipe_cards con 32); Playwright 180 en celular y computadora, con axe. Capturas de las dos fichas en celular, computadora y papel.
- **Revisores:** db-reviewer y security-auditor sin graves. Se corrigieron las medias: la base controla que la receta sea del local (`costing.require_report_recipe`), el registro guarda la receta, y las pruebas que no podían fallar ahora pueden. ui-reviewer marcó un grave (la ficha técnica sin alérgenos): corregido, en pantalla, papel, Excel y CSV.
- **Quedó afuera:** la lista compacta de la ficha técnica en celular (hoy son tarjetas, una por ingrediente) y que /reportes muestre la receta en "Últimas exportaciones" (el registro ya la guarda).
- **Falta después:** los agregados chicos (aviso de rendimiento, `recipes.approve_costs`, huecos de recetas, aprobación en varios pasos), las compuertas con datos reales y el informe de cierre para Soy.

## Antes: reportes (etapa 2.5; fusionado, PR #44)

- **Qué se hizo** (ADR-0034): `/reportes`, con cinco reportes en PDF, Excel y CSV: materias primas, rendimientos, dónde se usa, cambios de costo y calidad de datos. Lo que se exporta queda en el registro de seguridad.
- **Pruebas (2026-11-07), `npm run test` completo desde una base recién creada:** lint y tipos ✅ · Vitest 231 de 231 ✅ · pgTAP 2.036 de 2.036 ✅ · Playwright 178 de 178 ✅ · formato ✅.
- **Revisión:** `db-reviewer`, `security-auditor` y `ui-reviewer`. Los graves están corregidos y casi todos los medios también. Las correcciones no volvieron a revisión.
- **Decisiones de Joaco:** el PDF sale de la impresión del navegador; "Cambios de costo" muestra lo que pasó en el período, aunque la receta ya no se use; una versión nueva aparece marcada como "Cambió la receta" (ADR-0034).
- **Queda sin hacer:** medir "Cambios de costo" con años de historia, poner un tope a `log_report`, y la vuelta en texto plano cuando se pierde el permiso con la pantalla abierta.
- **Sin comprobar:** una impresora real, Safari en iPhone (`window.print` después de esperar al registro) y un CSV abierto en un Excel argentino de verdad.
- **Falta después:** las dos fichas por receta (técnica y de costeo), y las compuertas con datos reales y el informe de cierre para Soy.

## Antes: tablero de Inicio (etapa 2.5, PR 2; fusionado, PR #43)

- **Qué se hizo** (ADR-0033): el Inicio responde "¿qué tan completo y confiable está nuestro recetario?", con 6 tarjetas, un gráfico, costos y actividad. El cocinero ve el Inicio de siempre.
- **Pruebas (2026-11-07), `npm run test` completo desde una base recién creada:** lint y tipos ✅ · Vitest 211 de 211 ✅ · pgTAP 1.983 de 1.983 ✅ · Playwright 160 de 164. Las 4 que faltaron (`fase1` y `materias-primas`, en celular y computadora) las rompió el tablero: el saludo había dejado de mostrar los roles, y la prueba encontraba dos paneles de filtros. Corregidas, `fase1`, `materias-primas`, `inicio` y `cuenta` pasaron solas, 44 de 44, sin otra corrida completa.
- **Revisión:** `db-reviewer`, `security-auditor` y `ui-reviewer`. Los graves y los medios están corregidos, salvo los dos selectores de local. Las correcciones no volvieron a revisión.
- **Decidido sin consultar, a confirmar por Joaco:** "Costo por corregir" como nombre, y que una receta que recién tiene costo se muestre como "Ahora tiene costo".
- **Falta después:** `/reportes`, que espera la decisión del PDF. Después, las compuertas con datos reales y el informe de cierre para Soy.

## Antes: calidad de datos (etapa 2.5, PR 1; fusionado, PR #42)

- **Qué se hizo** (ADR-0033): `/calidad`. Once indicadores por local, en dos ejes, y cada uno abre la lista de lo que hay que corregir. Quien ve más de un local los compara.
- **Pruebas (2026-11-06), `npm run test` completo desde una base recién creada:** lint y tipos ✅ · Vitest 209 de 209 ✅ · pgTAP 1.950 de 1.950 ✅ · Playwright 156 de 156 ✅ · formato ✅. Después cambiaron dos textos de pantalla, y `calidad` volvió a pasar sola.
- **Revisión:** `db-reviewer`, `security-auditor` y `ui-reviewer`. Los graves están corregidos y los medios también, salvo los que siguen. Las correcciones no volvieron a revisión.
- **Decisiones de Joaco:** se cuentan todas las recetas, aunque la persona no las vea, y cuentan también las sin publicar de la marca y del grupo (ADR-0033).
- **Queda sin hacer:** "Reintentar" en `app/error.tsx` usa `reset()`, que en Next 16 no vuelve a traer los datos: pasa en toda la app. La tarea de la noche no avisa si falla. La comparación muestra 20 locales como máximo.
- **Sin comprobar:** la tarea de la noche disparándose a su hora, un celular físico y los estados de carga y error en pantalla.
- **A confirmar con Joaco:** las excepciones a las reglas de tableros de ADR-0033.
- **A validar con el Controller:** las definiciones de ADR-0033 (costo completo, unidad normalizada, posible duplicado).
- **Falta después:** PR 2, el tablero de Inicio. Después, `/reportes`, que espera la decisión del PDF.

## Antes: retiro del documento de ensayo (fusionado, PR #41)

- **Qué se hizo** (ADR-0023): se retiró `core.test_documents` y `/ensayo`. Las pruebas 2, 3 y 7 de la Fase 1 pasan sobre recetas reales en `238_fase1_recetas_reales`. La auditoría vieja queda.
- **Pruebas (2026-11-05), `npm run test` completo desde una base recién creada:** lint y tipos ✅ · Vitest 201 de 201 ✅ · pgTAP 1.898 de 1.898 ✅ · Playwright 142 de 142 ✅ · formato ✅.
- **Revisión:** `db-reviewer`, `security-auditor` y `ui-reviewer`. El grave (una prueba que no podía fallar, también en `170` y `190`) y los medios están corregidos. Sus correcciones no volvieron a revisión.
- **Además:** el Inicio suma "Recetas": en el celular, el cocinero la tenía solo detrás del menú. La exportación del historial ya tiene prueba de que tapa los costos.
- **Antes de aplicar en producción:** contar las solicitudes pendientes. Las de asignar un rol van a fallar con "los permisos del rol cambiaron" y hay que pedirlas de nuevo; las de cambiar `test_documents.*`, rechazarlas. Falla cerrado.
- **GitHub Actions:** la primera corrida del PR se cortó con 80 pruebas de Playwright en verde y ninguna fallada. El trabajo tenía un límite de 45 minutos: se subió a 90. Si sigue creciendo, repartir Playwright en varios trabajos.
- **Queda sin hacer:** `formatMoney` de `lib/data.ts` quedó sin uso.
- **Falta después:** la etapa 2.5 (Inicio, `/calidad` y `/reportes`, que espera la decisión sobre el PDF) y la compuerta 2.3 con el Controller.

## Antes: escenarios (etapa 2.3, PR 3C; fusionado, PR #40)

- **Qué se hizo** (ADR-0032): `/costos/escenarios`. Se simula un precio (también de otro proveedor), un rendimiento o un gramaje en un local, y se ve cuánto cambia cada receta. Nunca toca lo oficial. Con esto se cierra el contenido de la etapa 2.3.
- **Pruebas (2026-11-04), `npm run test` completo desde una base recién creada:** lint y tipos ✅ · Vitest 202 de 202 ✅ · pgTAP 1.883 de 1.883 ✅ · Playwright 141 de 142. La que faltó (`escenarios`, celular) la rompió la prueba nueva de anchos, que no volvía al tamaño original. Corregida, `escenarios` pasó sola, 6 de 6 en celular y computadora, sin otra corrida completa.
- **Revisión:** `db-reviewer`, `security-auditor` y `ui-reviewer`. Sus graves y medios están corregidos, salvo los que siguen.
- **A confirmar con Joaco:** si un precio simulado puede completar una receta incompleta (hoy sí, con la etiqueta "Simulado"). Y lo que ya estaba: las excepciones a las reglas de tableros, la excepción a la auditoría, el aviso de costo sin porcentaje y la planilla DEMO.
- **Queda sin hacer:** los desplegables de materias primas y recetas no tienen búsqueda, y la lista de escenarios corta en 200, con aviso. Con un precio todavía en la cola, la diferencia puede ser engañosa hasta que se procese.
- **Sin comprobar:** un celular físico, un escenario archivado en pantalla, la paginación real (más de 50 recetas) y la etiqueta "No se aplica". Dos cargas a la vez tampoco se probaron.

## Antes: escalado (etapa 2.3, PR 3B; fusionado, PR #39)

- **Qué se hizo** (ADR-0032): `/recetas/[id]/escalar`, con factor, cantidades, líneas para ajustar a mano, aviso de más tandas, costo proyectado e impresión. El editor de pasos pide equipo y capacidad.
- **Pruebas (2026-11-04), `npm run test` completo desde una base recién creada:** lint y tipos ✅ · Vitest 191 de 191 ✅ · pgTAP 1.780 de 1.780 ✅ · Playwright 136 de 136 ✅ · formato ✅. Después hubo ajustes chicos: pasaron Vitest (192), `236` (48) y Playwright de `escalado` y `recetas`, sin otra corrida completa.
- **Falta:** una impresión en una impresora real, para ver los cortes de página.
- **Falta en esta etapa:** PR 3C (escenarios), con su plan. Después, retirar `core.test_documents`.
- **A confirmar con Joaco:** las excepciones a las reglas de tableros, la excepción a la auditoría, el aviso de costo sin porcentaje y la planilla DEMO.

## Antes: costos al día (etapa 2.3, PR 3A; fusionado, PR #38)

- **Qué se hizo** (ADR-0032): tarea diaria, foto de fin de mes, cierre de recálculos fallidos, aviso con impacto de costo e `integration_outbox`.
- **Pruebas (2026-11-04), `npm run test` completo desde una base recién creada:** lint y tipos ✅ · Vitest 184 de 184 ✅ · pgTAP 1.734 de 1.734 ✅ · Playwright 130 de 130 ✅ · formato ✅. Después se ajustó una prueba de `235`, que pasó sola.
- **Al retomar (Joaco):** abrir el PR de `feat/costos-al-dia` contra `main` y mirar GitHub Actions. Después, armar el plan del PR 3B.
- **Sin comprobar:** las dos tareas programadas disparándose a su hora. `ui-reviewer` no revisó este PR.
- **Falta en esta etapa:** PR 3B (escalado) y PR 3C (escenarios), cada uno con su plan. Después, retirar `core.test_documents`.
- **A confirmar con Joaco:** las excepciones a las reglas de tableros, la excepción a la auditoría en las fotos y la cola, y la planilla DEMO.

## Antes: pantallas de costos (etapa 2.3, PR 2 de 3; fusionado, PR #37)

- **Qué se hizo** (ADR-0032, sección PR 2): `/costos`, el detalle de una receta, el impacto de un precio, y el costo en la lista y la ficha de recetas.
- **Pruebas (2026-11-04), desde una base recién creada:** lint y tipos ✅ · Vitest 183 de 183 ✅ · pgTAP 1.684 de 1.684 ✅ · Playwright 126 de 128 en la corrida completa. Las 2 que faltaron (Chef, celular y computadora) esperaban un texto viejo; corregido, `costos` pasó sola en los dos proyectos. Sin otra corrida completa después.
- **Cambios contra lo anotado:** `core.test_documents` se retira en un PR aparte, y el aviso con impacto de costo pasa al PR 3.
- **A confirmar con Joaco:** las excepciones a las reglas de tableros (ADR-0032), la excepción a la auditoría en las fotos y la cola, y la planilla DEMO.
- **Falta:** PR 3 (escalado, escenarios, tarea diaria, fin de mes, `integration_outbox`, aviso con impacto), PR de retiro de `core.test_documents`, reintentar o descartar recálculos fallidos.

## Antes: motor de costos (etapa 2.3, PR 1 de 3; fusionado, PR #36)

- **Qué se hizo** (ADR-0032): cada receta tiene costo en cada local, con y sin IVA, por porción y con su confiabilidad.
  - **Cantidades congeladas al publicar:** una densidad nueva ya no mueve una receta publicada.
  - **Fotos históricas** que no cambian, y **cola de recálculo** cada minuto: aprobar un precio tarda milisegundos.
  - **Variantes:** un plato usa la variante de su local.
- **Decisiones de Joaco:** ver ADR-0032 (qué ve el Chef, qué ve Compras, cola y bajas de precio).
- **Falta en esta etapa:**
  - **PR 2:** pantallas (costos en la receta, `/costos`, impacto de un precio), mostrar los errores de la cola y retirar `core.test_documents`.
  - **PR 3:** escalado, escenarios, tarea diaria (precios con fecha futura y "desactualizado") y `integration_outbox`.
- **Compuerta 2.3:** Joaco y el Controller validan [docs/guias/costos-demo.md](guias/costos-demo.md).
- **Pruebas (2026-11-03), desde una base recién creada:** lint y tipos ✅ · Vitest 174 de 174 ✅ · pgTAP 1.642 de 1.642 ✅ · formato ✅ · Playwright 117 de 118 en la corrida completa. La que faltó (`admin`, celular) falló en la primera carga del servidor y pasó sola, en celular y computadora.
- **Producción:** Joaco lo ve después.
- **Al retomar (Joaco):**
  1. abrir el PR de `feat/costos-motor` contra `main` y mirar GitHub Actions (hay que confirmar Playwright completo);
  2. confirmar la excepción a la auditoría en las fotos y la cola (aprobada solo para el costo vigente);
  3. validar la planilla de costos DEMO con el Controller;
  4. después de fusionar, armar el plan del PR 2 (pantallas).
- **Sin causa encontrada:** una vez falló el reset de la base al iniciar el contenedor, y después anduvo cuatro veces seguidas.

## Antes: pantallas de precios (fusionado, PR #35)

- **Qué se hizo** (ADR-0029, sección "PR 2"):
  - **ficha de materia prima:** tarjeta "Precios" (solo con `prices.view`) con el costo en el local, los precios vigentes, el historial y "Proponer precio";
  - **aprobaciones:** resumen propio de los precios, con la variación contra hoy y contra hace N días; la tarjeta dice cuándo pasó a Dirección General;
  - **Panel de control → Precios:** el %, los días hacia atrás y los de desactualizado, y los días por categoría (Dirección General);
  - **subas en escalones** (respuesta 8 de Soy): migración `20261111120000_prices_lookback.sql`.
- **Revisiones:** `security-auditor` apto; `db-reviewer` y `ui-reviewer` sin graves, medios resueltos.
- **Pruebas (2026-11-03), `npm run test` completo desde una base recién creada:** lint y tipos ✅ · Vitest 174 de 174 ✅ · pgTAP 1.487 de 1.487 ✅ · Playwright 118 de 118 ✅ · formato ✅.
- **Confirmado por Joaco:** una baja grande también pasa a Dirección.

## Antes: panel de control de la estructura (rama `feat/panel-estructura`)

- **Qué se hizo** (ADR-0031): el "Panel de control" (`/configuracion`), que pidió Soy para cargar los datos reales.
  - **marcas** (alta, nombre, código y estado);
  - **locales** (alta con tipo y razón social en un paso, datos, tipo y estado);
  - **áreas** de cada local;
  - **razones sociales** (CUIT con o sin guiones, condición frente al IVA, qué locales usa cada una y cuáles no tienen).
- **Quién puede:** se carga con Superadministrador (decisión de Joaco). No cambió ningún permiso: la Directora maneja su marca, el Gerente los datos y áreas de su local, y la razón social la elige solo quien administra el grupo.
- **Base:** migración `20261110120000_org_panel.sql`. `create_restaurant` acepta tipo y razón social, y arregla un error de la Fase 1: una fecha de apertura vacía rompía el alta.
- **Revisiones:**
  - `security-auditor`: apto;
  - `db-reviewer`: sin graves, sus 2 medios resueltos;
  - `ui-reviewer`: su grave (un aviso falso de "sin razón social") resuelto.
- **Pruebas (2026-11-03), `npm run test` completo desde una base recién creada:** lint y tipos ✅ · Vitest 167 de 167 ✅ · pgTAP 1.466 de 1.466 ✅ · Playwright 110 de 110 ✅ · formato ✅.
  - La prueba `admin` («Dirección ve los 4 locales») ahora busca los 4 locales del seed por nombre y no por cantidad: el panel crea locales en la misma base. La del Gerente sigue exacta.
  - Ojo: `npm run test` corre pgTAP sobre la base que dejó la corrida anterior de Playwright. Antes de correrlo, `npm run db:reset`.
- **Fuera de esta versión:** archivar y restaurar, y el traspaso de un local.
- **Respondido por Joaco (2026-11-03):** el Gerente puede cambiar el código de su local, y los locales cerrados siguen apareciendo en «Personas por local». Queda como está.
- **Después:** con producción creada (plan Pro), Joaco y Soy cargan juntos los datos reales desde el panel.

## Antes: terceras respuestas de Soy (ADR-0030)

- **Registradas en ADR-0030.** Lo que cambia el plan:
  - **plan pago de Supabase: sí.** Joaco crea el proyecto de producción con la cuenta de Soy;
  - **datos reales:** Soy pide un **panel de control** para dar de alta marcas, locales y razones sociales; cuando esté, los cargan juntos (en producción, nunca en desarrollo);
  - **"administración maestra":** un permiso que se asigna desde el panel de roles, no un rol fijo;
  - **aprobación de recetas en varios pasos:** el "Salón" es el Gerente del local; el orden es Chef → Compras → Gerente;
  - **aviso de rendimiento:** umbral cargado a mano y aviso al Chef y al Controller;
  - **precios:** confirma la comparación contra el costo de hoy; pide además comparar contra el precio de hace 30 días (subas en escalones) y que el % lo cambie "el administrador";
  - **otros negocios:** no por ahora.
- **Próximo, en este orden:**
  1. **panel de control de la estructura del grupo** (marcas, locales y razones sociales): es lo que frena la carga real;
  2. **2.1 C, PR 2:** pantallas de precios, configuración y subas en escalones;
  3. **producción**, con la carga de datos reales junto a Soy y la compuerta 2.4;
  4. **2.3, motor de costos;** después, la aprobación en varios pasos, con su plan.
- **A confirmar con Soy:**
  - ¿"el administrador" del % es Dirección General o el Superadministrador?
  - ¿el permiso de "administración maestra" nace asignado a algún rol?
  - en una receta que usan varios locales, ¿aprueba un Gerente por local?

## Antes: etapa 2.1 C, precios (PR 1 de 2, base; fusionado, PR #32)

- **Estado:** fusionado (PR #32).
- **Qué se hizo:** migración `20261109120000_prices.sql`. Detalle en ADR-0029.
  - **razones sociales** (`org.legal_entities`) y la de cada local: deciden si el costo va con o sin IVA;
  - **precios solo de inserción y solo aprobados** (`costing.price_records`), con neto y bruto calculados por la base y el contenido del envase congelado al aprobar;
  - **aprobación:** Compras propone, aprueba el Controller y, si la variación contra el costo que se usa hoy supera el % del grupo (15 por defecto), también Dirección General;
  - **configuración del grupo** (% y días de desactualizado), solo Dirección General (`prices.configure`);
  - **qué precio vale** en un local (local → marca → grupo, el último aprobado) y el costo de una línea: `costing.resolve_price`, `resolve_prices` e `ingredient_line_cost`, nunca $ 0;
  - **el Gerente** ve los precios y costos de su local (respuesta 7 de Soy).
- **Decisiones de Joaco (2026-11-02):** 10, en ADR-0029. Entre otras:
  - el último aprobado entre varias presentaciones;
  - Controller y después Dirección;
  - la variación contra el costo que se usa hoy;
  - el contenido congelado al aprobar;
  - ninguna fecha anterior al precio que vale hoy;
  - la razón social de un local la elige solo quien administra el grupo;
  - los fletes quedan para después.
- **Revisiones:**
  - `db-reviewer`: dos pasadas; los graves y medios quedaron resueltos o aceptados por escrito;
  - `security-auditor`: cuatro pasadas; la última, **apto**, sin graves ni medios. Todos los caminos que encontraron para mover un costo sin aprobación quedaron cerrados y con prueba.
- **Pruebas nuevas:** `210`, `211` y `212` (500 materias primas por debajo de 300 ms). Snapshots actualizados a propósito: `000`, `030`, `050` y `140`.
- **Pruebas (2026-11-02), `npm run test` completo desde una base recién creada:** lint y tipos ✅ · Vitest 148 de 148 ✅ · pgTAP 1.442 de 1.442 ✅ · Playwright 98 de 98 ✅ · formato ✅.
- **Preguntas para Soy:** se le pasaron a Joaco el 2026-11-02 (plan de Supabase, datos reales del grupo, "administración maestra", pasos de aprobación y Salón, aviso de rendimiento, variación de precio y subas en escalones, otros negocios, compras excepcionales).
- **Pendiente:**
  - el PR 2, con las pantallas: precios en la ficha, proponer, la bandeja y la configuración. Tiene que pedir que no se escriban montos en el motivo;
  - **pregunta abierta para Joaco y Soy:** ¿se miden las subas en escalones (varias por debajo del %) contra el precio de hace N días?
  - **para la 2.3:** congelar la cantidad de las líneas de receta en la unidad de uso, porque hoy una densidad nueva la cambia sin aprobación.

## Antes: etapa 2.4, importar el recetario de Excel (PR 2 de 2, lector y pantallas; fusionado, PR #31)

- **Sale de la rama del PR 1** (`feat/importar-recetario`), que **ya está fusionada (PR #28)**: el PR 2 va contra `main`.
- **Estado:** fusionado (PR #31).
- **Pruebas (2026-11-02), `npm run test` completo desde una base recién creada:** lint y tipos ✅ · Vitest 161 de 161 ✅ · pgTAP 1.316 de 1.316 ✅ · Playwright 102 de 102 ✅ (con axe, en celular y computadora).
  - En la corrida anterior falló `materias-primas.spec.ts:22`: la importación de prueba creaba "MUZZA DEMO" y la búsqueda "muzz" encontraba 2. Se arregló en la causa: el Excel DEMO usa nombres que ninguna otra prueba busca ("QUESO TYBO XLS", "ZAPALLO XLS", etc.).
- **Pantallas:** miradas en capturas de celular y computadora (subir, vista previa y lista).
- **El arreglo del sellado ya está fusionado (PR #29):** esta rama trae `main` con ese cambio. Con las dos migraciones juntas, desde una base recién creada: pgTAP 1.330 de 1.330 ✅.
- **Qué se hizo** (detalle en ADR-0027, "Cómo quedó (PR 2)"):
  - **lector del Excel** en el servidor con ExcelJS 4.4.0 (`lib/imports/recipe-book.ts`), con topes contra archivos enormes;
  - **el navegador sube el Excel directo al bucket** (Vercel no acepta más de 4,5 MB por pedido) y una acción de servidor lo lee con la sesión de quien lo subió;
  - **pantallas:** `/recetas/importar` (lista), `/nueva` (subir) y `/[id]` (vista previa, confirmar materias primas o recetas, validar, cancelar, recetas creadas, problemas y su CSV). Botón "Importaciones" en Recetas;
  - **migración `20261108120000_imports_upload_checks.sql`:**
    - lee su archivo quien lo subió, mientras importe en la marca;
    - se sube solo a nombre propio;
    - la importación se registra solo sobre un archivo propio;
    - una carga cortada no se valida (`expected_rows`).
- **Excel real de Nonnos:** comprobado **solo leyéndolo**, con una prueba temporal borrada; nunca entró en la base. 161 materias primas, 65 preparaciones, 135 platos y 602 líneas, iguales al análisis inicial. Se lee en unos 15 s.
- **Revisiones:**
  - `ui-reviewer`: sin graves, 5 medios resueltos;
  - `security-auditor`: apto, sin graves. 2 de sus 3 medios resueltos;
  - `db-reviewer`: 1 grave (una prueba) resuelto; la segunda pasada, sin graves ni medios.
- **Pendiente para decidir con Joaco antes de producción:** los **archivos huérfanos** del bucket (medio 2 de seguridad). Un Excel que se subió pero no se importó queda guardado y nadie lo puede borrar. Propuesta: una limpieza programada en el servidor y una regla de cuántos días se guardan.
- **Pendiente para la próxima migración de importaciones:** que `parsed` acepte solo valores simples (menor 4 de seguridad).
- **Después del PR 2, la compuerta 2.4 (en producción):** Joaco y el Chef cargan el Excel real de Nonnos y verifican que no haya duplicados. El Excel real nunca entra en desarrollo.

## Antes: arreglo del sellado de la auditoría (fusionado, PR #29)

- **Qué pasaba:** el sellado de la auditoría y del registro de seguridad salteaba eventos nuevos en el medio de la secuencia. Eso dejaba huecos, y la verificación daba "alterado" sin que nadie hubiera tocado nada: una falsa alarma. Detalle en ADR-0028.
- **Qué se hizo:** migración `20261107120000_audit_seal_contiguous.sql`.
  - el sellado toma solo el tramo continuo de la secuencia;
  - un evento con fecha futura se rechaza, porque frenaría el sellado.
- **Pruebas:** nueva `025` (14 casos). Contra el código anterior fallan 10.
- **Revisiones:** `security-auditor` apto; `db-reviewer` sin graves. Sus menores están resueltos y el medio está documentado.
- **Pendiente antes de las importaciones grandes:** acotar la duración de las transacciones a menos que el margen del sellado (ADR-0028).

## Antes: etapa 2.4, importar el recetario de Excel (PR 1 de 2, base; fusionado, PR #28)

- **Qué se hizo:** migración `20261106120000_imports.sql`. Detalle en ADR-0027.
  - zona intermedia con vista previa, sin tocar nada oficial;
  - confirmación en dos pasos: Compras confirma las materias primas y la cocina las recetas, que quedan en borrador;
  - sin duplicados (caso 8);
  - las reglas del recetario: alcance, unidades, círculos y niveles;
  - precios aparte, solo para quien ve precios.
- **Decisiones de Joaco (2026-10-31):**
  - precios del Excel como prueba;
  - "Plato finalizado" son los platos de la carta;
  - se conservan los códigos con el prefijo de la marca;
  - un importador para las tres marcas;
  - ExcelJS en el servidor;
  - dos pasos;
  - el Chef no ve precios;
  - se acepta el riesgo de la carga de filas.
- **Revisiones:**
  - `security-auditor`: apto en la segunda pasada;
  - `db-reviewer`: 3 graves en total (2 en la primera pasada y 1 en la segunda), todos reproducidos, resueltos y con prueba.
- **Pruebas (2026-10-31):** pgTAP 1.306 de 1.306 ✅ (nuevas `200`, `201` y `205`) · lint, tipos y Vitest 145 ✅ · Playwright 88 de 88 ✅.
- **Datos reales:** el Excel de Nonnos sigue fuera del repositorio y nunca se carga en desarrollo. Se carga en producción con el PR 2.
- **Encontrado al fusionar (problema de la Fase 1, va en un PR aparte):** el sellado del registro de seguridad (`audit.seal_security_events`, que corre a los 7 minutos de cada hora) toma los eventos de más de 10 minutos aunque queden huecos en la secuencia. Si un evento con número más bajo es más nuevo, el sello deja un hueco y `verify_security_seals` lo marca inválido: una falsa alarma de registro alterado. Pasó en local al reiniciar la base a las 16:06 (la prueba `060` falla si el sellado corre dentro de los 10 minutos posteriores a un `db reset`). En producción puede pasar con transacciones cruzadas. **Arreglo:** sellar solo el tramo continuo de la secuencia, y revisar `audit.seal_events`, que podría tener la misma forma.
- **Próximo:** PR 2 de la importación:
  - lector con ExcelJS;
  - Excel ficticio de prueba;
  - pantallas de vista previa y confirmación;
  - CSV de errores escapado.

## Antes: etapa 2.2 B, subrecetas y variantes (PR 2 de 2, pantallas; fusionado, PR #27)

- **Ya fusionados:** el PR 1 (base, #25) y los avisos de la respuesta 5 de Soy (#26).
- **Qué se hizo:** sin migraciones nuevas (solo un aviso DEMO en el seed). Detalle en ADR-0025 (PR 2).
  - el buscador del editor trae materias primas y preparaciones;
  - en la ficha: "Recetas que la usan como preparación", variantes de local con el formulario para crear una, y las diferencias con la maestra;
  - la vista de cocina enlaza cada preparación con su ficha;
  - la lista tiene el filtro "Variantes de local";
  - "Aprobaciones" tiene la sección "Avisos de recetas".
- **Revisiones:**
  - `ui-reviewer`: sin graves; 5 medios resueltos;
  - `security-auditor`: apto, sin graves ni medios.
- **Pantallas:** miradas en capturas de celular y computadora.
- **Pruebas (2026-10-30):**
  - **antes de las correcciones de las revisiones, `npm run test` completo:** lint y tipos ✅ · Vitest 147 de 147 ✅ · pgTAP 1.209 de 1.209 ✅ · Playwright 98 de 98 ✅;
  - **después de las correcciones:** lint, tipos y Vitest de líneas ✅, y Playwright de recetas y subrecetas 18 de 18 ✅;
  - **corrida final (2026-10-31), con todas las correcciones:** lint y tipos ✅ · Vitest 148 de 148 ✅ · pgTAP 1.209 de 1.209 ✅ · Playwright 98 de 98 ✅.
  - Ojo: si Playwright falla en masa en el ingreso con "name resolution failed", el contenedor de Edge Functions quedó apagado (`docker start supabase_edge_runtime_grupo-lf`). Pasó el 2026-10-31.
- **Excel de Nonnos:** está en `C:\Users\julym\Downloads\proyecto Lucho\recetarios\`, fuera del repositorio. Análisis hecho: 294 insumos, 65 pre-elaborados y 66 platos.

## Antes: segundas respuestas de Soy (ADR-0026)

- **Registradas en ADR-0026.** Lo que cambia el plan:
  - **precios (2.1 C):** vienen de un sistema futuro de lectura de facturas; mientras tanto, valores simbólicos. La 2.1 C se achica a guardar precios con historia y aprobación;
  - **avisos de recetas:** a los locales que usan el plato. Ya aplicado en la rama de subrecetas;
  - **aprobación de recetas en varios pasos** (Chef, Compras y Salón, configurable): cambia el motor de aprobaciones y necesita su propio plan;
  - **alérgenos:** un rol nuevo, "Auditor externo de alérgenos", con su usuario;
  - **traspaso de local:** las recetas propias pasan al local nuevo;
  - **compuerta de la Fase 2:** todas las recetas las aprueban el Chef y la administración, no 20;
  - **Excel del recetario de Nonnos:** se importa. **El archivo no llegó al chat**: hay que dejarlo en la carpeta del proyecto.
- **Abierto con Soy:** precio mientras no haya facturas, umbral de rendimiento, "Salón" y pasos de aprobación, quién es la "administración maestra", otros negocios.

## Antes: etapa 2.2 B, subrecetas y variantes (PR 1 de 2, base, rama `feat/recetario-subrecetas`)

- **Qué se hizo (PR 1, base):** migración `20261104120000_recipes_subrecipes.sql`. Detalle en ADR-0025.
  - una línea de receta puede ser una preparación (subreceta), que usa siempre su versión vigente ("cambian solos", respuesta 10 de Soy);
  - sin círculos (caso 10), hasta 10 niveles, al alcance del plato y con una unidad como la de su rendimiento;
  - los alérgenos bajan por las preparaciones (caso 23);
  - al publicarse una preparación que otros usan, se avisa al Chef de cada plato y a Compras, Dirección y Gerencia de los locales que lo usan (caso 26, respuesta 5 de Soy, ADR-0026);
  - variantes locales: las crea el Chef Ejecutivo; al publicarse, el local deja de usar la maestra;
  - el editor de componentes ya guarda bien las líneas de preparación (las pantallas nuevas van en el PR 2).
- **Revisiones:**
  - `security-auditor`: apto, con 3 medios resueltos;
  - `db-reviewer`: 1 grave (el límite de niveles solo miraba hacia abajo, y un plato con harina en el nivel 17 decía "sin gluten verificado") y 4 medios, todos resueltos. Detalle en ADR-0025.
- **Pruebas (2026-10-30, después de las revisiones):** lint y tipos ✅ · Vitest 145 de 145 ✅ · pgTAP 1.209 de 1.209 ✅ (la nueva `190` tiene 79 y la `195` mide el volumen) · Playwright 88 de 88 ✅.
- **Para que decida Joaco (ADR-0025):**
  - ¿un plato se puede usar como preparación de otro (por ejemplo, un combo)?
  - ¿las diferencias de una variante las ve también el Jefe de Cocina del local, aunque ya no vea la maestra?
- **Próximo:** PR 2 (pantallas: buscador de preparaciones, "Dónde se usa", crear variante y sus diferencias, avisos en `/aprobaciones`).

## Antes: etapa 2.2 A, recetas (PR 3 de 3, fotos; fusionado, PR #24)

- **La rama sale de `feat/recetario-pantallas`:** fusionar en orden `docs/respuestas-soy`, `feat/recetario-pantallas` y este.
- **Qué se hizo:** fotos de las recetas en Supabase Storage (bucket privado `recipe-media`). Son parte de la versión: se agregan en un borrador, pasan por la revisión y la cocina ve las de la vigente. Detalle en ADR-0023 (PR 3).
- **Revisiones:** `security-auditor` apto (3 medios resueltos); `ui-reviewer` sin graves (4 medios resueltos).
- **Pruebas (2026-10-30, `npm run test` completo):** lint y tipos ✅ · Vitest 141 de 141 ✅ · pgTAP 1.128 de 1.128 ✅ (la nueva `180` tiene 31) · Playwright 88 de 88 ✅.
- **Cambio de plan:** el retiro del documento de ensayo de la Fase 1 pasa a la 2.3 (ADR-0023).
- **Con esto termina la 2.2 A.** Para la compuerta de la 2.2 falta que un Chef cargue una receta completa sin ayuda en staging (antes: categorías y materias primas cargadas allá).

## Antes: etapa 2.2 A, recetas (PR 2 de 3, pantallas, rama `feat/recetario-pantallas`)

- **La rama sale de `docs/respuestas-soy`:** fusionar primero ese PR y después este.
- **Qué se hizo:** lista, alta, ficha por bloques con editores de componentes y pasos, vista de cocina, la bandeja con el resumen de la versión, "Dónde se usa" en materias primas y categorías de recetas en la configuración. Detalle en ADR-0023 (PR 2).
- **Revisiones:** `security-auditor` apto; `ui-reviewer` con 2 graves y 8 medios, todos resueltos.
- **Pruebas (2026-10-30, `npm run test` completo):** lint y tipos ✅ · Vitest 141 de 141 ✅ · pgTAP 1.097 de 1.097 ✅ · Playwright 86 de 86 ✅ (la nueva `recetas.spec` recorre alta, edición, "salir y volver", revisión, aprobación y vista de cocina).
- **Pantallas:** miradas en capturas de celular y computadora.
- **Para el Chef en staging (compuerta de la 2.2):** primero, categorías y materias primas cargadas en staging.
- **Próximo:** PR 3 (fotos y retiro del documento de ensayo de la Fase 1).

## Antes: respuestas de Soy (ADR-0024)

- **Respondidas:** orden de precios (con aviso de dónde se hereda), IVA (costo sin IVA recuperable, mostrar con y sin IVA, precio "ingresado" sin factura, razón social por local, fletes aparte), quién aprueba precios (Dirección con un porcentaje configurable), plazo de precio viejo, rendimiento aprobado con alertas de desvío, el Gerente ve costos de su local, Superadmin con permisos del recetario, Compras de grupo, subrecetas que cambian solas con avisos, Pariggi como proveedor externo, alérgenos firmados por un externo, quiénes validan.
- **Sin respuesta:** con qué producto se costea si hay varios (4) y el Excel del recetario actual (14). Las 20 recetas reales (15) y la lista de marcas y locales (16), las pasa después.
- **A confirmar con Soy:** los puntos marcados en ADR-0024 (fletes, razón social compartida, cómo se mide la variación de precio, umbral de alerta de rendimiento, a quién avisar por una subreceta, cómo firma el externo de alérgenos, quién valida qué).
- **Siguen pendientes de Joaco (ADR-0023):** si quien redactó un borrador puede aprobarlo, y si en un traspaso de local pasan sus recetas.
- **Staging:** crear las categorías reales en Materias primas → Configuración, con un usuario de Compras o Superadministrador.

## Antes: etapa 2.2 A, recetas (PR 1 de 3, base; fusionado, PR #22)

- **Qué se hizo (PR 1, solo base):**
  - migración `20261101120000_recipes.sql`: siete tablas en `recipes` (categorías, recetas, versiones, líneas, pasos, dependencias y asignaciones);
  - versiones con aprobación: aprobar = publicar, y quien pidió la revisión no aprueba;
  - ficha de cocina sin valores económicos, camino crítico, alérgenos propagados y diferencias entre versiones;
  - seed con 20 recetas DEMO; el esquema `recipes` se expone por la API y entra en los tipos y el diccionario.
  - Detalle, revisiones y decisiones en ADR-0023.
- **Revisiones:**
  - `security-auditor`: apto, con sus 3 medios resueltos;
  - `db-reviewer`: 2 graves (rendimiento de las políticas y del camino crítico) y 6 medios, todos resueltos. Las políticas pasaron de 2,7 segundos a menos de 35 ms con 2.000 recetas (prueba `175`).
- **Pruebas (2026-10-29, `npm run test` completo):** lint y tipos ✅ · Vitest 141 de 141 ✅ · pgTAP 1.094 de 1.094 ✅ (la `170` tiene 97 y la `175` mide el volumen) · Playwright 80 de 80 ✅.
- **Pendiente de Joaco (ADR-0023):**
  - ¿quien redactó el borrador puede aprobarlo si la revisión la pidió otra persona?
  - en un traspaso de local, ¿pasan sus recetas y asignaciones?
- **Próximo de la 2.2 A:** PR 2 (pantallas: lista, editor, vista de cocina, bandeja) y PR 3 (fotos y retiro del documento de ensayo de la Fase 1).

## Antes: configuración del catálogo (fusionado, PR #21)

- **Por qué:** en staging no se podía cargar ninguna materia prima. Cada una necesita una categoría, las categorías solo las cargaba el seed (que no corre en staging) y no había cómo crearlas. Lo detectó Joaco.
- **Qué se hizo:**
  - migración `20261031120000_catalog_settings.sql`: crear, renombrar y dar de baja categorías (`catalog.manage` de grupo) y procesos de rendimiento (`yields.approve` de grupo). Nada en uso se da de baja;
  - pantalla `/materias-primas/configuracion`, con enlace desde la lista de materias primas;
  - el alta de materia prima sin categorías lleva a la configuración;
  - una baja y una carga al mismo tiempo ya no se cruzan (trigger con `for share`, probado a mano con dos sesiones).
  - Detalle en ADR-0022.
- **Pruebas (2026-10-29, `npm run test` completo, después de las revisiones):**
  - lint y tipos ✅;
  - Vitest 141 de 141 ✅;
  - pgTAP 995 de 995 ✅ (la nueva `160` tiene 44);
  - Playwright 80 de 80 ✅ (celular y computadora, con axe).
- **Pantalla:** mirada en capturas de celular y computadora.
- **Revisiones:** `security-auditor` apto; `db-reviewer` y `ui-reviewer` sin graves. Todo lo medio y lo menor que valía la pena, resuelto (ADR-0022).
- **Arreglo de paso en la 2.1 B:** la prueba `150` usaba la fecha UTC y fallaba después de las 21 h de la Argentina. Ahora usa la fecha de la Argentina, como la base.
- **Pendiente de Joaco:**
  1. abrir el PR y fusionarlo con "Pruebas" en verde;
  2. en staging, entrar con alguien que tenga `catalog.manage` de grupo (Superadministrador o Compras de grupo) y crear las categorías reales en Materias primas → Configuración;
  3. recién ahí se pueden cargar materias primas en staging.
- **Próximas etapas:** 2.2 A (recetas sin subrecetas ni Pariggi; no depende de Soy), 2.2 B y 2.1 C (necesitan respuestas de Soy).

## Antes: etapa 2.1 B terminada (fusionada, PR #20)

- **Qué se hizo:**
  - migración `20261030120000_catalog_yields.sql`: procesos, estándar de rendimiento con aprobación y ensayos (solo de inserción);
  - sección "Rendimientos" en la ficha de la materia prima: registrar un ensayo y proponer un estándar;
  - la aprobación usa la bandeja `/aprobaciones`, que ahora muestra "80,0 %" y "se expande ×2,5";
  - seed: persona nueva `chefgrupo@ejemplo.test` (Chef Ejecutivo de todo el grupo), 5 procesos, 2 estándares y 2 ensayos DEMO.
  - Detalle y decisiones de Joaco en ADR-0021.
- **Pruebas (2026-10-29):**
  - lint y tipos ✅;
  - Vitest 137 de 137 ✅;
  - pgTAP 951 de 951 ✅ (la nueva `150` tiene 61);
  - Playwright 70 de 72 en la corrida completa; las 2 que fallaron eran de `rendimientos.spec` por un selector ambiguo de la prueba (no de la app). Se corrigió y esa prueba pasó 4 de 4. **Falta una corrida completa final**, que corre igual en GitHub Actions al abrir el PR.
- **Revisiones:** `security-auditor`, `db-reviewer` y `ui-reviewer` sin graves; sus medios resueltos (ADR-0021).
- **Aviso:** la prueba de rendimiento de la Fase 1 (`110`, A10) una vez dio 311 ms (límite 300) con la máquina cargada; repetida, pasó 3 de 3. No se tocó. Si se repite, revisar.
- **Pendiente de Joaco:** abrir el PR y fusionarlo con "Pruebas" en verde. Staging publica solo la migración nueva.
- **Próximas etapas:** 2.2 (recetas; necesita las decisiones 1 y 6 de Soy) y 2.1 C (precios; necesita las respuestas de Soy sobre precios).

## Antes: etapa 2.1 A terminada (fusionada, PR #19)

- **Qué se hizo:**
  - migraciones `20261028120000_recipes_permissions.sql`, `20261028120100_catalog.sql` y `20261029120000_catalog_review_fixes.sql`;
  - pantallas `/materias-primas`, `/nueva` y `/[id]`;
  - seed con 50 materias primas DEMO;
  - diccionario `docs/modulos/02-recetario-diccionario.md`.
  - Detalle en ADR-0020.
- **Pruebas (2026-10-29, `npm run test` completo):**
  - lint y tipos ✅;
  - Vitest 126 de 126 ✅;
  - pgTAP 889 de 889 ✅;
  - Playwright 68 de 68 ✅.
- **Revisiones:**
  - `security-auditor`: apto, sin graves;
  - `db-reviewer`, segunda revisión: sin graves, con sus dos medios resueltos;
  - `ui-reviewer`: sin graves, con sus medios resueltos.
  - Lo que queda para más adelante está en ADR-0020 (sección Revisiones) y en el plan.
- **Arreglo que toca la Fase 1:** el selector de local usaba un id fijo. Como Next guarda ocultas las pantallas anteriores, quedaba repetido; ahora usa `useId`. La prueba de Playwright de Materias primas controla que no haya ids repetidos.
- **Pendiente de Joaco:** abrir el PR y fusionarlo con "Pruebas" en verde. Staging publica solo la migración nueva.
- **Próxima etapa:** 2.1 B (rendimientos). No depende de Soy.
- **Pendiente de Soy** (la lista detallada se le pasó a Joaco el 2026-10-29):
  - precios: orden por local, IVA, quién aprueba y aumento grande, plazo, producto preferido;
  - rendimiento aprobado;
  - qué ve el Gerente (N2) y los permisos del Superadministrador;
  - Compras por marca;
  - subrecetas y Pariggi;
  - quién valida los alérgenos;
  - quiénes validan cada etapa;
  - el Excel del recetario actual y las 20 recetas reales;
  - la lista de marcas y locales;
  - el plan Pro de Supabase para producción.
- **Supabase local:** después de cambiar `api.schemas`, hay que reiniciarlo (`npx supabase stop` y `start`).

## Staging (funciona desde el 2026-10-28)

- **La primera publicación completa salió en verde** el 2026-10-28, después del PR #17:
  - base, funciones y configuración en el Supabase de staging;
  - la app en `https://restaurante-100-digital.vercel.app`.
- **De ahora en más se publica sola:** con cada push a `main` y "Pruebas" en verde. Las personas de prueba se cargan solo a mano, una vez, con la casilla.
- **Pendiente de Joaco:**
  - confirmar que las personas de prueba se cargaron y que se puede entrar;
  - activar la doble verificación en las 7 cuentas con MFA (`superadmin`, `direccion`, `direccion2`, `director`, `gerente`, `gerente2` y `controller`), con `STAGING_DEMO_ADMIN_PASSWORD`;
  - si el ingreso falla, revisar que `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` no tenga un salto de línea al final en Vercel;
  - proteger `main` en GitHub, ahora que tiene el permiso: que nada entre sin PR ni con "Pruebas" en rojo. Está postergado desde la Fase 0.
- **A verificar en staging** (ADR-0018 y ADR-0014):
  - que `config push` haya aceptado `email_sent = 2`;
  - el límite por IP del ingreso, mandando `x-client-ip` y `x-forwarded-for` falsos.
- **Supabase está en el plan gratis:** pausa el proyecto tras unos 7 días sin uso. Se reactiva con "Restore project", sin perder datos.
- **Errores corregidos en la primera publicación, en orden** (además del PR #12, el espacio faltante en los comandos de Supabase):
  1. **Error del flujo (PR #15, fusionado).** La app recibía el proyecto como salida de la parte de la base, pero GitHub vacía las salidas que coinciden con un secreto (`STAGING_PROJECT_REF`). Ahora la app lo lee de `config.toml`, y el error muestra la URL encontrada.
  2. **Error de Vercel (corregido por Joaco).** `NEXT_PUBLIC_SUPABASE_URL` tenía un salto de línea al final. Joaco lo reescribió a mano. **Falta confirmar** que la publishable key no tenga el mismo problema: el flujo no lo controla en esa variable.
  3. **Error del flujo (PR #16, fusionado).** La lista de variables permitidas no aceptaba `VERCEL` (con valor `"1"`), una variable que agrega Vercel. La prueba nueva fija qué variables pasan y cuáles no.
  4. **Error del flujo (PR #17, fusionado).** `vercel inspect` no lee `VERCEL_ORG_ID`. Sin `--scope`, busca en la cuenta personal del dueño del token, y el token solo alcanza al equipo de Soy. Ahora lleva `--scope "$VERCEL_ORG_ID"`.

## Al retomar: Fase 2 (recetario)

- **Documento de Soy:** [docs/fases/fase-2-recetario.md](fases/fase-2-recetario.md). Está completo; el diagrama de la sección 5 y la tabla de la sección 20 se pasaron desde capturas.
- **Plan:** [docs/fases/fase-2-plan.md](fases/fase-2-plan.md). Aprobado por Joaco el 2026-10-28, con N1, N4 y la regla de que un precio cuenta recién cuando se aprueba (ADR-0020).
- **Decisiones de Soy:** las 8 de la sección 22, más N2, N3, N5, N6 y el "aumento grande". Joaco las ve con Soy más adelante.
  - Sin la decisión 3 (IVA) y la N6 (qué producto de compra usa el motor), la etapa 2.1 puede construir el catálogo, pero no cerrar los precios.
- **Plantilla de Excel v0 (borrador):** [docs/plantillas/plantilla-recetario-v0.xlsx](plantillas/plantilla-recetario-v0.xlsx). Se ajusta cuando llegue el Excel actual del recetario, que hay que pedirle a Soy.
- **Ya confirmado (2026-10-28):**
  - `grupo-lf-staging` está en la organización de Soy;
  - Vercel tiene plan Pro;
  - Supabase sigue en el plan gratis: alcanza para staging; para producción hace falta el plan Pro.
- **Demo local:**
  - para levantarla hace falta `.env.local`, copiado de `.env.example`;
  - si el ingreso da "name resolution failed", falta el contenedor de Edge Functions: `npx supabase stop` y después `npx supabase start`.

## Historia: staging bloqueado por el ambiente de GitHub (resuelto el 2026-10-28)

La causa era la primera de las dos: Joaco no tenía permiso de administrador.

- **Qué pasa:**
  - "Publicar en staging" frena en el primer control: "STAGING_PROJECT_REF no coincide con [remotes.staging]". Pasó dos veces, la segunda después de que Joaco volvió a cargar el secreto.
  - El código está bien: el mismo `awk`, corrido sobre `main`, da exactamente `tdbciscmemfdwjttgurj`. Entonces, el secreto le llega al flujo vacío o distinto.
  - El control funcionó como se esperaba: no se tocó nada en Supabase ni en Vercel.
- **Causa probable:**
  - Joaco abre `https://github.com/GRUPO-LOPEZ/RESTAURANTE-100-DIGITAL/settings/environments` y le da "página no encontrada". Eso pasa por una de dos razones:
    1. **Joaco no es Admin del repositorio** (sin la pestaña Settings, GitHub responde 404). Soy le da el rol Admin en **Settings → Collaborators and teams**, o carga él los secretos.
    2. **El plan gratis de GitHub no tiene ambientes en repositorios privados** (hacen falta Pro, Team o Enterprise). Si es esto, decide Soy:
       - **A (recomendada):** pasar la organización a GitHub Team. Producción va a necesitar ambientes con aprobación de todos modos.
       - **B:** usar secretos del repositorio. Eso afloja la seguridad, porque cualquier rama las alcanza, y obliga a cambiar el flujo y el ADR-0018.
  - **Falta que Joaco diga** si ve la pestaña Settings del repositorio, para saber cuál de las dos es.
- **Cuando se destrabe:**
  - crear el ambiente `staging` (con la regla de rama `main`) y sus 9 secretos (`docs/guias/staging.md`, sección 3);
  - correr **Actions → Publicar en staging → Run workflow** con "Cargar las personas y datos de prueba";
  - activar la doble verificación en las 7 cuentas con MFA.
  - Si el error persiste con el ambiente bien armado, agregar al control un mensaje que diga si el secreto llega vacío o con otro largo, sin mostrar el valor.
- **Ojo:**
  - `https://restaurante-100-digital.vercel.app/ingresar` ya muestra la pantalla de ingreso, pero **no la publicó nuestro flujo**. Es casi seguro de cuando el proyecto de Vercel estuvo conectado al repositorio, antes de desconectarlo.
  - No sirve como prueba de que staging funciona.
- **PR #12** corrigió un espacio que faltaba en los 4 comandos de la CLI de Supabase del flujo (`supabaselink`). La prueba de Vitest ahora exige el comando completo.
- **Sin instalar en esta compu:** GitHub CLI (`gh`). Por eso Claude Code no puede ver las corridas de Actions del repositorio privado. Para instalarlo: `winget install GitHub.cli` y `gh auth login`.

## Antes (2026-10-27): staging listo para PR

Plan aprobado: `C:\Users\julym\.claude\plans\silly-cuddling-ocean.md`. Decisión: ADR-0018. Guía para Joaco: `docs/guias/staging.md`.

- **Proyecto de Supabase:** `grupo-lf-staging`, Reference ID `tdbciscmemfdwjttgurj`. **Falta que Joaco confirme** que está en la organización de Soy.
- **Decisiones de Joaco:**
  - **2026-10-26:**
    - personas de prueba con un script propio de staging;
    - sin servicio de correo propio por ahora;
    - la app la publica GitHub Actions en Vercel.
  - **2026-10-27:**
    - CLI de Vercel como devDependency exacta (63.1.2);
    - dos contraseñas de demo;
    - el token personal de Supabase se acepta hasta antes de producción.
- **Hecho y probado en local:**
  - `[remotes.staging]` en `config.toml` (la CLI lo acepta);
  - el flujo `deploy-staging.yml`, en dos jobs, con las claves paso por paso;
  - `supabase/staging/demo-data.sql`: carga 12 personas, una segunda corrida no cambia nada, aborta con otros datos y sin contraseña no arranca. Con las contraseñas: el cocinero entra solo con la suya y Dirección con la de los roles con doble verificación. La auditoría guarda el número de corrida.
- **Pruebas (2026-10-27):**
  - formato, lint y tipos ✅;
  - Vitest 115 de 115 ✅;
  - pgTAP 785 de 785 ✅;
  - Playwright 60 de 60 ✅.
- **Revisiones:**
  - **`security-auditor`:**
    - primera revisión: NO APTO, con 1 grave y 5 medios;
    - segunda revisión: **apto**, con un medio nuevo (N1, el token de Vercel durante el armado de la app);
    - N1 y los menores fáciles están corregidos; lo que queda está aceptado con motivo en el ADR.
  - **`db-reviewer`:** sin graves; sus medios están corregidos.
- **`npm audit`:**
  - sobre lo que se publica (`--omit=dev`): 0 vulnerabilidades;
  - completo: unas 30 altas y 1 crítica, todas de la CLI de Vercel; aceptado en el ADR.
- **Bloqueantes para producción (ADR-0018):**
  - mover staging a una organización de Supabase y a un equipo de Vercel aparte, con tokens de cuentas técnicas;
  - fijar las acciones de GitHub por SHA;
  - revisar `npm ci --ignore-scripts`.
- **A verificar en la primera corrida de staging:**
  - que `db push` funcione sobre Supabase alojado;
  - que `config push` acepte `email_sent = 2`;
  - que `vercel build` funcione sin token;
  - el límite por IP del ingreso, mandando `x-client-ip` y `x-forwarded-for` falsos.
- **Pendientes de Joaco:**
  - ~~abrir el PR de `chore/staging`~~ (fusionado, PR #11);
  - el PR `docs/estado-fase-1-en-main` sigue sin abrir (es solo documentación; se puede cerrar sin fusionar, porque este estado lo reemplaza);
  - seguir la guía: Vercel a nombre de Soy y los secretos en el ambiente `staging` de GitHub.

## Las 6 preguntas pendientes (terminadas en local, 2026-10-23)

Decisiones en ADR-0017. Migración `20261023120000_old_questions.sql`, pruebas `130_old_questions.test.sql`.

1. Quitarle el rol a otro superadmin lo aprueba Dirección. También suspender o dar de baja su cuenta (Joaco, 2026-10-23, por la revisión de base).
2. Un local o una marca cerrados o borrados dejan de dar permisos; los roles de marca y de grupo siguen viendo su historia.
3. A alguien de Dirección lo da de baja o lo reactiva el superadmin u otra persona de Dirección, con la aprobación de otra persona de Dirección. Si no hay quién apruebe, se rechaza de entrada.
4. Un rol sensible lo aprueba Dirección o el Director de Marca de ese lugar, y el Director solo si tiene todos los permisos del rol (Joaco, 2026-10-23). El Controller y la Chef ya no lo aprueban.
5. La reactivación ya funcionaba así; hay prueba.
6. El bloqueo a propósito de una cuenta pasa a "antes de producción", con dispositivo de confianza.

**Rendimiento:**

- El tablero de usuarios bajó de 213–668 ms a 55–123 ms.
- El historial filtrado, de 147–374 ms a 129–205 ms.
- Cómo: índices por tabla en la auditoría, planes con los valores reales y costos calculados una vez por consulta.

**Revisiones:**

- `db-reviewer`: un hallazgo grave (suspender o dar de baja a otro superadmin al instante) y medios; todos corregidos o decididos por Joaco.
- `security-auditor`: sin graves. Medios corregidos: varios grupos y persona borrada.
- `ui-reviewer`: sin graves. Medios corregidos: la ficha recibe de la base si una acción va con aprobación, con aviso destacado y botón "Pedir…"; la prueba de pantalla limpia pedidos viejos antes de empezar.

**Decidido por Joaco (2026-10-23):** el rol Director de Marca solo se da para una marca (`20261023150000_brand_director_scope.sql`).

**Verificación completa (2026-10-23, `npm run test` desde una base nueva, sin nada más corriendo, con todos los cambios):**

| Prueba                                                                   | Resultado     |
| ------------------------------------------------------------------------ | ------------- |
| Formato, lint y tipos                                                    | ✅            |
| Lógica y configuración (Vitest)                                          | ✅ 95 de 95   |
| Base de datos (pgTAP), con A10                                           | ✅ 781 de 781 |
| Pantallas en celular y computadora, con accesibilidad (Playwright + axe) | ✅ 60 de 60   |

## Alineación de la Fase 1 con el documento de Soy (terminada en local)

Plan aprobado: `C:\Users\julym\.claude\plans\dapper-dazzling-haven.md`. Decisiones y diferencias que quedan: ADR-0015. Informe para Soy: `docs/fases/fase-1-cierre.md`.

**Qué se hizo:**

- **Base de datos.** Cuatro migraciones nuevas:
  - `20261021180000_phase_doc_enums.sql`
  - `20261021180100_align_with_phase_doc.sql`
  - `20261021190000_phase_doc_features.sql`
  - `20261021200000_phase_doc_screens.sql`

  Contenido:
  - nombres y columnas de las secciones 4 a 7;
  - estados activo, suspendido y desactivado;
  - membresías con lugar y fechas;
  - permisos nuevos;
  - avisos dentro de la app;
  - tabla de ensayo;
  - historial con filtros y exportación;
  - tablero de control;
  - sesiones cerradas que dejan de operar en el momento.

- **Pantallas:**
  - recuperar la contraseña;
  - "recordar sesión";
  - mi cuenta;
  - selector de local;
  - tablero de usuarios y lista con filtros;
  - ficha;
  - roles y permisos;
  - bandeja con el antes y el después;
  - historial con filtros y CSV;
  - ensayo;
  - menú y filtros plegables en el celular.
- **Revisiones:**
  - `db-reviewer` y `security-auditor`, en los tres pasos de base;
  - `ui-reviewer`, en las pantallas.

  Graves y medios corregidos. Lo que queda abierto está en ADR-0015.

- **Ajuste de configuración local:** el límite de ingresos de Auth subió de 30 a 300 cada 5 minutos, **solo en `supabase/config.toml`** (local y CI), porque la suite de pantallas ingresa muchas veces desde la misma IP. Staging y producción conservan el suyo.
- **Diccionario de datos:** se regenera con `npm run db:dictionary` (script nuevo, `scripts/data-dictionary.mjs`).

**Respuestas de Joaco a las 9 preguntas (2026-10-22), ya implementadas** (detalle en ADR-0015 y ADR-0016):

1. La Chef **no** publica lo que ella misma mandó a revisión: lo publica otra persona. La base lo rechaza y la pantalla no le ofrece el botón.
2. El último acceso, el primer ingreso, quién invitó y los motivos de suspensión o baja los ve solo quien administra a la persona: permiso nuevo `users.view_admin_details` (Superadmin, Dirección, Director de Marca y Gerente), sobre **todos** sus roles.
   - La tabla de personas ya no entrega esas columnas por la API (hallazgo grave de seguridad, corregido).
   - La bandeja oculta el motivo de una baja a quien no administra ni decide.
   - El historial los sigue mostrando a quien tiene `audit.view`, porque es para auditar (decisión de Joaco).
3. Los permisos de ensayo sumados quedan aprobados.
4. Los gráficos usan tonos fuertes (`chart-strong-*`, 3:1 o más sobre el fondo); los pasteles quedan para fondos.
5. Todos los KPI del tablero se comparan con hace 7 días, con la fecha a la vista.
6. React Hook Form en todos los formularios: errores debajo de cada campo antes de enviar, con el mismo esquema que el servidor (`lib/forms/schemas.ts`). El adaptador de Zod es propio, porque `@hookform/resolvers` choca con las dependencias del proyecto (ADR-0016).
7. "Recordar mi sesión" viene sin marcar.
8. Exportación sin límite de frecuencia; queda el tope por archivo.
9. El lugar donde trabaja una persona limita sus roles. La base no deja terminar una membresía que cubre un rol, y el traspaso de un local lleva la membresía al local nuevo.

**También se corrigió:**

- el encabezado del celular;
- "Grupo Grupo Demo";
- en `docs/modulos/00-identidad.md`, la tabla de roles copiada de Soy, que una edición anterior había pisado por error.

**Revisiones:**

- `db-reviewer`: sin graves. Medios corregidos: un bloqueo entre transacciones en las membresías, el criterio de "administra" y pruebas más precisas.
- `security-auditor`: 1 grave (las columnas de la tabla de personas) y 4 medios, corregidos. El del historial quedó como excepción decidida por Joaco.
- `ui-reviewer`: 1 grave corregido. Sin JavaScript, el formulario se enviaba por la dirección; ahora va siempre por POST y hay una prueba que lo controla. También se corrigieron los medios:
  - el foco y el aviso para lectores de pantalla;
  - la invitación con el mismo esquema;
  - la leyenda del gráfico;
  - los mensajes en inglés.

**Verificación completa (2026-10-22, `npm run test` desde una base nueva, sin nada más corriendo en paralelo):**

| Prueba                                                                   | Resultado     |
| ------------------------------------------------------------------------ | ------------- |
| Formato, lint y tipos                                                    | ✅            |
| Lógica y configuración (Vitest)                                          | ✅ 95 de 95   |
| Base de datos (pgTAP), con A10 por debajo de 300 ms                      | ✅ 736 de 736 |
| Pantallas en celular y computadora, con accesibilidad (Playwright + axe) | ✅ 58 de 58   |

Además se miró la pantalla real: el tablero en computadora y celular, el error por campo y la ficha vista por el auditor.

**Notas para trabajar en local:**

- **Las pruebas de pantalla no se corren dos veces a la vez.** Comparten los usuarios de prueba: una corrida en paralelo bloquea cuentas y cierra sesiones de la otra, y aparecen fallas que no son del código (pasó el 2026-10-22).
- **Antes de una demo, correr `npm run db:reset`:** las pruebas automáticas dejan datos en la base local.
- **Para abrir la app en local hace falta `.env.local`,** copiado de `.env.example`, que tiene los valores públicos de desarrollo local.
- **En una base recién cargada, "Cuentas activas" dice "+20 contra el …":** la comparación usa la historia de la auditoría, y las personas de prueba se crean al cargar la base.

**Para la Fase 2:** llevar la regla "quien manda a revisión no publica" al trigger de versiones de las recetas reales (revisión de seguridad, m5).

**Lo que falta, fuera del código:**

- subir la rama y ver GitHub Actions en verde;
- proyectos de Supabase de desarrollo en la nube y de staging, a nombre de Soy, más Vercel;
- la demo de la compuerta sobre staging;
- proteger `main`.

## Resumen para Soy: la Fase 1 está construida

**Qué se hizo:** el sistema ya tiene la base de todo lo que viene. Sabe **quién es cada persona, qué puede hacer y dónde**, y **registra cada cambio para siempre**.

- **Ingreso:**
  - Se entra solo por invitación, con correo y contraseña.
  - Los roles de los niveles 1 a 4 y Controller además usan una **app de doble verificación** en el celular.
  - **Cinco intentos fallidos bloquean la cuenta 10 minutos.** Un administrador la puede liberar antes.
- **Permisos por lugar:**
  - Cada persona ve y hace solo lo de su grupo, su marca o su local.
  - El cocinero no ve costos.
  - Nadie se puede dar permisos a sí mismo.
  - Los roles que aprueban cosas los tiene que aprobar otra persona.
  - El Superadministrador puede **pedir** cualquier rol, pero lo aprueba Dirección General.
- **Aprobaciones:** hay una bandeja para aprobar o rechazar cambios. Nadie aprueba lo que pidió, y quien bloquea una cuenta no puede reactivarla.
- **Cuentas:** desactivar una cuenta la saca al instante y cierra todas sus sesiones. Para reactivarla hace falta la aprobación de otra persona.
- **Historial:** se ve quién cambió qué, cuándo y por qué. Es inalterable y está sellado cada hora.
- **Pantallas:**
  - ingreso;
  - doble verificación;
  - inicio;
  - **tablero de usuarios** ("¿Quién tiene acceso y dónde?");
  - ficha de cada persona;
  - invitar;
  - aprobaciones;
  - historial.

  Todas están en español, pensadas primero para el celular y con los colores pastel.

**Cómo está probado (en la computadora de desarrollo, 2026-10-21):**

| Prueba                                                                   | Resultado                                                   |
| ------------------------------------------------------------------------ | ----------------------------------------------------------- |
| Base de datos (pgTAP)                                                    | ✅ 520 de 520                                               |
| Lógica y configuración (Vitest)                                          | ✅ 73 de 73                                                 |
| Pantallas en celular y computadora, con accesibilidad (Playwright + axe) | ✅ 28 de 28                                                 |
| Lint, formato, tipos y compilación                                       | ✅                                                          |
| Las **13 pruebas obligatorias y las 10 adicionales** del Módulo Maestro  | ✅ todas, en local (mapa en `docs/modulos/00-identidad.md`) |

**Revisiones:** cada paso pasó por los revisores de base de datos, seguridad y diseño, varias veces. Los graves que encontraron se corrigieron.

- **Seguridad:** en la primera ronda de M6 y M7 encontró dos huecos graves en cómo el Superadministrador daba y quitaba roles. Están cerrados.
- **Base:** encontró consultas que con mucho volumen tardaban segundos. Ahora tardan milisegundos.
- **Diseño:** pidió una pantalla de error, una página de "no encontrada" en español y un historial en lenguaje simple. Las tres están hechas.

**Qué falta para cerrar la Fase 1:**

1. Subir las ramas a GitHub y ver las pruebas en verde allá (es requisito). Necesita la confirmación de Joaco.
2. Que usted recorra la **checklist de validación** (sección 14 del prompt maestro) con los usuarios de prueba.
3. Las decisiones que están abajo.

## Preguntas para Joaco (respondidas el 2026-10-22: ver ADR-0017)

1. ¿Un superadmin le puede quitar el rol a otro superadmin sin aprobación, siempre que quede uno? Hoy sí.
2. ¿Un local cerrado o borrado deja de dar permisos a quienes tenían rol ahí? Hoy no.
3. Nadie puede desactivar a una persona de Dirección General, ni cambiar los permisos de ese rol, salvo con una migración documentada. ¿Está bien?
4. Controller puede aprobar que se le dé a alguien un rol que aprueba cosas (ADR-0008). ¿Se mantiene?
5. ¿Quién aprueba una reactivación? Hoy, otra persona con permiso sobre esa cuenta. ¿Tiene que ser alguien de igual o mayor alcance que quien la desactivó?
6. Ante el bloqueo a propósito de una cuenta (alguien falla 5 veces cada 10 minutos), ¿dejamos entrar igual a quien pone la contraseña y el código de doble verificación correctos?
7. El tablero de usuarios muestra el **estado actual**, sin comparar con un período anterior. ¿Lo aceptamos como excepción a la regla de tableros?

Riesgos técnicos antes de producción: ADR-0014, sección "Riesgos que quedan".

## Dónde está cada cosa

| Paso                                                | Rama / commit                                |
| --------------------------------------------------- | -------------------------------------------- |
| M5: permisos y lectura por la API                   | `feat/fase-1-permisos` · `2d49eaa`           |
| M6 y M7: roles, aprobaciones, registro de seguridad | `feat/fase-1-roles-aprobaciones` · `607ebd4` |
| M8 y M9, pantallas, Edge Functions, CI              | `feat/fase-1-cuentas-pantallas`              |

Las ramas están apiladas una sobre la otra y **todavía no están en GitHub**.

**Notas técnicas:**

- `.env.example` tiene la clave pública (publishable) de Supabase local. La CI verifica que coincida con la suya.
- Supabase local prende las Edge Functions (`auth-login` e `invite-user`), el hook de ingreso y la doble verificación TOTP.
- Playwright recrea la base antes de correr.
- Usuarios de prueba: `<rol>@ejemplo.test` con la contraseña `Demo-Local-2026!`. Los roles con doble verificación usan el secreto TOTP ficticio `JBSWY3DPEHPK3PXP`.

## Resumen para Soy: personas, roles y permisos (M4)

**Qué se hizo:** la base ya conoce a las personas y qué puede hacer cada una.

- Están cargados **los 10 roles de su Módulo Maestro** y los permisos de esta fase. Cada rol tiene su lista de permisos (la matriz que aprobó Joaco está en `docs/modulos/00-identidad.md`).
- **Llevan doble verificación (MFA):** Superadministrador, Dirección General, Director de Marca, Gerente y Controller. A esos roles nadie les puede sacar el MFA.
- Cada persona tiene un rol **en un lugar**: todo el grupo, una marca o un local. La base no deja dar un local que no es de esa marca, ni dar un rol a alguien que no es del grupo o que tiene la cuenta bloqueada.
- **Nada se borra:** sacar un rol deja quién lo sacó, cuándo y por qué. Una persona no se borra, se bloquea.
- Para probar hay **una persona inventada por rol**, un gerente de dos locales y una cuenta técnica para los agentes del futuro. Ya se puede entrar con ellas en la computadora de desarrollo.
- Todo sigue **cerrado**: ninguna pantalla puede leer estos datos hasta que existan las reglas de acceso (M5).

**Cómo está probado:** 285 pruebas de base de datos en verde. Pasó por los revisores de base de datos y de seguridad: ninguno encontró problemas graves, y los puntos que se podían arreglar ahora ya se arreglaron. El resto quedó anotado como requisito de M5, M6 y M8.

**Preguntas para usted:**

- ~~**P15:** ¿cómo se pasa un local a otra marca?~~ Resuelta por Joaco: se crea el local nuevo y se cierra el viejo, que conserva su historia. Si hiciera falta, se puede cambiar más adelante (ADR-0007).
- ~~**P16:** las 10 pruebas adicionales.~~ Recibidas; la 6 (alcance incoherente) ya pasa.
- ~~**P5:** cómo se registran los ingresos.~~ Resuelta por Joaco (ADR-0010). El ingreso pasa por una función nuestra que anota y cuenta los intentos, y una cuenta bloqueada no recibe sesión. Funciona con el plan gratis o Pro.
- ~~**P18:** duración del bloqueo.~~ Resuelta por Joaco: dura 10 minutos y se libera solo. Un administrador puede liberarlo antes, y eso queda registrado.
- ~~**P17:** operación rechazada.~~ Resuelta por Joaco: quedan registradas las aprobaciones rechazadas y los intentos sin permiso en las funciones importantes (ADR-0009).
- ~~**P7:** ¿qué cambios necesitan aprobación?~~ Resuelta por Joaco (ADR-0008). Piden aprobación de otra persona:
  - dar roles que aprueban;
  - dar el rol Superadministrador;
  - cambiar los permisos de los roles;
  - pasar un local a otra marca;
  - reactivar una cuenta.

  Bloquear una cuenta es inmediato.

**Estado:** rama `feat/fase-1-identidad` (sale de `feat/fase-1-organizacion`). Es un **adelanto**: no se suma a `main` sin su aprobación.

| Prueba                                        | Resultado                                         |
| --------------------------------------------- | ------------------------------------------------- |
| pgTAP (`000` a `040`)                         | ✅ 285 de 285                                     |
| `npx supabase db reset` (con el seed)         | ✅                                                |
| Ingreso local con una persona del seed (Auth) | ✅ entra; contraseña mala y alta libre rechazadas |

Revisiones de M4:

- **`db-reviewer`:** sin hallazgos graves. Corregidos en la misma migración:
  - asignación duplicada;
  - carrera entre dar un rol y sacar la membresía;
  - reglas entre tablas (permisos y roles borrados, cuentas bloqueadas);
  - vigencias que se extendían;
  - pruebas faltantes;
  - el ingreso local apagado por `config.toml`.

  Anotados: el traspaso (P15), la sincronización del correo (M8) y SSO.

- **`security-auditor`:** apto. Corregidos:
  - los códigos de permisos y roles, que se podían renombrar (era una vía para darse más permisos);
  - el MFA de los roles del catálogo, que se podía bajar;
  - la guarda del seed, ahora más fuerte.

  Pasaron a requisitos de M5, M6 y M8: separación de funciones (cuentas títere, superadmin que edita la matriz), reglas sobre a quién se puede bloquear, comparación por permisos y no por nivel, y la configuración de Auth en los paneles remotos.

## Resumen para Soy: estructura del grupo (M3)

**Qué se hizo:** la base ya conoce cómo está armado el grupo: **grupo → marcas → restaurantes → áreas** (cocina, salón, depósito). Para probar hay datos inventados: "Grupo Demo", 3 marcas y 4 locales.

- Un local **no puede quedar en una marca de otro grupo**, ni un área en un local de otro grupo: la base lo rechaza.
- Por decisión de Joaco:
  - **no se puede borrar algo que todavía tiene cosas vigentes adentro** (una marca con locales abiertos, por ejemplo);
  - **un local no se puede mover a otra marca con una edición común**. Va a haber un trámite que pide motivo y queda en el historial.
- Cada alta, cambio o borrado queda en el historial, **con el local, la marca y el grupo correctos**, aunque alguien intente cargar datos engañosos.
- Todo sigue **cerrado**: ninguna pantalla puede leer estos datos hasta que existan los permisos (ADR-0005).

**Cómo está probado:** 207 pruebas de base de datos en verde, revisadas por los revisores de base de datos y de seguridad (sin hallazgos graves; lo que encontraron está corregido).

**Preguntas para usted:** P13 (¿se puede editar algo borrado?), P14 (¿alcanzan los estados "operando" y "cerrado"?) y P10 (¿qué datos lleva cada local: dirección, CUIT…?).

**Estado:** rama `feat/fase-1-organizacion` (sale de `feat/fase-1-base-auditoria`). Es un **adelanto**: no se suma a `main` sin su aprobación.

| Prueba                                | Resultado     |
| ------------------------------------- | ------------- |
| Lint, formato y tipos                 | ✅            |
| Vitest                                | ✅ 63 de 63   |
| pgTAP (`000`, `010`, `020`, `030`)    | ✅ 207 de 207 |
| Playwright + axe                      | ✅ 10 de 10   |
| `npx supabase db reset` (con el seed) | ✅            |

Revisiones de M3: `db-reviewer` sin graves (2 medias que eran reglas de negocio, ya decididas por Joaco, y 5 menores corregidas). `security-auditor` apto (3 medias latentes: alcance falsificable en la auditoría, ya corregido; riesgos del ADR-0005, ya documentados; permisos por defecto en `public`, ya cortados; y 4 menores corregidas).

## Adelanto de la Fase 1: base común y auditoría (M1 y M2)

**Qué se hizo:** se construyó el **historial inalterable** del sistema, la parte de la Fase 1 que no depende de su documento:

- Cada cambio que se haga en cualquier tabla va a quedar registrado: **quién, cuándo, qué había antes, qué quedó y por qué**.
- **Nadie puede borrar ni cambiar ese historial**, ni siquiera un administrador. Y si alguien con la contraseña máxima de la base lo intentara, unos **sellos** (huellas digitales encadenadas) lo detectan. Hay una prueba que simula ese ataque.
- Las contraseñas, tokens y claves **nunca** quedan en el historial, aunque vengan escondidos dentro de otros datos.
- Los datos de "quién creó o cambió esto" los pone siempre la base, nunca la aplicación, así que no se pueden falsear.

**Cómo está probado:** 156 pruebas de base de datos en verde, revisadas por los revisores de base de datos y de seguridad (sin hallazgos graves; todo lo que encontraron ya está corregido).

**Qué falta:** su Módulo Maestro de Usuarios, para los roles, permisos y las 13 pruebas. Y una pregunta nueva (P13): ¿se puede editar algo que ya está borrado, o hay que restaurarlo primero?

**Estado:** rama `feat/fase-1-base-auditoria`. Es un **adelanto**: no se suma a `main` hasta que usted apruebe la Fase 0 y este avance.

### Pruebas de esta tarea (local, 2026-10-20)

| Prueba                               | Resultado     |
| ------------------------------------ | ------------- |
| Lint, formato y tipos                | ✅            |
| Vitest                               | ✅ 63 de 63   |
| pgTAP (`000`, `010`, `020`)          | ✅ 156 de 156 |
| Playwright + axe                     | ✅ 10 de 10   |
| `npx supabase db reset` (desde cero) | ✅            |

Revisiones: `db-reviewer` sin graves (4 medias y 6 menores, corregidas o anotadas), `security-auditor` apto (4 medias y 8 menores, corregidas o anotadas en ADR-0006). Dos errores reales los encontraron las propias pruebas antes de commitear: los permisos por defecto por esquema no cerraban nada, y `postgres` sin herencia no podía conectar el trigger de auditoría.

### Pendientes de la Fase 1 que salen de esta tarea

- Tarea programada que selle la auditoría cada hora, y exportación externa con la última huella (ADR-0006).
- `audit.authentication_security_events` (diseño en ADR-0009 y ADR-0010).
- La lectura de la auditoría tiene que ocultar costos a quien no tenga `costing.view_costs` (ADR-0006).
- P13 (resuelta): un registro borrado no se edita, primero se restaura. Se implementa junto con M5.

## Fase 0 (mergeada en `main`, PR #1)

**Qué se hizo:** se preparó el "taller" donde se va a construir el sistema. Todavía no hay pantallas para los restaurantes; eso es a propósito. Quedó listo:

- **Las reglas del proyecto adentro del código.** Claude las lee solo en cada sesión: principios, base de datos, seguridad, diseño y agentes.
- **Candados automáticos.** Claude no puede leer claves, no puede tocar producción, no puede forzar cambios en GitHub ni editar cambios de base de datos ya guardados. Cada candado tiene su prueba.
- **La base de datos local**, ordenada en 12 temas (identidad, organización, auditoría, recetas, costos, etc.), todavía vacía y **cerrada por defecto**: nadie entra a nada hasta que se le dé permiso explícito.
- **El estilo visual:** colores pastel, letra Inter, botones grandes para el celular. Está controlado por pruebas automáticas: si alguien usa un color fuera de la paleta o con poco contraste, la prueba falla.
- **Pruebas automáticas que corren en cada cambio** (en GitHub, una vez que se suba).
- **El plan detallado de la Fase 1** (usuarios, permisos e historial), ya revisado por los revisores de base de datos y de seguridad.

**Qué falta para arrancar la Fase 1:** el documento del Módulo Maestro de Usuarios (roles, niveles, permisos y las 13 pruebas). Sin eso no se puede cerrar la Fase 1.

**Riesgos:** ninguno grave en lo construido. Los riesgos de diseño que encontraron los revisores ya están corregidos en el plan de la Fase 1.

## Hecho

Rama `chore/fase-0-entorno`, mergeada en `main` con el PR #1. Falta confirmar si GitHub Actions dio verde en ese PR.

| Paso del prompt de arranque                   | Estado  | Dónde                                                                                  |
| --------------------------------------------- | ------- | -------------------------------------------------------------------------------------- |
| 1. Estructura del repositorio (sección 4)     | ✅      | raíz del repo (ADR-0001)                                                               |
| 2. `CLAUDE.md` y `.claude/rules/`             | ✅      | `CLAUDE.md`, `.claude/rules/{database,security,design,agents}.md`                      |
| 3. Permisos y hooks                           | ✅      | `.claude/settings.json`, `.claude/hooks/` (guardián, migraciones, formato, pre-commit) |
| 4. Subagentes revisores y skills              | ✅      | `.claude/agents/`, `.claude/skills/{nueva-tabla,nuevo-modulo}`                         |
| 5. Next.js + TS strict + Tailwind + shadcn/ui | ✅      | Next 16.4, Tailwind 4 (ADR-0002), tokens en `app/globals.css`                          |
| 6. Supabase local, pgTAP, Playwright, CI      | ✅ / ⚠️ | Todo corre en local. **CI escrito, sin verificar en GitHub** (falta subir la rama).    |
| 7. Plan de la Fase 1                          | ✅      | `docs/fases/fase-1-plan.md`                                                            |

### Pruebas (corridas en local el 2026-10-20, resultado literal)

| Prueba                                          | Resultado                         |
| ----------------------------------------------- | --------------------------------- |
| `npm run lint`                                  | ✅ sin errores ni advertencias    |
| `npm run format:check`                          | ✅                                |
| `npm run typecheck`                             | ✅                                |
| Vitest (hooks + contraste de la paleta)         | ✅ 63 de 63                       |
| `npx supabase db reset`                         | ✅ aplica la migración desde cero |
| pgTAP (`npx supabase test db`)                  | ✅ 60 de 60                       |
| Playwright + axe (celular Pixel 7 y escritorio) | ✅ 10 de 10                       |
| `npm audit --omit=dev`                          | ✅ 0 vulnerabilidades             |

### Revisiones de los subagentes

- **ui-reviewer:** aprobado con cambios. Corregidos: contraste del hover del botón, `link` sin 44 px, pruebas del botón (tamaño y foco), tamaños, pesos y radios fuera de la escala, pares de contraste nuevos y aviso sobre componentes nuevos de shadcn en `design.md`.
- **db-reviewer:** Fase 0 sin hallazgos graves. Prueba de humo ampliada (12 esquemas × 3 roles). Sus 2 graves y 9 medios del diseño de la Fase 1, corregidos en el plan y en la skill `nueva-tabla`.
- **security-auditor:** Fase 0 apta. Corregidos los 9 hallazgos del guardián y los permisos (17 ataques nuevos en las pruebas), `format.mjs` sin shell, `shadcn` movido a dependencias de desarrollo y control de migraciones inmutables en CI. Sus 2 graves de diseño de la Fase 1 (escalada en asignación de roles y suplantación de cuentas técnicas), corregidos en el plan.

### Control de reglas (paso 2)

Se compararon 110 reglas clave del prompt maestro contra `CLAUDE.md` + `.claude/rules/` + `settings.json`. Faltaban 2, que ya se agregaron: "Joaco accede como miembro" y la nota pendiente sobre marcas, locales y otros negocios.

## Falta

_Actualizado el 2026-10-20._

**Hecho fuera de la Fase 1:** conector MCP de Supabase solo contra la base local, en solo lectura (ADR-0011, rama `chore/mcp-supabase-local`). Pendiente: el MCP de GitHub.

1. **Construir M5, M6 y M8** y las pantallas de ingreso, "sin acceso" y usuarios. No dependen de nadie.
2. **M7 (aprobaciones)**: P7 y P17 ya están resueltas (ADR-0008 y ADR-0009).
3. Preguntas de la Fase 1: **todas resueltas**. P10, P13 y P14 se implementan junto con M5. Para producción falta la lista real de marcas y locales.
4. **Subir las 3 ramas de adelanto** (M1–M2, M3, M4) como PRs y verificar GitHub Actions en verde. Necesita la confirmación de Joaco para el `git push`.
5. **Supabase remoto:**
   - Soy ya creó la organización y Joaco es administrador.
   - Faltan los proyectos `grupo-lf-staging` y `grupo-lf-prod` (región São Paulo), los ajustes de Auth en el panel, y el flujo de GitHub Actions con sus secretos. Lo hace Joaco desde el panel, nunca Claude Code.
   - Pendiente también una guía escrita para Soy.
6. Vercel, respaldos y exportación semanal del historial (Soy).
7. **Proteger `main` en GitHub: postergado por decisión de Joaco (2026-10-20).** Mientras tanto se sigue la regla igual, por costumbre:
   - nada entra a `main` sin un PR aprobado por Soy;
   - Claude Code nunca hace push a `main`;
   - el push forzado está bloqueado por el guardián.

   Se retoma antes de pasar a producción.

8. Texto completo del Módulo Maestro y tabla de fases (sección 12) de Soy.

## Bloqueado

- **Fase 1:** necesita el Módulo Maestro de Usuarios de Soy (`docs/modulos/00-identidad.md` está vacío, con un aviso de pendiente).
- **Tabla de fases** (sección 12 del prompt maestro): no llegó completa.

## Riesgos y avisos conocidos

- `npm audit` completo (con desarrollo) marca 5 vulnerabilidades altas de `braces`, en el linter de Next (`eslint-config-next`). No afecta lo que llega al usuario. El "arreglo" automático baja el linter a una versión vieja; se espera el arreglo de Next y lo trae Dependabot.
- npm 11 avisa que `unrs-resolver` tiene un script de instalación no aprobado. ESLint funciona sin ese script.
- El guardián de Claude Code es una ayuda, no la única barrera. La defensa real es que **en esta máquina nunca haya claves ni tokens de staging o producción**, y que nunca se haga `supabase link`.
- Docker tiene unos 3,9 GB de RAM; Supabase local usa alrededor de 1,1 GB. Si se pone lento, ver ADR-0001.

## Prueba de restauración mensual

Todavía no aplica: no hay producción.

## Agregado en main el 2026-12-11 (antes de pasar al estado corto)

_Última actualización: 2026-12-11._ **Revisión de staging de Soy (2026-12-07 y 2026-12-08): `docs/prompts/2026-12-08-revision-staging-soy.md`, todo decidido por él. Se trabaja en PRs chicos, en el orden de abajo. Fase 4 «Precios y Carta»: Prompts 0 a 7 fusionados (el 6 en el #127). `main` protegida con un ruleset de GitHub desde el 2026-12-02.**

## Al 2026-12-11

- **Fusionados hoy:** #139 (menú en una consulta), #141 (fecha de los Sorrentinos en el seed: la pgTAP 460 rompía `main`), #142 (M4: el IVA lo define el rubro), #144 (pantallas de carga), #146 (ADR-0088) y #145 (M5: las materias primas del rubro, al lado de su ficha). `main` en verde con todo junto.
- **ADR-0088:** #139 y #142 tomaron el mismo número de migración (`20270106120000`) y `main` dejó de levantar la base. La del IVA pasó a `20270107120000`, con una excepción puntual en el control de CI (decisión de Joaco). Antes de fusionar, mirar los números de `origin/main` y de los PRs abiertos.
- **Abierto:** el #147 (otra sesión, pagar observadas) choca con el mismo problema: su migración usa `20270107120000`, la del IVA. Hay que renumerarla antes de fusionarlo. Sus fallas de hoy fueron además por el límite de descargas de Docker («Rate exceeded»), no por su código.
- **M6, en su PR (decisión de Joaco del 2026-12-11):** los artículos sin mapear no se olvidan. El chef (quien tiene `catalog.map_articles`) los ve en «Requiere atención» del Inicio, con enlace a la cola, hasta que se resuelvan; Compras no. Y la campana se los recuerda cuando un artículo cumple 2 días sin mapear (una vez por artículo, en el trabajo diario de compras de las 9:45). Migración `20270110120000_unmapped_reminder.sql`, pgTAP 493 y 050, e2e `sin-mapear-en-inicio.spec.ts`.
- **Sigue:** M7 a M10, C2 a C7 y PC1 a PC3. Esperan a Imanol: P4 (padrón de ARCA), C1 (facturas con IA) y el punto 6 de M3 (ADR-0087). La pgTAP 432 (rendimiento de alarmas) falla solo en esta máquina: comparar con `main`.

## Mejoras del sistema (aprobadas por Soy el 2026-12-09)

- Plan: `docs/prompts/2026-12-09-mejoras-del-sistema.md` (rama `docs/prompts-mejoras-sistema`). Orden: 0 → 1 → 2 → 8 → 3 → 4; antes de producción, 5 → 6 → 7.
- **Prompt 0 (hecho, 2026-12-10):** staging tiene la base en `us-west-2` y la app pasó de `iad1` a `pdx1`. Producción se crea en San Pablo (`sa-east-1` y `gru1`). El detalle está en la rama del PR #132.
- **Prompt 1 (PR abierto, rama `perf/menu-en-una-consulta`):** `core.my_menu_permissions` responde los 49 permisos del menú en una llamada (por dentro, las mismas `has_permission_anywhere` y `permitted_group_ids`; tope de 100 por lista). Si falla, ningún menú. La campana muestra «—» si no se pudieron leer los avisos. pgTAP 463 (igualdad por persona y valores fijos por rol) y Vitest `menu-and-unread`. Revisores de base y seguridad sin graves.
  - Playwright local no se pudo completar: otras sesiones (`wt-m2`, `wt-m3`) resetearon la misma base en medio de la corrida. Queda en manos de GitHub Actions. Falta medir el antes y el después con la base libre.

## Revisión de staging de Soy (2026-12-08)

- **Plan de PRs (aprobado por Joaco el 2026-12-08):**
  1. reglas 1 y 2 (tres pruebas y semáforo): **fusionado** (#128);
     - 1b: la banda amarilla configurable («Atención desde» junto a cada parámetro): **fusionado** (#129);
  2. A1: datos simulados de todo Compras en staging, con aprobaciones pendientes de otras personas: **fusionado** (#130);
  3. A2 y A3: lectura del PDF de facturas y listas: **fusionado** (#131);
     - A3 (comprobado): el worker de pdfjs no entraba en el rastro del build y Vercel no lo publicaba; ahora se carga con un import literal;
     - A2 (causa probable): el PDF sin tipo del navegador se trataba como foto; los comprobantes se reconocen por su contenido (`lib/document-file.ts`), en el navegador y en el servidor, y una foto HEIC del iPhone avisa su motivo;
     - **prueba 2 de la regla 1 (2026-12-09), con dos listas de vinos y una factura reales que mandó Soy** (probadas en local, nunca en el repositorio): las dos listas abrían pero el lector no encontraba los encabezados y pedía cargarlas a mano. Ahora reconoce «Variedad» como nombre, toma como nombre la columna sin título conocido que sigue al código (Santa Julia la titula con la línea), suma la presentación al nombre («MALBEC 12 X 375 CC») y arma los títulos partidos en varios renglones desde las columnas de los datos (Domaine Nico). Resultado: 7 de 7 y 55 de 55 renglones, con el precio de la caja sin IVA. Las pruebas usan PDF inventados con esos formatos. La factura real es un PDF válido de 100 KB: con el cambio se reconoce por su contenido;
     - revisores de seguridad («apto») y de pantalla (medios corregidos), pgTAP completa, build con `pdf.worker.mjs` en el rastro, e2e de facturas y listas en verde. Queda para otro PR: el aviso HEIC en las fotos de recetas y materias primas;
     - después de publicar, Soy repite e05 y e08 en staging (prueba 3);
  4. A4 y A5: pantalla sin permiso, rol con vencimiento y bloqueo de la sesión: **PR #132**, rama `feat/sin-permiso-y-sesion` (ADR-0084);
     - A4: «No tenés acceso a **Pagos**. Necesitás el permiso **Ver pagos**. Pedíselo a tu jefe» en las 81 pantallas (`lib/auth/menu-access.ts`, `/sin-permiso`); en la ficha de la persona, el rol «Para siempre | Hasta una fecha», con «Vence pronto» a 7 días;
     - A5, decisión de Joaco (2026-12-09): la sesión **no se cierra**; a las **8 horas sin uso** se bloquea y se desbloquea **solo con la contraseña, sin el código** (`/bloqueada`). «Salir» sí pide los dos al volver. Riesgos aceptados en el ADR;
     - pgTAP 411 (17), Vitest y Playwright `sin-permiso-y-sesion.spec.ts` en verde; revisores de base, seguridad (el desbloqueo roto, corregido) y pantalla, sin graves abiertos;
     - la pgTAP 432 (rendimiento de alarmas de la carta) falla en esta máquina también sin los cambios: a mirar en GitHub;
  5. y 6. S1 a S6 y P1 a P5;
     - S1 a S6 (ADR-0085), en su PR: títulos de 28 px (pantalla) y 20 px (tarjeta); paneles y ventanas con datos al doble de ancho; tablas con su propio scroll; selector de local más ancho y sin «Aplicado» a la vista; búsqueda por el código del proveedor; motivos con letras reales en todo el sistema (la base lo controla en `set_change_context`, y las pantallas usan la misma regla) y «Comentar» en las aprobaciones, que avisa solo a quien pidió (decisión de Joaco);
     - pruebas: pgTAP 470 y 17 pgTAP viejas con motivos reales; Vitest 748; e2e `todo-el-sistema.spec.ts` y las de pantallas sin scroll en verde. La pgTAP 432 falla en esta máquina, también sin el cambio;
     - quedan las validaciones de servidor con «al menos 3 letras» (Compras, listas, sin mapear): dejan pasar un motivo corto y lo frena la base con el mensaje nuevo;
     - P1 a P4 (rama `feat/panel-de-control`, ADR-0061 actualizado): solapas en el Panel, un solo nombre para la configuración del catálogo, «Ver en Google Maps» (Georef respondía 521), teléfonos con +54 al guardar y el dígito del CUIT también en el navegador. De P4 quedan la IA (C1) y el padrón de ARCA (Imanol);
     - P5 (correo de cada local, con Vault, ADR-0086): **PR 7**, rama `feat/correo-por-local` (sale de `feat/panel-de-control`);
       - cuentas en `org.mail_accounts` con la contraseña en Vault; un correo principal del grupo; las administran el Superadministrador y Dirección (permiso nuevo `org.mail_accounts`); el correo del local lo elige quien edita el local;
       - `dispatch-messages` manda por la cuenta de cada mensaje; `mail-check` (nueva) prueba la conexión sin mandar;
       - pantallas: solapa «Correos» del Panel y «Correo de salida» en la ficha del local (aparte del guardado de la ficha, por el PR 5);
       - probado: envío real contra Mailpit desde la cuenta cargada, pgTAP 480 (33) y completa, Vitest, Playwright `correos.spec.ts` y las del Panel;
       - guía de Soy: `docs/guias/correo-de-salida-soy.md`. Al publicar: Soy carga el principal y después se borran los secretos `SMTP_*`; publicar `mail-check`;
  - **Para un PR aparte (decisión de Joaco del 2026-12-09):** los rubros de Recetas, al panel fijo de la izquierda (criterio 7 de Soy). Hoy son tarjetas: 15 rubros ocupan 3 filas y, para que la tabla no quede en 0 px, el PR 5 le dio un mínimo de 24 rem, así que el listado puede necesitar scroll de página;
  6. y 8. M1 a M10 (M10 empieza por evaluar el recetario: pedírselo a Soy);
  7. C2 a C7 y PC1 a PC3 (incluye cambiar «deriva» por «suba del costo» en el aviso por factura);
  8. C1, facturas con IA: primero el ADR y la charla con Imanol;
  - en paralelo, A6 (TapTapChef); la sección 8 (lo del 2/12) se verifica en staging y se suma al PR que corresponda.
- **PR 1, hecho:**
  - `thresholdState` (`lib/metrics.ts`) y `policy` en `Metric`/`Kpi`;
  - migración `20261230120000_menu_alerts_red_out_of_policy.sql`: las alarmas de la carta que pasan su límite, rojas;
  - Platos en rojo («Perdió margen» y food cost teórico) y con tooltips;
  - «N alarmas críticas de la carta» en «Requiere atención» del Inicio, con su propio enlace a las alarmas; lo cuenta la base (`menu.critical_alert_count`, con la RLS de las alarmas);
  - migración `20261230130000_menu_alerts_sales_recipients.sql`: las alarmas de ventas (la fuga por descuentos, ahora roja) avisan en la campana solo a quien tiene `sales.view` (hallazgo medio de la auditoría de seguridad);
  - «Deriva» pasa a «Suba del costo» en la planilla, en Configuración y en la guía de Soy de la Fase 4;
  - pgTAP 434 y 461 actualizadas a la regla nueva, con el paso de amarilla a roja y el aviso sin `sales.view`; 050 con la función nueva; Vitest `threshold.test.ts`.
  - Pruebas: Vitest 813, pgTAP 4698 (la 432 en verde en la corrida completa), Playwright completa 414 bien y 4 fallas por tiempo que pasaron solas. Revisores de base, seguridad y pantalla sin graves; los medios, corregidos. Capturas en las 4 pantallas y en el celular, con quien edita y quien solo lee.
  - Staging: no hace falta otro plato; el Tagliatelle y el Peceto ya pasan su parámetro y quedan en rojo con la migración.
  - Quedan para otro PR: el tooltip no abre con un toque en el celular.
- **PR 1b, hecho (decisiones de Joaco del 2026-12-08, ADR-0083):**
  - migración `20261231120000_menu_warn_bands.sql`: 4 columnas «Atención desde» en `menu.pricing_policies` (food cost, contribución, suba del costo y diferencia entre canales), con su control de rango y de lado (la banda va antes del límite); `menu.band_severity`, gemela de `thresholdState`;
  - un plato dentro de la banda abre una alarma **amarilla, sin campana**: va a la bandeja y al mail de las 8:00 («Para mirar»); al pasar el límite, roja y con campana;
  - una alarma pospuesta que pasa a roja **no avisa** en la campana;
  - Configuración: el «Atención desde» va debajo de cada límite, en la misma celda (cuatro columnas más no entraban en 1440), opcional y validado en el navegador y en la base;
  - Platos: estado «Cerca del límite», el indicador «Fuera de política» en Atención si hay platos cerca, y los tooltips con la banda; la ficha del plato usa `thresholdState` en vez de comparar a mano;
  - staging: `supabase/staging/demo-menu-bands.sql` (lo incluye `demo-menu.sql`) carga bandas al grupo y a 4 rubros; en el ensayo sin seed dejó 7 alarmas amarillas y el Fettuccine pomodoro «Cerca del límite»;
  - una roja pospuesta suena cuando vence la posposición (si no, nunca sonaba: hallazgo medio de la revisión de base); `evaluate_alerts` recreada en la misma migración;
  - Platos: «Fuera de política» se pone en Atención solo por food cost o contribución cerca del límite; la suba del costo cerca de su máximo va a «Perdieron margen por costo»;
  - Configuración en 1440 y 1600: el «desde» se muestra como «≥»/«≤» (la palabra cortaba la última columna); desde 1700, la palabra. Una banda del lado equivocado marca su casilla y dice qué límite falló;
  - pruebas: pgTAP 437 nueva (21: también la roja al vencer, la auditoría con motivo y el rango), Vitest `threshold` y `menu`, Playwright del Controller cargando la banda y la tabla de políticas sin cortarse a lo ancho en las 4 pantallas;
  - corridas (2026-12-08): pgTAP 437, 434, 461, 433 y 050 en verde; la 432 entre 306 y 624 ms en esta máquina (la versión vieja, entre 295 y 723 en la misma base); Playwright de Precios y Carta y del Inicio, 30 bien y 1 falla del inicio de sesión en el celular (el login tardó más de 5 s; sola pasó); revisores de base, seguridad y pantalla sin graves, medios corregidos;
  - quedan menores para después: el orden «Cerca del límite» contra «Costo desactualizado», un filtro «cerca del límite» en Platos, el «Atención desde» del grupo (hoy solo por rubro) y `band_severity` sin validar la dirección;
  - Pendiente: la prueba 2 de Soy (sus datos reales disfrazados): pedírselos.
- **Riesgo anotado:** la pgTAP 432 (control de alarmas sin cambios < 300 ms) dio 343 ms en la corrida completa y 257 a 259 ms sola, en esta máquina con poca memoria. Está cerca del límite. Con el 1b dio entre 300 y 540 ms, igual que la versión anterior medida en la misma base y a la misma hora: es ruido de la máquina, no el cambio.
- **PR 2 (A1), hecho:** `supabase/staging/demo-purchasing-more.sql`, que incluye `demo-purchasing.sql` y corre también con la Fase 3 ya cargada (el caso de staging):
  - órdenes en borrador, pendiente de aprobación, con novedad y cancelada; facturas cargada, cancelada, observada, X, nota a mano y pagada; orden de pago con 3 medios, e-cheq, tarjeta, pago con código y un pago anulado;
  - para Dirección (Soy), dos aprobaciones pedidas por otros: el aceite un 30 % más caro (con la firma de la Controller) y la Distribuidora sin aprobación de OC; la Distribuidora pasa a requerir aprobación;
  - ensayado en una copia sin seed: desde cero, sobre las Fases 3 y 4 de `main` ya cargadas, dos veces seguidas y con DRY_RUN; la bandeja de Dirección muestra los 2 pedidos (y la carta de la Fase 4) que puede decidir;
  - guía: «Compras completa (A1)» en `docs/guias/prueba-fase-3-soy.md`, con las tareas de Soy (las dos aprobaciones e imprimir la orden de pago, punto 14 de lo del 2/12);
  - para cargarlo en staging, Joaco corre «Publicar en staging» con «Cargar compras, facturas y pagos de prueba» tildada, después de fusionar.
- **TapTapChef (A6), 2026-12-08:**
  - Joaco probó la clave (tienda `ragu`, autorizada) y la cargó, junto con `SYNC_SECRET`, en los secretos de Edge Functions del proyecto de producción;
  - **producción no está publicada:** no tiene funciones ni existe un proceso de publicación (solo `deploy-staging.yml`), y Supabase la había pausado (plan gratis);
  - Vault (`sales_sync_secret`, `sales_sync_url` → `/functions/v1/sync-sales`) queda para cuando se publique;
  - decidir con Soy e Imanol el plan de Supabase y el proceso de publicación con aprobación de Soy.
- **Sección 9, respuestas pendientes de Joaco:** si el SMTP y Vault de ADR-0072 están cargados en staging, y la fecha para A1.

## Fase 4: precios y carta (Módulo 3, órbita Rentabilidad)

- **Pedido de Soy (2026-11-23, documentos fusionados en el PR #112):**
  - el documento original: `docs/fases/fase-4-precios-y-carta.md`;
  - la API de TapTapChef;
  - los 9 prompts con sus decisiones y las 10 mejoras: `docs/prompts/2026-11-23-precios-y-carta-modulo-3.md`. **Manda este archivo**;
  - el boceto aprobado.
- **Prompt 0 (rama `docs/plan-fase-4-precios-y-carta`):** el plan está en `docs/fases/fase-4-plan.md` y la decisión de alcance en ADR-0073. Joaco aprobó el índice y el plan el 2026-12-01, y aceptó las recomendaciones de P1 a P12.
- **Orden de los PRs:**
  - **Etapa 4.1** (sin ventas):
    1. base de carta y precios, y el motor;
    2. Platos, ficha del plato y Configuración;
    3. Inicio, alarmas, aviso de la factura e informe semanal;
    4. prueba para Soy en staging.
  - **Etapa 4.2:** 5. TapTapChef y mapeo; 6. matriz, alarmas con ventas e informe mensual.
  - **Etapa 4.3:** 7. cartas versionadas; 8. simulador, decisiones y objetivos.
- **Pendiente:**
  - **Prompt 6 (ADR-0080): matriz de ingeniería de menú, alarmas con ventas e informe mensual, PR #127 abierto, esperando GitHub para fusionar.**
    - **decisiones de Joaco (2026-12-05):**
      - un solo PR;
      - disponible = días en carta (afuera si no llega al 80 %); un rubro con menos de 30 unidades queda «Pocos datos»; los dos, en Configuración;
      - los descuentos del ticket se reparten entre sus platos;
      - CM_CUBIERTO_BAJO es un aviso aparte (campana y mail semanal a Dirección; solo con los datos del mes cargados);
    - **hecho:**
      - migraciones `20261229110000_menu_matrix_kinds.sql` y `20261229120000_menu_matrix.sql`: 4 tablas, la matriz guardada con versiones (`menu.compute_matrix`, trabajo `grupo-lf-carta-matriz` a las 9:30 UTC), las lecturas (`menu.matrix`, `matrix_compare`, `sales_kpis`, `item_sales_summary`), 4 alarmas con ventas en `menu.alert_findings`, el aviso del cubierto (lunes) y el informe mensual (día 2);
      - la pestaña Matriz, la franja «Ventas de {mes}» del Inicio, «Cómo se vende» en la ficha y «Metodología de la matriz» en Configuración;
      - el seed suma dos meses de ventas de Pastas Centro (las 4 clases, un Perro estratégico, uno en gracia, PedidosYa con pocos datos y una fuga por descuentos). Las pgTAP 434, 440 y 441 arrancan sin esa historia;
      - staging: dos meses de historia en `demo-sales.sql`, ensayada en una copia sin seed (los 4 cuadrantes en el mes cerrado), y la etapa 4.2 en la guía de Soy;
      - pruebas: pgTAP 460, 461 y 462 (80 platos y 22.772 renglones: el cálculo en 374 ms, las lecturas en menos de 300 ms), Vitest `matrix.test.ts` y Playwright `matriz.spec.ts`;
    - **después de fusionar (Joaco, en staging):** «Crear el superadministrador de prueba» y «Cargar platos y precios de prueba».
  - **Prompt 7 (ADR-0078): fusionado (#124, 2026-12-04), con GitHub Actions en verde.** Se adelantó porque el 5B y el 6 esperaban la estructura de TapTapChef.
    - **después de fusionar (Joaco, en staging):** «Crear el superadministrador de prueba» (permiso `menu.publish_menus`) y «Cargar platos y precios de prueba»;
    - **decisiones de Joaco (2026-12-04):**
      - aprobación en un paso: Dirección General aprueba y queda publicada (nunca la suya);
      - se congelan precio, nombre, descripción y alérgenos al publicar, con el aviso «Hay precios nuevos»;
      - el horario sale de una lista del catálogo;
      - se imprime con el navegador y el impacto es sin mix de ventas;
    - **hecho:**
      - migraciones `20261227110000_menu_cards_kinds.sql` (aviso `menu_published`) y `20261227120000_menu_cards.sql` (4 tablas, permiso `menu.publish_menus`, workflow `menu.publish_menu`, funciones de escritura y lectura);
      - la pestaña Cartas (listado, alta en modal, ficha sin scroll, carta para imprimir), la tarjeta «Horarios de carta» en Configuración y la carta en Aprobaciones;
      - el seed suma la «Carta de salón» publicada de Pastas y la «Carta de mediodía» de Centro en borrador (las arma la Controller; el Director de Marca no hace nada en el seed, por las pruebas del Historial);
      - staging: `supabase/staging/demo-menu-cards.sql`, incluido por `demo-menu.sql` (también cuando la prueba ya estaba cargada), y la guía de Soy;
      - velocidad: los alérgenos del borrador en una sola consulta (`menu.versions_allergens`, igual a `recipes.version_allergens` en las 20 recetas del seed): la ficha pasó de 3 s a 83 ms;
    - **revisiones** (`db-reviewer`, `security-auditor`, `ui-reviewer`), corregido todo lo grave y medio:
      - alérgenos de combos (suma de sus partes; sin receta publicada, «sin verificar»);
      - el congelado no depende de lo que ve quien aprueba;
      - no aprueba quien armó o cambió el borrador;
      - en revisión no se toca ni desde la base;
      - los platos dados de baja o que el local dejó de vender no pasan a la versión nueva ni se publican;
      - secciones de una lista;
      - el aviso de publicación va a quien ve la carta en el local donde vale;
      - la carta impresa sin avisos internos;
      - el contraste de las filas pastel;
      - «Mandar a aprobar» frena con cambios sin guardar;
      - el desplegable de platos agrega con botón;
      - indicadores sin estado falso (sin la tarjeta Impacto, que los repetía);
      - el código no se reutiliza;
    - **pruebas:**
      - pgTAP 450 (53), 451 (32) y 452 (18, las reglas de las revisiones); 050 y 430 actualizadas; toda la pgTAP en verde (96 archivos, 4520);
      - Vitest `menus.test.ts`;
      - Playwright `cartas.spec.ts` en verde (sin scroll en las 4 medidas, con quien edita y con quien lee; axe con una fila quitada);
      - corrida completa en local (2026-12-04, 2,5 h con la base reiniciada a mitad): 381 en verde y 27 caídas por tiempo, casi todas en el login; repetidas, quedan 2 fuera de las cartas (`respuestas` del último acceso en el celular y `listas-de-precios`), que vuelven a pasarse de tiempo en esta máquina: las juzga GitHub Actions;
    - **para decidir con Joaco** (ADR-0078):
      - descartar un borrador y dar de baja una carta (hoy no hay forma);
      - si se excluye de aprobar también a quien cambió la ficha de un plato mientras la carta esperaba;
      - qué se imprime con alérgenos sin verificar (hoy «Consultá los alérgenos con el personal»).
  - **Prompt 5B:** ya está la estructura real de las 6 tablas (consulta de Joaco del 2026-12-04, solo nombres y tipos: [fase-4-taptapchef-estructura.md](fases/fase-4-taptapchef-estructura.md)).
    - la clave y la tienda `ragu` funcionan; los campos de `tickets` que usa la 5A están todos;
    - tiendas de la clave (Joaco, 2026-12-04): `ragu` = Ragú Bodegón, `italica` = Trattoria Padella y `nonos` = Casa Nonnos. Se cargan en producción, en Precios y Carta → Ventas, en el local de cada marca;
    - **límite de la clave (TapTapChef, 2026-12-04):** `ratelimitSecs: 10` y `ratelimitDia: 50`. La 5A no tiene tope diario y con 3 locales hace 57 por día (27 de noche y 30 de día cada 4 h): la 5B suma un tope diario en la cola (primero la noche) y menos consultas de día;
    - **falta (Joaco):** qué es `price2` en `productosweb` y, de TapTapChef, a qué hora se reinician las 50, si una consulta rechazada cuenta y si son por clave o por local;
    - **plan aprobado por Joaco (2026-12-04), ADR-0079, rama `feat/ventas-mapeo`:**
      - decisiones: MAPEO_FALTANTE es un aviso aparte (campana y un mail por día al Gerente); solo de noche por defecto; la cobertura es la quinta tarjeta del Inicio;
      - hecho: migraciones `20261228110000_sales_mapping_kinds.sql` y `20261228120000_sales_mapping.sql` (5 tablas, permiso `sales.map_items`, tope de 50 en 24 h con prioridad, noche de 5 consultas por local, notas de crédito, control de turnos, mapeo, cobertura, aviso diario y cambio de nombre); el panel «Sin mapear en TapTapChef» en Platos, la quinta tarjeta, la línea de TapTapChef en la ficha y el uso del tope en Ventas; el seed y `supabase/staging/demo-sales.sql` (incluido por `demo-menu.sql`); la fuente «archivo» con la estructura real;
      - **revisiones** (`db-reviewer`, `security-auditor`, `ui-reviewer`), corregido todo lo grave y medio:
        - las pruebas de ventas arrancan sin las ventas del seed (se sacan dentro de su transacción);
        - la reserva de la noche crece con los locales (5 por local más 5; nunca menos de 10);
        - un rechazo por límite espera 15 minutos;
        - moneda en los importes importados, y un renglón se anula una sola vez;
        - el motivo de los mapeos del seed y de staging;
        - el celular no confirma mapeos (no tiene dónde guardarlos);
        - el panel «Sin mapear» cuenta el total aunque traiga los 200 que más vendieron;
        - «Sin tope» no se ve en verde, y controles de 36 px;
        - los menores que quedan están en el ADR;
      - pruebas: pgTAP 442 (50) y 443 (47), 440, 441 y 050 actualizadas; toda la pgTAP en verde (98 archivos, 4618); Vitest; Playwright `mapeo.spec.ts` y `ventas.spec.ts`; velocidad con un mes de ventas: cobertura 48 ms, «Sin mapear» 124 ms, Inicio 40 ms;
      - **después de fusionar (Joaco, en staging):** «Crear el superadministrador de prueba» (permiso `sales.map_items`) y «Cargar platos y precios de prueba» (ahora suma las ventas);
    - el Prompt 6 (matriz) va después: lee los rubros bloqueados de `sales.coverage`.
  - **Prompt 5A (ADR-0077): fusionado (#123, 2026-12-03).**
    - **para 5B (Joaco):** la estructura, el límite y las tiendas ya están (arriba);
    - **después de fusionar:**
      - volver a correr «Crear el superadministrador de prueba» en staging (permisos `sales.view` y `sales.manage_stores`);
      - Soy elige una `sales_sync_secret` distinta en cada ambiente y distinta de `dispatch_secret`, y la carga en Vault con `sales_sync_url`;
      - Soy carga `SYNC_SECRET` en la función y, solo en producción, `TAPTAPCHEF_API_SECRET`.
  - **Prompt 4 (rama `feat/prueba-carta-soy`): fusionado (#122, 2026-12-03, con las 7 pruebas en verde en GitHub).**
    - **retomado el 2026-12-03:** el script con el corte por cola ocupada, ensayado de nuevo en la copia de staging (ensayo y carga real en verde); las 19 de Playwright repetidas pasaron (la de admin, sola: con la del celular antes encuentra el pedido ya hecho);
    - **corrido:** pgTAP completo en verde (91 archivos, 4288), Vitest 741 de 742 (`sync-repo` por tiempo, sola pasa), lint, tipos y formato; Playwright 376 en verde y las otras 19 al repetirlas;
    - **revisiones:** seguridad apta y base sin graves. Atendido: el comentario de las colas y el corte por la cola ocupada. Queda para después: `items_for_recipes` recorre todos los platos (medir antes de crecer) y más casos pgTAP (variante, combo, dos niveles de preparación). `\o :'files_out'` con comillas no funciona en psql: queda sin comillas (la ruta la fija el workflow);
    - **hecho:** `supabase/staging/demo-menu.sql` (canal PedidosYa, datos de Centro, políticas de los 4 rubros de plato, 9 platos, precios de marca, uno de PedidosYa y una excepción de Centro, y una factura del Frigorífico que sube el osobuco 35 %); las opciones «Cargar platos y precios de prueba» y «solo ensayar» en «Publicar en staging», con su propio paso de fotos; la guía `docs/guias/prueba-fase-4-soy.md`, con las cuentas a mano;
    - **corrección del Prompt 3:** `20261225120000_menu_alerts_sub_recipes.sql`: las alarmas y el aviso de la factura no veían el plato que lleva una preparación (el osobuco del ragú) hasta el control de la noche. pgTAP 435 suma el caso (falla con la función vieja);
    - **corrección de la Fase 3:** en `demo-purchasing.sql`, el alias «r» pisaba la variable del recorrido y la guarda del CBU fallaba al volver a correr el script;
    - **ensayo en una copia local de staging** (sin seed: `demo-data`, rubros, `demo-recipes` con las fechas 13 días antes, como en staging, y `demo-purchasing`): «solo ensayar» no deja nada; la carga deja 5 alarmas en Centro y un aviso de factura a Dirección; volver a correr no cambia nada; sin la Fase 3 frena con su mensaje. La pantalla, con el superadmin de prueba, muestra los números de la guía sin scroll en 1440 × 900 y 1715 × 843, y las 3 tareas funcionan (repreciar, aprobar con Dirección y que se cierre la alarma, posponer);
    - **después de fusionar (lo lanza Joaco):** «Publicar en staging» con «Cargar platos y precios de prueba» y «solo ensayar»; después sin ensayar; después «Crear el superadministrador de prueba» (permiso `menu.manage_alerts`). Comparar las tablas del paso con la guía y pasarle el recorrido a Soy.
  - **Prompt 3 (rama `feat/carta-inicio-y-alarmas`, ADR-0076): fusionado (#120, 2026-12-02, con las 6 pruebas obligatorias en verde en GitHub).**
    - **decisiones de Joaco (2026-12-02):** plata por plato vendido (sin $ por mes hasta tener ventas); control cada noche y con cada cambio, campana en el momento y mail a las 8:00 con tope de 5 rojas; Dirección = Dirección General + Director de Marca; «Diferencia máxima entre canales» en la política;
    - **hecho:** migraciones `20261224110000_menu_alert_kinds.sql` y `20261224120000_menu_alerts.sql` (alarmas, cola de reevaluación, aviso por factura, mails de la carta en el despacho de ADR-0072, informe semanal de los lunes, permiso `menu.manage_alerts`); el Inicio del módulo; la pestaña Alarmas con «Gestionar»; Platos filtrada desde el aviso (`?factura=`); la columna nueva en Configuración;
    - **pruebas:** pgTAP 434, 435 y 436 (y 432 con el control de alarmas; la 382 cuenta la factura 4568 que suma el seed para el aviso en Pastas Centro), Vitest `menu.test.ts`, Playwright `precios-y-carta-inicio.spec.ts`;
    - **revisiones de base, seguridad y diseño:** corregidas; el aviso de la factura pasa a ser de un solo local; quien pospone o cierra una alarma que no es suya avisa a quienes actúan (decisión de Joaco);
    - **corrido en local:** pgTAP completo (91 archivos, 4286), lint, tipos, formato, Vitest (738 de 739: `sync-repo` falla por tiempo con todo en paralelo y pasa sola) y Playwright completo (387; las 8 que fallaron por carga o arranque en frío pasaron al repetirlas); capturas de Inicio, Alarmas y Configuración en `docs/capturas/precios-y-carta/`;
    - **queda para después:** la fecha de los datos en el encabezado; paginar las alarmas en el celular; ocultar montos dentro de los textos de la historia de auditoría a quien no ve costos; más pruebas de la cola;
    - **después de fusionar (pendiente, lo lanza Joaco):** volver a correr el superadmin de prueba en staging (permiso nuevo `menu.manage_alerts`);
    - **para Soy:** lista de cambios en `docs/modulos/36-precios-y-carta-alarmas-lista-de-cambios.md`; cargar la «Diferencia máxima entre canales» en Configuración.
  - **Prompt 2 (rama `feat/carta-pantallas`, ADR-0075): fusionado (#119, 2026-12-02).**
    - **hecho:** migración `20261223120000_menu_screens.sql` (volver al precio de la marca, canal en uso, sin TACC, lecturas y escrituras de pantalla); las pestañas Platos (repreciación en planilla) y Configuración; la ficha del plato; el alta en modal; el lote en Aprobaciones; «Precio y margen» en la ficha de receta; «Datos del mes» en la ficha del local;
    - **pruebas:** pgTAP 433, Vitest `menu.test.ts` y Playwright `precios-y-carta.spec.ts`;
    - **revisiones de base, seguridad y diseño:** corregidas en `20261223120100_menu_screens_fixes.sql` y en las pantallas;
    - **corrido en local:** pgTAP completo (88 archivos, 4208), Vitest (734), lint, tipos, formato y el Playwright del módulo (8 pruebas, sin scroll en las 4 medidas y sin desborde a lo ancho de la tabla); capturas en `docs/capturas/precios-y-carta/`;
    - **después de fusionar:** marcar «Cereales con gluten» como gluten en staging y producción (hoy solo lo hace el seed); volver a correr el superadmin de prueba en staging, por las dudas (no hay permisos nuevos);
  - **Prompt 1 (rama `feat/carta-base`, ADR-0074): fusionado (#114).**
    - **hecho:** migración `20261222120000_menu_base.sql`, motor de márgenes, aprobación en lote, seed y pgTAP 430, 431 y 432;
    - **rendimiento:** 80 platos en 167 ms;
    - **revisiones de base y seguridad:** corregidas en `20261222120100`; queda para decidir cómo vuelve un local al precio de la marca (ADR-0074);
    - **pruebas:** pgTAP completo (87 archivos, 4175), Vitest (724), lint, tipos y formato;
    - **después de fusionar:** volver a correr el superadmin de prueba en staging.
  - **Joaco:** pedirle a TapTapChef la credencial, el rate limit y el ID de tienda de cada local, y hacer la consulta de prueba antes del Prompt 5 (solo nombres y tipos de campos);
  - **Soy:** cargar en Configuración el IIBB, las comisiones, los canales y el redondeo, después de su prueba en staging.

## Correcciones de Compras, PR E (pedido de la lista nueva por mail y por WhatsApp, ADR-0072): fusionado (#111, 2026-12-01)

- **Decisiones de Joaco:** el mail sale del Gmail de la empresa (SMTP con contraseña de aplicación). Solo sale el pedido de lista; las OC y OP siguen en cola.
- **Hecho:**
  - migraciones `20261221120000` (cola, despacho, disparador con `pg_net` + Vault + `pg_cron` cada 10 minutos) y `20261221120100` (correcciones de las revisiones);
  - la función `dispatch-messages` (`nodemailer`, tecnología nueva);
  - «Pedir por WhatsApp» en la ficha del proveedor y en la de la lista vencida, con el estado del mail en la de la lista.
- **Pruebas:**
  - pgTAP completo (84 archivos, 4083), con la 424 (22) y la 425 (25);
  - Vitest (713);
  - Playwright de pedido, proveedores y listas en verde con `next start`;
  - envío completo contra Mailpit: 2 mails enviados y auditados como `edge_function` con la clave de servidor.
- **Arreglado de paso:** la 391 fallaba el 1 y el 2 de cada mes (el seed emite las facturas ayer). La 000 ahora admite `service_role` en `purchasing`, a propósito.
- **Revisiones:** base, seguridad y diseño. Los hallazgos están corregidos y se anotaron dos riesgos aceptados en ADR-0072:
  - los permisos de `pg_net`, que la plataforma da y una migración no puede quitar;
  - el texto de un proveedor dentro del mail.
- **Falta:**
  - que Soy cree la contraseña de aplicación y cargue los secretos y Vault en staging, con los pasos en ADR-0072 y `docs/modulos/33`. Hasta entonces los pedidos quedan «en cola».
- **Para Soy:** `docs/modulos/33-pedido-de-lista-lista-de-cambios.md`.

## Correcciones de Compras, PR D (listas de precios: importar, controles, versiones, ADR-0071): fusionado (#110, 2026-12-01)

- **Decisiones de Joaco:** se parte en D y E; el mail será Gmail (SMTP de Google) y solo saldrá el pedido de lista (las OC y OP siguen en cola).
- **Hecho:** migraciones `20261220120000` y `20261220120100`; lectura de Excel, CSV y PDF (`pdfjs-dist`, tecnología nueva); planilla modelo; carga con pantalla dividida; ficha con versiones, Corregir y Anular.
- **Decisión de Joaco (revisión de seguridad):** lo que Compras elige a mano («Es…») entra a la cola de mapeo con la sugerencia y lo confirma el chef; recién ahí se recuerda.
- **Pruebas:** pgTAP completo (82 archivos, 4036, con la 423 de 50); Vitest (703); Playwright de listas, proveedores e importar en verde con `next start`.
- **Revisiones:** base, seguridad y diseño, sin graves abiertos (el grave de diseño, el error del renglón solo con color, corregido). Pendientes anotados en ADR-0071.
- **Fusionado** el 2026-12-01, con la suite de GitHub en verde.
- **Para Soy:** `docs/modulos/32-listas-de-precios-lista-de-cambios.md`.

## Correcciones de Compras, PR C (facturas y orden de pago, ADR-0070): fusionado (#109, 2026-11-27)

- **Decisiones de Joaco:** un solo PR; la orden de pago se numera por razón social; las cajas y cuentas las carga quien administra el grupo, en la ficha de la razón social; «Para dar conforme» son las observadas que la persona puede decidir y no cargó; cheques solo con sus datos en el pago, sin cartera.
- **Hecho:**
  - base: `org.legal_entity_accounts`, `purchasing.payment_orders`, `register_payment_order`, `void_payment_order`, el detalle y la lista, el CAE al controlar y los filtros `to_approve` y `overdue`;
  - pantallas: «Registrar pago» en dos columnas, la orden de pago imprimible, la pestaña «Órdenes de pago», el listado de facturas con los filtros nuevos, el alta corta sin CAE y la tarjeta «Cajas y cuentas»;
  - seed y staging con cajas y cuentas ficticias.
- **Revisiones:** las tres hechas. Dos graves corregidos (orden a nombre de otra razón social; anular suelto un medio de una orden) y los medios de base y diseño. Para decidir con Joaco: si gerente y auditor ven el CBU de las cuentas propias, el CBU en la auditoría y el prefijo de la numeración (ADR-0070).
- **Pruebas:** pgTAP completo en verde (81 archivos, 3986); Vitest (688), tipos, lint y formato en verde; Playwright de Compras (orden de pago, pagos, facturas, criterios y órdenes de compra) en verde con la base limpia, en local. La de órdenes de compra ahora elige su local en la dirección (tomaba el que guardó otra prueba).
- **Fusionado** (#109). Al pasar a staging, volver a correr `test-superadmin.sql` (lo lanza Joaco desde Actions).
- **Para Soy:** `docs/modulos/31-orden-de-pago-lista-de-cambios.md`.

## Correcciones de Compras, PR B (orden de compra en una pantalla, ADR-0069): fusionado (#108, 2026-11-26)

- **Decisiones de Joaco:**
  - el precio, el subtotal y el total, solo para quien ve listas de precios;
  - el pedido mínimo en la orden (ya existía en la condición de pago y se ve con su misma regla);
  - la aprobación sigue siendo por proveedor.
- **Base:** migración `20261219130000_order_one_screen`:
  - `order_catalog`: recientes de 60 días y precio de la lista vigente;
  - `order_supplier_info`;
  - `save_order_draft` solo con artículos del proveedor. La de antes pasó a ser `save_order_draft_internal`.

  pgTAP 420 (28). Se ajustaron la 340, la 370 y la 371 (las OC viejas con materia prima se siguen recibiendo) y la 050.

- **Pantalla:** `/compras/ordenes/nueva` en una pantalla:
  - en la computadora, tres columnas; en el celular, una, con la barra fija;
  - sin elegir el local antes;
  - la cantidad arranca en 0;
  - «Enviar orden».
- **Pruebas:** pgTAP completo (79), Vitest (673), `ordenes-de-compra` y `recepcion` (11) en local.
- **Revisiones:** seguridad apta; base (un grave: proveedor sin días de entrega) y diseño (7 medios), corregidos.
- **Suite en GitHub:** en verde (con la espera del desplegable del proveedor en el celular, que en GitHub medía antes de que estuviera).
- **Fusionado** (#108, 2026-11-26).
- **Para Soy:** `docs/modulos/30-orden-de-compra-lista-de-cambios.md`.

## Correcciones de Compras, PR A (criterios de Soy en todo Compras, ADR-0068): en curso (2026-11-26)

- **Plan aprobado por Joaco.** Decidió que el título baje a 20 px en todo el sistema y que la fecha sea un campo propio con el calendario del navegador, sin librerías nuevas.
- **Base:** migración `20261219120000_purchasing_group_counts`, con 5 conteos para el panel izquierdo. pgTAP 419 (36 pruebas) compara cada conteo con su lista para Compras, el gerente, la gerente de dos locales y el chef, con cada filtro, y nunca sin datos.
- **Pantallas:**
  - panel izquierdo en Órdenes, Facturas, Pagos, Listas y Proveedores;
  - `DateInput` y `FormDate` (dd/mm/aaaa) en los 22 campos de fecha de la app;
  - `FileUpload` en los 8 campos de archivo;
  - título de 20 px y acciones en fila;
  - ficha de la OC con 4 indicadores;
  - ficha de factura con los datos sin scroll;
  - nombres sin «…».
- **Pruebas:**
  - Vitest: `date-input`, `group-counts`, `order-indicators` y `no-native-inputs`;
  - Playwright: `compras-criterios.spec.ts`, con axe, sin scroll en los 4 tamaños con Compras y con el Auditor, y con Chrome en inglés para las fechas.
- **Revisiones:**
  - seguridad: apta;
  - base: medios corregidos (la prueba 419, reescrita);
  - diseño: el grave (`FormDate` sin etiqueta) y los medios, corregidos;
  - lo anotado está en el ADR.
- **Para Soy:** `docs/modulos/29-compras-criterios-lista-de-cambios.md`.
- **Falta:**
  - capturas en `docs/capturas/compras-criterios/`;
  - suite completa en GitHub;
  - el PR.

_Antes (2026-11-14): Soy aprobó la Fase 1 (ADR-0019). Joaco aprobó el plan de la Fase 2 (ADR-0020). Staging funciona. Fusionados: 2.1 A y 2.1 B (PR #19 y #20), configuración del catálogo (#21) y la base de recetas (#22). **Llegaron las respuestas de Soy a las decisiones de la Fase 2 (ADR-0024).** Fusionado el rediseño completo (PR #52). Fusionado Rubros (PR #53), el arreglo del CI más la sincronización al abrir (PR #54) y la matriz de permisos (PR #56). Fusionado medidas, mermas y rendimientos (PR #57) y los prompts de las fichas únicas (PR #58). Fusionado códigos automáticos y listados por rubro (PR #59) y la ficha única de receta (PR #60). Fusionada la ficha única de materia prima (PR #61, ADR-0043): están los 3 prompts de fichas únicas. Fusionados los prompts del Inicio (PR #63) y rubro con precios y producto de compra (PR #64, ADR-0044). Fusionados los prompts de las fichas sin scroll (PR #66). Fusionado el Inicio sin scroll (PR #65, ADR-0045; publicado en staging). Fusionada la ficha de materia prima sin scroll (PR #67, ADR-0046). Fusionada la ficha de receta sin scroll (PR #68, ADR-0047). Fusionados los prompts de Costos (PR #69). Fusionado Costos sin scroll y selector de local (PR #70, ADR-0048). **Próximo: el Módulo 2 «Facturas» (Fase 3, compras): documento de Soy, 7 prompts y 7 decisiones respondidas (2026-11-14).**_

## Tanda 2, PR D2 («Proponer precio» simple y subpantallas de la ficha): fusionado el 2026-11-26 (PR #105)

- **Rama `feat/proponer-precio`, ADR-0067, lista para Soy en `docs/modulos/28-proponer-precio-lista-de-cambios.md`, capturas en `docs/capturas/proponer-precio/`.** Plan aprobado por Joaco el 2026-11-25. Última entrega de la Tanda 2. Lo fusiona Joaco (o yo, si lo pide).
- **Base:** `20261218110000_price_preview.sql` (`costing.preview_price`, `costing.propose_price` partida en controles e importes que usan las dos, sin cambiar lo que guarda; `catalog.next_product_code`, código del producto automático, que también usa `purchasing.resolve_article` y ya no se traba en 100) y `20261218120000_price_not_nan.sql` (un precio `NaN` se rechaza). Sin tablas ni permisos nuevos.
- **Pantalla:** cinco datos y el resultado a la vista («Queda $ … por kg sin IVA: sube … %. Lo aprueba…»), el resto en «Más datos» con su resumen. «26.000» ahora son veintiséis mil (antes, $ 26). Mermas, rendimientos, ensayos y productos, con el mismo criterio.
- **Decisiones de Joaco (2026-11-25):** la alícuota, del último precio aprobado del producto (si no, 21 %); el origen arranca en «Carga manual»; se dice quién aprueba; el código del producto es automático.
- **Pruebas:** pgTAP 418 (67) y completo (3.859), Vitest (629), lint, tipos y formato en verde. Playwright de lo tocado (precios, costos, mermas, rendimientos y ficha de materia prima), versión final: 48 bien, 11 salteadas y 1 falla del ingreso en celular (tardó en pasar a la doble verificación), que solo no se repite (costos, 18 de 18). La suite completa la corre GitHub Actions.
- **Revisiones:** las tres. Base y seguridad, sin graves (compararon la propuesta vieja y la nueva en más de 5.000 casos, sin diferencias). Pantallas: 1 grave («26.000») y medios, corregidos; segunda pasada sin graves, sus medios corregidos. Lo no aplicado, anotado en el ADR.
- **Medido** sin scroll de página en 1440 × 900, 1600 × 900, 1715 × 843 y 1920 × 1080 con el panel abierto.
- **Sigue:** con el D2 fusionado se cierra la Tanda 2. Falta que Joaco corra `test-superadmin.sql` en staging.

## Tanda 2, PR D1 (rubros, materias primas en una pantalla y foto): fusionado el 2026-11-25 (PR #104, `bd562d9`), publicado en staging

- **Rama `feat/materias-primas-y-rubros`, ADR-0066, lista para Soy en `docs/modulos/27-rubros-y-materias-primas-lista-de-cambios.md`, capturas en `docs/capturas/rubros-y-materias-primas/`.** Plan aprobado por Joaco el 2026-11-25. Lo fusioné con su autorización; `main` en verde y publicado en staging.
- **Base:** `20261217110000_rubro_sheet.sql` (ícono y descripción del rubro, ficha que se guarda junta, «con precio al día») y `20261217120000_ingredient_media.sql` (foto de la materia prima). Sin permisos nuevos. Se quitan `recipes.rename_top_category` y `recipes.set_category_used_in_recipes`, que la ficha reemplaza.
- **Decisiones de Joaco (2026-11-25):** dos PR; la lista de Recetas no cambia; la foto la cambia quien edita la materia prima; el precio vigente en la lista y «Con precio al día», solo quien ve precios, según el local; en D2, la alícuota sale del último precio aprobado del producto (si no, 21 %) y el código de producto es automático.
- **Pruebas:** pgTAP completo (3.792) y Vitest (616) en verde; Playwright de lo tocado, sin fallas abiertas. La suite completa la corre GitHub Actions. Con 500 materias primas: 41, 30 y 45 ms.
- **Revisiones:** las tres. Base y seguridad, sin graves; pantallas, 2 graves (lo escrito se perdía al buscar u ordenar; con zoom la tabla quedaba en 0 px), corregidos, y segunda pasada sin graves. Todo corregido o anotado en el ADR.
- **Sigue:** D2 (`Proponer precio` con 5 datos y las subpantallas de la ficha), con su plan.

## Tanda 2, PR C (hacer varias recetas y fichas técnicas): fusionado por Joaco el 2026-11-25 (PR #103, `43b346e`), publicado en staging

- **Rama `feat/fichas-tecnicas`, ADR-0065, lista para Soy en `docs/modulos/26-fichas-tecnicas-lista-de-cambios.md`.** Plan aprobado por Joaco el 2026-11-24.
- **Por qué pedía densidad:** la planilla multiplicaba los gramos de cada línea, no su cantidad. La base no tenía el problema.
- **Base:** `20261216110000_recipe_cards.sql` (la ficha trae sector, partida y quién aprobó; se multiplica por recetas, con medidas prácticas). Sin tablas ni permisos nuevos.
- **Pantallas:** «Hacer varias recetas», las 4 fichas en `/recetas/[id]/fichas` (`/cocina` redirige), las columnas «Hacer» de la planilla y el punto crítico por paso.
- **Pruebas:** pgTAP 415 (51, en verde). Joaco pidió correr la suite completa en GitHub Actions (2026-11-25); en local, Playwright de escalado, fichas, recetas y subrecetas.
- **Revisiones:** las tres, sin graves; los medios, corregidos o anotados en el ADR.
- **Medido y con capturas** (`docs/capturas/fichas-tecnicas/`): sin scroll de página en los 4 tamaños; celular y papel, con una receta larga simulada (84 filas en 3 hojas, completa).
- **En el papel, el nombre y la versión van en todas las hojas** (pedido de Joaco, 2026-11-25).
- **Decisión de Joaco (2026-11-25):** en la ficha de Servicio, si la medida no da entera («0,42 taza»), el gramaje va en grande.
- **Trampa:** `next build` lanzado desde Bash en segundo plano falló con `0xc0000142` (Windows no abrió un proceso); desde PowerShell armó bien.

## Tanda 2, PR B (ficha de receta): fusionado el 2026-11-24 (PR #102)

- **Rama `feat/receta-planilla`, ADR-0064, lista para Soy en `docs/modulos/25-ficha-de-receta-lista-de-cambios.md`, capturas en `docs/capturas/receta-planilla/`.** Plan aprobado por Joaco el 2026-11-24.
- **Base:** migraciones `20261215110000` a `20261215140000`: aviso `ingredient_created`, permiso `catalog.create_ingredients`, medida práctica por línea, y sector, partida y equipo por id.
- **Decisiones de Joaco (2026-11-24):** el permiso nuevo es de Compras, Superadministrador y Chef Ejecutivo (la Directora de Marca lo tiene por la regla G2); la versión publicada queda congelada; la suite completa de Playwright de este PR la corre GitHub Actions (la máquina local no tenía memoria).
- **Publicado en staging el 2026-11-25. Falta** volver a correr `test-superadmin.sql` para que el superadmin de prueba vea el permiso nuevo (lo lanza Joaco).
- **Sigue:** PR C (`feat/fichas-tecnicas`): hacer varias recetas y las 4 fichas técnicas, con su plan.
- **Trampa:** después de fusionar el #101, la corrida de `main` falló porque el runner no pudo levantar un contenedor de Supabase («failed to set up container networking»). Se relanzó solo ese job y la publicación en staging salió.

## Tanda 2, PR A (Configuración del catálogo): fusionado el 2026-11-24 (PR #101)

- **Rama `feat/catalogo-listas`, ADR-0063, lista para Soy en `docs/modulos/24-catalogo-listas-lista-de-cambios.md`, capturas en `docs/capturas/catalogo-listas/`.** Plan aprobado por Joaco el 2026-11-24.
- **Base:** migraciones `20261214120000` (4 listas de la cocina), `20261214130000` (el texto de las recetas pasa a las listas, sin tocar lo que no es borrador) y `20261214140000` (leer y guardar las 8 listas).
- **Pantalla:** las 8 listas a la izquierda y la elegida en una tabla que se edita en el lugar. En el celular, de consulta.
- **Pruebas:** pgTAP 411 (111) y 412 (41); pgTAP completo, 3.500; Vitest, 575; `configuracion-catalogo.spec.ts` rehecha, y ajustadas `mermas` y `recetas`.
  - Corrida completa local (394): 325 bien, 67 salteadas y 2 fallas. Una, de la prueba nueva (medía antes de que se viera), corregida; la otra, `reportes.spec.ts` (tardó más de 5 s en pasar de página), no se repite en 5 intentos. Los dos archivos, en verde después.
- **Revisiones:** las tres, con los graves y los medios corregidos. Lo pendiente está anotado en el ADR.
- **Sigue:** PR B (`feat/receta-planilla`): planilla, medida práctica, sector, partida y equipo de lista, con su plan.

## Usuarios en una pantalla (cierra la Tanda 1): fusionado el 2026-11-24 (PR #100)

- **Rama `feat/usuarios-en-una-pantalla`, ADR-0062, lista para Soy en `docs/modulos/23-usuarios-lista-de-cambios.md`, capturas en `docs/capturas/usuarios/`. PR abierto; lo fusiona Joaco.**
- **Base:** migraciones `20261213110000` (eventos y aviso nuevos) y `20261213120000`: `core.save_user_sheet` (guardado en lote con sello), `core.user_sheet_state`, `core.close_user_sessions`, `core.cannot_place_user` y el control del nombre.
- **Pantallas:** ficha de persona, invitar en un modal, tablero y lista sin scroll; en Mi cuenta, los avisos de la propia cuenta (`account_changed`) y su número en el perfil.
- **Decisiones de Joaco (2026-11-24):** otro Superadministrador queda como está (no se edita sin Dirección). El puesto y el área no dan permisos: cambiarlos pide `users.manage` en todos los lugares de la persona, sin tener todos sus permisos. Darle `users.manage` a Dirección no resolvía nada (editaría solo a los Auditores).
- **Pruebas:** pgTAP 410 (87), Vitest `user-sheet` y `table-labels`, Playwright `usuarios.spec.ts`; ajustados `admin`, `fase1` y `respuestas`.
  - Corrida completa local: pgTAP y Vitest (560) en verde; Playwright 322 bien, 59 salteadas y 3 fallas. Dos eran de la prueba ajustada (no cerraba el modal antes de salir) y una, lentitud de la ficha de receta al volver de «Enviar a revisión» (el envío se guardó). Corregida la prueba, `respuestas.spec.ts` pasa entero (10 de 10); la suite completa no se repitió en local.
- **Revisiones:** `db-reviewer` (1 grave), `ui-reviewer` y `security-auditor` (dos pasadas, sin graves), corregidas.
- **Pendiente, chico:** el control del nombre en la invitación (Edge Function `invite-user`) y que las demás pantallas lean `?aviso=` con `own`.
- **Sigue:** la Tanda 2 (Base de conocimiento): 4 PR, cada uno con su plan.

## Para retomar (2026-11-22): correcciones del Módulo 1, Tanda 1 (Panel de control y Usuarios)

- **Pedido:** Soy mandó las correcciones del Módulo 1 en tandas (`docs/prompts/2026-11-22-correcciones-modulo-1.md`, bocetos en `docs/prompts/2026-11-22-boceto-*`). Los prompts se fusionaron en el PR #97. **Hasta terminar todas las tandas no se arranca un módulo nuevo.**
- **Plan de la Tanda 1, aprobado por Joaco el 2026-11-22:**
  - 3 PR al principio; después Joaco eligió juntar la base y las pantallas del Panel en uno;
  - Usuarios va aparte.
- **PR del Panel: PR #98, fusionado el 2026-11-22 con GitHub Actions en verde** (rama `feat/panel-y-usuarios-en-una-pantalla`, ADR-0061, lista para Soy en `docs/modulos/22-panel-de-control-lista-de-cambios.md`):
  - **Base:** migraciones `20261212120000` a `20261212160000`.
    - Códigos `NN-PALABRA` y `PALABRA-NNN`; nombre corto y zona.
    - «En apertura» con la columna `opening`; 7 obligatorios para abrir (la razón social es opcional).
    - Provincias, ubicación de Georef, razón social con los datos de ARCA, actividades, historial por local y constancia en PDF.
    - Guardado en lote de las dos fichas; cerrar y reabrir.
  - **Pantallas:**
    - `/configuracion` (tipo A, con mapa de Leaflet y OpenStreetMap);
    - ficha del local y alta en un modal;
    - ficha de razón social;
    - la ficha de marca es un panel lateral;
    - las direcciones viejas redirigen.
  - **Pruebas:**
    - pgTAP nuevas: 400, 401 y 402. Se ajustaron 030, 050, 210, 220, 239, 242 y 380: CUIT del seed válidos, firmas nuevas y conteos.
    - Vitest: `org-codes` y `org-sheet`.
    - Playwright: `panel-estructura.spec.ts` rehecho, con Georef de mentira (`tests/e2e/georef-stub.mjs`, segundo `webServer` en el 3190) y sin scroll en los 4 tamaños, con Superadministrador y con Dirección General.
  - **Revisiones:**
    - `db-reviewer`: 2 graves (el código se cambiaba pasando por vacío; dos marcas con la misma palabra) y 6 medios, corregidos.
    - `security-auditor`: 1 grave (HTML en el mapa) y 1 medio (datos de ARCA visibles para cualquiera con precios), corregidos.
    - `ui-reviewer`: sin graves; los 7 medios corregidos.
  - **Tecnología nueva:** `leaflet` 1.9.4, justificada en el ADR.
- **Decisiones de Joaco (2026-11-22):** los datos de ARCA de `org.legal_entities` no se restringen (los ve quien ve precios, como el nombre y el CUIT); la razón social es opcional para abrir un local.
- **Trampas de hoy:**
  - Docker Desktop se cayó en medio de las pruebas; al abrirlo, Edge Functions vuelve a quedar apagado (`docker start supabase_edge_runtime_grupo-lf`).
  - El build tarda unos 7 minutos y el `webServer` de Playwright espera 4: correr `npm run build` y `next start -p 3100` a mano (con `GEOREF_URL=http://127.0.0.1:3190` y el stub levantado) antes de Playwright.
- **Corrida completa local antes del PR:**
  - lint, tipos y Vitest (554) en verde; pgTAP (3261) en verde;
  - Playwright: 312 pasan y 4 fallaron, todas resueltas en el PR: `inicio.spec` (2), adaptada al Panel nuevo; `calidad.spec` (1), que elegía otro local mientras el `?local=` se aplicaba; `fase1.spec` (1), intermitente, pasa sola.
- **Sigue (sesión del 2026-11-22 cerrada acá):**
  1. **El PR de Usuarios**, que cierra la Tanda 1: ficha de persona en una pantalla, invitar en un modal, y el tablero y la lista sin scroll. Ya está en el plan aprobado (rama `feat/usuarios-en-una-pantalla`, ADR-0062).
     - Base: `core.close_user_sessions`, `core.save_user_sheet` (roles sensibles a aprobación) y los cambios de 30 días en `core.user_detail`.
     - Pruebas que se ajustan: `admin.spec`, `fase1.spec`, `respuestas.spec` y `cuenta.spec`.
  2. **La Tanda 2** (Base de conocimiento): 4 PR, cada uno con su plan (`docs/prompts/2026-11-22-correcciones-modulo-1.md`).
- **Pendiente para Joaco:** borrar en GitHub la rama `feat/panel-y-usuarios-en-una-pantalla` (ya fusionada).

## Para retomar (2026-11-19)

- **Prompt 6, pagos, cuenta corriente y tablero de compras** (rama `feat/pagos-y-tablero-de-compras`, ADR-0060, lista para Soy en `docs/modulos/21-pagos-y-tablero-lista-de-cambios.md`). **Terminado, con el PR abierto.**
  - **Base:** migraciones `20261211110000` a `20261211170000` (pagos, aplicaciones, saldo calculado, efectivo al recibir, avisos de vencimiento, cuenta corriente y lecturas del tablero). La 170000 corrige las revisiones: un solo orden de bloqueo (facturas y después el pago), un solo umbral de saldada (0,005), el orden de la cuenta corriente y la nota de crédito que deja saldo a favor sin pagos.
  - **Pantallas:** `/compras` (Tablero de compras, sin scroll en los 4 tamaños; el chef sin importes), `/compras/pagos` con «Registrar pago» y «Para confirmar», la cuenta corriente en la ficha del proveedor y «Saldo y pagos» en la ficha de la factura.
  - **Pruebas:** pgTAP 390 (61) y 391 (con el caso 34: el tablero en 16 a 18 ms con 500 facturas), Vitest del tablero y del reparto, Playwright `pagos.spec.ts` con axe. Suite completa en verde en local.
  - **Revisiones:** base y seguridad (apta) corregidas; diseño: el grave (menú con dos actuales) y los 7 medios corregidos. Anotado sin cambio: comparación entre locales, paginar «Para confirmar», «Ver los N» en pagos próximos y sin mapear.
- **Compuerta de la Fase 3:** antes de cargar proveedores reales, Soy prueba en staging con los datos de prueba los 3 pasos de la lista de cambios (pagar una factura en dos partes, el efectivo al recibir y el tablero como Compras y como chef). Recién con su visto bueno se cargan proveedores reales en producción.
- **Prueba de la Fase 3 para Soy en staging** (rama `feat/prueba-compras-soy`, pedido de Joaco del 2026-11-19): `supabase/staging/demo-purchasing.sql` y la opción «Cargar compras, facturas y pagos de prueba» de **Publicar en staging**. Guía y recorrido: `docs/guias/prueba-fase-3-soy.md`.
  - Se apoya en la prueba de la Fase 2: sus 3 proveedores ficticios y sus materias primas, en Demo Pastas Centro. Carga 5 listas, 8 OC, 7 recepciones, 6 facturas, una nota de crédito y 2 pagos, con las funciones de la app y la sesión de cada persona de prueba.
  - Deja las 3 tareas de la compuerta para Soy: pagar en dos partes, confirmar el efectivo y dar conforme la factura de ese efectivo.
  - Fotos: la imagen «FACTURA DE PRUEBA» (`supabase/staging/factura-de-prueba.jpg`). El script deja el registro vacío en Storage y el paso «Subir las fotos de prueba» lo reemplaza con la CLI (`storage rm` y `storage cp`, sin claves nuevas).
  - Ensayada en local imitando staging: sin código de local, sin razón social y sin Almacén. Las 3 tareas de Soy, probadas con la sesión de la Superadministradora.
  - **Falta:** que Joaco fusione y la lance (con la Fase 2 ya cargada).
- **Dependencias (#89):** en verde en GitHub. Falta fusionarlo (reemplaza a #79, #8, #4, #3 y #2, que se cierran).
- **Para Joaco:**
  - después de fusionar, volver a correr «Crear el superadministrador de prueba» en staging (Actions → Publicar en staging): el rol `superadmin_test` copia los permisos al correrse y no tiene los de pagos ni del tablero;
  - borrar en GitHub las ramas `feat/facturas-base`, `feat/facturas-pantallas`, `ci/playwright-en-paralelo`, `chore/dependencias` y `fix/facturas-pruebas-en-tandas`;
  - pedirle a Soy que active la protección de `main` (hoy no tiene ninguna).

## En curso, en paralelo: prueba de la Fase 2 para Soy en staging (rama `feat/prueba-fase-2-soy`)

- **Pedido:** Joaco, 2026-11-19: «con Soy queremos hacer una prueba: que inventes y cargues materias primas, recetas y costos, para que vea que todo funciona». Elegido: en staging, vía Actions, tamaño mediano.
- **Hecho:** `supabase/staging/demo-recipes.sql` y la opción «Cargar materias primas, precios y recetas de prueba» de **Publicar en staging**. Carga, con las funciones de la app y la sesión de cada persona de prueba, 3 proveedores ficticios, 28 materias primas, 54 precios aprobados (grupo y Demo Pastas Centro) y 13 recetas de Demo Pastas publicadas y asignadas. A propósito: los Ñoquis salen desactualizados y el Risotto incompleto. Guía y recorrido para Soy: `docs/guias/prueba-fase-2-soy.md`.
- **Pruebas:** ensayo en la base local con `DRY_RUN=1` (todo y rollback, sin dejar datos): los costos coinciden con las cuentas a mano de la guía; las guardas de «ya cargado» y de nombres repetidos frenan sin tocar nada. `staging-config.test.ts` suma 2 controles (25 en verde en ese archivo).
- **Revisiones:** `db-reviewer` y `security-auditor` sin hallazgos graves. Se aplicaron sus medios y menores: cada aprobación tiene que dar «aprobada» y lleva el motivo con el número de corrida; antes de confirmar, un control exige 28 materias primas, 54 precios, 13 recetas y el estado esperado de cada costo (si no, deshace todo; probado forzando un error); la salvia se ajusta al plazo de vencimiento del grupo; guardas de personas activas, locales y rubros por tabla; CUIT en el rango ficticio del seed.
- **PR #91 fusionado (2026-11-19).** La primera corrida en staging frenó en la guarda, sin cargar nada: «Faltan estos rubros activos en el grupo: MP-ALM». El arroz arborio estaba en Almacén, que existe en la base local por el seed pero no es un rubro de Soy. Pasa a MP-HAR (Harinas, cereales y legumbres). Ensayo local con Almacén desactivado, como en staging: carga todo y los costos no cambian.
- **PR #92 fusionado.** La segunda corrida llegó al final pero el control deshizo todo: las 13 recetas salían «incompletas» porque los locales de staging no tienen razón social (el seed la carga, `demo-data.sql` no) y el motor no sabe si el costo va con o sin IVA (`missing_legal_entity`). Arreglo (rama `fix/prueba-soy-razon-social`): si a un local de Demo Pastas le falta, la Superadministradora de prueba crea «Demo Pastas S.R.L. (ficticia)», responsable inscripta, y se la asigna. Ensayo local imitando staging (sin razón social y sin Almacén): carga todo con los números de la guía.
- **Falta:** fusionar el arreglo, volver a correr **Publicar en staging** con la opción tildada y el recorrido con Soy.

## Fusionado: Prompt 5B, pantallas de facturas (PR #88, 2026-11-19)

- **Pantallas:**
  - `/compras/facturas` (listado con pestañas y filtros);
  - «Nueva factura» (modal y página);
  - `/compras/facturas/[id]`: ficha sin scroll, con 4 indicadores, datos y pie, líneas con su control, «Todo junto» y barra de guardado;
  - «Facturas» en el grupo Compras del menú.
- **Origen del precio:** «Factura A 0003-00012345 · Proveedor» en la ficha de la materia prima y en el impacto de un precio.
- **Migraciones:**
  - `20261210120000_invoice_screens`: lecturas;
  - `20261210130000_invoice_texts`: la plata como se lee acá en los textos del control;
  - `20261210140000_invoice_screens_fixes`: correcciones de las revisiones.
- **Pruebas:**
  - pgTAP 382 (33) y ajustes en 050 y 380 (dos textos esperados, siguen exactos);
  - Vitest `invoice-screens.test.ts` (20);
  - Playwright `facturas.spec.ts` (4): el circuito completo (cancelar, cargar, ajustar, controlar, nota con foto, conforme del Controller y el precio en la materia prima), el listado, sin scroll en las 4 pantallas con quien edita y quien lee, y el celular.
- **Revisiones:**
  - `security-auditor`: apto;
  - `db-reviewer`: sin graves (se corrigió el medio);
  - `ui-reviewer`: un grave («Contra la lista» decía «igual» sin lista) y los medios, corregidos.
- **Capturas:** `docs/capturas/facturas/`.
- **Menú contraído (decisión de Joaco, 2026-11-18):** con «Facturas», el superadmin tiene 18 accesos y contraído se pasaba 27 px en 1715 × 843. Ahora, si no entran, los íconos van de 32 px (`collapsedFits`, ADR-0057 y design.md).
- **Suite completa (2026-11-18, base recién recreada):** lint, tipos, Vitest (516) y pgTAP en verde. En Playwright pasaron 305, se saltearon 46 y fallaron 7:
  - la del menú contraído, que se arregló;
  - 6 que pasaron solas, 12 de 12 en el celular y la computadora: el ingreso lento de la corrida larga (`cuenta`, `precios` ×2, `costos` ×2) y `escenarios`, ya anotada como inestable.
- **Falta:** el PR (contra `main`, que ya tiene el #86). Después se puede borrar la rama `feat/facturas-base`.

## Fusionado: Prompt 5A, base de facturas (PR #86, 2026-11-18, ADR-0058)

- **Plan aprobado por Joaco (2026-11-18):** dos PRs, 5A la base y 5B las pantallas. Lo que va por peso se compara y se costea por kilo.
- **Hecho:**
  - **Migraciones:** `20261209110000_invoice_kinds`, `20261209120000_invoices`, `20261209130000_invoice_costs`, `20261209140000_invoice_functions`, `20261209150000_invoice_review_fixes` y `20261209160000_invoice_review_fixes_2` (segunda pasada);
  - **6 tablas:** facturas, OC que cubre, líneas, percepciones, controles (solo de inserción) y notas de crédito y débito;
  - **el control de 3 vías:** cantidad, precio contra la lista vigente a la fecha, mapeo, totales, razón social, OC y notas;
  - **costos:** el precio de cada línea de una factura conforme pasa a `costing.price_records` (origen `invoice`, del local, neto en A y final en las demás, por kilo en lo que va por peso). Las alícuotas de 2,5 % y 5 % se suman también al precio cargado a mano (P5);
  - **seed:** 9 facturas inventadas en Demo Parrilla Centro y Pastas Norte (las 4 de Soy, una nota de crédito y una de cada forma de papel). Los avisos que dejan quedan leídos.
- **Revisiones:** `db-reviewer` y `security-auditor` encontraron 3 graves, que `security-auditor` reprodujo. Están corregidos en la migración de correcciones, con pruebas:
  - facturar dos veces lo mismo;
  - quien corrige la factura después la daba por conforme;
  - una sola persona de Compras podía fijar un costo.
- **Decisiones de Joaco en la revisión (2026-11-18):**
  - el conforme automático no vale si quien controla cargó o aceptó la lista vigente («doble firma»);
  - **Compras exige doble verificación**, como el Controller (`.claude/rules/security.md` actualizado; Playwright ingresa como Compras con `mfa: true`).
- **Pruebas:**
  - pgTAP 380 (97) y 381 (8);
  - ajustes en 040, 050, 210, 211, 320 y 330: las listas suman lo nuevo y los números del seed cambian; ninguna se debilitó (lo controló `db-reviewer`);
  - Vitest de `lib/invoices.ts`;
  - **suite completa (2026-11-18, base recién recreada):** lint, tipos, formato, Vitest (496) y pgTAP en verde. En Playwright pasaron 306, 42 se saltearon y fallaron 2 en el celular, que no tocan facturas y pasaron al repetirlas (4 de 4):
    - `admin.spec` («Dirección ve los 4 locales»), la primera de la corrida: el ingreso tardó más de 5 s;
    - `recepcion.spec` («Compras recibe sin OC»): la pantalla tenía dos selectores «Proveedor» a la vez (la pantalla anterior todavía montada). Queda para el PR de pruebas inestables.

## Para retomar

- **`chore/dependencias`** (worktree `.claude/worktrees/dependencias`, con `main` del 2026-11-18): la suite completa dio Vitest y pgTAP en verde, y 5 fallas en Playwright: 3 de ingreso (no llegó a «Hola»), Calidad (dos títulos «Cómo está cada local», la pantalla anterior oculta) y la ficha de receta (no apareció el aviso «enviados a revisión»). **Falta ver** si alguna la causa la actualización (Playwright 1.65.1, React y Next). Reemplaza a #79, #8, #4, #3 y #2.
- **Pruebas inestables para un PR aparte:** `escenarios.spec` («un precio inválido se explica») y `roles.spec` (el tooltip del permiso) fallaron también corridas solas; `recepcion.spec` («Compras recibe sin OC») vio dos selectores «Proveedor»; `sync-repo.test.ts` tarda 3 a 4 s por caso (el límite es 5 s).
- Mirar la recepción en un celular real.

## Fusionado: menú con grupos plegados y grupo Compras (PR #85, 2026-11-18, ADR-0057)

- **Qué es:** si el menú no entra abierto en 843 de alto, queda abierto solo el grupo de la pantalla actual; un grupo cerrado muestra sus avisos en el título. Grupo nuevo «Compras» (Proveedores, Listas de precios, Órdenes de compra, Recepción e Inventario; ahí van Facturas y Pagos).
- **Medido en 1715 × 843:** ningún rol tiene scroll en el menú. `layout.spec.ts` lo cuida.
- **Va en el mismo PR:** `costos.spec` y `rubros.spec` repiten el clic si llegó antes de que la página cargara.

## Fusionado: Prompt 4, recepción y stock (PR #83, y el botón del Inicio, PR #84, 2026-11-18, ADR-0056)

- **Qué es:** «pedido → recepción». Lo que llega se valida renglón por renglón contra la OC, con la foto del papel como llegó y la del papel firmado, y entra al stock (D8: todavía nada descuenta). Se recibe también sin OC.
- **Hecho:**
  - **Base:**
    - las tablas `purchasing.receipts`, `purchasing.receipt_lines` e `inventory.stock_movements` (esquema nuevo en la API);
    - los permisos `purchasing.receive` e `inventory.view`;
    - `close_receipt`, en una sola transacción;
    - fotos en `purchasing-documents`;
    - el efectivo protegido por columna;
    - el seed con dos recepciones inventadas en Demo Parrilla Centro.
  - **Pantallas:**
    - `/compras/recepcion`, con cuatro pasos en el celular;
    - el informe en la ficha de la OC;
    - `/inventario`, con filtro por lote;
    - «Buscar un lote» en Calidad.
  - **Decisiones de Joaco (2026-11-17):**
    - los títulos de grupo de la barra lateral pasan a 28 px;
    - lo vencido no suma stock;
    - toda recepción sin OC avisa a Compras;
    - un peso que se aleja más de un 20 % de lo estimado se observa.
- **Pruebas:**
  - pgTAP `370_receipts` (82) y `371_stock_movements` (30). Se actualizaron las listas de 000, 040, 050 y 320;
  - Vitest de `lib/receipts.ts` y `lib/photos.ts`;
  - Playwright `recepcion.spec.ts` con axe: la compuerta (el Gerente recibe en el celular una OC con un faltante y la cocinera ve el aviso), «Recibir sin OC», el informe y el inventario sin scroll en las cuatro pantallas.
- **Revisiones:** `db-reviewer`, `security-auditor` y `ui-reviewer`, sin graves. Lo corregido y lo anotado está en ADR-0056.
- **Capturas:** `docs/capturas/recepcion/`.
- **Suite completa (2026-11-17):** lint, tipos, Vitest (466), pgTAP y Playwright (302 pasaron). Una sola falla, en `costos.spec` («un precio nuevo muestra a qué recetas les pegó»): el clic en «Proponer precio» llegó antes de que la página terminara de cargar. Corrida sola pasa, en celular y computadora. No toca recepción.
- **Ojo:** `npm run test` corre pgTAP sobre la base como está. Después de correr Playwright o sacar capturas, hacer `npm run db:reset` antes, o fallan la 100 y la 340 por datos que quedaron (como PCE-0005).
- **Botón «Recibir mercadería» en el Inicio (rama `feat/recibir-en-inicio`, sale de `feat/recepcion`):** en el encabezado, para quien recibe; secundario al lado de «Ver qué falta corregir», principal en el Inicio simple. `inicio.spec.ts` (14 de 14) prueba la cocinera, el Jefe de Cocina (sin scroll en 1440 × 900 y 1715 × 843) y que el Controller no lo ve. Capturas en `docs/capturas/inicio-recibir/`. `ui-reviewer` sin graves: se igualó el ancho de los botones en el celular y se rehízo una captura en 1440 × 900. Se fusiona después del PR #83.
- **Falta:** mirarlo en un celular real.

## Fusionado: importar proveedores desde planilla (PR #82, 2026-11-18, ADR-0055)

- **Qué es:** la P1 de la Fase 3 (ADR-0050): cargar de una vez los ~30 proveedores reales en producción, desde la app y por Compras. La planilla real nunca entra al repositorio: todo se probó con planillas inventadas.
- **Hecho:**
  - **Pantalla `/proveedores/importar`:** bajar la plantilla, subir el Excel, ver qué pasa con cada fila (se crea, se omite o tiene error) y confirmar con motivo. Si una fila tiene error, no se crea ninguno. En el celular, un aviso: se hace en la computadora.
  - **Base:** `purchasing.import_suppliers`, con vista previa que hace todo y lo deshace. El alta y la ficha pasaron a internas con envoltorios: un solo camino de escritura, con origen `import` o `manual`. No entran las cuentas de pago ni los números de cliente.
  - **Un CUIT por proveedor (decisión de Joaco, 2026-11-17):** índice único sobre el CUIT normalizado, en `20261207130000_supplier_tax_id_unique.sql`. Vale para el alta, la ficha y la importación.
  - **Tope real del zip:** se mide lo descomprimido de verdad, no lo que dice el índice del archivo. Vale también para el recetario.
- **Pruebas:**
  - pgTAP `350_supplier_import`: 41 controles;
  - `320` (77) y `050` (73) en verde. La `320` y `proveedores.spec.ts` usaban un CUIT repetido o fijo: ahora usan uno inventado y distinto, y controlan lo mismo;
  - Vitest: 27 del lector y del zip (466 en total);
  - Playwright `importar-proveedores.spec.ts` con axe: sin scroll en 1440 × 900, 1600 × 900, 1715 × 843 y 1920 × 1080; también el aviso en el celular.
- **Revisiones:**
  - `db-reviewer` y `security-auditor`: sin graves. Medios corregidos: la base limita las claves de cada fila y los envoltorios prueban su origen `manual`; el tope del zip ahora es real;
  - `ui-reviewer`: un grave corregido (si fallaba «Crear» no se veía el aviso) y sus medios.
- **Capturas:** `docs/capturas/importar-proveedores/`.
- **Suite completa con `main` (ya tiene el #81), 2026-11-17:** en verde. Playwright: 302 pasaron, 36 salteadas (las de un solo proyecto), ninguna falló.

## Fusionado: la Chef ve el costo neto (PR #81, 2026-11-17, ADR-0054)

- **Pedido:** Joaco, 2026-11-16: «sí, que la Chef vea el costo neto, en otro PR». Hallazgo menor de `security-auditor` en el PR #80.
- **Problema:** la Chef tiene `recipes.view_costs` y no `prices.view`. El costo neto de la ficha de materia prima salía de `costing.ingredient_line_cost`, que pide `prices.view`, y el indicador decía «No ves los costos de este local».
- **Hecho:** migración `20261206120000_ingredient_net_cost.sql`:
  - el cálculo pasa a `costing.ingredient_line_cost_internal`, sin `execute` para nadie;
  - `ingredient_line_cost` queda igual, como envoltorio con `prices.view`;
  - la nueva `costing.ingredient_net_cost` pide `recipes.view_costs` y devuelve solo lo que la ficha muestra, sin producto, proveedor ni registro de precio.
  - `getIngredientNetCost` hace una sola llamada.
- **Pruebas:**
  - pgTAP `360_ingredient_net_cost`: 20 controles en verde, y `050`, `211`, `230`, `232`, `270` y `290` siguen en verde;
  - Playwright: la Chef, con Demo Pastas Centro, ve «Costo neto por kg» con el motivo real, sin precios y sin scroll en 1440 × 900 y 1715 × 843, con axe.
- **Límite:** en el seed ninguna materia prima tiene la limpieza aprobada, así que en la pantalla el neto dice «Falta el rendimiento». El monto lo controla pgTAP.
- **Revisiones:** `db-reviewer` y `security-auditor` sin hallazgos graves ni medios. Se aplicaron sus menores: rechaza materia prima o local borrados, la fecha del precio se busca aparte, y la prueba fija las columnas y usa un segundo grupo de verdad.
- **Suite completa:** lint, tipos, Vitest y formato en verde; pgTAP en verde (las dos de rendimiento que fallaron por carga de la máquina pasan solas, 34 y 96 ms); Playwright 298 pasan y 1 falla de login en el celular (admin), que pasa sola.
- **Actions:** en verde (1 h 14 min). Fusionado por pedido de Joaco.

## Compras ve el precio del local elegido (PR #80, fusionado el 2026-11-17)

- **Pedido:** Soy respondió el 2026-11-16 la pregunta que estaba en «Para preguntar a Joaco» (ficha de materia prima): **Compras tiene que ver el precio del local que elige arriba, sin ver los costos de las recetas.** Quedó anotada en ADR-0052 y en el plan de la Fase 3 (llegó con el Prompt 2 ya fusionado).
- **Hecho:** la ficha toma el local de los precios (`resolvePricePlace`, `prices.view`) y el de los costos (`resolveCostPlace`, `recipes.view_costs`) por separado. Si el local de arriba no deja ver precios, dice «No ves los precios de…» y las filas, «Sin acceso». Sin migración: la base ya controlaba `prices.view` por local.
- **Pruebas:** `ficha-materia-prima.spec.ts` suma a Compras con un local elegido (monto a la vista, sin «Costo neto», sin scroll en 1440 × 900, 1600 × 900 y 1715 × 843, axe), y vuelve a «Todos mis locales» al final. Suite completa en verde: formato, Vitest 452, pgTAP 2755 y Playwright 298 (33 salteadas; un login del celular en rubros falló y pasó al repetirlo).
- **Revisiones:** `security-auditor` sin hallazgos graves ni medios; `ui-reviewer`, tres medios corregidos.
- **Estado al cerrar la sesión (2026-11-16):** PR #80 abierto, con GitHub Actions corriendo. **Falta:** que Actions dé verde y que Joaco apruebe la fusión. Después, el costo neto para la Chef (plan todavía no armado) y la importación de proveedores (plan aprobado).
- **Actions (2026-11-17):** la primera corrida falló en `330_price_lists` (13 de 81) por la hora, no por el arreglo: la prueba usaba `current_date` (UTC) y a las 21 h de la Argentina las listas «llegaban mañana». Ahora usa `pg_temp.today_ar()`. Se comprobó corriéndola en una zona donde ya es mañana: la vieja falla 13 y la nueva pasa las 81. pgTAP entero en verde.
- **Sigue (orden de Joaco):**
  1. **La Chef ve el costo neto de la materia prima** (decisión de Joaco, 2026-11-16). Hoy no lo ve: `costing.ingredient_line_cost` y `resolve_price` piden `prices.view`, y la Chef tiene costos sin precios. PR aparte, con migración y pgTAP.
  2. La importación de proveedores desde planilla (P1; plan aprobado).

## Antes: pantalla real de 1715 × 843 (rama `feat/pantalla-1715x843`, ADR-0051, PR #75 fusionado el 2026-11-16)

- **Qué hace:** las pantallas sin scroll también se prueban en 1715 × 843, la que midió Soy: Inicio, ficha de materia prima, ficha de receta y lista y detalle de Costos, con un rol que edita y uno que solo lee. Los tamaños de antes siguen.
- **Si algo no entra, la página queda quieta y la tarjeta se desplaza adentro** (`Tile scroll`). Mientras se desplaza, se llega con Tab y se recorre con las flechas.
- **Se arregló:** la ficha de materia prima con Compras (se pasaba por 31 px) y el Inicio (por 14 px).
- **Pruebas:** axe en 1715 × 843 y controles de que «Ver los N», «Ver cuáles», los alérgenos y «Ver los números» queden a la vista.
- **Queda escrito** en `.claude/rules/design.md`. No se diseña para menos de 843 de alto hasta medir la computadora de un local.
- **La ficha de proveedor** (PR #74) ya nace así y se prueba en 1715 × 843.
- **Pruebas:** Inicio, fichas, Costos, Reportes y Proveedores en verde (68 y 16 salteadas); Actions en verde (1 h 16 min).

## Fase 3: compras y facturas (Módulo 2 «Facturas»)

- **Prompt 0, plan de la Fase 3** (rama `docs/plan-fase-3-compras`, ADR-0049, solo documentos). Escrito el 2026-11-15:
  - `docs/fases/fase-3-plan.md`: resumen para Soy, qué se reutiliza y qué se agrega, diagrama, diccionario, permisos por rol, las 9 pantallas, 34 casos con la cuenta hecha, orden, riesgos, decisiones y lo que muestran las facturas reales;
  - ADR-0049, «Módulo de compras y facturas: alcance y reutilización».
- **Plan aprobado por Joaco y PR #72 fusionado (2026-11-15).** Sus respuestas:
  - P1: la importación de los proveedores reales desde planilla va en un PR aparte, justo después del Prompt 1;
  - P10: el pago con código electrónico es un medio más;
  - P2 a P9: valen las recomendaciones del plan. Se aplican en el prompt que usa cada una.
- **Respuestas de Soy (2026-11-15, PR #73):** P3, P4, P5, P6, P8 y P9 como recomienda el plan (detalle en `docs/fases/fase-3-plan.md`). P9 con énfasis: el lote tiene que poder seguirse desde Calidad (Prompt 4).
- **Facturas reales:** se miraron las 33 páginas, fuera del repo. El plan suma 14 hallazgos a los 12 del archivo de prompts, sin nombres, CUIT ni importes. Las imágenes sacadas de los PDF se borraron de la carpeta temporal el 2026-11-15, a pedido de Joaco.

### Prompt 1: ficha de proveedor (rama `feat/proveedores`, ADR-0050), PR #74 fusionado el 2026-11-16

- **Base** (`20261202110000_supplier_account_kind.sql` y `20261202120000_suppliers.sql`):
  - `catalog.suppliers` completo, con CUIT de dígito verificador (trigger: solo controla un CUIT nuevo o cambiado);
  - esquema `purchasing` con operativa, pago, cuentas, rubros y números de cliente;
  - el pago con RLS propia y solo para todo el grupo: el cocinero, el gerente, el Auditor y el Director de Marca no lo ven;
  - los números de cliente, por local;
  - funciones de alta (PROV-0001), ficha en una transacción, desactivar y listado;
  - permisos `purchasing.view_suppliers`, `manage_suppliers` y `view_payment_terms`;
  - el Historial oculta el pago a quien no lo ve (`core.hide_payment`);
  - cada cambio de cuenta avisa al Controller y a Dirección (`supplier_account_changed`).
- **Decisiones de Joaco (2026-11-15):**
  - el pago solo para todo el grupo;
  - aviso al Controller por cada cambio de cuenta (la aprobación previa llega con el Prompt 6);
  - el superadmin ve el pago (regla G2, aceptado y documentado);
  - el Historial oculta el pago.
- **Pantallas:**
  - `/proveedores`: listado con búsqueda, rubro, «Pedidos por» como botones, y pestañas Activos / Inactivos;
  - `/proveedores/[id]`: ficha sin scroll de página en 1440 × 900, 1600 × 900, **1715 × 843** (la pantalla de Soy) y 1920 × 1080, con Compras y con la cocinera. Lo que no entra se desplaza dentro de su tarjeta.
- **Revisiones:**
  - `db-reviewer`, `security-auditor` y `ui-reviewer`: los dos graves (el Historial mostraba el pago; el día elegido se veía solo por color) y los medios, corregidos. El detalle está en el ADR-0050.
  - Quedan menores anotados: el dígito verificador del CBU, el aviso de los rubros con lector de pantalla y probar 6 a 8 rubros.
- **Corrida completa (2026-11-15, base recién recreada):**
  - formato, lint y tipos: en verde;
  - Vitest: 424 de 424;
  - pgTAP: 2617 de 2617 (la `320` tiene 77);
  - Playwright: 288 en verde, 25 salteadas y 1 falla, «quién ve qué» de `admin.spec.ts` (el ingreso con doble verificación). No la toca este cambio y pasó sola, 4 de 4.
- **Pendiente:**
  1. El PR de la importación de proveedores desde planilla (P1).
- **Orden de los PRs:**

  | PR  | Rama                                 | Qué hace                                       |
  | --- | ------------------------------------ | ---------------------------------------------- |
  | 0   | `docs/plan-fase-3-compras`           | Plan (este)                                    |
  | 1   | `feat/proveedores`                   | Ficha completa de proveedor                    |
  | 2   | `feat/articulos-y-listas-de-precios` | Artículos de proveedor, cola de mapeo y listas |
  | 3   | `feat/ordenes-de-compra`             | OC con numeración por local, aprobación y cola |
  | 4   | `feat/recepcion`                     | Recepción con fotos y stock                    |
  | 5   | `feat/facturas`                      | Facturas, control de 3 vías y costos           |
  | 6   | `feat/pagos-y-tablero-de-compras`    | Pagos, cuenta corriente y tablero              |

  Cada uno con su plan aprobado antes de tocar nada.

### Prompt 2: artículos de proveedor, cola de mapeo y listas de precios (rama `feat/articulos-y-listas-de-precios`, ADR-0052)

- **Base** (`20261203110000_price_list_kinds.sql` y `20261203120000_price_lists.sql`):
  - el artículo de proveedor es el producto de compra, con el código del proveedor, si se factura por peso y el peso estimado;
  - se reconoce por código o por nombre normalizado, también con otros nombres (`article_aliases`);
  - lo que no se reconoce va a la cola (`unmapped_articles`). Se resuelve una vez: materia prima con su envase, «es el mismo que…» o descartar;
  - listas recibidas, aceptadas y reemplazadas, con una sola aceptada por proveedor;
  - neto con dos bonificaciones y bonificación en pesos (P6), IVA de 2,5 % y 5 % (P5);
  - «vencida» según la frecuencia de la ficha y un aviso diario a Compras (`grupo-lf-compras-diario`, 06:45);
  - archivos en el bucket privado `purchasing-documents` (`attachments`, solo de inserción);
  - Limpieza y Descartables «no van a recetas» (P2): la base rechaza líneas nuevas y el buscador no las ofrece;
  - **los precios de lista no tocan costos** (caso 10, probado).
- **Decisión de Joaco (2026-11-16):** la cola la resuelven también los chefs de una marca y de un local. Por la regla G2, también el Director de Marca y el Gerente.
- **Pantallas:**
  - `/listas-de-precios` (listado);
  - `/listas-de-precios/[id]` (detalle con «Aceptar», «Ver el archivo» y «Adjuntar archivo»);
  - `/listas-de-precios/nueva` (grilla con barra fija y aviso de cambios sin guardar);
  - `/materias-primas/sin-mapear` (la cola);
  - «Recetas» de un clic en Rubros;
  - el indicador «Lista de precios vigente» en la ficha de proveedor.
- **Revisiones:**
  - `db-reviewer` y `security-auditor`: sin graves; los medios (variantes, descartados que volvían, contador, rechazos sin registrar, historial con precios de lista) y casi todos los menores, corregidos. El detalle está en el ADR-0052;
  - `ui-reviewer`: un grave (un archivo pesado o un corte de red borraban la grilla) y los medios, corregidos.
- **Pruebas (2026-11-16, base recién recreada):**
  - tipos y lint: en verde;
  - Vitest: 442 de 442;
  - pgTAP: 2698 de 2698 (la `330` tiene 81);
  - Playwright (suite completa): 294 en verde, 29 salteadas y 1 falla, «un local sin recetas» de `inicio.spec.ts` (el ingreso, antes de llegar a la pantalla). No la toca este cambio y pasó sola, 2 de 2.
  - Vitest desde PowerShell rompe `sync-repo` (no encuentra `sh`): la suite se corre desde Bash.
- **Pendiente:**
  - el PR y el verde de Actions;
  - decidido por Joaco (2026-11-16): una lista con vigencia futura se acepta y queda vigente al instante, como está.

### Prompt 3: órdenes de compra (rama `feat/ordenes-de-compra`, ADR-0053)

- **Base** (`20261204110000_order_news_kind.sql` y `20261204120000_purchase_orders.sql`):
  - `purchase_orders`, `purchase_order_lines` (artículo del proveedor o materia prima «sin nombre de factura»), `purchase_order_events` y `outbound_messages` (la cola de envío);
  - numeración por local («PCE-0001»), con un contador propio y sin saltos ni repetidos; un local sin código no pide (P3);
  - fecha esperada con los días de entrega del proveedor, y un ranking de lo que más pide cada local;
  - aprobación `purchasing.approve_order`: la da Compras y nunca quien la pidió (decisión 3). Si se rechaza o se retira, la OC vuelve a borrador;
  - el mensaje queda en cola (decisión 9), con el número visible, el número de cliente y los kg estimados;
  - novedades con aviso a quien la pidió, y cancelación;
  - sin precios: `unit_price` queda vacío y protegido por columna.
- **Decisiones de Joaco (2026-11-16):**
  - desmarcar «requiere aprobación» de un proveedor pide el OK de Dirección (`purchasing.lower_po_approval`): si no, Compras podía saltear la aprobación de su propia OC;
  - una OC la cancela quien la pidió o Compras.
- **Pantallas:**
  - `/compras/ordenes/nueva` (celular primero, botones − / + de 44 px);
  - `/compras/ordenes` (listado, con las novedades sin leer arriba);
  - `/compras/ordenes/[id]` (ficha con el mensaje y «Copiar mensaje»);
  - la OC con sus líneas en Aprobaciones;
  - «Pedir que deje de requerir» en la ficha de proveedor.
- **Avisos de compras:** los de los Prompts 1, 2 y 3 ahora se ven en la sección «Avisos» de Aprobaciones. Antes se contaban en la campana, pero no se veían en ninguna pantalla.
- **Revisiones:**
  - `db-reviewer`: un grave (una OC quedaba trabada si se retiraba la aprobación) y los medios, corregidos;
  - `security-auditor`: un grave (Compras podía apagar «requiere aprobación» para mandar su propia OC) y los medios, corregidos;
  - `ui-reviewer`: dos graves (la barra de «Mandar OC» quedaba tapada en el celular; un mensaje fallido se veía en verde) y los medios, corregidos.
- **Pruebas (2026-11-16):**
  - tipos y lint en verde;
  - Vitest: 452 de 452;
  - pgTAP: 2755 de 2755 (la `340` tiene 57);
  - formato en verde;
  - Playwright, suite completa: 294 de 299. Las 5 que fallaron se corrigieron y pasan (42 de 42 en sus archivos):
    - el menú del controller se pasaba por 1 px en 900 de alto con «Órdenes de compra»: el espacio entre grupos bajó de 8 a 4 px;
    - la ficha de proveedor y Subrecetas esperaban la pantalla anterior (el interruptor guardado en Sí y el título «Avisos de recetas»);
    - Calidad en el celular: falla intermitente (título doble un instante), pasó al repetirla.
- **Aviso de Next.js:** el build avisaba de una vulnerabilidad moderada en 16.4.2 (GHSA-mfr8-8qww-v76h). Actualizado a 16.4.6 en el PR #78, fusionado.
- **Fusionado:** PR #77, el 2026-11-16, con Actions en verde.

## Antes: Módulo 2 «Facturas», compras (pedido de Soy, 2026-11-14)

- **Documento de Soy:** `docs/fases/fase-3-facturas.md` (completo, tal como llegó). Soy lo llama Módulo 2: Facturas; en la hoja de ruta es la Fase 3 (compras).
- **Prompts:** `docs/prompts/2026-11-14-facturas-modulo-2.md`, siete en orden, un PR cada uno: 0) plan de la Fase 3 (solo docs, `docs/fases/fase-3-plan.md`); 1) proveedores, ficha completa; 2) artículos de proveedor, cola de mapeo y listas de precios; 3) orden de compra; 4) recepción y stock; 5) facturas, control de 3 vías y costos; 6) pagos, cuenta corriente y tablero de compras.
- **Qué se reutiliza** (no se duplica): `catalog.suppliers` (proveedor), `catalog.purchase_products` (artículo de proveedor, el envase es el factor), `costing.price_records` con origen `invoice` (costos; `resolve_prices` es la vista de costos vigentes), `workflow.*` (aprobación de OC), `core.notifications` (alarmas), `catalog.code_series` (numeración RAG-0001), Storage con el patrón de `recipe-media`. Esquemas nuevos: `purchasing` e `inventory` (solo `stock_movements`).
- **Tres decisiones más de Soy (2026-11-14), ya respondidas** y escritas en el archivo de prompts: 1) la factura conforme es la aprobación del precio; una variación grande entra igual y avisa a Dirección (cambia el paso bloqueante del ADR-0029 para los precios de factura); 2) el conforme a mano lo da otra persona distinta de quien cargó la factura, validado por la base; 3) una OC que requiere aprobación la aprueba Compras, nunca quien la pidió.
- **Facturas reales de Soy (2026-11-14):** dos PDF con 33 comprobantes de unos 30 proveedores reales de los tres locales. **No se commitean** (CUIT, precios y firmas reales; el repo es público): Joaco los recibe aparte. El archivo de prompts resume, sin nombres ni importes, lo que cambian: seis clases de papel (factura A, factura/remito, remito R, remito harinero, comprobante X, nota manuscrita), facturación por peso, dos bonificaciones por línea, impuestos internos y percepciones, fletes, artículos que no son comida, un local que recibe a nombre de otro, CAE/CAI/CAEA y una factura con datos de emisor de ejemplo. Cada prompt tiene su sección «FACTURAS REALES».
- **Cuatro decisiones más de Soy (2026-11-14):** 4) ni los impuestos internos ni las percepciones suman al costo (se guardan aparte); 5) fletes y servicios no se reparten, quedan como gasto de la factura; 6) limpieza, descartables y bebidas de reventa van como materias primas en rubros que no van a recetas; 7) en la recepción se marca el pago en efectivo y Compras lo confirma. Ya no queda ninguna decisión pendiente para arrancar.
- **Carga real:** los proveedores reales se cargan en producción desde la ficha (o con una importación desde planilla, a decidir en el plan del Prompt 1), nunca por el seed.
- **Orden:** Costos sin scroll ya está fusionado (PR #70). Sigue el Prompt 0 y después los seis PRs en orden.
- **Sin verificar desde la máquina de Soy:** el formato (`npm run format:check`) de estos archivos de docs.

## Antes: Costos sin scroll y selector de local (rama `feat/costos-sin-scroll`, ADR-0048, PR #70 fusionado)

- **Pedido:** `docs/prompts/2026-11-14-costos-sin-scroll.md`; boceto en `docs/prompts/2026-11-14-boceto-costos/`. Plan aprobado por Joaco el 2026-11-14. **Sin cambios en la base.**
- **La causa del selector, reproducida con Playwright antes de cambiar nada** (Controller, base recién recreada):
  - (a) **se reprodujo:** elegir un local en la barra sin apretar «Cambiar» lo mostraba arriba y Costos seguía pidiendo uno. Es lo que vio Soy;
  - (b) una pantalla guardada por Next con un valor viejo: **no se reprodujo**;
  - (c) el local aplicado sin permiso de costos: descartada para Soy;
  - (d) **se reprodujo:** un enlace con `?local=` mostraba ese local y arriba decía otro.
- **Decisión de Joaco (2026-11-14):** un `?local=` se aplica arriba al llegar.
- **Hecho:**
  - selector controlado, con chip «Aplicado / Sin aplicar / Aplicando…»; con mouse o dedo aplica al elegir, con el teclado pide «Aplicar»; `?local=` se aplica al llegar y sale de la dirección;
  - `PlacePrompt` (Costos, Calidad, Reportes, Escenarios): «{Pantalla} se ve de a un local» y botones que aplican el local; dice si el local aplicado no deja ver costos;
  - lista `/costos` en una pantalla: 4 indicadores con la regla única, confiabilidad como botones con `aria-pressed`, `DataTable scroll` (nuevo) con encabezado fijo;
  - detalle `/costos/[id]` en una pantalla: franja de lo que falta, 4 indicadores, línea por línea de mayor a menor con barra (lo que falta, al final), historia con panel y «Para bajar el costo»;
  - `lib/costs.ts`: `costListMetrics`, `costTip`, `missingSummary`, `sortCostLines` (lo que falta al final), `resolveCostPlace` con `blockedActive`;
  - `design.md` (selector y listados en una pantalla), ADR-0048 y `docs/modulos/13-costos-sin-scroll-lista-de-cambios.md`.
- **Medido con `next start` (Controller, seed):** lista y detalle sin scroll de página en 1440 × 900, 1600 × 900 y 1920 × 1080, y la tabla entra entera de ancho en 1440. Celular revisado en capturas.
- **Aprendido:**
  - un contenedor con `overflow: auto` sin `relative` deja escapar el `sr-only` (absoluto) del título de la tabla y la página crece (1104 px en 1440);
  - las pruebas eligen el local antes de la hidratación y React vuelve al valor anterior: `chooseLocal()` espera `data-ready` y `data-applied` del formulario;
  - como un `?local=` ahora cambia el local de la persona, las pruebas que esperan «Todos mis locales» lo eligen primero;
  - sacar el `?local=` con `router.replace` navegaba: pisaba un clic rápido (ordenar una columna) y dejaba la pestaña sin título un momento (axe fallaba). Se saca con `window.history.replaceState`, que Next sincroniza sin navegar;
  - el selector semitransparente mientras aplica no llegaba al contraste: ya no se aclara, el chip dice «Aplicando…»;
  - un script que espera «Aplicado» después de un `?local=` lo encuentra antes de tiempo (el chip de «Todos mis locales»): hay que esperar `data-applied`.
- **Capturas** (`docs/capturas/costos-sin-scroll/`, base recién recreada): lista, detalle completo (Ravioles de ricota) e incompleto (Lasaña bolognesa) en 1440, 1600, 1920 y celular. En el seed ninguna receta está «Completo»: Ravioles tiene todas sus líneas pero está «Desactualizado».
- **Pruebas:** primera corrida completa: Vitest 407/407 y pgTAP 2540/2540 (con la base limpia); Playwright con 11 fallas. Arregladas de raíz: contraste del selector, `?local=` con `replaceState`, pruebas que esperaban el comportamiento de antes (`local=` en la dirección, «Todos mis locales» de entrada) y el localizador del 404 (el anunciador de rutas repite el texto). Mermas, roles y tres ingresos que quedaron en «Cargando…» pasaron al repetirlas (lentitud de la corrida larga). Las 7 pruebas que usan `?local=`: 98 pasan, 4 omitidas.
- **Corrida final (2026-11-15):** lint, tipos y Vitest 407/407; pgTAP 2540/2540 (base recién recreada); Playwright 282 pasan, 21 omitidas y 1 falla: roles en el celular, por tiempo. El ingreso esperó 19 s el código de doble verificación siguiente (no se repite uno usado) y a la prueba le quedaron 11 s. Arreglado en `freshTotp` (`tests/e2e/helpers.ts`): esa espera se suma al límite de la prueba. Con la base recreada, roles pasa 10/10.
- **Aprendido:** con la computadora cargada (68 % de CPU en reposo, Docker con 3,7 GB), pgTAP tardó 12 minutos en vez de 3 y fallaron por tiempo pruebas de rendimiento distintas en cada corrida. Antes de medir, cerrar lo pesado.

## Antes: Inicio sin scroll (rama `feat/inicio-sin-scroll`, ADR-0045, PR #65 fusionado)

- **Qué se hizo** (pedido de Soy, `docs/prompts/2026-11-13-inicio-sin-scroll.md`; boceto aprobado):
  - el Inicio entra entero en 1440 × 900, 1600 × 900 y 1920 × 1080, sin scroll (en 1440 termina en 889 px);
  - encabezado «Hola, {nombre} · {local}» con la línea de datos; solo «Ver qué falta corregir» (sin «+ Nueva receta»);
  - aviso «Requiere atención» en una franja de 44 px (suma las revisiones y el recálculo);
  - 4 KPIs compactos; tres tarjetas: confiabilidad (5 filas), cada local (hasta 5) y tareas;
  - un solo ranking con botones (`aria-pressed`, formulario GET `?ranking=`) y 6 accesos con su número del momento;
  - Usuarios, Roles e Historial salen del Inicio; la Cocinera sigue con el Inicio simple;
  - celular: aviso, KPIs de a 2, «Para decidir» y locales, sin ranking ni accesos grandes.
  - Lista para Soy: `docs/modulos/10-inicio-sin-scroll-lista-de-cambios.md`.
- **Regla única de lo que falta** (decisión de Soy): `missingState` en `lib/metrics.ts`. Más de la mitad = Crítico; la mitad o menos = Atención. La usan el Inicio, Calidad (la lista de indicadores antes era siempre amarilla) y los accesos.
- **Sin cambios en la base.** Se borró `components/reliability-chart.tsx` (Recharts), que ya no usaba nadie.
- **Pruebas:** Vitest nueva `home-shortcuts.test.ts` (10); Playwright `inicio.spec.ts` reescrita (7 por proyecto, con axe); el ingreso de las pruebas ahora espera el h1 «Hola, …» en lugar de «Inicio» (10 lugares, misma exigencia).
- **Mi cuenta** suma «Tus roles» (los roles salieron del Inicio y no se veían en ningún otro lado).
- **Revisores (2026-11-13):** seguridad apta (3 menores, corregido «Este local» en Tareas); diseño aprobable con cambios: corregidos los 2 medios (rol ARIA del formulario del ranking y la fila del medio que no ocupaba el alto en 1920) y casi todos los menores. La excepción de 28 y 32 px en este panel la aprobó Joaco y quedó en `design.md` (ADR-0045).
- **Aprendido:**
  - En una corrida completa, las pruebas anteriores cambian los números del seed y crean recetas para todo el grupo (llegan a cualquier local nuevo). Las pruebas del Inicio controlan la regla con los números de la pantalla, no números fijos.
  - `lf-main` con `flex-1` ignora su alto: para que una pantalla ocupe la ventana hace falta `min-h-dvh` y `flex-none`.
  - El 1440 × 900 de la prueba es la ventana entera; en un monitor real quedan unos 790 px útiles y ahí la página hace scroll (no encima nada).
- **Corridas (2026-11-13, base recién recreada):**
  - formato, lint, tipos, Vitest 375 de 375 y pgTAP 2534 de 2534 (incluida la `100`, que antes había fallado por velocidad con la máquina cargada);
  - Playwright, primera corrida completa: 8 fallas, todas de pruebas de este cambio con números fijos o del rol en el Inicio. Se cambiaron para que controlen la regla y para buscar el rol en Mi cuenta;
  - segunda corrida completa: 267 en verde, 15 salteadas y 2 fallas. (1) Con datos reales (importaciones y 26 recetas) el Inicio medía 923 px en 1440 × 900: se ajustaron la línea de importación (un renglón), la separación interna de las tarjetas y la línea de datos, y la prueba ahora controla también las 4 listas del ranking. (2) `recetas` «las fotos van con la versión»: «Salir» no navegó; no la toca este cambio y pasó al repetirla;
  - después del ajuste, `inicio` + `recetas` sobre la base que dejó la corrida completa: 20 en verde y 2 salteadas. **No se repitió la corrida completa entera después de ese último ajuste:** la confirma GitHub Actions en el PR.
- **Capturas** (seed limpio, antes del último ajuste de 2 px): 1440, 1600, 1920 y celular.
- **PR #65 fusionado (2026-11-13)** con las pruebas en verde en el PR.

## En curso: fichas sin scroll — Prompt 1, ficha de materia prima (rama `feat/ficha-materia-prima-sin-scroll`, ADR-0046)

- **Pedido:** `docs/prompts/2026-11-13-fichas-sin-scroll.md` (dos prompts en orden; el 2, ficha de receta, va en `feat/ficha-receta-sin-scroll`, que sale de esta rama). Plan aprobado por Joaco el 2026-11-13.
- **La rama sale de `feat/inicio-sin-scroll`** (usa su regla de colores y `AppShell fill`). El #65 ya está fusionado: al retomar, actualizar con `main` antes del PR.
- **Hecho:**
  - piezas comunes: `components/ui/tile.tsx`, `components/ui/short-list.tsx`, `components/focus-target.tsx`; `AppShell`/`PageHeader` con `back` y `meta`; `Kpi`/`Metric` con `action`; `ActionModal` con `variant="link"`, `icon="none"` y `size="sm"`; `BackLink` con `label`. El Inicio ya usa `Tile` y `ShortList`;
  - la ficha (`app/materias-primas/[id]/page.tsx`, `components/ingredient-sheet/sheet-editor.tsx`, `components/ingredient-prices.tsx` con `part`): encabezado en una línea con «Desactivar» como botón, 4 indicadores, columnas 4 : 5 : 4, precios unidos con «Ver los N productos», mermas con su motivo, conversiones con panel sobre el borrador, alérgenos con un botón que cambia en cada clic y un solo «Origen de estos cambios»;
  - **decisión de Joaco (2026-11-13):** «Dónde se usa» sale como tarjeta y pasa al indicador «Recetas que la usan» con «Ver cuáles» (con 14 alérgenos la tercera columna no entraba; el boceto tampoco);
  - «Proponer precio» sigue en el celular (ADR-0044);
  - `.claude/rules/design.md`: sección «Pantallas de carga sin scroll»; ADR-0046; lista para Soy en `docs/modulos/11-ficha-materia-prima-sin-scroll-lista-de-cambios.md`;
  - Vitest: ciclo de alérgenos y origen común (`ingredient-sheet.test.ts`), `short-list.test.ts`; formato, lint y tipos en verde;
  - Playwright ajustadas: `ficha-materia-prima` (más una prueba nueva de una pantalla y foco en la tarjeta), `materias-primas`, `mermas`, `rendimientos`, `precios`, `costos` y `openSection` en `helpers.ts`.
- **Medido con el servidor de desarrollo (Cebolla, seed):** sin scroll en 1440 × 900, 1600 × 900 y 1920 × 1080.
- **Revisiones (2026-11-14):** seguridad apta (corregido `FocusTarget` con un `#` mal armado; el Chef vuelve a ver el costo neto). Diseño: un grave (los montos se salían de la tarjeta) y varios medios, **todos corregidos** (detalle en el ADR-0046, «Después de las revisiones»). `design.md`: la excepción de 28 y 32 px se amplió a las pantallas sin scroll, con aclaraciones del patrón.
- **El aviso de guardado** va en la barra de abajo en la computadora (con 5 productos, arriba hacía scroll); en el celular y para quien no edita, arriba. El helper `notice()` de las pruebas mira solo los avisos visibles.
- **Últimos ajustes (2026-11-14):** el número del indicador compacto sin aire extra (`leading-none`), la ayuda de la unidad en una línea («Fija: tiene precios. Se calcula en gramos (g).») y el botón «+ Producto» (nombre accesible «Agregar producto de compra»).
- **Corridas (2026-11-14), con la base recién recreada:**
  - suite completa (`npm run test`): formato, lint y tipos en verde; Vitest 382 de 382; pgTAP en verde; Playwright 269 en verde, 16 salteadas y 1 falla;
  - la falla fue `rubros` («un rubro con insumos pide el destino…», en la computadora). Esta rama no toca rubros, y en el celular pasó en la misma corrida. Corrida sola, 3 veces seguidas: 24 de 24 en verde. Es una prueba inestable: el panel no llegó a abrirse;
  - la ficha entra sin scroll en 1440 × 900, 1600 × 900 y 1920 × 1080, con Compras (edita) y con la Chef (solo lee).
- **Capturas:** `docs/capturas/ficha-materia-prima-sin-scroll/`. Compras editando la Cebolla en 1440, 1600 y 1920, el Gerente con precio de su local en 1440 y el celular.
- **Respondida por Soy (2026-11-16):** Compras ve el precio del local elegido arriba, sin ver costos de recetas. Se resolvió en `fix/precio-local-compras`.
- **Pendiente:**
  1. PR «feat(materias-primas): ficha en una pantalla sin scroll». Esperar el verde de Actions antes de fusionar.
  2. **Con 14 alérgenos no está probado** (el seed tiene 8): mirarlo en staging.
  3. Después, el Prompt 2 (receta), con su plan detallado.
- **Queda para después:** entre 800 y 1279 px las tres columnas son angostas (no es un ancho objetivo).

## En curso (en paralelo): fichas sin scroll — Prompt 2, ficha de receta (rama `feat/ficha-receta-sin-scroll`, ADR-0047)

- **Plan aprobado por Joaco (2026-11-14).** Se trabaja en un git worktree aparte (`.claude/worktrees/ficha-receta-sin-scroll`), porque otro chat cierra el Prompt 1 en la carpeta principal. Sale del commit `765b875` del Prompt 1.
- **Hecho:**
  - `app/recetas/[id]/page.tsx`:
    - encabezado en una línea (`AppShell fill/back/meta/actions`);
    - franja «En revisión» con quién pidió la versión, cuándo y el motivo (de `getInbox`);
    - resumen con los paneles de Alérgenos, Dónde se usa y Versiones;
    - `FocusTarget` para los enlaces de antes;
    - se fue el índice de secciones.
  - `components/recipe-sheet/sheet-editor.tsx`:
    - 4 indicadores (`sheetKpis`);
    - la planilla con scroll propio, con el encabezado y el total fijos;
    - columna derecha de 300 px;
    - paneles de datos y de pasos sobre el mismo borrador;
    - la barra con el aviso de guardado.
  - `ReviewBox` como barra (computadora) o tarjeta (celular); `PhotoCarousel compact`; `Notice status="review"`.
  - Vitest nueva `recipe-sheet-kpis.test.ts` (12).
  - Playwright: `ficha-receta.spec.ts` reescrita (25 ingredientes con el teclado y 12 pasos en 3 tamaños, enlaces de antes, panel de datos, 44 px en el celular). Ajustadas `helpers.ts` (`openSection` y `closePanels`), `recetas`, `respuestas`, `mermas` y `costos`.
  - ADR-0047 y `docs/modulos/12-ficha-receta-sin-scroll-lista-de-cambios.md`.
- **Medido con la pantalla real (`next start`, 2026-11-14):** sin scroll de página en 1440 × 900, 1600 × 900 y 1920 × 1080, con el chef y con el director con local.
  - Para entrar hizo falta:
    - que la planilla tenga base `0px` (no `0%`);
    - que la columna derecha vaya en una capa `absolute`;
    - tarjetas de 12 px de margen;
    - pasos de una línea que se cortan solos.
  - Con dinero, la planilla se desplaza de costado en 1440 y 1600, con Código e Ingrediente fijos (decisión de Joaco).
- **Decisión de Joaco (2026-11-14): optimizar la grilla.**
  - Migración `20261201120000_preview_sheet_fast.sql`: `preview_sheet_lines` bajó de 4,3 s a 73 ms con 25 filas. El join de la preparación evaluaba los permisos de todas las recetas por fila.
  - La búsqueda va por la ruta GET `/recetas/buscar-componentes`: no hace cola detrás de las acciones.
  - pgTAP `290` con 6 pruebas nuevas (54 en total, en verde). `db-reviewer`: sin graves ni medios.
- **Confirmado por Joaco (2026-11-14):** quien no ve costos ve «Tiempo total» e «Ingredientes con peso» en lugar de los indicadores de plata.
- **Corregido al probar:**
  - la búsqueda que se reiniciaba con cada desplazamiento;
  - controles de 40 px que debían ser de 32;
  - medida y código cortados;
  - el enlace «Variante de …» que se había perdido;
  - «Editar el paso» en singular;
  - el contraste de la sugerencia marcada;
  - la columna derecha en pantallas bajas.
- **Corrido (2026-11-14):**
  - `db:reset` y pgTAP completo: 2538 de 2538.
  - Lint y tipos en verde.
  - Playwright en verde: `ficha-receta`, `recetas`, `subrecetas`, `respuestas`, `escalado`, `mermas` y `calidad`; `costos`, 14 de 14 con la base recién recreada.
  - Con la base ya usada por otras corridas, `costos` falló 3 veces por datos cambiados por las pruebas anteriores.
  - Un cálculo con una preparación (Salsa bolognesa) tarda 1,3 s en el motor de costos: no es de esta pantalla, queda anotado.
- **Pendiente:**
  1. Capturas hechas en `docs/capturas/ficha-receta-sin-scroll/`: plato en edición, plato en revisión y preparación en edición, en 1440, 1600 y 1920 (sin scroll de página), y plato en el celular.
  2. Revisiones hechas (`db-reviewer`, `security-auditor` y `ui-reviewer`): los graves y los medios están corregidos. El detalle y los menores que quedan están en el ADR-0047, «Revisiones».
  3. Actualizar con el Prompt 1 terminado (su rama ya tiene `28ff920` y `1d54fda`; solo choca `docs/estado.md`) (y con `main`, cuando se fusione el PR 1). Después, la suite completa y el PR «feat(recetas): ficha en una pantalla con planilla con scroll propio».

## Antes: rubro con precios y edición de productos de compra (rama `feat/rubro-y-producto-de-compra`, PR #64 fusionado)

- **Qué se hizo** (ADR-0044, decisiones de Joaco del 2026-11-13):
  - Compras cambia el rubro de una materia prima con precios desde la ficha, con motivo y auditoría. La unidad de recetas sigue fija.
  - Cada producto de compra tiene «Editar» en la computadora. Con precios, el envase y el contenido no cambian (lo hace cumplir la base, por cualquier camino); lo demás sí.
  - «Ya no se compran (N)»: los productos desactivados se ven debajo de la tabla y se pueden volver a activar.
  - «Proponer precio» sigue en el celular.
  - Lista para Soy: `docs/modulos/09-rubro-con-precios-y-producto-de-compra-lista-de-cambios.md`.
- **Base** (`20261130120000_rubro_y_producto.sql`): `guard_priced_ingredient` redefinida (solo la unidad), `category_locked_by_prices` borrada, trigger nuevo `guard_priced_product`, `ingredient_sheet_state` con `priced_products` y `price_record_defaults` con `for share` (la carrera entre cambiar el envase y cargar el primer precio).
- **Pruebas:** pgTAP nueva `310_rubro_y_producto` (29) y ajustadas `211`, `250` y `300`, sin borrar ninguna; Vitest nueva `purchase-product.test.ts`; Playwright `ficha-materia-prima.spec.ts` ampliada.
- **Revisores (2026-11-13):** base sin graves ni medios, seguridad apta y diseño aprobable. Lo corregido y lo que queda está en el ADR-0044.
- **Corrida (2026-11-13):**
  - suite completa (con la versión previa a las correcciones de los revisores): Playwright 265 en verde y 15 salteadas; pgTAP con 1 falla de rendimiento en `100_features` (bandeja de aprobaciones, 842 ms con la máquina cargada; no la toca este cambio);
  - con la versión final, sobre la base recién recreada: pgTAP completo en verde (incluida la `100`), formato, lint, tipos, Vitest 365 de 365, y `ficha-materia-prima` + `codigos` 14 en verde y 4 salteadas.
- **PR #64 fusionado (2026-11-13).** Las pruebas del PR fallaron por la máquina de GitHub (el puerto 54324 de Mailpit ya estaba ocupado al levantar Supabase), no por el código: las migraciones se aplicaron bien. Se fusionó sin esperar el resultado; la corrida sobre `main` es la que vale. **Conviene esperar el verde antes de fusionar.**

## Antes: ficha única de materia prima (rama `feat/ficha-unica-materia-prima`, PR #61 fusionado)

- **Qué se hizo** (ADR-0043, Prompt 3 de Soy): las 6 pestañas de la materia prima pasan a una sola ficha con índice, con la misma forma que la receta.
  - Se editan donde se ven, con una barra que guarda todo junto con un motivo: datos generales, otros nombres, congelada, conversiones y alérgenos.
  - Las altas y las propuestas van en un panel al costado: producto, proveedor, merma o rendimiento, ensayo y precio.
  - En el celular, la ficha es de consulta.
  - Lista para Soy: `docs/modulos/08-ficha-unica-materia-prima-lista-de-cambios.md`.
- **Base** (`20261129120000_ingredient_sheet.sql`): `catalog.save_ingredient_sheet` (guardado en lote), `catalog.ingredient_sheet_state` (sello, precios y rubro trabado), `catalog.category_locked_by_prices` (la regla del rubro, que comparte con el trigger, redefinido) y `costing.ingredient_product_prices` (la tabla de productos con su precio).
- **Pruebas:** pgTAP nueva `300_ingredient_sheet` (49) y `050` ajustada; Vitest nueva `ingredient-sheet.test.ts`; Playwright nueva `ficha-materia-prima.spec.ts` y ajustadas `materias-primas`, `mermas`, `rendimientos` y `precios`.
- **Revisores (2026-11-12):** seguridad apta, base sin graves (3 medios corregidos) y diseño aprobable con cambios (los medios y casi todos los menores corregidos). Lo que queda está en el ADR-0043, «Lo que queda».
- **Para decidir con Soy:** hoy ningún rol puede cambiar el rubro de una materia prima con precios (hacen falta `catalog.manage` y `prices.configure` juntos). Y «Proponer precio» sigue en el celular.
- **Aprendido:** no recrear la base (`db:reset`) mientras corre Playwright, y no lanzar revisores que corran pruebas en paralelo a una corrida propia: se pisan y la corrida no sirve.
- **Retomado el 2026-11-13:**
  - La falla era la prevista: Compras no tiene `yields.record`, así que no ve «Proponer merma o rendimiento» (es lo correcto: lo decide la base). La prueba ahora controla que Compras no vea el botón y la merma la propone la Chef en la misma ficha.
  - Arreglado en el camino:
    - la ficha ya no se rearma al guardar (se perdían cambios hechos enseguida);
    - un pedido para dejar de comprarla congelada muestra lo vigente;
    - un solo aviso de guardado y la etiqueta del motivo;
    - la marca ✓ de los botones segmentados salía en todas las opciones (también en otras pantallas que usan `SegmentedField`): ahora solo en la elegida;
    - los alérgenos entran en una línea a 1440.
  - Las capturas de la ficha se toman como Compras (con la barra), en 1440, 1600 y 1920.
  - **Corrida completa (2026-11-13):**
    - formato, lint y tipos: en verde;
    - pgTAP sobre la base recién recreada: 2503 de 2503 (52 archivos);
    - Playwright: 263 en verde, 15 salteadas y 2 fallas, en `codigos.spec` (celular y computadora). Buscaba «código · rubro» juntos y el encabezado nuevo los separa. Ahora controla el código, el rubro y que la unidad quedó en gramos: 11 en verde y 1 salteada.
  - Capturas mirando la pantalla real: 1440, 1600, 1920 y celular, en `test-results/ficha-materia-prima-*`.
- **PR #61 fusionado (2026-11-13):** GitHub Actions en verde y publicado en staging.
- **Decisiones de Joaco (2026-11-13), sobre lo que quedaba:**
  - el rubro de una materia prima con precios **se tiene que poder cambiar** (falta definir quién);
  - «Proponer precio» **sigue disponible en el celular**;
  - **se arma la pantalla** para editar un producto de compra.
  - Las tres van en una rama nueva, con su plan.
- **Revisión de consumo de la nube (2026-11-13):**
  - Se paga **USD 40 por mes, todo en Vercel**: plan Pro con 2 lugares en el equipo. Se gastaron USD 0,77 de los USD 20 de crédito.
  - GitHub es gratis: el repo es público, y los ~3.350 minutos de pruebas de noviembre no se cobran.
  - Supabase es gratis y está lejos de los límites: la base va por 48 MB de 500.
  - Lo que puede decidir el dueño:
    - pasar la clave de publicación de GitHub Actions a una del dueño y después sacar a Joaco del equipo de Vercel (de USD 40 a USD 20);
    - activar la verificación en dos pasos en Vercel;
    - decidir si el repo sigue público (privado, los minutos de pruebas costarían);
    - el staging de Supabase gratis se pausa solo si pasa alrededor de una semana sin uso.

## Ficha única de receta (rama `feat/ficha-unica-receta`, PR #60 fusionado)

- **Qué se hizo** (Prompt 2; ADR-0042; lista para Soy en `docs/modulos/07-ficha-unica-receta-lista-de-cambios.md`):
  - **Base** (`20261128120000_recipe_sheet.sql`):
    - `recipes.save_sheet`: datos, rendimiento, líneas y pasos en una transacción con un motivo; crea el borrador si se edita la vigente; con `p_submit` pide la revisión; en un plato con peso de porción calcula las porciones;
    - `costing.preview_sheet_lines`: la grilla con el mismo motor (`recipe_line_costs_internal` acepta `p_memo.lines`); pesos para quien trabaja la receta, costos con `recipes.view_costs`, precio solo con `prices.view`;
    - `catalog.ingredient_unit_options` (medidas que admite cada materia prima);
    - `recipe_versions.target_yield_ratio`, congelado al pedir la revisión de una preparación (para el control de lotes).
  - **Pantalla:** `/recetas/[id]` es una sola ficha con índice de anclas (`?seccion=` redirige), carrusel de fotos, grilla tipo planilla (`components/recipe-sheet/`), rendimiento de plato o preparación, pasos, barra fija con contador, motivo, Descartar, Guardar y Enviar a revisión. Quien revisa decide desde la ficha. En el celular, consulta.
  - Se borraron los editores viejos (`recipe-lines-editor`, `recipe-steps-editor`) y sus acciones.
- **Decisiones de Joaco (2026-11-12):** precio por kg solo con `prices.view`; los platos viejos conservan sus porciones hasta cargar el peso de la porción; el costo de filas sin guardar solo para quien edita o publica; un plato sin gramos se guarda igual y avisa.
- **Pruebas:** pgTAP nueva `290_recipe_sheet` (48) y `050` ajustada; Vitest nueva `recipe-sheet.test.ts` (347 en total); Playwright nueva `ficha-receta.spec.ts` y ajustadas recetas, subrecetas, escalado, respuestas, costos, mermas y calidad. La carga de la ficha se prueba en la computadora; en el celular, la consulta.
- **Revisores (2026-11-12):** base sin graves; seguridad «no apto» por un grave (la grilla dejaba deducir precios) y diseño con 4 graves. Todo lo grave y lo medio, corregido; Joaco decidió el costo de la grilla y las porciones (ADR-0042, decisiones 3 y 4). Los menores que quedan están en el ADR.
- **Corrida completa (2026-11-12):**
  - formato ✅; pgTAP 2.454 en 51 archivos ✅, desde una base recién creada;
  - Playwright: 238 en verde, 10 omitidas a propósito y 26 en rojo;
  - **causa de casi todas:** la página le pasaba una función (`anchor`) a un componente de cliente, y en la versión armada para producción la ficha no cargaba («Functions cannot be passed directly to Client Components»). Ahora pasa un texto (`anchorSuffix`);
  - otras dos se corrigieron en la prueba, sin aflojarlas:
    - `calidad`: el Controller solo lee recetas y la ficha lo manda a la vista de cocina, igual que en `main`. La prueba vieja miraba la dirección intermedia; ahora controla el enlace (`?seccion=fotos`) y la llegada a la cocina;
    - `recetas`: el carrusel buscaba la flecha antes de que se viera la única foto;
  - las 9 specs afectadas se corrieron de nuevo: 82 en verde y 3 en rojo (las dos de arriba). Corregidas, pasaron solas (3 de 3).
  - pgTAP falló en la corrida completa porque corrió sobre la base que dejaron las pruebas de Playwright, sin recrearla. Recreada, pasó todo.
- **Sigue:** el PR. Después, el Prompt 3 (ficha única de materia prima).

## Antes: códigos automáticos y listados por rubro (fusionado, PR #59)

- **Qué se hizo** (Prompt 1 de `docs/prompts/2026-11-12-fichas-unicas-recetas-y-materias-primas.md`; ADR-0041; lista para Soy en `docs/modulos/06-codigos-y-listados-lista-de-cambios.md`):
  - **Base** (`20261127120000_auto_codes.sql`):
    - el código lo arma la base: `PLA-CAF-0001`, `PRE-SAL-0001`, `MPR-CAR-0001` y, en las variantes, `<maestra>-V01`;
    - contador `catalog.code_series` con bloqueo, sin reutilizar números;
    - vista previa sin consumir (`recipes.preview_code`, `catalog.preview_ingredient_code`);
    - las altas ya no reciben código y avisan si salió otro;
    - el código de una materia prima ya no cambia (`catalog.guard_code`).
  - **Pantallas:**
    - alta de receta en el orden de Soy, con Plato | Preparación, el rubro obligatorio y el código en solo lectura;
    - alta de materia prima con todas las unidades (se guarda la base);
    - `/recetas` y `/materias-primas` con tarjetas de rubros que filtran la tabla, y Platos | Preparaciones con su cantidad.
- **Decisiones de Joaco (2026-11-12):**
  - 9999 pasa a 5 dígitos;
  - variantes con -V01;
  - la importación conserva el código del Excel;
  - «Se usa en recetas en» con todas las unidades, guardando g, ml o unidad.
- **Pruebas (2026-11-12):**
  - db reset desde cero y tipos regenerados; lint, tipos y formato;
  - Vitest 322 (nueva `codes.test.ts`);
  - pgTAP 2.406 en 50 archivos (nueva `280_auto_codes`, con 51; ajustadas `050`, `140`, `160`, `170`, `190`, `238` y `250`);
  - Playwright: nueva `codigos.spec.ts` (11 en verde, 1 omitida a propósito), en celular y computadora (1440, 1600 y 1920), con axe;
  - las specs relacionadas dieron 111 en verde y 4 en rojo. Las 4 eran 2 pruebas que buscaban preparaciones en la pestaña Platos, y se ajustaron;
  - Playwright completo (2026-11-12): 261 en verde, 4 omitidas a propósito y 1 caída por tiempo en `roles.spec` (celular), que no toca este cambio; corrida sola, pasaron sus 5 pruebas.
- **Revisores:**
  - base: sin graves; los 2 medios (prueba de auditoría y RLS para anónimo o sin membresía) corregidos;
  - seguridad: apto; 2 de los 3 menores corregidos y el tercero (la numeración del grupo deja intuir cantidades) documentado;
  - diseño: sin graves; los 2 medios (código duplicado en el celular, búsqueda en la pestaña equivocada) y los menores de una línea, corregidos.
- **Quedó** (ADR-0041, «Lo que queda»):
  - las tarjetas no dependen del buscador;
  - «insumos» o «materias primas»: falta unificar el término con Soy;
  - reservar los prefijos PLA, PRE y MPR en la importación.
- **Sigue:** el PR de este Prompt 1. Después, el Prompt 2 (ficha única de receta) y el Prompt 3 (ficha única de materia prima).

## Antes: medidas, mermas y rendimientos (fusionado, PR #57)

- **Qué se hizo** (pedido de Soy; ADR-0040; lista para Soy en `docs/modulos/05-mermas-y-rendimientos-lista-de-cambios.md`):
  - **Base** (`20261126120000_units_and_waste.sql`):
    - unidades con nombre largo y abreviatura, y 10 medidas de recetario;
    - alta y baja de unidades;
    - «se compra congelada» (`requires_thawing`) y el proceso DESCONGELADO, que el motor suma al rendimiento (`catalog.costing_yield` y `catalog.thawing_factor`, también en escenarios);
    - mermas en % con aprobación (`catalog.propose_waste`);
    - merma de cocción informativa (`recipes.cooking_loss`).
  - **Pantallas:**
    - en la ficha de la materia prima, la tarjeta «Mermas y rendimiento neto»: 4 indicadores, interruptor de congelada y propuesta con vista previa;
    - en la ficha de la receta, el rendimiento final, el costo por kg y la merma de cocción;
    - Unidades en la configuración del catálogo;
    - desplegables «Kilogramo (kg)».
  - **Respaldo** de la base local antes de empezar: el archivo `respaldo-antes-mermas-2026-11-11.sql` de la carpeta temporal de la sesión.
- **Decisiones de Joaco (2026-11-11):**
  - mermas sobre el estándar aprobado;
  - nunca suponer;
  - rendimiento final obligatorio;
  - después de las revisiones: dejar de comprar congelada pide aprobación (marcar es directo), y las unidades las crea Compras, con baja para las cargadas a mano que nada usó.
- **El costo de lo cargado no cambia:** las 198 líneas del seed dan igual antes y después de la migración, y 270 lo prueba.
- **Pruebas (2026-11-11):**
  - db reset desde cero; tipos regenerados; lint, tipos y formato;
  - Vitest 306;
  - pgTAP 2.355 en 49 archivos (nueva `270_units_and_waste`, con 68; ajustadas `050` y `140`);
  - Playwright `mermas.spec.ts` (8) en celular y computadora, con axe WCAG 2.2;
  - Playwright completo: 246 pasaron, 3 omitidas y 5 fallaron en la primera vuelta. Cuatro eran pruebas viejas que chocaban con lo nuevo: «Limpieza (%)» ahora coincide con «Merma de limpieza (%)» en `rendimientos.spec`, y la lista de unidades de peso en `subrecetas.spec` tiene nombres largos y 6 opciones. Se ajustó el localizador y la lista esperada, y siguen controlando lo mismo (solo unidades de peso). La quinta, `precios.spec` en computadora, falló por tiempo. Las tres specs se corrieron de nuevo: 26 de 26.
- **Revisores:** seguridad apto; base y diseño sin graves. Los medios están resueltos o documentados en el ADR-0040.
- **Quedó:**
  - las unidades de las recetas siguen en `lib/recipe-format.ts`: una unidad nueva llega a las recetas con una actualización;
  - la foto del costo no guarda el perfil de descongelado aparte;
  - el costo neto de la ficha se muestra con `menus.costs` y la base pide `prices.view`.
- **Aprendido:**
  - una función `security invoker` nueva tiene que probarse con la sesión de un usuario: `recipes.cooking_loss` usaba `recipes.unit_to_base` (interna) y solo andaba como superusuario;
  - en los scripts de Node, `split/join` en vez de `replace`: un `$$` del texto nuevo se convierte en `$`.

## Antes: matriz de permisos (fusionado, PR #56)

- **Qué se hizo** (prompt de Soy «Rediseño Roles y permisos → Matriz de permisos»; ADR-0039; lista para Soy en `docs/modulos/04-matriz-de-permisos-lista-de-cambios.md`):
  - **Base** (`20261125120000_permission_matrix.sql`):
    - nombre corto y orden para los 40 permisos y la tabla `core.permission_modules`;
    - `core.apply_permission_matrix`: guarda un lote todo o nada. Aplica en el momento las quitas y los permisos comunes, y deja pedidas para Dirección las altas de permisos sensibles. Con bloqueos de la matriz y de las asignaciones de roles, sin tocar roles propios, con la separación de funciones y con auditoría y motivo.
  - **Pantalla `/roles`:** matriz con toggles de un clic, contador, motivo, Guardar/Descartar, confirmación de sensibles, celdas «pendiente», tooltip con mouse y teclado, primera columna y encabezado fijos y celular.
  - **CLAUDE.md:** sección «Edición directa» para todo el sistema.
- **Decisiones de Joaco (2026-11-11):**
  - la matriz se aplica directo;
  - después de la revisión de seguridad, «Mixto»: los permisos sensibles los aprueba Dirección. Se implementó con un pedido por permiso (el camino que ya existía). Una sola tarjeta por lote queda para otro PR, si se quiere.
- **Pruebas (2026-11-11):**
  - db reset desde cero; lint, tipos y formato; Vitest 288;
  - pgTAP 2.287 en 48 archivos (nueva `260_permission_matrix`, con 38; ajustadas `040`, `050` y `060`);
  - Playwright `roles.spec.ts` y `admin.spec.ts` (la prueba 12 del Módulo 0 ahora usa la aprobación de un rol) en celular y computadora, con axe y WCAG 2.2;
  - capturas en 1440, 1600, 1920 y celular;
  - la corrida completa de Playwright: 243 en verde y 3 omitidas a propósito, sin fallas (1,1 h).
- **Revisores:**
  - `security-auditor` no apto en la primera versión (permisos sensibles sin aprobación): resuelto con «Mixto», más las carreras, los bloqueos y los menores;
  - `db-reviewer`: grave (`040` y `060` sin nombre en sus permisos de prueba) corregido, más los medios;
  - `ui-reviewer`: sin graves de código; corregidos los medios y casi todos los menores.
- **Quedó:**
  - «Superadministrador» se corta en tres líneas en el encabezado;
  - el código técnico en el tooltip y el rojo para «No lo tiene» (los pidió Soy);
  - la matriz es una sola para todo el sistema (revisar si se suma otro grupo);
  - solo entra quien tiene `permissions.manage`.
- **Aprendido:** `next build` revisa los tipos también de `tests/e2e`. Un archivo de prueba temporal con errores de tipos hace fallar el servidor de Playwright con «webServer was not able to start».
- **Sigue:** el PR de la matriz y después **medidas, mermas y rendimientos** (plan aprobado en `C:\Users\julym\.claude\plans\streamed-giggling-snowflake.md`, PR 2).

## Antes: bajar cambios al abrir (fusionado, PR #54)

- **Qué se hizo (2026-11-11):** hook `SessionStart` (`.claude/hooks/sync-repo.sh`) que, al abrir Claude Code en VS Code, consulta GitHub y baja los cambios nuevos de la rama actual. Nunca pisa trabajo: si hay archivos modificados sin commitear o la rama se separó de la remota, no baja nada y avisa. Sin internet, avisa y sigue.
- **Por qué en `sh` y no en Node:** en la compu donde se armó (`E:\Luciano\...`) no hay Node ni `node_modules`. El hook solo necesita git. **Ojo:** por lo mismo, los otros hooks del proyecto (`guard`, `protect-migrations`, `pre-commit`, `format`) hoy no corren en esa compu, y tampoco `npm run test`.
- **Pruebas:** 5 casos probados a mano con un remoto de mentira (al día, baja cambios, archivos sin commitear, ramas separadas, sin conexión) y salida JSON válida. `tests/hooks/sync-repo.test.ts` cubre lo mismo en Vitest; no se pudo correr acá por falta de Node: corre en GitHub Actions.

## Antes: Rubros del recetario (fusionado, PR #53)

- **Qué se hizo** (pedido de Soy, `instrucciones-rubros-claude-code.md`; ADR-0038; lista para Soy en `docs/modulos/03-rubros-lista-de-cambios.md`):
  - **Base** (`20261124120000_rubros.sql`, solo aditiva): código (`MP-`, `SR-`, `PL-`) e `is_active` en las dos tablas de categorías, `kind` (sub-recetas o menú) en las de recetas, los 46 rubros de Soy por grupo, la vista `recipes.top_categories`, los conteos en una sola consulta agrupada (`recipes.category_overview`) y funciones para dar de alta, renombrar, dar de baja con destino y reactivar.
  - **Reglas en la base:** un plato va en un rubro de menú; una preparación o un componente, en uno de sub-recetas. Un rubro dado de baja no recibe nada nuevo. Una baja con usos exige un destino.
  - **Datos actuales:** `recipes.map_legacy_categories` empareja las categorías vigentes con los rubros de Soy (por equivalencia, por nombre o por la primera palabra) y deja un código propio en el resto. Lo borrado queda como estaba.
  - **Panel `/rubros`** (Base de conocimiento): pestañas, buscador, orden por cantidad o A-Z, resumen (total, activos, dados de baja, sin uso) y tarjetas de 88 px (5 columnas en la computadora, 2 en el celular) con nombre editable en el lugar, contador, % y barra.
  - **Otras pantallas:** el alta y la ficha de receta ofrecen solo los rubros de su clase; las materias primas no ofrecen los dados de baja; en Configuración del catálogo se crean solo subcategorías.
- **Respaldo:** volcado de la base local antes de empezar (carpeta temporal de la sesión).
- **Pruebas (2026-11-11, todas en verde, con las decisiones de Joaco y de Soy):** db reset desde cero; tipos regenerados sin diferencias; lint, tipos y formato; Vitest 280 en 21 archivos; pgTAP 2.249 en 47 archivos (nueva `250_rubros`, con 114); Playwright 233 en celular y computadora, con axe (3 omitidas a propósito), corrida completa sin fallas.
  - Playwright: la corrida completa dio 224 en verde y 7 en rojo. Las 7 volvieron a correr sobre una base limpia: 5 eran por la carga de una corrida de 1,1 h y pasan solas, y la de cuenta fallaba porque el correo local (Mailpit) dejó de responder; pasó después de reiniciarlo.
  - La de «sin scroll» de Rubros fallaba de verdad: dependía de cuántos rubros de compra agregaban otras pruebas. Ahora mide que entren 5 filas (hasta 25 tarjetas) y, si hay 25 o menos, que no haya scroll.
  - Se ajustaron, sin debilitarlas, las pruebas que usaban los datos de prueba viejos: 050, 170, 230 a 242, `configuracion-catalogo` y `design-system`.
- **Revisores:** security-auditor apto (4 menores, corregidos); db-reviewer (1 grave en el mapeo de datos viejos y 3 medios, corregidos); ui-reviewer (1 grave y 5 medios, corregidos, y casi todos los menores).
- **Quedó para después:** `catalog.create_category` sin madre todavía crea rubros (la pantalla ya no la usa; la importación sí); la importación no avisa por fila si nombra un rubro dado de baja; los selectores dicen «Categoría» y no muestran el código.
- **Decisiones de Joaco (2026-11-10), ya aplicadas y probadas:**
  - **Materias primas con precio:** al dar de baja un rubro de compra, las pasa Compras o Dirección, cada uno por su cuenta. La baja marca el rubro como inactivo antes del pase, y `catalog.guard_priced_ingredient` acepta el cambio de `catalog.manage` solo si la materia prima sale de un rubro dado de baja. Fuera de una baja, sigue la regla de ADR-0029. Los rubros de compra los administran `catalog.manage` o `prices.configure`.
  - **Permiso propio** `recipes.manage_categories` para los rubros de sub-recetas y menú. Arranca en los roles que tenían `recipes.draft`, y Soy se lo puede dar a otro rol desde Roles.
  - Pruebas: 14 más en `250_rubros` (109 en total) y una de pantalla para Dirección. `140_catalog` cuenta el permiso nuevo (22 del recetario).
  - Revisión de seguridad de estos cambios: apta, sin graves. Corregido: las funciones de antes (`recipes.rename_category` y `archive_category`) ya no esquivan el permiso nuevo, gracias al trigger `recipes.guard_top_category`. Agregadas las pruebas que faltaban.
- **Decisión de Joaco (2026-11-10):** se acepta que Compras pueda dar de baja un rubro de compra y reactivarlo, aunque así cambie cuándo vencen los precios del rubro sin Dirección. Queda auditado.
- **Equivalencias de nombres (aprobadas por Soy, 2026-11-11), cargadas y probadas.** A partir de las 7 categorías de staging, que Joaco sacó con una consulta de solo lectura: Carne → MP-CAR Carnes y aves, QUESOS → MP-LAC Lácteos y quesos, Verdura → MP-VER Verduras y hortalizas, CARNES (su receta es un plato) → PL-CAR Principales de carne y PESCADOS → PL-PES Principales de pescado. PASTAS y POSTRES se emparejan solas.
  - Por decisión de Soy, las emparejadas toman también el nombre de su lista, salvo que otro rubro del grupo ya se llame así.
  - `250_rubros` (114 pruebas) simula staging y comprueba que quedan exactamente los 46 rubros de Soy.
  - Antes de producción: correr la misma consulta allá. Las categorías que staging no tenga quedarían con código propio.
- **Sigue:** PR a `main`. Después, la lista de cambios a Soy antes de producción.

## Antes: rediseño de la interfaz, PR 4 de 4 (fusionado, PR #52)

- **Qué se hizo** (ADR-0036, adenda del PR 4; sin cambios en la base). Con este PR **termina el rediseño**: todas las pantallas usan el sistema nuevo.
  - **Usuarios:** tablero con 4 tarjetas confiables (cada una lleva a sus registros; «Sin permiso» y «Sin comparación» cuando corresponde), tablas por local y por rol, y cambios críticos con «Ver todos» al Historial. Lista de personas con filtros que se aplican solos, pestañas de estado, tabla y paginación con cursor. Ficha en pestañas (Datos y cuenta, Roles, Actividad), con el nombre como título y «← Volver a personas» que conserva los filtros. Invitar con ancho limitado.
  - **Historial:** filtros que se aplican solos (fechas, persona, módulo, marca y registro), tabla y paginación con cursor («Más antiguos»), exportar en la tarjeta.
  - **Aprobaciones** sin pestañas (pendientes, avisos y resueltas en la misma página, para que el aviso de una decisión se vea en la tarjeta resuelta), con «Marcar avisos como leídos» arriba. **Roles:** el rol se elige con un filtro que se aplica solo. **Mi cuenta** en pestañas (Mis datos, Contraseña y doble verificación, Sesiones) con aviso de cambios sin guardar. **Panel de control** en grilla, con aviso si no hay nada para administrar.
  - **Pendientes de los PR anteriores, cerrados:** «Salir» del celular dentro de «Menú»; el título de las fichas de receta y de materia prima es el nombre del registro; Importaciones con la tabla y la paginación nuevas; un único «← Volver» (`components/back-link.tsx`) en todas las pantallas; se borraron `FiltersPanel` y `UsersTable`.
  - **Arreglado de paso:** la barra inferior del celular tapaba el final del menú; las tablas anchas con scroll no se podían recorrer con teclado (axe).
- **Decisiones de Joaco (2026-11-10):** el local de Usuarios e Historial es el de arriba, y «Todos mis locales» muestra todo el alcance (la Marca aparece como filtro solo en ese caso); paginación con cursor con el estilo nuevo, sin total ni número de página y sin ordenar columnas (el orden lo fija la base).
- **Pruebas (2026-11-10, todas en verde):** db reset desde cero; lint, tipos y formato; Vitest 265; pgTAP 2.133 en 46 archivos; Playwright 217 de 217 en celular y computadora, con axe. Pruebas nuevas: cursor, pestañas y local de arriba en Personas; pestañas de la ficha y «Volver a personas»; cursor y local en Historial; «Salir» dentro de «Menú» en el celular. Capturas en 1440, 1600, 1920, tablet y celular.
- **Revisores:** security-auditor apto, sin graves ni medios; los 4 menores corregidos (el título y los botones del encabezado repiten el control de permisos; un local fuera del alcance se dice; un cursor a medias vuelve al principio; Mi cuenta confirma la sesión antes de leer). ui-reviewer: los 5 medios corregidos (tarjetas que decían «Operando» con 0, tarjetas sin enlace, título de la ficha de persona, enlace al Historial que forzaba «todos», «la otra sesión» en singular) y casi todos los menores.
- **Quedó para después (menores):** una parada de teclado de más en las tablas que no se desplazan (el precio de cumplir axe en las que sí); el selector de persona del Historial lista hasta 100 (falta un buscador); los cambios críticos se ven como tarjetas en el tablero y como tabla en el Historial; la fila de 4 tarjetas aprieta entre 800 y 1200 px (también en Inicio y Calidad); en el celular, la pestaña «Sesiones» de Mi cuenta queda cortada en el borde (la misma pista de «hay más pestañas» que falta en Recetas).
- **Decisión de Joaco (2026-11-10): TanStack Table sale del stack.** Ya no la usaba ninguna pantalla (la tabla común ordena y pagina en el servidor). Se quitó la dependencia y se actualizaron CLAUDE.md y ADR-0036.
- **Sigue:** volver a la Fase 2 (pendientes de «Antes: aviso de rendimiento»).

## Antes: rediseño, PR 3 de 4 (fusionado, PR #51)

- **Qué se hizo** (ADR-0036, adenda del PR 3; sin cambios en la base):
  - **Materias primas:** lista con filtros que se aplican solos, pestañas de estado, orden por nombre o código y 15 por página; alta en un modal (el mismo formulario de `/materias-primas/nueva`); ficha en 6 pestañas (`?seccion=`) con «← Volver» que conserva los filtros.
  - **Reportes:** sin selector de local propio (usa el de arriba y, con «Todos mis locales», pide uno); período y búsqueda de receta que se aplican solos; paginación común; exportaciones en tabla. La tabla del reporte sigue propia por la impresión (encabezado repetido en cada hoja).
  - **Calidad:** panel con «Requiere atención», 4 tarjetas con `Metric` (las mismas de Inicio, ahora en `components/quality-board.tsx`), barras de avance y comparación entre locales en tabla; la lista de un indicador con tabla, paginación y «Ir» directo a la pestaña donde se corrige.
  - El aviso de rendimiento desviado abre la ficha en «Rendimientos» (`lib/notices.ts`).
- **Pruebas (2026-11-10, todas en verde):** db reset desde cero; lint, tipos y formato; Vitest 262; pgTAP 2.133 en 46 archivos; Playwright 210 de 210 en celular y computadora, con axe. Pruebas nuevas: orden, paginación y pestañas de Materias primas; pestañas de la ficha y volver con filtros; foco del modal; Reportes y Calidad con el local de arriba (también cambiándolo con un reporte o una lista abiertos). Capturas en 1440, 1600, 1920, tablet y celular.
- **Revisores:** security-auditor apto, sin graves ni medios. ui-reviewer: 1 grave (cambiar el local arriba con un reporte o una lista de Calidad abiertos daba «no encontrado») y 4 medios (foco al cerrar el modal, nombre de los enlaces de Calidad, la comparación que tumbaba la pantalla, filtros sin JavaScript), todos corregidos y probados, más varios menores.
- **Quedó para después (menores de la revisión):** la fila de 4 tarjetas aprieta entre 800 y 1200 px (también en Inicio); una pista de que hay más pestañas en el celular (también en Recetas); el aviso de alérgenos sin validar armado a mano; si fallan las «Últimas exportaciones», la tarjeta desaparece sin aviso; quien propone precios sin `catalogManage` ve vacío el desplegable de proveedor (ya pasaba antes).
- **Para Joaco:** Reportes y Calidad pasan de 50 a 15 filas por página, como el resto (se puede elegir 10, 25 o 50).
- **Siguió:** PR 4, Aprobaciones, Usuarios, Historial, Roles, Mi cuenta y Panel de control.

## Antes: superadministrador de prueba sin MFA (TEMPORAL; fusionado, PR #49)

- **Qué se hizo** (ADR-0037, pedido de Joaco del 2026-11-10): un rol `superadmin_test` con los permisos del Superadministrador y sin doble verificación, y la persona `superadmin.prueba@ejemplo.test`. Va en un script aparte, `supabase/dev/test-superadmin.sql`, no en migraciones ni en el seed: la regla de MFA no cambia para nadie más.
- **Cómo se usa:** en local, `npm run db:test-admin` después de cada `npm run db:reset`, con la contraseña local del seed. En staging, Actions → «Publicar en staging» → «Crear el superadministrador de prueba», con el secreto `STAGING_TEST_ADMIN_PASSWORD`, que tiene que crear Joaco.
- **Probado:** en local el script corre dos veces sin duplicar nada y deja la auditoría; en el navegador entra sin código y ve Usuarios, Roles y permisos e Historial; el Superadministrador de siempre sigue pidiendo el código.
- **Ojo:** con el script corrido, `040` y `050` fallan en local (11 roles). Antes de las pruebas, `npm run db:reset`.
- **Revisión de seguridad:** apto, sin graves. Corregido: la contraseña viaja solo en una consulta con hash de costo 10; el script corre solo si el único grupo es el ficticio; la auditoría lleva el número de corrida; una prueba de Vitest vigila que no aparezca en otro flujo, en migraciones ni en el seed.
- **Mientras exista (ADR-0037):** no cargar un segundo Superadministrador en staging (el de prueba lo podría suspender sin Dirección) y no aprobar pedidos de «Superadministrador de prueba» para otras personas.
- **Pendiente:** **quitarlo antes de la Fase de producción**: el script, la opción de Actions y el secreto; en staging, quitarle el rol, desactivar la cuenta y dar de baja los permisos del rol y el rol (desactivar solo no alcanza).
- **Sigue:** PR 3 del rediseño, Materias primas, Reportes y Calidad.

## Antes: rediseño, PR 2 de 4 (fusionado, PR #48)

- **Qué se hizo** (ADR-0036, adenda del PR 2):
  - **Inicio** como panel: aviso «Requiere atención», 4 KPIs, comparación entre locales y tareas pendientes.
  - **Costos** como listado: KPIs confiables («Sin recetas con costo calculado»), pestañas por confiabilidad, tabla ordenable en la base (`p_order`, migración autorizada) y paginación.
  - **Recetas:** listado con filtros, pestañas y orden; alta en un modal; ficha en 9 pestañas con barra Guardar / Cancelar fija y aviso de cambios sin guardar.
  - **Sin selectores de local propios** en Inicio, Costos y Escenarios.
- **Decisiones de Joaco (2026-11-09):** un solo PR; la migración del orden; «Crítico» gana; la ficha por pestañas.
- **Pruebas (2026-11-10):** db reset desde cero; lint, tipos y build; Vitest 258; pgTAP 2.133 en 46 archivos (245_cost_order con 25). Playwright en la corrida completa: 196 de 198. Las 2 que fallaron se corrigieron y pasan solas, con la base recreada (18 de 18): `materias-primas.spec` contaba también la búsqueda global de la barra superior (ahora mira solo el contenido) y `admin.spec` en celular, donde el ingreso con doble verificación terminó en el Inicio una vez (intermitente; ya se había visto en costos). Capturas en 1440, 1600, 1920, tablet y celular.
- **Revisores:** db-reviewer, security-auditor y ui-reviewer sin graves. Corregido: la prueba del orden ahora puede fallar de verdad (25 aserciones, las 12 combinaciones); la pestaña Costos sin versión; volver sin perder filtros; la barra fija arriba de la barra inferior del celular; el aviso de cambios sin guardar en los formularios de la ficha; nombres, «—» cuando falta un dato, página máxima 1.000.
- **Arreglado de paso:** `234_cost_screens` fallaba entre las 21 y las 24 de la Argentina (usaba la fecha UTC). Ahora usa `recipes.today()`.
- **Quedó para después:** el título de la ficha dice «Receta» y no el nombre (el nombre está en el encabezado de la tarjeta); la lista de Importaciones todavía sin la tabla nueva (va con el PR 4).

## Antes: rediseño, PR 1 de 4 (fusionado, PR #47)

- **Qué se hizo** (ADR-0036, prompt de rediseño de Joaco del 2026-11-09): paleta y tipografía nuevas; layout global (barra lateral fija de 240/68 px que se recuerda en una cookie, barra superior con ruta, selector global de local, búsqueda, avisos y perfil, área fluida, barra inferior en el celular); biblioteca de componentes (tabla con orden y paginación en el servidor, filtros que se aplican solos, paginación de 15, pestañas, barra de avance, modal, panel lateral, confirmación, estados, métrica confiable); búsqueda global en /buscar. Reglas actualizadas: design.md y CLAUDE.md («computadora para operar, celular para supervisar»).
- **Decisiones de Joaco (2026-11-09):** 4 PR por fases; la barra se recuerda en el navegador; se conservan «En revisión» y «Borrador»; la búsqueda trae recetas y materias primas.
- **Pruebas (2026-11-09, todas en verde):** db reset desde cero; lint, tipos y build; Vitest 257 (contraste de la paleta, navegación, listados, métricas y enlaces internos); pgTAP 2.108 en 45 archivos; Playwright 194 en celular y computadora, con axe (layout.spec nuevo: barra lateral en 1440, 1600 y 1920 px, sin desborde en 800 y 1024 px, barra inferior, selector global y búsqueda). Se actualizaron pruebas por cambios buscados: diseno.spec (paleta nueva y 40 px en la computadora), el helper del menú (botón «Menú» visible). Capturas en 1440, 1600, 1920, tablet y celular.
- **Revisores:** security-auditor apto, sin graves ni medios (menores corregidos: enlaces solo internos y cookie Secure en https). ui-reviewer sin graves; los 8 medios corregidos (foco en la barra oscura, activo del celular no solo por color, barra superior sin desborde entre 800 y 1280 px, un solo h1 con acciones, comparación en la métrica, contraste del texto de ejemplo, campo en /buscar, anuncio de la paginación) y casi todos los menores.
- **Mientras no se migren los módulos:** las tablas viejas van dentro de un contenedor con scroll propio (con la barra lateral el contenido es más angosto que la ventana). Se reemplazan por DataTable en los PR 2 a 4.
- **Quedó para después:** «Salir» del celular dentro de «Menú» (cambia cómo cierran sesión todas las pruebas; va con Mi cuenta); el salto inicial cuando la barra está contraída; un borde más marcado para los campos. **Para Joaco:** si un dato vencido además es «Crítico», hoy gana «Desactualizado» (como dice la tabla de design.md).
- **Sigue:** PR 2, Inicio, Recetas y Costos.

## Antes: aviso de rendimiento (fusionado, PR #46)

- **Qué se hizo** (ADR-0035): si un ensayo de rendimiento se desvía del estándar que usa el costo más que un umbral (10 % de fábrica), llega un aviso en /aprobaciones a quien tiene `yields.alerts` en ese local: Chef, Controller, Director de marca y Dirección General. El umbral se cambia en /configuracion/precios. La ficha de la materia prima marca cuando el promedio de los ensayos pasa el umbral.
- **Decisiones de Joaco (2026-11-09):** umbral de 10 %; permiso nuevo; lo cambia quien tiene `prices.configure`; también lo tienen el Director y Dirección (nadie da un permiso que no tiene); se compara contra el estándar del costo.
- **Pruebas (2026-11-09):** db reset desde cero; lint y tipos; Vitest 238; pgTAP 2.108 en 45 archivos (244_yield_alerts con 40), con una salvedad: en la corrida completa, la prueba de rendimiento 175 dio 475 ms en «la Cocinera cuenta sus recetas» (tope 300 ms); la rama no toca recetas, antes había pasado y corrida sola pasó 3 de 3. Playwright 184 de 184 en celular y computadora, con axe. Capturas del aviso, la ficha y la configuración.
- **Revisores:** db-reviewer, security-auditor y ui-reviewer sin graves. Corregidos: el estándar del costo, las pruebas de corte y de proveedor, que cambiar el umbral no pise el resto (`costing.update_yield_alert`), `catalog.view` para recibir el aviso, el texto del aviso en palabras de cocina y la etiqueta en celulares angostos.
- **Para Joaco:** el Controller figura como «nunca gramajes», pero puede leer los gramos de los ensayos desde la 2.1 B. Si eso no va, se cierra en un PR aparte.
- **Falta después:** `recipes.approve_costs`, huecos de recetas, aprobación en varios pasos (Chef → Compras → Gerente, con su plan), las compuertas con datos reales y el informe de cierre para Soy.

## Antes: fichas por receta (etapa 2.5; fusionado, PR #45)

- **Qué se hizo** (ADR-0034): ficha técnica y ficha de costeo de una receta, en PDF, Excel y CSV. Con esto están los siete reportes de la sección 18, y queda construido lo que pide Soy para la Fase 2.
- **Pruebas (2026-11-08, todas en verde):** db reset desde cero; lint y tipos; Vitest 235; pgTAP 2.068 en 44 archivos (243_recipe_cards con 32); Playwright 180 en celular y computadora, con axe. Capturas de las dos fichas en celular, computadora y papel.
- **Revisores:** db-reviewer y security-auditor sin graves. Se corrigieron las medias: la base controla que la receta sea del local (`costing.require_report_recipe`), el registro guarda la receta, y las pruebas que no podían fallar ahora pueden. ui-reviewer marcó un grave (la ficha técnica sin alérgenos): corregido, en pantalla, papel, Excel y CSV.
- **Quedó afuera:** la lista compacta de la ficha técnica en celular (hoy son tarjetas, una por ingrediente) y que /reportes muestre la receta en "Últimas exportaciones" (el registro ya la guarda).
- **Falta después:** los agregados chicos (aviso de rendimiento, `recipes.approve_costs`, huecos de recetas, aprobación en varios pasos), las compuertas con datos reales y el informe de cierre para Soy.

## Antes: reportes (etapa 2.5; fusionado, PR #44)

- **Qué se hizo** (ADR-0034): `/reportes`, con cinco reportes en PDF, Excel y CSV: materias primas, rendimientos, dónde se usa, cambios de costo y calidad de datos. Lo que se exporta queda en el registro de seguridad.
- **Pruebas (2026-11-07), `npm run test` completo desde una base recién creada:** lint y tipos ✅ · Vitest 231 de 231 ✅ · pgTAP 2.036 de 2.036 ✅ · Playwright 178 de 178 ✅ · formato ✅.
- **Revisión:** `db-reviewer`, `security-auditor` y `ui-reviewer`. Los graves están corregidos y casi todos los medios también. Las correcciones no volvieron a revisión.
- **Decisiones de Joaco:** el PDF sale de la impresión del navegador; "Cambios de costo" muestra lo que pasó en el período, aunque la receta ya no se use; una versión nueva aparece marcada como "Cambió la receta" (ADR-0034).
- **Queda sin hacer:** medir "Cambios de costo" con años de historia, poner un tope a `log_report`, y la vuelta en texto plano cuando se pierde el permiso con la pantalla abierta.
- **Sin comprobar:** una impresora real, Safari en iPhone (`window.print` después de esperar al registro) y un CSV abierto en un Excel argentino de verdad.
- **Falta después:** las dos fichas por receta (técnica y de costeo), y las compuertas con datos reales y el informe de cierre para Soy.

## Antes: tablero de Inicio (etapa 2.5, PR 2; fusionado, PR #43)

- **Qué se hizo** (ADR-0033): el Inicio responde "¿qué tan completo y confiable está nuestro recetario?", con 6 tarjetas, un gráfico, costos y actividad. El cocinero ve el Inicio de siempre.
- **Pruebas (2026-11-07), `npm run test` completo desde una base recién creada:** lint y tipos ✅ · Vitest 211 de 211 ✅ · pgTAP 1.983 de 1.983 ✅ · Playwright 160 de 164. Las 4 que faltaron (`fase1` y `materias-primas`, en celular y computadora) las rompió el tablero: el saludo había dejado de mostrar los roles, y la prueba encontraba dos paneles de filtros. Corregidas, `fase1`, `materias-primas`, `inicio` y `cuenta` pasaron solas, 44 de 44, sin otra corrida completa.
- **Revisión:** `db-reviewer`, `security-auditor` y `ui-reviewer`. Los graves y los medios están corregidos, salvo los dos selectores de local. Las correcciones no volvieron a revisión.
- **Decidido sin consultar, a confirmar por Joaco:** "Costo por corregir" como nombre, y que una receta que recién tiene costo se muestre como "Ahora tiene costo".
- **Falta después:** `/reportes`, que espera la decisión del PDF. Después, las compuertas con datos reales y el informe de cierre para Soy.

## Antes: calidad de datos (etapa 2.5, PR 1; fusionado, PR #42)

- **Qué se hizo** (ADR-0033): `/calidad`. Once indicadores por local, en dos ejes, y cada uno abre la lista de lo que hay que corregir. Quien ve más de un local los compara.
- **Pruebas (2026-11-06), `npm run test` completo desde una base recién creada:** lint y tipos ✅ · Vitest 209 de 209 ✅ · pgTAP 1.950 de 1.950 ✅ · Playwright 156 de 156 ✅ · formato ✅. Después cambiaron dos textos de pantalla, y `calidad` volvió a pasar sola.
- **Revisión:** `db-reviewer`, `security-auditor` y `ui-reviewer`. Los graves están corregidos y los medios también, salvo los que siguen. Las correcciones no volvieron a revisión.
- **Decisiones de Joaco:** se cuentan todas las recetas, aunque la persona no las vea, y cuentan también las sin publicar de la marca y del grupo (ADR-0033).
- **Queda sin hacer:** "Reintentar" en `app/error.tsx` usa `reset()`, que en Next 16 no vuelve a traer los datos: pasa en toda la app. La tarea de la noche no avisa si falla. La comparación muestra 20 locales como máximo.
- **Sin comprobar:** la tarea de la noche disparándose a su hora, un celular físico y los estados de carga y error en pantalla.
- **A confirmar con Joaco:** las excepciones a las reglas de tableros de ADR-0033.
- **A validar con el Controller:** las definiciones de ADR-0033 (costo completo, unidad normalizada, posible duplicado).
- **Falta después:** PR 2, el tablero de Inicio. Después, `/reportes`, que espera la decisión del PDF.

## Antes: retiro del documento de ensayo (fusionado, PR #41)

- **Qué se hizo** (ADR-0023): se retiró `core.test_documents` y `/ensayo`. Las pruebas 2, 3 y 7 de la Fase 1 pasan sobre recetas reales en `238_fase1_recetas_reales`. La auditoría vieja queda.
- **Pruebas (2026-11-05), `npm run test` completo desde una base recién creada:** lint y tipos ✅ · Vitest 201 de 201 ✅ · pgTAP 1.898 de 1.898 ✅ · Playwright 142 de 142 ✅ · formato ✅.
- **Revisión:** `db-reviewer`, `security-auditor` y `ui-reviewer`. El grave (una prueba que no podía fallar, también en `170` y `190`) y los medios están corregidos. Sus correcciones no volvieron a revisión.
- **Además:** el Inicio suma "Recetas": en el celular, el cocinero la tenía solo detrás del menú. La exportación del historial ya tiene prueba de que tapa los costos.
- **Antes de aplicar en producción:** contar las solicitudes pendientes. Las de asignar un rol van a fallar con "los permisos del rol cambiaron" y hay que pedirlas de nuevo; las de cambiar `test_documents.*`, rechazarlas. Falla cerrado.
- **GitHub Actions:** la primera corrida del PR se cortó con 80 pruebas de Playwright en verde y ninguna fallada. El trabajo tenía un límite de 45 minutos: se subió a 90. Si sigue creciendo, repartir Playwright en varios trabajos.
- **Queda sin hacer:** `formatMoney` de `lib/data.ts` quedó sin uso.
- **Falta después:** la etapa 2.5 (Inicio, `/calidad` y `/reportes`, que espera la decisión sobre el PDF) y la compuerta 2.3 con el Controller.

## Antes: escenarios (etapa 2.3, PR 3C; fusionado, PR #40)

- **Qué se hizo** (ADR-0032): `/costos/escenarios`. Se simula un precio (también de otro proveedor), un rendimiento o un gramaje en un local, y se ve cuánto cambia cada receta. Nunca toca lo oficial. Con esto se cierra el contenido de la etapa 2.3.
- **Pruebas (2026-11-04), `npm run test` completo desde una base recién creada:** lint y tipos ✅ · Vitest 202 de 202 ✅ · pgTAP 1.883 de 1.883 ✅ · Playwright 141 de 142. La que faltó (`escenarios`, celular) la rompió la prueba nueva de anchos, que no volvía al tamaño original. Corregida, `escenarios` pasó sola, 6 de 6 en celular y computadora, sin otra corrida completa.
- **Revisión:** `db-reviewer`, `security-auditor` y `ui-reviewer`. Sus graves y medios están corregidos, salvo los que siguen.
- **A confirmar con Joaco:** si un precio simulado puede completar una receta incompleta (hoy sí, con la etiqueta "Simulado"). Y lo que ya estaba: las excepciones a las reglas de tableros, la excepción a la auditoría, el aviso de costo sin porcentaje y la planilla DEMO.
- **Queda sin hacer:** los desplegables de materias primas y recetas no tienen búsqueda, y la lista de escenarios corta en 200, con aviso. Con un precio todavía en la cola, la diferencia puede ser engañosa hasta que se procese.
- **Sin comprobar:** un celular físico, un escenario archivado en pantalla, la paginación real (más de 50 recetas) y la etiqueta "No se aplica". Dos cargas a la vez tampoco se probaron.

## Antes: escalado (etapa 2.3, PR 3B; fusionado, PR #39)

- **Qué se hizo** (ADR-0032): `/recetas/[id]/escalar`, con factor, cantidades, líneas para ajustar a mano, aviso de más tandas, costo proyectado e impresión. El editor de pasos pide equipo y capacidad.
- **Pruebas (2026-11-04), `npm run test` completo desde una base recién creada:** lint y tipos ✅ · Vitest 191 de 191 ✅ · pgTAP 1.780 de 1.780 ✅ · Playwright 136 de 136 ✅ · formato ✅. Después hubo ajustes chicos: pasaron Vitest (192), `236` (48) y Playwright de `escalado` y `recetas`, sin otra corrida completa.
- **Falta:** una impresión en una impresora real, para ver los cortes de página.
- **Falta en esta etapa:** PR 3C (escenarios), con su plan. Después, retirar `core.test_documents`.
- **A confirmar con Joaco:** las excepciones a las reglas de tableros, la excepción a la auditoría, el aviso de costo sin porcentaje y la planilla DEMO.

## Antes: costos al día (etapa 2.3, PR 3A; fusionado, PR #38)

- **Qué se hizo** (ADR-0032): tarea diaria, foto de fin de mes, cierre de recálculos fallidos, aviso con impacto de costo e `integration_outbox`.
- **Pruebas (2026-11-04), `npm run test` completo desde una base recién creada:** lint y tipos ✅ · Vitest 184 de 184 ✅ · pgTAP 1.734 de 1.734 ✅ · Playwright 130 de 130 ✅ · formato ✅. Después se ajustó una prueba de `235`, que pasó sola.
- **Al retomar (Joaco):** abrir el PR de `feat/costos-al-dia` contra `main` y mirar GitHub Actions. Después, armar el plan del PR 3B.
- **Sin comprobar:** las dos tareas programadas disparándose a su hora. `ui-reviewer` no revisó este PR.
- **Falta en esta etapa:** PR 3B (escalado) y PR 3C (escenarios), cada uno con su plan. Después, retirar `core.test_documents`.
- **A confirmar con Joaco:** las excepciones a las reglas de tableros, la excepción a la auditoría en las fotos y la cola, y la planilla DEMO.

## Antes: pantallas de costos (etapa 2.3, PR 2 de 3; fusionado, PR #37)

- **Qué se hizo** (ADR-0032, sección PR 2): `/costos`, el detalle de una receta, el impacto de un precio, y el costo en la lista y la ficha de recetas.
- **Pruebas (2026-11-04), desde una base recién creada:** lint y tipos ✅ · Vitest 183 de 183 ✅ · pgTAP 1.684 de 1.684 ✅ · Playwright 126 de 128 en la corrida completa. Las 2 que faltaron (Chef, celular y computadora) esperaban un texto viejo; corregido, `costos` pasó sola en los dos proyectos. Sin otra corrida completa después.
- **Cambios contra lo anotado:** `core.test_documents` se retira en un PR aparte, y el aviso con impacto de costo pasa al PR 3.
- **A confirmar con Joaco:** las excepciones a las reglas de tableros (ADR-0032), la excepción a la auditoría en las fotos y la cola, y la planilla DEMO.
- **Falta:** PR 3 (escalado, escenarios, tarea diaria, fin de mes, `integration_outbox`, aviso con impacto), PR de retiro de `core.test_documents`, reintentar o descartar recálculos fallidos.

## Antes: motor de costos (etapa 2.3, PR 1 de 3; fusionado, PR #36)

- **Qué se hizo** (ADR-0032): cada receta tiene costo en cada local, con y sin IVA, por porción y con su confiabilidad.
  - **Cantidades congeladas al publicar:** una densidad nueva ya no mueve una receta publicada.
  - **Fotos históricas** que no cambian, y **cola de recálculo** cada minuto: aprobar un precio tarda milisegundos.
  - **Variantes:** un plato usa la variante de su local.
- **Decisiones de Joaco:** ver ADR-0032 (qué ve el Chef, qué ve Compras, cola y bajas de precio).
- **Falta en esta etapa:**
  - **PR 2:** pantallas (costos en la receta, `/costos`, impacto de un precio), mostrar los errores de la cola y retirar `core.test_documents`.
  - **PR 3:** escalado, escenarios, tarea diaria (precios con fecha futura y "desactualizado") y `integration_outbox`.
- **Compuerta 2.3:** Joaco y el Controller validan [docs/guias/costos-demo.md](guias/costos-demo.md).
- **Pruebas (2026-11-03), desde una base recién creada:** lint y tipos ✅ · Vitest 174 de 174 ✅ · pgTAP 1.642 de 1.642 ✅ · formato ✅ · Playwright 117 de 118 en la corrida completa. La que faltó (`admin`, celular) falló en la primera carga del servidor y pasó sola, en celular y computadora.
- **Producción:** Joaco lo ve después.
- **Al retomar (Joaco):**
  1. abrir el PR de `feat/costos-motor` contra `main` y mirar GitHub Actions (hay que confirmar Playwright completo);
  2. confirmar la excepción a la auditoría en las fotos y la cola (aprobada solo para el costo vigente);
  3. validar la planilla de costos DEMO con el Controller;
  4. después de fusionar, armar el plan del PR 2 (pantallas).
- **Sin causa encontrada:** una vez falló el reset de la base al iniciar el contenedor, y después anduvo cuatro veces seguidas.

## Antes: pantallas de precios (fusionado, PR #35)

- **Qué se hizo** (ADR-0029, sección "PR 2"):
  - **ficha de materia prima:** tarjeta "Precios" (solo con `prices.view`) con el costo en el local, los precios vigentes, el historial y "Proponer precio";
  - **aprobaciones:** resumen propio de los precios, con la variación contra hoy y contra hace N días; la tarjeta dice cuándo pasó a Dirección General;
  - **Panel de control → Precios:** el %, los días hacia atrás y los de desactualizado, y los días por categoría (Dirección General);
  - **subas en escalones** (respuesta 8 de Soy): migración `20261111120000_prices_lookback.sql`.
- **Revisiones:** `security-auditor` apto; `db-reviewer` y `ui-reviewer` sin graves, medios resueltos.
- **Pruebas (2026-11-03), `npm run test` completo desde una base recién creada:** lint y tipos ✅ · Vitest 174 de 174 ✅ · pgTAP 1.487 de 1.487 ✅ · Playwright 118 de 118 ✅ · formato ✅.
- **Confirmado por Joaco:** una baja grande también pasa a Dirección.

## Antes: panel de control de la estructura (rama `feat/panel-estructura`)

- **Qué se hizo** (ADR-0031): el "Panel de control" (`/configuracion`), que pidió Soy para cargar los datos reales.
  - **marcas** (alta, nombre, código y estado);
  - **locales** (alta con tipo y razón social en un paso, datos, tipo y estado);
  - **áreas** de cada local;
  - **razones sociales** (CUIT con o sin guiones, condición frente al IVA, qué locales usa cada una y cuáles no tienen).
- **Quién puede:** se carga con Superadministrador (decisión de Joaco). No cambió ningún permiso: la Directora maneja su marca, el Gerente los datos y áreas de su local, y la razón social la elige solo quien administra el grupo.
- **Base:** migración `20261110120000_org_panel.sql`. `create_restaurant` acepta tipo y razón social, y arregla un error de la Fase 1: una fecha de apertura vacía rompía el alta.
- **Revisiones:**
  - `security-auditor`: apto;
  - `db-reviewer`: sin graves, sus 2 medios resueltos;
  - `ui-reviewer`: su grave (un aviso falso de "sin razón social") resuelto.
- **Pruebas (2026-11-03), `npm run test` completo desde una base recién creada:** lint y tipos ✅ · Vitest 167 de 167 ✅ · pgTAP 1.466 de 1.466 ✅ · Playwright 110 de 110 ✅ · formato ✅.
  - La prueba `admin` («Dirección ve los 4 locales») ahora busca los 4 locales del seed por nombre y no por cantidad: el panel crea locales en la misma base. La del Gerente sigue exacta.
  - Ojo: `npm run test` corre pgTAP sobre la base que dejó la corrida anterior de Playwright. Antes de correrlo, `npm run db:reset`.
- **Fuera de esta versión:** archivar y restaurar, y el traspaso de un local.
- **Respondido por Joaco (2026-11-03):** el Gerente puede cambiar el código de su local, y los locales cerrados siguen apareciendo en «Personas por local». Queda como está.
- **Después:** con producción creada (plan Pro), Joaco y Soy cargan juntos los datos reales desde el panel.

## Antes: terceras respuestas de Soy (ADR-0030)

- **Registradas en ADR-0030.** Lo que cambia el plan:
  - **plan pago de Supabase: sí.** Joaco crea el proyecto de producción con la cuenta de Soy;
  - **datos reales:** Soy pide un **panel de control** para dar de alta marcas, locales y razones sociales; cuando esté, los cargan juntos (en producción, nunca en desarrollo);
  - **"administración maestra":** un permiso que se asigna desde el panel de roles, no un rol fijo;
  - **aprobación de recetas en varios pasos:** el "Salón" es el Gerente del local; el orden es Chef → Compras → Gerente;
  - **aviso de rendimiento:** umbral cargado a mano y aviso al Chef y al Controller;
  - **precios:** confirma la comparación contra el costo de hoy; pide además comparar contra el precio de hace 30 días (subas en escalones) y que el % lo cambie "el administrador";
  - **otros negocios:** no por ahora.
- **Próximo, en este orden:**
  1. **panel de control de la estructura del grupo** (marcas, locales y razones sociales): es lo que frena la carga real;
  2. **2.1 C, PR 2:** pantallas de precios, configuración y subas en escalones;
  3. **producción**, con la carga de datos reales junto a Soy y la compuerta 2.4;
  4. **2.3, motor de costos;** después, la aprobación en varios pasos, con su plan.
- **A confirmar con Soy:**
  - ¿"el administrador" del % es Dirección General o el Superadministrador?
  - ¿el permiso de "administración maestra" nace asignado a algún rol?
  - en una receta que usan varios locales, ¿aprueba un Gerente por local?

## Antes: etapa 2.1 C, precios (PR 1 de 2, base; fusionado, PR #32)

- **Estado:** fusionado (PR #32).
- **Qué se hizo:** migración `20261109120000_prices.sql`. Detalle en ADR-0029.
  - **razones sociales** (`org.legal_entities`) y la de cada local: deciden si el costo va con o sin IVA;
  - **precios solo de inserción y solo aprobados** (`costing.price_records`), con neto y bruto calculados por la base y el contenido del envase congelado al aprobar;
  - **aprobación:** Compras propone, aprueba el Controller y, si la variación contra el costo que se usa hoy supera el % del grupo (15 por defecto), también Dirección General;
  - **configuración del grupo** (% y días de desactualizado), solo Dirección General (`prices.configure`);
  - **qué precio vale** en un local (local → marca → grupo, el último aprobado) y el costo de una línea: `costing.resolve_price`, `resolve_prices` e `ingredient_line_cost`, nunca $ 0;
  - **el Gerente** ve los precios y costos de su local (respuesta 7 de Soy).
- **Decisiones de Joaco (2026-11-02):** 10, en ADR-0029. Entre otras:
  - el último aprobado entre varias presentaciones;
  - Controller y después Dirección;
  - la variación contra el costo que se usa hoy;
  - el contenido congelado al aprobar;
  - ninguna fecha anterior al precio que vale hoy;
  - la razón social de un local la elige solo quien administra el grupo;
  - los fletes quedan para después.
- **Revisiones:**
  - `db-reviewer`: dos pasadas; los graves y medios quedaron resueltos o aceptados por escrito;
  - `security-auditor`: cuatro pasadas; la última, **apto**, sin graves ni medios. Todos los caminos que encontraron para mover un costo sin aprobación quedaron cerrados y con prueba.
- **Pruebas nuevas:** `210`, `211` y `212` (500 materias primas por debajo de 300 ms). Snapshots actualizados a propósito: `000`, `030`, `050` y `140`.
- **Pruebas (2026-11-02), `npm run test` completo desde una base recién creada:** lint y tipos ✅ · Vitest 148 de 148 ✅ · pgTAP 1.442 de 1.442 ✅ · Playwright 98 de 98 ✅ · formato ✅.
- **Preguntas para Soy:** se le pasaron a Joaco el 2026-11-02 (plan de Supabase, datos reales del grupo, "administración maestra", pasos de aprobación y Salón, aviso de rendimiento, variación de precio y subas en escalones, otros negocios, compras excepcionales).
- **Pendiente:**
  - el PR 2, con las pantallas: precios en la ficha, proponer, la bandeja y la configuración. Tiene que pedir que no se escriban montos en el motivo;
  - **pregunta abierta para Joaco y Soy:** ¿se miden las subas en escalones (varias por debajo del %) contra el precio de hace N días?
  - **para la 2.3:** congelar la cantidad de las líneas de receta en la unidad de uso, porque hoy una densidad nueva la cambia sin aprobación.

## Antes: etapa 2.4, importar el recetario de Excel (PR 2 de 2, lector y pantallas; fusionado, PR #31)

- **Sale de la rama del PR 1** (`feat/importar-recetario`), que **ya está fusionada (PR #28)**: el PR 2 va contra `main`.
- **Estado:** fusionado (PR #31).
- **Pruebas (2026-11-02), `npm run test` completo desde una base recién creada:** lint y tipos ✅ · Vitest 161 de 161 ✅ · pgTAP 1.316 de 1.316 ✅ · Playwright 102 de 102 ✅ (con axe, en celular y computadora).
  - En la corrida anterior falló `materias-primas.spec.ts:22`: la importación de prueba creaba "MUZZA DEMO" y la búsqueda "muzz" encontraba 2. Se arregló en la causa: el Excel DEMO usa nombres que ninguna otra prueba busca ("QUESO TYBO XLS", "ZAPALLO XLS", etc.).
- **Pantallas:** miradas en capturas de celular y computadora (subir, vista previa y lista).
- **El arreglo del sellado ya está fusionado (PR #29):** esta rama trae `main` con ese cambio. Con las dos migraciones juntas, desde una base recién creada: pgTAP 1.330 de 1.330 ✅.
- **Qué se hizo** (detalle en ADR-0027, "Cómo quedó (PR 2)"):
  - **lector del Excel** en el servidor con ExcelJS 4.4.0 (`lib/imports/recipe-book.ts`), con topes contra archivos enormes;
  - **el navegador sube el Excel directo al bucket** (Vercel no acepta más de 4,5 MB por pedido) y una acción de servidor lo lee con la sesión de quien lo subió;
  - **pantallas:** `/recetas/importar` (lista), `/nueva` (subir) y `/[id]` (vista previa, confirmar materias primas o recetas, validar, cancelar, recetas creadas, problemas y su CSV). Botón "Importaciones" en Recetas;
  - **migración `20261108120000_imports_upload_checks.sql`:**
    - lee su archivo quien lo subió, mientras importe en la marca;
    - se sube solo a nombre propio;
    - la importación se registra solo sobre un archivo propio;
    - una carga cortada no se valida (`expected_rows`).
- **Excel real de Nonnos:** comprobado **solo leyéndolo**, con una prueba temporal borrada; nunca entró en la base. 161 materias primas, 65 preparaciones, 135 platos y 602 líneas, iguales al análisis inicial. Se lee en unos 15 s.
- **Revisiones:**
  - `ui-reviewer`: sin graves, 5 medios resueltos;
  - `security-auditor`: apto, sin graves. 2 de sus 3 medios resueltos;
  - `db-reviewer`: 1 grave (una prueba) resuelto; la segunda pasada, sin graves ni medios.
- **Pendiente para decidir con Joaco antes de producción:** los **archivos huérfanos** del bucket (medio 2 de seguridad). Un Excel que se subió pero no se importó queda guardado y nadie lo puede borrar. Propuesta: una limpieza programada en el servidor y una regla de cuántos días se guardan.
- **Pendiente para la próxima migración de importaciones:** que `parsed` acepte solo valores simples (menor 4 de seguridad).
- **Después del PR 2, la compuerta 2.4 (en producción):** Joaco y el Chef cargan el Excel real de Nonnos y verifican que no haya duplicados. El Excel real nunca entra en desarrollo.

## Antes: arreglo del sellado de la auditoría (fusionado, PR #29)

- **Qué pasaba:** el sellado de la auditoría y del registro de seguridad salteaba eventos nuevos en el medio de la secuencia. Eso dejaba huecos, y la verificación daba "alterado" sin que nadie hubiera tocado nada: una falsa alarma. Detalle en ADR-0028.
- **Qué se hizo:** migración `20261107120000_audit_seal_contiguous.sql`.
  - el sellado toma solo el tramo continuo de la secuencia;
  - un evento con fecha futura se rechaza, porque frenaría el sellado.
- **Pruebas:** nueva `025` (14 casos). Contra el código anterior fallan 10.
- **Revisiones:** `security-auditor` apto; `db-reviewer` sin graves. Sus menores están resueltos y el medio está documentado.
- **Pendiente antes de las importaciones grandes:** acotar la duración de las transacciones a menos que el margen del sellado (ADR-0028).

## Antes: etapa 2.4, importar el recetario de Excel (PR 1 de 2, base; fusionado, PR #28)

- **Qué se hizo:** migración `20261106120000_imports.sql`. Detalle en ADR-0027.
  - zona intermedia con vista previa, sin tocar nada oficial;
  - confirmación en dos pasos: Compras confirma las materias primas y la cocina las recetas, que quedan en borrador;
  - sin duplicados (caso 8);
  - las reglas del recetario: alcance, unidades, círculos y niveles;
  - precios aparte, solo para quien ve precios.
- **Decisiones de Joaco (2026-10-31):**
  - precios del Excel como prueba;
  - "Plato finalizado" son los platos de la carta;
  - se conservan los códigos con el prefijo de la marca;
  - un importador para las tres marcas;
  - ExcelJS en el servidor;
  - dos pasos;
  - el Chef no ve precios;
  - se acepta el riesgo de la carga de filas.
- **Revisiones:**
  - `security-auditor`: apto en la segunda pasada;
  - `db-reviewer`: 3 graves en total (2 en la primera pasada y 1 en la segunda), todos reproducidos, resueltos y con prueba.
- **Pruebas (2026-10-31):** pgTAP 1.306 de 1.306 ✅ (nuevas `200`, `201` y `205`) · lint, tipos y Vitest 145 ✅ · Playwright 88 de 88 ✅.
- **Datos reales:** el Excel de Nonnos sigue fuera del repositorio y nunca se carga en desarrollo. Se carga en producción con el PR 2.
- **Encontrado al fusionar (problema de la Fase 1, va en un PR aparte):** el sellado del registro de seguridad (`audit.seal_security_events`, que corre a los 7 minutos de cada hora) toma los eventos de más de 10 minutos aunque queden huecos en la secuencia. Si un evento con número más bajo es más nuevo, el sello deja un hueco y `verify_security_seals` lo marca inválido: una falsa alarma de registro alterado. Pasó en local al reiniciar la base a las 16:06 (la prueba `060` falla si el sellado corre dentro de los 10 minutos posteriores a un `db reset`). En producción puede pasar con transacciones cruzadas. **Arreglo:** sellar solo el tramo continuo de la secuencia, y revisar `audit.seal_events`, que podría tener la misma forma.
- **Próximo:** PR 2 de la importación:
  - lector con ExcelJS;
  - Excel ficticio de prueba;
  - pantallas de vista previa y confirmación;
  - CSV de errores escapado.

## Antes: etapa 2.2 B, subrecetas y variantes (PR 2 de 2, pantallas; fusionado, PR #27)

- **Ya fusionados:** el PR 1 (base, #25) y los avisos de la respuesta 5 de Soy (#26).
- **Qué se hizo:** sin migraciones nuevas (solo un aviso DEMO en el seed). Detalle en ADR-0025 (PR 2).
  - el buscador del editor trae materias primas y preparaciones;
  - en la ficha: "Recetas que la usan como preparación", variantes de local con el formulario para crear una, y las diferencias con la maestra;
  - la vista de cocina enlaza cada preparación con su ficha;
  - la lista tiene el filtro "Variantes de local";
  - "Aprobaciones" tiene la sección "Avisos de recetas".
- **Revisiones:**
  - `ui-reviewer`: sin graves; 5 medios resueltos;
  - `security-auditor`: apto, sin graves ni medios.
- **Pantallas:** miradas en capturas de celular y computadora.
- **Pruebas (2026-10-30):**
  - **antes de las correcciones de las revisiones, `npm run test` completo:** lint y tipos ✅ · Vitest 147 de 147 ✅ · pgTAP 1.209 de 1.209 ✅ · Playwright 98 de 98 ✅;
  - **después de las correcciones:** lint, tipos y Vitest de líneas ✅, y Playwright de recetas y subrecetas 18 de 18 ✅;
  - **corrida final (2026-10-31), con todas las correcciones:** lint y tipos ✅ · Vitest 148 de 148 ✅ · pgTAP 1.209 de 1.209 ✅ · Playwright 98 de 98 ✅.
  - Ojo: si Playwright falla en masa en el ingreso con "name resolution failed", el contenedor de Edge Functions quedó apagado (`docker start supabase_edge_runtime_grupo-lf`). Pasó el 2026-10-31.
- **Excel de Nonnos:** está en `C:\Users\julym\Downloads\proyecto Lucho\recetarios\`, fuera del repositorio. Análisis hecho: 294 insumos, 65 pre-elaborados y 66 platos.

## Antes: segundas respuestas de Soy (ADR-0026)

- **Registradas en ADR-0026.** Lo que cambia el plan:
  - **precios (2.1 C):** vienen de un sistema futuro de lectura de facturas; mientras tanto, valores simbólicos. La 2.1 C se achica a guardar precios con historia y aprobación;
  - **avisos de recetas:** a los locales que usan el plato. Ya aplicado en la rama de subrecetas;
  - **aprobación de recetas en varios pasos** (Chef, Compras y Salón, configurable): cambia el motor de aprobaciones y necesita su propio plan;
  - **alérgenos:** un rol nuevo, "Auditor externo de alérgenos", con su usuario;
  - **traspaso de local:** las recetas propias pasan al local nuevo;
  - **compuerta de la Fase 2:** todas las recetas las aprueban el Chef y la administración, no 20;
  - **Excel del recetario de Nonnos:** se importa. **El archivo no llegó al chat**: hay que dejarlo en la carpeta del proyecto.
- **Abierto con Soy:** precio mientras no haya facturas, umbral de rendimiento, "Salón" y pasos de aprobación, quién es la "administración maestra", otros negocios.

## Antes: etapa 2.2 B, subrecetas y variantes (PR 1 de 2, base, rama `feat/recetario-subrecetas`)

- **Qué se hizo (PR 1, base):** migración `20261104120000_recipes_subrecipes.sql`. Detalle en ADR-0025.
  - una línea de receta puede ser una preparación (subreceta), que usa siempre su versión vigente ("cambian solos", respuesta 10 de Soy);
  - sin círculos (caso 10), hasta 10 niveles, al alcance del plato y con una unidad como la de su rendimiento;
  - los alérgenos bajan por las preparaciones (caso 23);
  - al publicarse una preparación que otros usan, se avisa al Chef de cada plato y a Compras, Dirección y Gerencia de los locales que lo usan (caso 26, respuesta 5 de Soy, ADR-0026);
  - variantes locales: las crea el Chef Ejecutivo; al publicarse, el local deja de usar la maestra;
  - el editor de componentes ya guarda bien las líneas de preparación (las pantallas nuevas van en el PR 2).
- **Revisiones:**
  - `security-auditor`: apto, con 3 medios resueltos;
  - `db-reviewer`: 1 grave (el límite de niveles solo miraba hacia abajo, y un plato con harina en el nivel 17 decía "sin gluten verificado") y 4 medios, todos resueltos. Detalle en ADR-0025.
- **Pruebas (2026-10-30, después de las revisiones):** lint y tipos ✅ · Vitest 145 de 145 ✅ · pgTAP 1.209 de 1.209 ✅ (la nueva `190` tiene 79 y la `195` mide el volumen) · Playwright 88 de 88 ✅.
- **Para que decida Joaco (ADR-0025):**
  - ¿un plato se puede usar como preparación de otro (por ejemplo, un combo)?
  - ¿las diferencias de una variante las ve también el Jefe de Cocina del local, aunque ya no vea la maestra?
- **Próximo:** PR 2 (pantallas: buscador de preparaciones, "Dónde se usa", crear variante y sus diferencias, avisos en `/aprobaciones`).

## Antes: etapa 2.2 A, recetas (PR 3 de 3, fotos; fusionado, PR #24)

- **La rama sale de `feat/recetario-pantallas`:** fusionar en orden `docs/respuestas-soy`, `feat/recetario-pantallas` y este.
- **Qué se hizo:** fotos de las recetas en Supabase Storage (bucket privado `recipe-media`). Son parte de la versión: se agregan en un borrador, pasan por la revisión y la cocina ve las de la vigente. Detalle en ADR-0023 (PR 3).
- **Revisiones:** `security-auditor` apto (3 medios resueltos); `ui-reviewer` sin graves (4 medios resueltos).
- **Pruebas (2026-10-30, `npm run test` completo):** lint y tipos ✅ · Vitest 141 de 141 ✅ · pgTAP 1.128 de 1.128 ✅ (la nueva `180` tiene 31) · Playwright 88 de 88 ✅.
- **Cambio de plan:** el retiro del documento de ensayo de la Fase 1 pasa a la 2.3 (ADR-0023).
- **Con esto termina la 2.2 A.** Para la compuerta de la 2.2 falta que un Chef cargue una receta completa sin ayuda en staging (antes: categorías y materias primas cargadas allá).

## Antes: etapa 2.2 A, recetas (PR 2 de 3, pantallas, rama `feat/recetario-pantallas`)

- **La rama sale de `docs/respuestas-soy`:** fusionar primero ese PR y después este.
- **Qué se hizo:** lista, alta, ficha por bloques con editores de componentes y pasos, vista de cocina, la bandeja con el resumen de la versión, "Dónde se usa" en materias primas y categorías de recetas en la configuración. Detalle en ADR-0023 (PR 2).
- **Revisiones:** `security-auditor` apto; `ui-reviewer` con 2 graves y 8 medios, todos resueltos.
- **Pruebas (2026-10-30, `npm run test` completo):** lint y tipos ✅ · Vitest 141 de 141 ✅ · pgTAP 1.097 de 1.097 ✅ · Playwright 86 de 86 ✅ (la nueva `recetas.spec` recorre alta, edición, "salir y volver", revisión, aprobación y vista de cocina).
- **Pantallas:** miradas en capturas de celular y computadora.
- **Para el Chef en staging (compuerta de la 2.2):** primero, categorías y materias primas cargadas en staging.
- **Próximo:** PR 3 (fotos y retiro del documento de ensayo de la Fase 1).

## Antes: respuestas de Soy (ADR-0024)

- **Respondidas:** orden de precios (con aviso de dónde se hereda), IVA (costo sin IVA recuperable, mostrar con y sin IVA, precio "ingresado" sin factura, razón social por local, fletes aparte), quién aprueba precios (Dirección con un porcentaje configurable), plazo de precio viejo, rendimiento aprobado con alertas de desvío, el Gerente ve costos de su local, Superadmin con permisos del recetario, Compras de grupo, subrecetas que cambian solas con avisos, Pariggi como proveedor externo, alérgenos firmados por un externo, quiénes validan.
- **Sin respuesta:** con qué producto se costea si hay varios (4) y el Excel del recetario actual (14). Las 20 recetas reales (15) y la lista de marcas y locales (16), las pasa después.
- **A confirmar con Soy:** los puntos marcados en ADR-0024 (fletes, razón social compartida, cómo se mide la variación de precio, umbral de alerta de rendimiento, a quién avisar por una subreceta, cómo firma el externo de alérgenos, quién valida qué).
- **Siguen pendientes de Joaco (ADR-0023):** si quien redactó un borrador puede aprobarlo, y si en un traspaso de local pasan sus recetas.
- **Staging:** crear las categorías reales en Materias primas → Configuración, con un usuario de Compras o Superadministrador.

## Antes: etapa 2.2 A, recetas (PR 1 de 3, base; fusionado, PR #22)

- **Qué se hizo (PR 1, solo base):**
  - migración `20261101120000_recipes.sql`: siete tablas en `recipes` (categorías, recetas, versiones, líneas, pasos, dependencias y asignaciones);
  - versiones con aprobación: aprobar = publicar, y quien pidió la revisión no aprueba;
  - ficha de cocina sin valores económicos, camino crítico, alérgenos propagados y diferencias entre versiones;
  - seed con 20 recetas DEMO; el esquema `recipes` se expone por la API y entra en los tipos y el diccionario.
  - Detalle, revisiones y decisiones en ADR-0023.
- **Revisiones:**
  - `security-auditor`: apto, con sus 3 medios resueltos;
  - `db-reviewer`: 2 graves (rendimiento de las políticas y del camino crítico) y 6 medios, todos resueltos. Las políticas pasaron de 2,7 segundos a menos de 35 ms con 2.000 recetas (prueba `175`).
- **Pruebas (2026-10-29, `npm run test` completo):** lint y tipos ✅ · Vitest 141 de 141 ✅ · pgTAP 1.094 de 1.094 ✅ (la `170` tiene 97 y la `175` mide el volumen) · Playwright 80 de 80 ✅.
- **Pendiente de Joaco (ADR-0023):**
  - ¿quien redactó el borrador puede aprobarlo si la revisión la pidió otra persona?
  - en un traspaso de local, ¿pasan sus recetas y asignaciones?
- **Próximo de la 2.2 A:** PR 2 (pantallas: lista, editor, vista de cocina, bandeja) y PR 3 (fotos y retiro del documento de ensayo de la Fase 1).

## Antes: configuración del catálogo (fusionado, PR #21)

- **Por qué:** en staging no se podía cargar ninguna materia prima. Cada una necesita una categoría, las categorías solo las cargaba el seed (que no corre en staging) y no había cómo crearlas. Lo detectó Joaco.
- **Qué se hizo:**
  - migración `20261031120000_catalog_settings.sql`: crear, renombrar y dar de baja categorías (`catalog.manage` de grupo) y procesos de rendimiento (`yields.approve` de grupo). Nada en uso se da de baja;
  - pantalla `/materias-primas/configuracion`, con enlace desde la lista de materias primas;
  - el alta de materia prima sin categorías lleva a la configuración;
  - una baja y una carga al mismo tiempo ya no se cruzan (trigger con `for share`, probado a mano con dos sesiones).
  - Detalle en ADR-0022.
- **Pruebas (2026-10-29, `npm run test` completo, después de las revisiones):**
  - lint y tipos ✅;
  - Vitest 141 de 141 ✅;
  - pgTAP 995 de 995 ✅ (la nueva `160` tiene 44);
  - Playwright 80 de 80 ✅ (celular y computadora, con axe).
- **Pantalla:** mirada en capturas de celular y computadora.
- **Revisiones:** `security-auditor` apto; `db-reviewer` y `ui-reviewer` sin graves. Todo lo medio y lo menor que valía la pena, resuelto (ADR-0022).
- **Arreglo de paso en la 2.1 B:** la prueba `150` usaba la fecha UTC y fallaba después de las 21 h de la Argentina. Ahora usa la fecha de la Argentina, como la base.
- **Pendiente de Joaco:**
  1. abrir el PR y fusionarlo con "Pruebas" en verde;
  2. en staging, entrar con alguien que tenga `catalog.manage` de grupo (Superadministrador o Compras de grupo) y crear las categorías reales en Materias primas → Configuración;
  3. recién ahí se pueden cargar materias primas en staging.
- **Próximas etapas:** 2.2 A (recetas sin subrecetas ni Pariggi; no depende de Soy), 2.2 B y 2.1 C (necesitan respuestas de Soy).

## Antes: etapa 2.1 B terminada (fusionada, PR #20)

- **Qué se hizo:**
  - migración `20261030120000_catalog_yields.sql`: procesos, estándar de rendimiento con aprobación y ensayos (solo de inserción);
  - sección "Rendimientos" en la ficha de la materia prima: registrar un ensayo y proponer un estándar;
  - la aprobación usa la bandeja `/aprobaciones`, que ahora muestra "80,0 %" y "se expande ×2,5";
  - seed: persona nueva `chefgrupo@ejemplo.test` (Chef Ejecutivo de todo el grupo), 5 procesos, 2 estándares y 2 ensayos DEMO.
  - Detalle y decisiones de Joaco en ADR-0021.
- **Pruebas (2026-10-29):**
  - lint y tipos ✅;
  - Vitest 137 de 137 ✅;
  - pgTAP 951 de 951 ✅ (la nueva `150` tiene 61);
  - Playwright 70 de 72 en la corrida completa; las 2 que fallaron eran de `rendimientos.spec` por un selector ambiguo de la prueba (no de la app). Se corrigió y esa prueba pasó 4 de 4. **Falta una corrida completa final**, que corre igual en GitHub Actions al abrir el PR.
- **Revisiones:** `security-auditor`, `db-reviewer` y `ui-reviewer` sin graves; sus medios resueltos (ADR-0021).
- **Aviso:** la prueba de rendimiento de la Fase 1 (`110`, A10) una vez dio 311 ms (límite 300) con la máquina cargada; repetida, pasó 3 de 3. No se tocó. Si se repite, revisar.
- **Pendiente de Joaco:** abrir el PR y fusionarlo con "Pruebas" en verde. Staging publica solo la migración nueva.
- **Próximas etapas:** 2.2 (recetas; necesita las decisiones 1 y 6 de Soy) y 2.1 C (precios; necesita las respuestas de Soy sobre precios).

## Antes: etapa 2.1 A terminada (fusionada, PR #19)

- **Qué se hizo:**
  - migraciones `20261028120000_recipes_permissions.sql`, `20261028120100_catalog.sql` y `20261029120000_catalog_review_fixes.sql`;
  - pantallas `/materias-primas`, `/nueva` y `/[id]`;
  - seed con 50 materias primas DEMO;
  - diccionario `docs/modulos/02-recetario-diccionario.md`.
  - Detalle en ADR-0020.
- **Pruebas (2026-10-29, `npm run test` completo):**
  - lint y tipos ✅;
  - Vitest 126 de 126 ✅;
  - pgTAP 889 de 889 ✅;
  - Playwright 68 de 68 ✅.
- **Revisiones:**
  - `security-auditor`: apto, sin graves;
  - `db-reviewer`, segunda revisión: sin graves, con sus dos medios resueltos;
  - `ui-reviewer`: sin graves, con sus medios resueltos.
  - Lo que queda para más adelante está en ADR-0020 (sección Revisiones) y en el plan.
- **Arreglo que toca la Fase 1:** el selector de local usaba un id fijo. Como Next guarda ocultas las pantallas anteriores, quedaba repetido; ahora usa `useId`. La prueba de Playwright de Materias primas controla que no haya ids repetidos.
- **Pendiente de Joaco:** abrir el PR y fusionarlo con "Pruebas" en verde. Staging publica solo la migración nueva.
- **Próxima etapa:** 2.1 B (rendimientos). No depende de Soy.
- **Pendiente de Soy** (la lista detallada se le pasó a Joaco el 2026-10-29):
  - precios: orden por local, IVA, quién aprueba y aumento grande, plazo, producto preferido;
  - rendimiento aprobado;
  - qué ve el Gerente (N2) y los permisos del Superadministrador;
  - Compras por marca;
  - subrecetas y Pariggi;
  - quién valida los alérgenos;
  - quiénes validan cada etapa;
  - el Excel del recetario actual y las 20 recetas reales;
  - la lista de marcas y locales;
  - el plan Pro de Supabase para producción.
- **Supabase local:** después de cambiar `api.schemas`, hay que reiniciarlo (`npx supabase stop` y `start`).

## Staging (funciona desde el 2026-10-28)

- **La primera publicación completa salió en verde** el 2026-10-28, después del PR #17:
  - base, funciones y configuración en el Supabase de staging;
  - la app en `https://restaurante-100-digital.vercel.app`.
- **De ahora en más se publica sola:** con cada push a `main` y "Pruebas" en verde. Las personas de prueba se cargan solo a mano, una vez, con la casilla.
- **Pendiente de Joaco:**
  - confirmar que las personas de prueba se cargaron y que se puede entrar;
  - activar la doble verificación en las 7 cuentas con MFA (`superadmin`, `direccion`, `direccion2`, `director`, `gerente`, `gerente2` y `controller`), con `STAGING_DEMO_ADMIN_PASSWORD`;
  - si el ingreso falla, revisar que `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` no tenga un salto de línea al final en Vercel;
  - proteger `main` en GitHub, ahora que tiene el permiso: que nada entre sin PR ni con "Pruebas" en rojo. Está postergado desde la Fase 0.
- **A verificar en staging** (ADR-0018 y ADR-0014):
  - que `config push` haya aceptado `email_sent = 2`;
  - el límite por IP del ingreso, mandando `x-client-ip` y `x-forwarded-for` falsos.
- **Supabase está en el plan gratis:** pausa el proyecto tras unos 7 días sin uso. Se reactiva con "Restore project", sin perder datos.
- **Errores corregidos en la primera publicación, en orden** (además del PR #12, el espacio faltante en los comandos de Supabase):
  1. **Error del flujo (PR #15, fusionado).** La app recibía el proyecto como salida de la parte de la base, pero GitHub vacía las salidas que coinciden con un secreto (`STAGING_PROJECT_REF`). Ahora la app lo lee de `config.toml`, y el error muestra la URL encontrada.
  2. **Error de Vercel (corregido por Joaco).** `NEXT_PUBLIC_SUPABASE_URL` tenía un salto de línea al final. Joaco lo reescribió a mano. **Falta confirmar** que la publishable key no tenga el mismo problema: el flujo no lo controla en esa variable.
  3. **Error del flujo (PR #16, fusionado).** La lista de variables permitidas no aceptaba `VERCEL` (con valor `"1"`), una variable que agrega Vercel. La prueba nueva fija qué variables pasan y cuáles no.
  4. **Error del flujo (PR #17, fusionado).** `vercel inspect` no lee `VERCEL_ORG_ID`. Sin `--scope`, busca en la cuenta personal del dueño del token, y el token solo alcanza al equipo de Soy. Ahora lleva `--scope "$VERCEL_ORG_ID"`.

## Al retomar: Fase 2 (recetario)

- **Documento de Soy:** [docs/fases/fase-2-recetario.md](fases/fase-2-recetario.md). Está completo; el diagrama de la sección 5 y la tabla de la sección 20 se pasaron desde capturas.
- **Plan:** [docs/fases/fase-2-plan.md](fases/fase-2-plan.md). Aprobado por Joaco el 2026-10-28, con N1, N4 y la regla de que un precio cuenta recién cuando se aprueba (ADR-0020).
- **Decisiones de Soy:** las 8 de la sección 22, más N2, N3, N5, N6 y el "aumento grande". Joaco las ve con Soy más adelante.
  - Sin la decisión 3 (IVA) y la N6 (qué producto de compra usa el motor), la etapa 2.1 puede construir el catálogo, pero no cerrar los precios.
- **Plantilla de Excel v0 (borrador):** [docs/plantillas/plantilla-recetario-v0.xlsx](plantillas/plantilla-recetario-v0.xlsx). Se ajusta cuando llegue el Excel actual del recetario, que hay que pedirle a Soy.
- **Ya confirmado (2026-10-28):**
  - `grupo-lf-staging` está en la organización de Soy;
  - Vercel tiene plan Pro;
  - Supabase sigue en el plan gratis: alcanza para staging; para producción hace falta el plan Pro.
- **Demo local:**
  - para levantarla hace falta `.env.local`, copiado de `.env.example`;
  - si el ingreso da "name resolution failed", falta el contenedor de Edge Functions: `npx supabase stop` y después `npx supabase start`.

## Historia: staging bloqueado por el ambiente de GitHub (resuelto el 2026-10-28)

La causa era la primera de las dos: Joaco no tenía permiso de administrador.

- **Qué pasa:**
  - "Publicar en staging" frena en el primer control: "STAGING_PROJECT_REF no coincide con [remotes.staging]". Pasó dos veces, la segunda después de que Joaco volvió a cargar el secreto.
  - El código está bien: el mismo `awk`, corrido sobre `main`, da exactamente `tdbciscmemfdwjttgurj`. Entonces, el secreto le llega al flujo vacío o distinto.
  - El control funcionó como se esperaba: no se tocó nada en Supabase ni en Vercel.
- **Causa probable:**
  - Joaco abre `https://github.com/GRUPO-LOPEZ/RESTAURANTE-100-DIGITAL/settings/environments` y le da "página no encontrada". Eso pasa por una de dos razones:
    1. **Joaco no es Admin del repositorio** (sin la pestaña Settings, GitHub responde 404). Soy le da el rol Admin en **Settings → Collaborators and teams**, o carga él los secretos.
    2. **El plan gratis de GitHub no tiene ambientes en repositorios privados** (hacen falta Pro, Team o Enterprise). Si es esto, decide Soy:
       - **A (recomendada):** pasar la organización a GitHub Team. Producción va a necesitar ambientes con aprobación de todos modos.
       - **B:** usar secretos del repositorio. Eso afloja la seguridad, porque cualquier rama las alcanza, y obliga a cambiar el flujo y el ADR-0018.
  - **Falta que Joaco diga** si ve la pestaña Settings del repositorio, para saber cuál de las dos es.
- **Cuando se destrabe:**
  - crear el ambiente `staging` (con la regla de rama `main`) y sus 9 secretos (`docs/guias/staging.md`, sección 3);
  - correr **Actions → Publicar en staging → Run workflow** con "Cargar las personas y datos de prueba";
  - activar la doble verificación en las 7 cuentas con MFA.
  - Si el error persiste con el ambiente bien armado, agregar al control un mensaje que diga si el secreto llega vacío o con otro largo, sin mostrar el valor.
- **Ojo:**
  - `https://restaurante-100-digital.vercel.app/ingresar` ya muestra la pantalla de ingreso, pero **no la publicó nuestro flujo**. Es casi seguro de cuando el proyecto de Vercel estuvo conectado al repositorio, antes de desconectarlo.
  - No sirve como prueba de que staging funciona.
- **PR #12** corrigió un espacio que faltaba en los 4 comandos de la CLI de Supabase del flujo (`supabaselink`). La prueba de Vitest ahora exige el comando completo.
- **Sin instalar en esta compu:** GitHub CLI (`gh`). Por eso Claude Code no puede ver las corridas de Actions del repositorio privado. Para instalarlo: `winget install GitHub.cli` y `gh auth login`.

## Antes (2026-10-27): staging listo para PR

Plan aprobado: `C:\Users\julym\.claude\plans\silly-cuddling-ocean.md`. Decisión: ADR-0018. Guía para Joaco: `docs/guias/staging.md`.

- **Proyecto de Supabase:** `grupo-lf-staging`, Reference ID `tdbciscmemfdwjttgurj`. **Falta que Joaco confirme** que está en la organización de Soy.
- **Decisiones de Joaco:**
  - **2026-10-26:**
    - personas de prueba con un script propio de staging;
    - sin servicio de correo propio por ahora;
    - la app la publica GitHub Actions en Vercel.
  - **2026-10-27:**
    - CLI de Vercel como devDependency exacta (63.1.2);
    - dos contraseñas de demo;
    - el token personal de Supabase se acepta hasta antes de producción.
- **Hecho y probado en local:**
  - `[remotes.staging]` en `config.toml` (la CLI lo acepta);
  - el flujo `deploy-staging.yml`, en dos jobs, con las claves paso por paso;
  - `supabase/staging/demo-data.sql`: carga 12 personas, una segunda corrida no cambia nada, aborta con otros datos y sin contraseña no arranca. Con las contraseñas: el cocinero entra solo con la suya y Dirección con la de los roles con doble verificación. La auditoría guarda el número de corrida.
- **Pruebas (2026-10-27):**
  - formato, lint y tipos ✅;
  - Vitest 115 de 115 ✅;
  - pgTAP 785 de 785 ✅;
  - Playwright 60 de 60 ✅.
- **Revisiones:**
  - **`security-auditor`:**
    - primera revisión: NO APTO, con 1 grave y 5 medios;
    - segunda revisión: **apto**, con un medio nuevo (N1, el token de Vercel durante el armado de la app);
    - N1 y los menores fáciles están corregidos; lo que queda está aceptado con motivo en el ADR.
  - **`db-reviewer`:** sin graves; sus medios están corregidos.
- **`npm audit`:**
  - sobre lo que se publica (`--omit=dev`): 0 vulnerabilidades;
  - completo: unas 30 altas y 1 crítica, todas de la CLI de Vercel; aceptado en el ADR.
- **Bloqueantes para producción (ADR-0018):**
  - mover staging a una organización de Supabase y a un equipo de Vercel aparte, con tokens de cuentas técnicas;
  - fijar las acciones de GitHub por SHA;
  - revisar `npm ci --ignore-scripts`.
- **A verificar en la primera corrida de staging:**
  - que `db push` funcione sobre Supabase alojado;
  - que `config push` acepte `email_sent = 2`;
  - que `vercel build` funcione sin token;
  - el límite por IP del ingreso, mandando `x-client-ip` y `x-forwarded-for` falsos.
- **Pendientes de Joaco:**
  - ~~abrir el PR de `chore/staging`~~ (fusionado, PR #11);
  - el PR `docs/estado-fase-1-en-main` sigue sin abrir (es solo documentación; se puede cerrar sin fusionar, porque este estado lo reemplaza);
  - seguir la guía: Vercel a nombre de Soy y los secretos en el ambiente `staging` de GitHub.

## Las 6 preguntas pendientes (terminadas en local, 2026-10-23)

Decisiones en ADR-0017. Migración `20261023120000_old_questions.sql`, pruebas `130_old_questions.test.sql`.

1. Quitarle el rol a otro superadmin lo aprueba Dirección. También suspender o dar de baja su cuenta (Joaco, 2026-10-23, por la revisión de base).
2. Un local o una marca cerrados o borrados dejan de dar permisos; los roles de marca y de grupo siguen viendo su historia.
3. A alguien de Dirección lo da de baja o lo reactiva el superadmin u otra persona de Dirección, con la aprobación de otra persona de Dirección. Si no hay quién apruebe, se rechaza de entrada.
4. Un rol sensible lo aprueba Dirección o el Director de Marca de ese lugar, y el Director solo si tiene todos los permisos del rol (Joaco, 2026-10-23). El Controller y la Chef ya no lo aprueban.
5. La reactivación ya funcionaba así; hay prueba.
6. El bloqueo a propósito de una cuenta pasa a "antes de producción", con dispositivo de confianza.

**Rendimiento:**

- El tablero de usuarios bajó de 213–668 ms a 55–123 ms.
- El historial filtrado, de 147–374 ms a 129–205 ms.
- Cómo: índices por tabla en la auditoría, planes con los valores reales y costos calculados una vez por consulta.

**Revisiones:**

- `db-reviewer`: un hallazgo grave (suspender o dar de baja a otro superadmin al instante) y medios; todos corregidos o decididos por Joaco.
- `security-auditor`: sin graves. Medios corregidos: varios grupos y persona borrada.
- `ui-reviewer`: sin graves. Medios corregidos: la ficha recibe de la base si una acción va con aprobación, con aviso destacado y botón "Pedir…"; la prueba de pantalla limpia pedidos viejos antes de empezar.

**Decidido por Joaco (2026-10-23):** el rol Director de Marca solo se da para una marca (`20261023150000_brand_director_scope.sql`).

**Verificación completa (2026-10-23, `npm run test` desde una base nueva, sin nada más corriendo, con todos los cambios):**

| Prueba                                                                   | Resultado     |
| ------------------------------------------------------------------------ | ------------- |
| Formato, lint y tipos                                                    | ✅            |
| Lógica y configuración (Vitest)                                          | ✅ 95 de 95   |
| Base de datos (pgTAP), con A10                                           | ✅ 781 de 781 |
| Pantallas en celular y computadora, con accesibilidad (Playwright + axe) | ✅ 60 de 60   |

## Alineación de la Fase 1 con el documento de Soy (terminada en local)

Plan aprobado: `C:\Users\julym\.claude\plans\dapper-dazzling-haven.md`. Decisiones y diferencias que quedan: ADR-0015. Informe para Soy: `docs/fases/fase-1-cierre.md`.

**Qué se hizo:**

- **Base de datos.** Cuatro migraciones nuevas:
  - `20261021180000_phase_doc_enums.sql`
  - `20261021180100_align_with_phase_doc.sql`
  - `20261021190000_phase_doc_features.sql`
  - `20261021200000_phase_doc_screens.sql`

  Contenido:
  - nombres y columnas de las secciones 4 a 7;
  - estados activo, suspendido y desactivado;
  - membresías con lugar y fechas;
  - permisos nuevos;
  - avisos dentro de la app;
  - tabla de ensayo;
  - historial con filtros y exportación;
  - tablero de control;
  - sesiones cerradas que dejan de operar en el momento.

- **Pantallas:**
  - recuperar la contraseña;
  - "recordar sesión";
  - mi cuenta;
  - selector de local;
  - tablero de usuarios y lista con filtros;
  - ficha;
  - roles y permisos;
  - bandeja con el antes y el después;
  - historial con filtros y CSV;
  - ensayo;
  - menú y filtros plegables en el celular.
- **Revisiones:**
  - `db-reviewer` y `security-auditor`, en los tres pasos de base;
  - `ui-reviewer`, en las pantallas.

  Graves y medios corregidos. Lo que queda abierto está en ADR-0015.

- **Ajuste de configuración local:** el límite de ingresos de Auth subió de 30 a 300 cada 5 minutos, **solo en `supabase/config.toml`** (local y CI), porque la suite de pantallas ingresa muchas veces desde la misma IP. Staging y producción conservan el suyo.
- **Diccionario de datos:** se regenera con `npm run db:dictionary` (script nuevo, `scripts/data-dictionary.mjs`).

**Respuestas de Joaco a las 9 preguntas (2026-10-22), ya implementadas** (detalle en ADR-0015 y ADR-0016):

1. La Chef **no** publica lo que ella misma mandó a revisión: lo publica otra persona. La base lo rechaza y la pantalla no le ofrece el botón.
2. El último acceso, el primer ingreso, quién invitó y los motivos de suspensión o baja los ve solo quien administra a la persona: permiso nuevo `users.view_admin_details` (Superadmin, Dirección, Director de Marca y Gerente), sobre **todos** sus roles.
   - La tabla de personas ya no entrega esas columnas por la API (hallazgo grave de seguridad, corregido).
   - La bandeja oculta el motivo de una baja a quien no administra ni decide.
   - El historial los sigue mostrando a quien tiene `audit.view`, porque es para auditar (decisión de Joaco).
3. Los permisos de ensayo sumados quedan aprobados.
4. Los gráficos usan tonos fuertes (`chart-strong-*`, 3:1 o más sobre el fondo); los pasteles quedan para fondos.
5. Todos los KPI del tablero se comparan con hace 7 días, con la fecha a la vista.
6. React Hook Form en todos los formularios: errores debajo de cada campo antes de enviar, con el mismo esquema que el servidor (`lib/forms/schemas.ts`). El adaptador de Zod es propio, porque `@hookform/resolvers` choca con las dependencias del proyecto (ADR-0016).
7. "Recordar mi sesión" viene sin marcar.
8. Exportación sin límite de frecuencia; queda el tope por archivo.
9. El lugar donde trabaja una persona limita sus roles. La base no deja terminar una membresía que cubre un rol, y el traspaso de un local lleva la membresía al local nuevo.

**También se corrigió:**

- el encabezado del celular;
- "Grupo Grupo Demo";
- en `docs/modulos/00-identidad.md`, la tabla de roles copiada de Soy, que una edición anterior había pisado por error.

**Revisiones:**

- `db-reviewer`: sin graves. Medios corregidos: un bloqueo entre transacciones en las membresías, el criterio de "administra" y pruebas más precisas.
- `security-auditor`: 1 grave (las columnas de la tabla de personas) y 4 medios, corregidos. El del historial quedó como excepción decidida por Joaco.
- `ui-reviewer`: 1 grave corregido. Sin JavaScript, el formulario se enviaba por la dirección; ahora va siempre por POST y hay una prueba que lo controla. También se corrigieron los medios:
  - el foco y el aviso para lectores de pantalla;
  - la invitación con el mismo esquema;
  - la leyenda del gráfico;
  - los mensajes en inglés.

**Verificación completa (2026-10-22, `npm run test` desde una base nueva, sin nada más corriendo en paralelo):**

| Prueba                                                                   | Resultado     |
| ------------------------------------------------------------------------ | ------------- |
| Formato, lint y tipos                                                    | ✅            |
| Lógica y configuración (Vitest)                                          | ✅ 95 de 95   |
| Base de datos (pgTAP), con A10 por debajo de 300 ms                      | ✅ 736 de 736 |
| Pantallas en celular y computadora, con accesibilidad (Playwright + axe) | ✅ 58 de 58   |

Además se miró la pantalla real: el tablero en computadora y celular, el error por campo y la ficha vista por el auditor.

**Notas para trabajar en local:**

- **Las pruebas de pantalla no se corren dos veces a la vez.** Comparten los usuarios de prueba: una corrida en paralelo bloquea cuentas y cierra sesiones de la otra, y aparecen fallas que no son del código (pasó el 2026-10-22).
- **Antes de una demo, correr `npm run db:reset`:** las pruebas automáticas dejan datos en la base local.
- **Para abrir la app en local hace falta `.env.local`,** copiado de `.env.example`, que tiene los valores públicos de desarrollo local.
- **En una base recién cargada, "Cuentas activas" dice "+20 contra el …":** la comparación usa la historia de la auditoría, y las personas de prueba se crean al cargar la base.

**Para la Fase 2:** llevar la regla "quien manda a revisión no publica" al trigger de versiones de las recetas reales (revisión de seguridad, m5).

**Lo que falta, fuera del código:**

- subir la rama y ver GitHub Actions en verde;
- proyectos de Supabase de desarrollo en la nube y de staging, a nombre de Soy, más Vercel;
- la demo de la compuerta sobre staging;
- proteger `main`.

## Resumen para Soy: la Fase 1 está construida

**Qué se hizo:** el sistema ya tiene la base de todo lo que viene. Sabe **quién es cada persona, qué puede hacer y dónde**, y **registra cada cambio para siempre**.

- **Ingreso:**
  - Se entra solo por invitación, con correo y contraseña.
  - Los roles de los niveles 1 a 4 y Controller además usan una **app de doble verificación** en el celular.
  - **Cinco intentos fallidos bloquean la cuenta 10 minutos.** Un administrador la puede liberar antes.
- **Permisos por lugar:**
  - Cada persona ve y hace solo lo de su grupo, su marca o su local.
  - El cocinero no ve costos.
  - Nadie se puede dar permisos a sí mismo.
  - Los roles que aprueban cosas los tiene que aprobar otra persona.
  - El Superadministrador puede **pedir** cualquier rol, pero lo aprueba Dirección General.
- **Aprobaciones:** hay una bandeja para aprobar o rechazar cambios. Nadie aprueba lo que pidió, y quien bloquea una cuenta no puede reactivarla.
- **Cuentas:** desactivar una cuenta la saca al instante y cierra todas sus sesiones. Para reactivarla hace falta la aprobación de otra persona.
- **Historial:** se ve quién cambió qué, cuándo y por qué. Es inalterable y está sellado cada hora.
- **Pantallas:**
  - ingreso;
  - doble verificación;
  - inicio;
  - **tablero de usuarios** ("¿Quién tiene acceso y dónde?");
  - ficha de cada persona;
  - invitar;
  - aprobaciones;
  - historial.

  Todas están en español, pensadas primero para el celular y con los colores pastel.

**Cómo está probado (en la computadora de desarrollo, 2026-10-21):**

| Prueba                                                                   | Resultado                                                   |
| ------------------------------------------------------------------------ | ----------------------------------------------------------- |
| Base de datos (pgTAP)                                                    | ✅ 520 de 520                                               |
| Lógica y configuración (Vitest)                                          | ✅ 73 de 73                                                 |
| Pantallas en celular y computadora, con accesibilidad (Playwright + axe) | ✅ 28 de 28                                                 |
| Lint, formato, tipos y compilación                                       | ✅                                                          |
| Las **13 pruebas obligatorias y las 10 adicionales** del Módulo Maestro  | ✅ todas, en local (mapa en `docs/modulos/00-identidad.md`) |

**Revisiones:** cada paso pasó por los revisores de base de datos, seguridad y diseño, varias veces. Los graves que encontraron se corrigieron.

- **Seguridad:** en la primera ronda de M6 y M7 encontró dos huecos graves en cómo el Superadministrador daba y quitaba roles. Están cerrados.
- **Base:** encontró consultas que con mucho volumen tardaban segundos. Ahora tardan milisegundos.
- **Diseño:** pidió una pantalla de error, una página de "no encontrada" en español y un historial en lenguaje simple. Las tres están hechas.

**Qué falta para cerrar la Fase 1:**

1. Subir las ramas a GitHub y ver las pruebas en verde allá (es requisito). Necesita la confirmación de Joaco.
2. Que usted recorra la **checklist de validación** (sección 14 del prompt maestro) con los usuarios de prueba.
3. Las decisiones que están abajo.

## Preguntas para Joaco (respondidas el 2026-10-22: ver ADR-0017)

1. ¿Un superadmin le puede quitar el rol a otro superadmin sin aprobación, siempre que quede uno? Hoy sí.
2. ¿Un local cerrado o borrado deja de dar permisos a quienes tenían rol ahí? Hoy no.
3. Nadie puede desactivar a una persona de Dirección General, ni cambiar los permisos de ese rol, salvo con una migración documentada. ¿Está bien?
4. Controller puede aprobar que se le dé a alguien un rol que aprueba cosas (ADR-0008). ¿Se mantiene?
5. ¿Quién aprueba una reactivación? Hoy, otra persona con permiso sobre esa cuenta. ¿Tiene que ser alguien de igual o mayor alcance que quien la desactivó?
6. Ante el bloqueo a propósito de una cuenta (alguien falla 5 veces cada 10 minutos), ¿dejamos entrar igual a quien pone la contraseña y el código de doble verificación correctos?
7. El tablero de usuarios muestra el **estado actual**, sin comparar con un período anterior. ¿Lo aceptamos como excepción a la regla de tableros?

Riesgos técnicos antes de producción: ADR-0014, sección "Riesgos que quedan".

## Dónde está cada cosa

| Paso                                                | Rama / commit                                |
| --------------------------------------------------- | -------------------------------------------- |
| M5: permisos y lectura por la API                   | `feat/fase-1-permisos` · `2d49eaa`           |
| M6 y M7: roles, aprobaciones, registro de seguridad | `feat/fase-1-roles-aprobaciones` · `607ebd4` |
| M8 y M9, pantallas, Edge Functions, CI              | `feat/fase-1-cuentas-pantallas`              |

Las ramas están apiladas una sobre la otra y **todavía no están en GitHub**.

**Notas técnicas:**

- `.env.example` tiene la clave pública (publishable) de Supabase local. La CI verifica que coincida con la suya.
- Supabase local prende las Edge Functions (`auth-login` e `invite-user`), el hook de ingreso y la doble verificación TOTP.
- Playwright recrea la base antes de correr.
- Usuarios de prueba: `<rol>@ejemplo.test` con la contraseña `Demo-Local-2026!`. Los roles con doble verificación usan el secreto TOTP ficticio `JBSWY3DPEHPK3PXP`.

## Resumen para Soy: personas, roles y permisos (M4)

**Qué se hizo:** la base ya conoce a las personas y qué puede hacer cada una.

- Están cargados **los 10 roles de su Módulo Maestro** y los permisos de esta fase. Cada rol tiene su lista de permisos (la matriz que aprobó Joaco está en `docs/modulos/00-identidad.md`).
- **Llevan doble verificación (MFA):** Superadministrador, Dirección General, Director de Marca, Gerente y Controller. A esos roles nadie les puede sacar el MFA.
- Cada persona tiene un rol **en un lugar**: todo el grupo, una marca o un local. La base no deja dar un local que no es de esa marca, ni dar un rol a alguien que no es del grupo o que tiene la cuenta bloqueada.
- **Nada se borra:** sacar un rol deja quién lo sacó, cuándo y por qué. Una persona no se borra, se bloquea.
- Para probar hay **una persona inventada por rol**, un gerente de dos locales y una cuenta técnica para los agentes del futuro. Ya se puede entrar con ellas en la computadora de desarrollo.
- Todo sigue **cerrado**: ninguna pantalla puede leer estos datos hasta que existan las reglas de acceso (M5).

**Cómo está probado:** 285 pruebas de base de datos en verde. Pasó por los revisores de base de datos y de seguridad: ninguno encontró problemas graves, y los puntos que se podían arreglar ahora ya se arreglaron. El resto quedó anotado como requisito de M5, M6 y M8.

**Preguntas para usted:**

- ~~**P15:** ¿cómo se pasa un local a otra marca?~~ Resuelta por Joaco: se crea el local nuevo y se cierra el viejo, que conserva su historia. Si hiciera falta, se puede cambiar más adelante (ADR-0007).
- ~~**P16:** las 10 pruebas adicionales.~~ Recibidas; la 6 (alcance incoherente) ya pasa.
- ~~**P5:** cómo se registran los ingresos.~~ Resuelta por Joaco (ADR-0010). El ingreso pasa por una función nuestra que anota y cuenta los intentos, y una cuenta bloqueada no recibe sesión. Funciona con el plan gratis o Pro.
- ~~**P18:** duración del bloqueo.~~ Resuelta por Joaco: dura 10 minutos y se libera solo. Un administrador puede liberarlo antes, y eso queda registrado.
- ~~**P17:** operación rechazada.~~ Resuelta por Joaco: quedan registradas las aprobaciones rechazadas y los intentos sin permiso en las funciones importantes (ADR-0009).
- ~~**P7:** ¿qué cambios necesitan aprobación?~~ Resuelta por Joaco (ADR-0008). Piden aprobación de otra persona:
  - dar roles que aprueban;
  - dar el rol Superadministrador;
  - cambiar los permisos de los roles;
  - pasar un local a otra marca;
  - reactivar una cuenta.

  Bloquear una cuenta es inmediato.

**Estado:** rama `feat/fase-1-identidad` (sale de `feat/fase-1-organizacion`). Es un **adelanto**: no se suma a `main` sin su aprobación.

| Prueba                                        | Resultado                                         |
| --------------------------------------------- | ------------------------------------------------- |
| pgTAP (`000` a `040`)                         | ✅ 285 de 285                                     |
| `npx supabase db reset` (con el seed)         | ✅                                                |
| Ingreso local con una persona del seed (Auth) | ✅ entra; contraseña mala y alta libre rechazadas |

Revisiones de M4:

- **`db-reviewer`:** sin hallazgos graves. Corregidos en la misma migración:
  - asignación duplicada;
  - carrera entre dar un rol y sacar la membresía;
  - reglas entre tablas (permisos y roles borrados, cuentas bloqueadas);
  - vigencias que se extendían;
  - pruebas faltantes;
  - el ingreso local apagado por `config.toml`.

  Anotados: el traspaso (P15), la sincronización del correo (M8) y SSO.

- **`security-auditor`:** apto. Corregidos:
  - los códigos de permisos y roles, que se podían renombrar (era una vía para darse más permisos);
  - el MFA de los roles del catálogo, que se podía bajar;
  - la guarda del seed, ahora más fuerte.

  Pasaron a requisitos de M5, M6 y M8: separación de funciones (cuentas títere, superadmin que edita la matriz), reglas sobre a quién se puede bloquear, comparación por permisos y no por nivel, y la configuración de Auth en los paneles remotos.

## Resumen para Soy: estructura del grupo (M3)

**Qué se hizo:** la base ya conoce cómo está armado el grupo: **grupo → marcas → restaurantes → áreas** (cocina, salón, depósito). Para probar hay datos inventados: "Grupo Demo", 3 marcas y 4 locales.

- Un local **no puede quedar en una marca de otro grupo**, ni un área en un local de otro grupo: la base lo rechaza.
- Por decisión de Joaco:
  - **no se puede borrar algo que todavía tiene cosas vigentes adentro** (una marca con locales abiertos, por ejemplo);
  - **un local no se puede mover a otra marca con una edición común**. Va a haber un trámite que pide motivo y queda en el historial.
- Cada alta, cambio o borrado queda en el historial, **con el local, la marca y el grupo correctos**, aunque alguien intente cargar datos engañosos.
- Todo sigue **cerrado**: ninguna pantalla puede leer estos datos hasta que existan los permisos (ADR-0005).

**Cómo está probado:** 207 pruebas de base de datos en verde, revisadas por los revisores de base de datos y de seguridad (sin hallazgos graves; lo que encontraron está corregido).

**Preguntas para usted:** P13 (¿se puede editar algo borrado?), P14 (¿alcanzan los estados "operando" y "cerrado"?) y P10 (¿qué datos lleva cada local: dirección, CUIT…?).

**Estado:** rama `feat/fase-1-organizacion` (sale de `feat/fase-1-base-auditoria`). Es un **adelanto**: no se suma a `main` sin su aprobación.

| Prueba                                | Resultado     |
| ------------------------------------- | ------------- |
| Lint, formato y tipos                 | ✅            |
| Vitest                                | ✅ 63 de 63   |
| pgTAP (`000`, `010`, `020`, `030`)    | ✅ 207 de 207 |
| Playwright + axe                      | ✅ 10 de 10   |
| `npx supabase db reset` (con el seed) | ✅            |

Revisiones de M3: `db-reviewer` sin graves (2 medias que eran reglas de negocio, ya decididas por Joaco, y 5 menores corregidas). `security-auditor` apto (3 medias latentes: alcance falsificable en la auditoría, ya corregido; riesgos del ADR-0005, ya documentados; permisos por defecto en `public`, ya cortados; y 4 menores corregidas).

## Adelanto de la Fase 1: base común y auditoría (M1 y M2)

**Qué se hizo:** se construyó el **historial inalterable** del sistema, la parte de la Fase 1 que no depende de su documento:

- Cada cambio que se haga en cualquier tabla va a quedar registrado: **quién, cuándo, qué había antes, qué quedó y por qué**.
- **Nadie puede borrar ni cambiar ese historial**, ni siquiera un administrador. Y si alguien con la contraseña máxima de la base lo intentara, unos **sellos** (huellas digitales encadenadas) lo detectan. Hay una prueba que simula ese ataque.
- Las contraseñas, tokens y claves **nunca** quedan en el historial, aunque vengan escondidos dentro de otros datos.
- Los datos de "quién creó o cambió esto" los pone siempre la base, nunca la aplicación, así que no se pueden falsear.

**Cómo está probado:** 156 pruebas de base de datos en verde, revisadas por los revisores de base de datos y de seguridad (sin hallazgos graves; todo lo que encontraron ya está corregido).

**Qué falta:** su Módulo Maestro de Usuarios, para los roles, permisos y las 13 pruebas. Y una pregunta nueva (P13): ¿se puede editar algo que ya está borrado, o hay que restaurarlo primero?

**Estado:** rama `feat/fase-1-base-auditoria`. Es un **adelanto**: no se suma a `main` hasta que usted apruebe la Fase 0 y este avance.

### Pruebas de esta tarea (local, 2026-10-20)

| Prueba                               | Resultado     |
| ------------------------------------ | ------------- |
| Lint, formato y tipos                | ✅            |
| Vitest                               | ✅ 63 de 63   |
| pgTAP (`000`, `010`, `020`)          | ✅ 156 de 156 |
| Playwright + axe                     | ✅ 10 de 10   |
| `npx supabase db reset` (desde cero) | ✅            |

Revisiones: `db-reviewer` sin graves (4 medias y 6 menores, corregidas o anotadas), `security-auditor` apto (4 medias y 8 menores, corregidas o anotadas en ADR-0006). Dos errores reales los encontraron las propias pruebas antes de commitear: los permisos por defecto por esquema no cerraban nada, y `postgres` sin herencia no podía conectar el trigger de auditoría.

### Pendientes de la Fase 1 que salen de esta tarea

- Tarea programada que selle la auditoría cada hora, y exportación externa con la última huella (ADR-0006).
- `audit.authentication_security_events` (diseño en ADR-0009 y ADR-0010).
- La lectura de la auditoría tiene que ocultar costos a quien no tenga `costing.view_costs` (ADR-0006).
- P13 (resuelta): un registro borrado no se edita, primero se restaura. Se implementa junto con M5.

## Fase 0 (mergeada en `main`, PR #1)

**Qué se hizo:** se preparó el "taller" donde se va a construir el sistema. Todavía no hay pantallas para los restaurantes; eso es a propósito. Quedó listo:

- **Las reglas del proyecto adentro del código.** Claude las lee solo en cada sesión: principios, base de datos, seguridad, diseño y agentes.
- **Candados automáticos.** Claude no puede leer claves, no puede tocar producción, no puede forzar cambios en GitHub ni editar cambios de base de datos ya guardados. Cada candado tiene su prueba.
- **La base de datos local**, ordenada en 12 temas (identidad, organización, auditoría, recetas, costos, etc.), todavía vacía y **cerrada por defecto**: nadie entra a nada hasta que se le dé permiso explícito.
- **El estilo visual:** colores pastel, letra Inter, botones grandes para el celular. Está controlado por pruebas automáticas: si alguien usa un color fuera de la paleta o con poco contraste, la prueba falla.
- **Pruebas automáticas que corren en cada cambio** (en GitHub, una vez que se suba).
- **El plan detallado de la Fase 1** (usuarios, permisos e historial), ya revisado por los revisores de base de datos y de seguridad.

**Qué falta para arrancar la Fase 1:** el documento del Módulo Maestro de Usuarios (roles, niveles, permisos y las 13 pruebas). Sin eso no se puede cerrar la Fase 1.

**Riesgos:** ninguno grave en lo construido. Los riesgos de diseño que encontraron los revisores ya están corregidos en el plan de la Fase 1.

## Hecho

Rama `chore/fase-0-entorno`, mergeada en `main` con el PR #1. Falta confirmar si GitHub Actions dio verde en ese PR.

| Paso del prompt de arranque                   | Estado  | Dónde                                                                                  |
| --------------------------------------------- | ------- | -------------------------------------------------------------------------------------- |
| 1. Estructura del repositorio (sección 4)     | ✅      | raíz del repo (ADR-0001)                                                               |
| 2. `CLAUDE.md` y `.claude/rules/`             | ✅      | `CLAUDE.md`, `.claude/rules/{database,security,design,agents}.md`                      |
| 3. Permisos y hooks                           | ✅      | `.claude/settings.json`, `.claude/hooks/` (guardián, migraciones, formato, pre-commit) |
| 4. Subagentes revisores y skills              | ✅      | `.claude/agents/`, `.claude/skills/{nueva-tabla,nuevo-modulo}`                         |
| 5. Next.js + TS strict + Tailwind + shadcn/ui | ✅      | Next 16.4, Tailwind 4 (ADR-0002), tokens en `app/globals.css`                          |
| 6. Supabase local, pgTAP, Playwright, CI      | ✅ / ⚠️ | Todo corre en local. **CI escrito, sin verificar en GitHub** (falta subir la rama).    |
| 7. Plan de la Fase 1                          | ✅      | `docs/fases/fase-1-plan.md`                                                            |

### Pruebas (corridas en local el 2026-10-20, resultado literal)

| Prueba                                          | Resultado                         |
| ----------------------------------------------- | --------------------------------- |
| `npm run lint`                                  | ✅ sin errores ni advertencias    |
| `npm run format:check`                          | ✅                                |
| `npm run typecheck`                             | ✅                                |
| Vitest (hooks + contraste de la paleta)         | ✅ 63 de 63                       |
| `npx supabase db reset`                         | ✅ aplica la migración desde cero |
| pgTAP (`npx supabase test db`)                  | ✅ 60 de 60                       |
| Playwright + axe (celular Pixel 7 y escritorio) | ✅ 10 de 10                       |
| `npm audit --omit=dev`                          | ✅ 0 vulnerabilidades             |

### Revisiones de los subagentes

- **ui-reviewer:** aprobado con cambios. Corregidos: contraste del hover del botón, `link` sin 44 px, pruebas del botón (tamaño y foco), tamaños, pesos y radios fuera de la escala, pares de contraste nuevos y aviso sobre componentes nuevos de shadcn en `design.md`.
- **db-reviewer:** Fase 0 sin hallazgos graves. Prueba de humo ampliada (12 esquemas × 3 roles). Sus 2 graves y 9 medios del diseño de la Fase 1, corregidos en el plan y en la skill `nueva-tabla`.
- **security-auditor:** Fase 0 apta. Corregidos los 9 hallazgos del guardián y los permisos (17 ataques nuevos en las pruebas), `format.mjs` sin shell, `shadcn` movido a dependencias de desarrollo y control de migraciones inmutables en CI. Sus 2 graves de diseño de la Fase 1 (escalada en asignación de roles y suplantación de cuentas técnicas), corregidos en el plan.

### Control de reglas (paso 2)

Se compararon 110 reglas clave del prompt maestro contra `CLAUDE.md` + `.claude/rules/` + `settings.json`. Faltaban 2, que ya se agregaron: "Joaco accede como miembro" y la nota pendiente sobre marcas, locales y otros negocios.

## Falta

_Actualizado el 2026-10-20._

**Hecho fuera de la Fase 1:** conector MCP de Supabase solo contra la base local, en solo lectura (ADR-0011, rama `chore/mcp-supabase-local`). Pendiente: el MCP de GitHub.

1. **Construir M5, M6 y M8** y las pantallas de ingreso, "sin acceso" y usuarios. No dependen de nadie.
2. **M7 (aprobaciones)**: P7 y P17 ya están resueltas (ADR-0008 y ADR-0009).
3. Preguntas de la Fase 1: **todas resueltas**. P10, P13 y P14 se implementan junto con M5. Para producción falta la lista real de marcas y locales.
4. **Subir las 3 ramas de adelanto** (M1–M2, M3, M4) como PRs y verificar GitHub Actions en verde. Necesita la confirmación de Joaco para el `git push`.
5. **Supabase remoto:**
   - Soy ya creó la organización y Joaco es administrador.
   - Faltan los proyectos `grupo-lf-staging` y `grupo-lf-prod` (región São Paulo), los ajustes de Auth en el panel, y el flujo de GitHub Actions con sus secretos. Lo hace Joaco desde el panel, nunca Claude Code.
   - Pendiente también una guía escrita para Soy.
6. Vercel, respaldos y exportación semanal del historial (Soy).
7. **Proteger `main` en GitHub: postergado por decisión de Joaco (2026-10-20).** Mientras tanto se sigue la regla igual, por costumbre:
   - nada entra a `main` sin un PR aprobado por Soy;
   - Claude Code nunca hace push a `main`;
   - el push forzado está bloqueado por el guardián.

   Se retoma antes de pasar a producción.

8. Texto completo del Módulo Maestro y tabla de fases (sección 12) de Soy.

## Bloqueado

- **Fase 1:** necesita el Módulo Maestro de Usuarios de Soy (`docs/modulos/00-identidad.md` está vacío, con un aviso de pendiente).
- **Tabla de fases** (sección 12 del prompt maestro): no llegó completa.

## Riesgos y avisos conocidos

- `npm audit` completo (con desarrollo) marca 5 vulnerabilidades altas de `braces`, en el linter de Next (`eslint-config-next`). No afecta lo que llega al usuario. El "arreglo" automático baja el linter a una versión vieja; se espera el arreglo de Next y lo trae Dependabot.
- npm 11 avisa que `unrs-resolver` tiene un script de instalación no aprobado. ESLint funciona sin ese script.
- El guardián de Claude Code es una ayuda, no la única barrera. La defensa real es que **en esta máquina nunca haya claves ni tokens de staging o producción**, y que nunca se haga `supabase link`.
- Docker tiene unos 3,9 GB de RAM; Supabase local usa alrededor de 1,1 GB. Si se pone lento, ver ADR-0001.

## Prueba de restauración mensual

Todavía no aplica: no hay producción.
