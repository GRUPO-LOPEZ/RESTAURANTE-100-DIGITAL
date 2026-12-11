# Grupo LF Design System: simple, plano y pastel (prompt maestro, sección 7; rediseño en ADR-0036)

Estilo minimalista y flat, de tipo SaaS corporativo. **La complejidad del negocio se resuelve en la arquitectura; para el usuario, la experiencia es simple.** Cada pantalla responde una pregunta y muestra solo lo necesario para actuar. Los números importantes tienen protagonismo; los títulos, no.

Todo está definido **una sola vez**: los valores en `app/globals.css` (bloque `@theme` de Tailwind 4) y los componentes en `components/ui/`. **Ningún módulo define colores, tamaños ni espacios propios**: nada de `#hex`, `rgb()` ni colores por defecto de Tailwind (`bg-blue-500`, etc.) en `app/` o `components/`. Se usan las clases de los tokens (`bg-app`, `text-ink`, `bg-ok text-ok-ink`, etc.). Cada módulo nuevo reutiliza la misma interfaz.

## Dispositivos

| Contexto                   | Dispositivo                       | Para qué                                                               |
| -------------------------- | --------------------------------- | ---------------------------------------------------------------------- |
| Operación (prioridad)      | Computadora: 1440, 1600 y 1920 px | Cargar y editar recetas, materias primas, costos, usuarios y reportes  |
| Supervisión                | Celular                           | KPIs, alertas, aprobaciones, reportes resumidos y consulta de fichas   |
| Carga en cocina (a futuro) | Celular                           | Checklists, temperaturas y registros: botones grandes, un paso por vez |

El celular **no** es una copia achicada de la computadora: tiene su propia disposición de lectura. No se compromete la computadora para que todo se vea igual. La vista de cocina, el escalado y las fichas impresas siguen pensadas para celular y papel.

## Layout global (`components/app-shell.tsx`)

- **Barra lateral fija** (desde 800 px): 240 px expandida, 68 px contraída (solo íconos; se recuerda en una cookie del navegador). Logo arriba; usuario, Mi cuenta y Salir abajo. Grupos: Visión general · Base de conocimiento · Compras · Gestión y análisis · Control · Administración. La navegación entra sin scroll en 1440 × 900 y 1715 × 843: si abierta no entra, los grupos se pliegan salvo el de la pantalla actual, y un grupo cerrado muestra sus avisos en el título (ADR-0057). Contraída, los íconos van de 36 px y, si no entran, de 32 (decisión de Joaco del 2026-11-18).
- **Barra superior fija** de 64 px: ruta de navegación, selector global de local, búsqueda, avisos y perfil.
- **El selector de local es único y global.** No se agregan selectores de local dentro de las pantallas. Lo que muestra es siempre lo aplicado (ADR-0048): con mouse o dedo se aplica al elegir, con el teclado se confirma con «Aplicar», y un `?local=` se aplica al llegar.
- **Área principal fluida:** sin `max-width` global. Márgenes de 32 px (45 px desde 1700 px). Solo los formularios de texto largo limitan su ancho.
- **Celular (menos de 800 px):** barra inferior con 4 accesos (Inicio, Recetas, Reportes, Control) y el resto en "Menú". Las tablas pasan a tarjetas con nombre, estado y acción.

## Paleta base

| Uso                          | Hex                   | Token                           |
| ---------------------------- | --------------------- | ------------------------------- |
| Fondo general                | `#F7F8FA`             | `app`                           |
| Tarjetas, tablas, paneles    | `#FFFFFF`             | `surface`                       |
| Bordes de 1 px               | `#E5E7EB`             | `line`                          |
| Texto principal              | `#1F2937`             | `ink`                           |
| Texto secundario y etiquetas | `#6B7280`             | `ink-muted`                     |
| Barra lateral                | `#22304A` / `#D6DEEC` | `nav` / `nav-ink`               |
| Ítem activo de la barra      | `#EAF0FB` / `#2F4F8F` | `nav-active` / `nav-active-ink` |
| Botón principal y enlaces    | `#4A6FB8` / `#3D5E9F` | `primary` / `primary-hover`     |

## Estados

Fondo pastel + texto oscuro del mismo tono, **siempre con una palabra** (nunca solo color).

| Estado                   | Fondo     | Texto     | Token                   |
| ------------------------ | --------- | --------- | ----------------------- |
| Al día                   | `#DCFCE7` | `#166534` | `ok` / `ok-ink`         |
| Atención                 | `#FEF3C7` | `#92400E` | `warn` / `warn-ink`     |
| Crítico                  | `#FEE2E2` | `#991B1B` | `bad` / `bad-ink`       |
| Sin datos / No aplicable | `#F1F2F4` | `#4B5563` | `none` / `none-ink`     |
| Información              | `#DBEAFE` | `#1E40AF` | `info` / `info-ink`     |
| En revisión (versiones)  | `#EDE9FE` | `#5B21B6` | `review` / `review-ink` |
| Borrador (versiones)     | `#FFEDD5` | `#9A3412` | `draft` / `draft-ink`   |

## Métricas confiables

**Un indicador nunca muestra un estado positivo cuando no hay datos.** Se usa el componente `Metric` (`components/ui/metric.tsx`).

| Situación                    | Se muestra                                 | Estado      |
| ---------------------------- | ------------------------------------------ | ----------- |
| Denominador = 0              | "Sin {cosa}" (nunca 0 % ni "Todas al día") | Sin datos   |
| Dato faltante o no calculado | "—" y el motivo                            | Sin datos   |
| Valor real igual a cero      | 0                                          | Según regla |
| Dato vencido                 | El valor y su fecha                        | Atención    |
| Vencido y además crítico     | El valor y su fecha                        | Crítico     |
| Dato completo y vigente      | El valor                                   | Al día      |

Cada estado sale de una regla verificable y cada tarjeta enlaza a los registros que originan su número.

### El semáforo contra un parámetro (regla 2 de Soy, ADR-0082 y ADR-0083)

| Estado              | Cuándo                                                                                                                 |
| ------------------- | ---------------------------------------------------------------------------------------------------------------------- |
| Verde «Al día»      | Dentro del parámetro                                                                                                   |
| Amarillo «Atención» | Desde el «Atención desde» que se carga junto con cada parámetro, en su misma unidad (máximo 32 %, atención desde 30 %) |
| Rojo «Crítico»      | **Fuera del parámetro, siempre** (no «1,5 veces», no «5 puntos más»)                                                   |
| Gris «Sin política» | Sin parámetro cargado. Nunca verde                                                                                     |

- **Una sola pieza decide el color:** `thresholdState` (`lib/metrics.ts`, con `warnAt`) en las pantallas y su gemela `menu.band_severity` en la base. Ninguna pantalla compara por su cuenta.
- **El «Atención desde» va debajo de su límite**, en la misma celda, y es opcional: vacío, sin amarillo. Un amarillo abre alarma sin campana (bandeja y mail de las 8:00); una pospuesta no suena.
- **Tooltip en cada indicador** con su parámetro y dónde se cambia: `policy` de `Metric` («Máximo 32 % · se cambia en Precios y Carta → Configuración»).
- **Lo rojo sube solo** a «Requiere atención» del Inicio.

## Gráficos

- Series pastel (`chart-1` a `chart-5`): `#93B4E8`, `#9ED9B8`, `#F4A9A0`, `#C4B5FD`, `#F6D59A`, para rellenos suaves.
- **Barras, líneas y puntos** van con los tonos fuertes (`chart-strong-1` a `chart-strong-6`), que llegan a 3:1 sobre el fondo (WCAG 1.4.11). Solo en gráficos (ADR-0015).
- Máximo **4 series** por gráfico. Nunca colores de estado como decoración. El color **nunca** es la única señal.

## Tipografía

- Una sola familia: **Inter**, con la fuente del sistema de respaldo.
- Escala: 12 (`xs`), 14 (`sm`), 16 (`base`), 20 (`xl`) y 28 px (`2xl`); números de KPI en 32 px (`kpi`), peso 600. **Mínimo 12 px** en cualquier texto.
- **Títulos con jerarquía (S1 de Soy, ADR-0085):** el de pantalla, 28 px (`2xl`), también en las fichas; el de tarjeta, 20 px (`xl`). Si algo no entra, se achica el espacio de las listas, nunca la letra.
- Pesos: 400 normal, 500 etiquetas, 600 títulos y KPI.
- Números tabulares (`tabular-nums`), alineados a la derecha en las tablas.

## Formas y espacio

- Espaciado en múltiplos de 4 px. Radio de 10 px en tarjetas (`rounded-md`) y 8 px en controles (`rounded-sm`). Bordes de 1 px.
- Controles de 36 a 40 px de alto en la computadora; **44 px como mínimo en el celular** (táctil).
  - Excepción (ADR-0045, aprobada por Joaco el 2026-11-13; ampliada en ADR-0046): en los **paneles de una pantalla** (el Inicio) y en las **pantallas de carga sin scroll** (las fichas), en la computadora:
    - 28 px: las filas de lista y los botones de una grilla de estados (por ejemplo, los alérgenos);
    - 32 px: los enlaces «Ver …», los botones chicos de una tarjeta (ranking, «Editar» de una fila, quitar un chip) y los controles de un formulario angosto (36 px si entran).
    - Nunca menos de 24 px (WCAG 2.5.8) y siempre 44 px en el celular.
  - Excepción (ADR-0056, decisión de Joaco del 2026-11-17): los títulos de grupo de la barra lateral miden 28 px, para que la navegación entre en 1440 × 900.
- Sin degradados, sin sombras pesadas, sin fondos con imágenes ni texturas.
- Íconos de trazo, del mismo set en todo el sistema (Lucide), **siempre con texto al lado** o con nombre accesible.

## Edición directa (ADR-0039)

Las reglas están en `CLAUDE.md` («Edición directa»): toggle de un clic para sí/no, botones visibles para pocas opciones, tooltip para las explicaciones, editar donde se ve y, si el cambio tiene impacto, contador + guardar en lote + auditoría. La matriz de permisos (`components/permission-matrix.tsx`) es el ejemplo:

- celdas `<button>` de 44 px con `aria-pressed` y `aria-label`, con ✓ sobre `ok` y ✕ sobre `bad`;
- la celda cambiada lleva un borde punteado;
- el contador y «Guardar cambios» van en la barra fija de abajo, con un motivo obligatorio.

## Tres tipos de pantalla

- **A. Paneles** (Inicio, Panel de control, Calidad): entender el estado en 5 segundos. Encabezado con acción a la derecha, aviso "Requiere atención", fila de 4 KPIs (5 en el Inicio de Precios y Carta, con la cobertura de ventas: ADR-0079), comparación entre locales y tareas pendientes, tabla resumida con "Ver todas". Lo principal entra sin scroll.
- **B. Carga y edición** (fichas, configuraciones): secciones o pestañas, obligatorios marcados, validación al salir del campo, barra de Guardar / Cancelar fija abajo, aviso de cambios sin guardar. Las altas simples van en un modal corto que crea el borrador.
- **C. Listados e informes**: filtros en una línea que se aplican solos (con etiquetas que se pueden quitar), pestañas de estado, tabla de ancho completo ordenable, paginación de 15 filas (10, 25, 50) con total. El detalle se abre en un panel lateral o una ficha con "← Volver", sin perder filtros ni página.

Mismo lugar para los botones, misma lógica de filtros y mismos nombres para las mismas acciones en todo el sistema.

## Pantallas de carga sin scroll (ADR-0046)

Las fichas (materia prima, receta y proveedor), los listados en una pantalla (Costos) y los paneles como el Inicio entran enteros, sin scroll de página, desde 1440 × 900 y hasta la pantalla real más baja medida: **1715 × 843** (la de Soy, ADR-0051). Todo nuevo tipo B sigue este patrón:

1. **Encabezado en una línea:** «← Volver», nombre (h1 de 28 px, `2xl`, como toda pantalla: ADR-0085), código · rubro · lo que lo define, y el estado con palabra (`AppShell` con `back` y `meta`). La acción secundaria (por ejemplo, Desactivar) es un botón a la derecha, no un desplegable. El aviso de guardado va en la barra de abajo, no en una fila arriba (en el celular, arriba).
2. **4 indicadores arriba** con `Metric` (`compact`). No se repiten más abajo. La unidad va en `unit`, no dentro del valor; el motivo de un dato faltante se ve entero, en su renglón. En el celular van de a uno (los montos no entran de a dos). Si un indicador tiene su lista, «Ver cuáles» la abre en un panel (`action`).
3. **Tarjetas en columnas** (`components/ui/tile.tsx`) que ocupan el alto que queda (`AppShell fill`). Se edita donde se ve. Lo que no entra en la tarjeta se edita en un panel corto que trabaja sobre el mismo borrador (cuenta en la barra y se guarda junto).
4. **Las listas se cortan** en 3 a 5 filas con «Ver los N …» (`components/ui/short-list.tsx`), que abre el panel lateral. La pantalla no crece con los datos. «Ver los N» también puede estar con la lista entera a la vista, si el panel tiene más (editar, historial), y su número cuenta lo que el panel muestra.
5. **Barra fija abajo:** contador, motivo obligatorio, Descartar y Guardar cambios.
6. **Se prueba en 1440 × 900, 1600 × 900, 1715 × 843 y 1920 × 1080** (sin scroll vertical, con datos reales: los números de una corrida completa no son los del seed), **con un rol que edita y con uno que solo lee** (la lectura no puede ser más alta que la edición), y con las listas llenas (por ejemplo, 5 productos). En el celular es de consulta, con scroll y 44 px.

- **Listados en una pantalla** (Costos, ADR-0048): 4 indicadores, filtros de pocas opciones como botones con `aria-pressed` (`components/costs/reliability-filter.tsx`) y `DataTable scroll`, que ocupa el alto que queda y se desplaza adentro con el encabezado fijo. Una fila, un renglón. Cada eslabón entre `AppShell fill` y la tabla lleva `min-h-0` y base `0px` (`flex-[1_1_0px]`); un contenedor con scroll lleva `relative` (si no, el `sr-only` del título escapa y agranda la página).
- Los enlaces de antes (`?seccion=`, `#ancla`, Calidad) llevan el foco a su tarjeta y la marcan (`components/focus-target.tsx`; la tarjeta tiene `id` y `tabIndex=-1`).
- **Si algo no entra, la página queda quieta y lo que sobra se desplaza dentro de su tarjeta** (ADR-0051), como la tabla de Costos: la grilla de tarjetas lleva `min-h-0`, base `0px` (`flex-[1_1_0px]`) y `grid-rows-[minmax(0,1fr)]`; cada tarjeta, `Tile scroll` (`relative min-h-0 overflow-y-auto`, y mientras se desplaza entra en el orden de Tab para recorrerla con el teclado). Nunca se achica letra ni controles por debajo de los mínimos.
- Si con eso no alcanza (lo importante queda escondido), se avisa y se decide qué sale (ADR-0046: «Dónde se usa» pasó al indicador «Recetas que la usan»).
- **No se diseña para menos de 843 de alto** hasta tener la medición de la computadora de un local (ADR-0051). Si da menos, la más chica pasa a ser el mínimo.

## Criterios de Soy para todas las pantallas (2026-11-22)

Salen de la revisión del Módulo 1 y de Compras. **Valen para todo módulo nuevo y para corregir los que ya existen.** Si una pantalla no los cumple, se corrige antes de darla por terminada.

1. **Una pantalla por tarea, sin scroll de página** en 1440 × 900, 1600 × 900, 1715 × 843 y 1920 × 1080. Lo que crece (listas, renglones) se desplaza dentro de su tarjeta.
2. **Sin subpantallas ni pasos intermedios.** No hay pantallas de «elegí el local» o «elegí el proveedor» antes de trabajar: el local sale del selector de arriba (si está en «Todos mis locales», la pantalla lo pide en la misma línea, con botones) y lo demás se elige en la misma pantalla. En la computadora no hay asistentes de varios pasos; en el celular de cocina, sí (un paso por vez).
3. **Las altas, en un modal corto:** 3 a 5 datos, sin scroll, que crea el borrador y abre la ficha. **Nunca se carga dos veces el mismo dato** (lo que se pidió en el modal no se vuelve a pedir en la ficha).
4. **Paneles laterales y modales sin scroll.** El panel lateral mide 1024 px y los modales con datos también (`Modal size="wide"`); las altas cortas siguen angostas (S2, ADR-0085). Si un formulario no entra, se acomoda en dos columnas, lo opcional va en «Más datos» (cerrado), o pasa a ser la ficha.
5. **Encabezado en una línea:** «← Volver», nombre, lo que lo define, estado con palabra y las acciones a la derecha **en fila**, nunca apiladas.
6. **Fichas:** 4 indicadores arriba, tarjetas en columnas que se editan donde se ven y barra fija abajo con contador, motivo, Descartar y Guardar cambios (ADR-0046).
7. **Listados:** a la izquierda, un panel fijo de 250 px con la agrupación (rubros, proveedores, estados), con ícono, nombre y cantidad, que no se desplaza; a la derecha, la tabla con su propio scroll, la búsqueda y las etiquetas de filtro.
8. **Planillas de carga** (ingredientes, renglones de lista de precios, de OC o de factura): números y unidades en celdas angostas, el texto con el resto del ancho; 8 renglones que crecen solos al llenar el último, y «+ Agregar».
9. **Opciones:** hasta 5, botones visibles; más de 5, desplegable. Todo lo que se repite (sectores, partidas, equipos, medidas, rubros) sale de una **lista del catálogo**, no de texto libre, con «+ Agregar» para quien puede editarla.
10. **Códigos y nombres automáticos y correlativos** (01-RAGU, RAGU-001, PCE-0004). Un código no cambia nunca.
11. **Lo que el sistema ya sabe se completa solo:** el local de arriba, la fecha de hoy, la alícuota y el proveedor del producto, el CUIT del proveedor. Se puede cambiar, pero no se pide.
12. **Todo en español, también los controles del navegador:** nada de «Choose File» ni fechas mm/dd/aaaa. Subir archivos con un botón propio («Subir foto o PDF») y fechas dd/mm/aaaa.
13. **Los nombres importantes no se cortan con «…»** (proveedor, comprobante, materia prima). Si no entran, la columna se acomoda o el texto pasa a dos renglones.
14. **Lo que se imprime o se comparte lleva la versión** y quién la aprobó.
15. **Mismo lugar, mismo nombre:** «+ Nuevo …» arriba a la derecha, «Guardar cambios» abajo a la derecha, «Ver los N» al pie de cada lista cortada.
16. **Menos pantallas, más botones (regla 3 de Soy, ADR-0088):**
    - **La acción que toca va en el renglón:** un botón con el verbo de lo que hay que hacer ahora («Revisar», «Dar conforme», «Pagar», «Ver qué pasa»). Una acción por fila, la que corresponde a su estado.
    - **Vista previa al costado:** al tocar una fila se abre un panel de 360 px a la derecha, con lo necesario para decidir y sus botones. La tabla sigue a la vista, sin perder filtros ni página. Con la vista previa abierta, la tabla muestra menos columnas (nombre, comprobante, importe y acción); la barra lateral queda como la dejó el usuario.
    - **La ficha completa, solo si hace falta**, con «Abrir completa» desde la vista previa.
    - **Lo que se hace con un registro, se hace desde su listado** (pagar, aprobar, observar), y después de la acción se queda donde estaba: la fila cambia de estado y se pasa a la siguiente.
    - Filtros en botones y 4 indicadores arriba, con el semáforo de la regla 2.

## Accesibilidad (WCAG 2.2 AA)

- Contraste mínimo de 4,5:1 en texto. Lo verifica `tests/unit/palette-contrast.test.ts` y axe en Playwright.
- Sobre un fondo pastel, el texto va **siempre** en su tono oscuro (`ok-ink` sobre `ok`, etc.). `ink-muted` sobre pastel no llega a AA.
- Los estados hover no aclaran fondos con texto encima: usar `primary-hover`, subrayado o `bg-line/50`.
- Todo se puede usar con teclado, con foco visible. Los estados no dependen solo del color.

## Aprobaciones y motivos (S6 de Soy, ADR-0085)

- En cada pedido, los mismos tres botones: **Aprobar | Rechazar | Comentar** (`app/aprobaciones/decision-form.tsx`). Rechazar y Comentar piden el texto.
- Un motivo o comentario **se tiene que entender**: 2 palabras con vocal, o una de 6 letras o más (`lib/meaningful-text.ts` y `core.is_meaningful_text`). Lo controla la base.

## Componentes nuevos de shadcn/ui

La paleta, los tamaños, los pesos y los radios por defecto de Tailwind están **borrados** (`initial` en `@theme`). Al agregar un componente con `npx shadcn add`, revisá todas sus clases. `bg-black/50`, `text-white`, `font-bold`, `rounded-xl` y `dark:` no generan nada **y no dan error**. Reemplazalas por tokens y cambiá `import { cn } from "cn"` por `@/lib/utils` (ADR-0004).

- Modo oscuro opcional, en una fase posterior. No construirlo ahora.

## Idioma y código

- Todo lo visible en español rioplatense. Código en inglés.
- Formularios con React Hook Form + Zod, con el mismo esquema en el navegador y en el servidor.
- La interfaz oculta lo que el usuario no puede hacer, pero nunca reemplaza a la seguridad de la base.
- Antes de cerrar, pedir revisión al subagente `ui-reviewer` y mirar la pantalla real en computadora (1440 × 900, 1600 × 900, 1715 × 843 y 1920 × 1080) y en celular.
