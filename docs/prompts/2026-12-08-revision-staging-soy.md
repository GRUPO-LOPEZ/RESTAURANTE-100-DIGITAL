# Revisión completa de staging de Soy (2026-12-07 y 2026-12-08)

Soy recorrió **todo el sistema** en staging con una guía de 72 pasos y fue dictando correcciones por el chat. Este documento junta en uno solo:

- lo que marcó en la guía;
- lo que pidió por el chat;
- lo que había quedado pendiente de la revisión del 2/12.

Todo lo que está acá **ya lo decidió Soy**: no hace falta volver a preguntarle. Si una regla de negocio no está clara, preguntale a él.

**Consultas muy técnicas** (modelo de IA, nube, NAS, ARCA, seguridad): las resolvés con **Imanol** (imanol.lopezfuente@pariggi.com.ar), siempre con copia a Soy. Imanol es el referente técnico del proyecto: revisa el sistema y lo va a administrar en la nube.

**Segunda parte (llega después, no frena esta):**

- el boceto de Facturas y Pagos con «menos pantallas, más botones» (va a ser la regla 3);
- las listas por defecto del catálogo de la cocina;
- el criterio de peso total y densidades de las recetas;
- la guía de prueba de Jessica.

Las prepara Claude con Soy y te llegan aprobadas.

---

## 1. Reglas de trabajo nuevas (valen hasta terminar todos los módulos)

### Regla 1: las tres pruebas de cada módulo

1. **Con datos inventados, por parte.** A medida que terminás cada parte de un módulo, la probás con datos realistas que inventa Claude: proveedores, facturas, listas, órdenes, pagos, recetas, platos.
2. **Con datos reales disfrazados.** Con el módulo completo, **le pedís a Soy los datos reales** que necesitás (facturas, listas, recetas, ventas) y los usás con los nombres, CUIT y datos personales cambiados. Los precios, los formatos y las cantidades quedan iguales. Así staging sigue sin datos reales (regla de ambientes de `.claude/rules/security.md`). Los archivos reales nunca van al repositorio.
3. **La entrega a Soy, con datos para ver.** Recién con todo probado se lo pasás, en staging **con datos cargados** y con su guía de prueba. **Nunca una pantalla vacía.** En esta revisión Soy no pudo probar facturas, listas, órdenes ni pagos porque no había nada cargado (pasos e01, e06, e09 y e12).

Sin las tres pruebas, el módulo no está terminado. **Sumala a la «Definición de terminado» de `CLAUDE.md`.**

### Regla 2: el semáforo de los indicadores, para todo el sistema

- **Verde «Al día»:** dentro del parámetro.
- **Amarillo «Atención»:** cerca del límite. El margen se configura junto con cada parámetro (no un 10 % fijo para todo).
- **Rojo «Crítico»:** **fuera del parámetro, siempre**, en todas las pantallas.
- **Gris «Sin política»:** si el parámetro no está cargado. Nunca verde.
- Siempre con palabra, nunca solo color.
- **Una sola pieza decide el color** (`components/ui/metric.tsx` o una función compartida), no cada pantalla. Revisar todos los indicadores existentes.
- **Tooltip en cada indicador** con su parámetro y dónde se cambia: «Máximo 32 % · se cambia en Precios y Carta → Configuración».
- **Lo rojo sube solo a «Requiere atención»** del Inicio.
- Ejemplo de hoy: en Platos, «Perdió margen» sale en amarillo con +23,1 % de suba del costo. Si pasó el límite, va en rojo. Manda esta regla sobre el «roja si > 1,5× umbral» de `docs/fases/fase-4-precios-y-carta.md`.

Sumala a `.claude/rules/design.md` («Métricas confiables»), con su ADR.

---

## 2. Prioridad alta (antes que lo demás)

| #   | Qué                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    | De dónde                     |
| --- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------- |
| A1  | **Cargar datos simulados en staging** para todo Compras: listas, órdenes, recepciones, facturas en todos sus estados, pagos con varios medios, y **aprobaciones pendientes hechas por otras personas** (Soy no tenía nada para aprobar: lo suyo lo aprueba otro, como corresponde).                                                                                                                                                                                                                                                                                    | e01, e06, e09, e12, g02, i02 |
| A2  | **La foto o el PDF de una factura no se lee:** al adjuntar un PDF dice «No pudimos leer la foto». Es un error, no una mejora.                                                                                                                                                                                                                                                                                                                                                                                                                                          | e08                          |
| A3  | **Un PDF de lista de precios no hace nada** y pide cargarla a mano. Revisar por qué no se lee (debería leerse sin IA si es un PDF hecho por computadora, decisión 17 de Compras). Pedile a Soy listas reales para probar.                                                                                                                                                                                                                                                                                                                                              | e05                          |
| A4  | **Pantalla sin permiso** (pedido «muy importante» de Soy). Hoy `requireMenu` (`lib/auth/session.ts`) manda al Inicio sin aviso. Tiene que mostrar: «No tenés acceso a **Pagos**. Necesitás el permiso **Ver pagos**. Pedíselo a tu jefe». **Sin botón de WhatsApp ni enlaces:** se pide de palabra. El jefe decide; quien administra usuarios lo da desde la ficha de la persona, **para siempre o hasta una fecha** (`core.user_role_assignments.valid_until` ya existe, falta en la pantalla), con motivo y en el historial. El menú sigue mostrando solo lo propio. | a07, chat                    |
| A5  | **Sesión:** se cierra después de **30 minutos sin uso** y al volver a entrar pide **contraseña y código** siempre (hoy el navegador la recordaba y entró sin el código).                                                                                                                                                                                                                                                                                                                                                                                               | a01, a06                     |
| A6  | **TapTapChef: ya tenés las claves.** Avanzá para que lea **todo**: todos los locales, todos los platos y las ventas completas, y contale a Soy qué se ve. Ojo con la regla 1: en staging, los datos reales van disfrazados. Si con TapTapChef no se puede, decidilo con Imanol y Soy.                                                                                                                                                                                                                                                                                  | f01                          |

---

## 3. Todo el sistema

| #   | Qué                                                                                                                                                                                                                                                                                                            | De dónde |
| --- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| S1  | **Títulos con más jerarquía:** títulos de pantalla de 28 px (`2xl`) y títulos de tarjeta un escalón más grandes, misma tipografía. Si en 1715 × 843 algo deja de entrar, se achica el espacio de las listas, **nunca la letra**. Cambia la regla de ADR-0046 (h1 de 20 px en fichas): nuevo ADR y `design.md`. | b03, b05 |
| S2  | **Paneles laterales y modales («lo que se abre delante») el doble de anchos**, sin scroll lateral, para apreciar bien los datos. Ejemplo: el panel «Precios de compra» de la ficha de materia prima.                                                                                                           | c02      |
| S3  | **Todas las tablas se desplazan por dentro**, en todo el sistema (ya es regla: revisar las que no la cumplen).                                                                                                                                                                                                 | d01      |
| S4  | **Selector de local:** el nombre entero («Demo Pastas Centro · I» sigue cortado). Más ancho. El «Aplicado» verde no se entiende: sacarlo o cambiarlo.                                                                                                                                                          | a03      |
| S5  | **La lupa de búsqueda más grande.** Y que busque también por **código del proveedor** (ver M3).                                                                                                                                                                                                                | a04      |
| S6  | **Aprobaciones:** en cada renglón, botones **Aprobar / Rechazar / Comentar**, igual en todas las aprobaciones del sistema. Rechazar motivos basura («jhjh», «...»), que el 2/12 se aceptaban.                                                                                                                  | g01      |

---

## 4. Panel de control

| #   | Qué                                                                                                                                                                                                                                                                                                                                                                                                            | De dónde           |
| --- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------ |
| P1  | **Solapas arriba en Panel de control:** Usuarios, Roles y permisos, Configuración del catálogo y Configuración de precios. **Sacar la fila «También en el Panel:» del pie:** Soy no encontró ninguna de las dos configuraciones y entró escribiendo la dirección. **Un solo nombre:** hoy la misma pantalla se llama «Configuración del catálogo», «Configuración» (Materias primas) y «Categorías» (Recetas). | b05, b08, b09, c01 |
| P2  | **Dirección del local:** el buscador no funciona. Buscar con **Georef** (servicio oficial y gratuito) y al lado un botón **«Ver en Google Maps»** (un enlace, sin la API de Google). **Sin tarjeta y sin gasto.** Reemplaza lo que se había decidido el 22/11 (mapa OpenStreetMap).                                                                                                                            | b02, b03           |
| P3  | **Teléfonos con el prefijo de Argentina (+54).**                                                                                                                                                                                                                                                                                                                                                               | b03                |
| P4  | **ARCA, en dos etapas** (razón social y proveedores): **ya:** al subir la constancia en PDF, la IA (ver C1) completa los datos sola y el CUIT se controla con su dígito verificador; **después:** con Imanol, el certificado digital de ARCA para validar que el CUIT esté activo (padrón).                                                                                                                    | b04, e03           |
| P5  | **Correo de salida:** hoy no está en ninguna pantalla (secretos SMTP, ADR-0072). Pedido: elegir **el correo de cada restaurante** desde la ficha del local, que **uno sirva para varios**, y ver solo si está conectado. **La contraseña sigue como secreto** (Vault), nunca en una tabla ni en pantalla.                                                                                                      | b10                |

---

## 5. Materias primas, rubros y recetas

| #   | Qué                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 | De dónde |
| --- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| M1  | **Alta de materia prima con criterios:** (1) «?» con tooltip en cada dato: **Nombre** (genérico, sin marca, singular, primero qué es y después variedad o corte, sin abreviaturas), **Rubro** (de la lista; define el IVA), **Se usa en recetas en** (g, ml o unidad; el envase va en el producto de compra) y **Motivo**; (2) «Ver los criterios», panel corto con ejemplos de bien y mal; (3) **aviso de parecidas** al escribir el nombre («¿Es alguna de estas? Queso parmesano (MP-…)»), para no duplicar.                                                                                                                                                     | c03      |
| M2  | **Impacto de un precio:** hoy está escondido (ficha → «Ver los N productos» → panel → «Ver el impacto», solo con precios aprobados). (1) **Mostrarlo en Aprobaciones, antes de aprobar**; (2) «Ver el impacto» a la vista en la tarjeta de la ficha; (3) al proponer, vista previa: «Si se aprueba, cambia el costo de N recetas».                                                                                                                                                                                                                                                                                                                                  | c05      |
| M3  | **Código del proveedor.** Una materia prima (código nuestro, por ejemplo Azúcar MP-…) puede tener 2 o más proveedores, cada uno con su código. La base ya lo tiene (`catalog.purchase_products.supplier_sku`, `purchasing.article_aliases`, `invoice_lines`, `price_list_items`). Falta: (1) mostrar en la ficha los códigos de cada proveedor; (2) que la factura reconozca el artículo por el código del proveedor; (3) código nuevo → Artículos sin mapear, se vincula una vez; (4) buscar por código del proveedor; (5) **comparar precios entre proveedores** en la ficha, con el más barato marcado; (6) que la IA de facturas (C1) use el código como clave. | chat     |
| M4  | **IVA claro:** que se vea dónde se define (lo define el rubro: arroz y tomate al 10,5 %, el 2/12 figuraban al 21 %). Y en cada compra, un botón **«Con factura / Sin factura»**: sin factura no hay IVA que descontar y **el costo es el precio completo**.                                                                                                                                                                                                                                                                                                                                                                                                         | c06      |
| M5  | **Rubros:** al tocar un rubro, un subpanel con **sus materias primas** que se desplaza por dentro, sin mover los indicadores y sin ir a otra pantalla.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              | c07      |
| M6  | **Artículos sin mapear → alarma al chef:** si entra algo sin mapear, hay que sumarlo.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               | c08      |
| M7  | **Recetas:** los rubros (de platos y de preparaciones) en el **panel izquierdo fijo**; al tocar «Pastas», la lista muestra las pastas y se desplaza, el panel no (criterio 7).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      | c09      |
| M8  | **Imprimir varias recetas juntas**, para aprovechar las hojas si se quiere.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         | c13      |
| M9  | **Ficha de servicio:** al lado del nombre de cada preparación, alineada, **la medida práctica** con la que se sirve («Cucharón 120 ml»). **Ficha de foto: hasta 5 fotos** (servirán también para redes).                                                                                                                                                                                                                                                                                                                                                                                                                                                            | c14      |
| M10 | **Importar el recetario existente (MUY IMPORTANTE para Soy):** evaluá si con la importación actual se puede cargar el recetario que ya tienen, **enseñándole al sistema una sola vez** qué columna es qué. Pedile el archivo y la ayuda a Soy.                                                                                                                                                                                                                                                                                                                                                                                                                      | c15      |

Los escenarios (d04) están bien: Soy quiere que los costos se recalculen solos.

---

## 6. Compras

| #   | Qué                                                                                                                                                                                                                                                                                                                                                                                         | De dónde |
| --- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| C1  | **Subir facturas con IA (prueba tuya, con Imanol).** Ver el detalle abajo.                                                                                                                                                                                                                                                                                                                  | chat     |
| C2  | **Pantalla de la factura, como una factura:** **foto escaneada grande a la izquierda**; a la derecha, los datos de la factura arriba y los renglones abajo, con scroll propio, y las notas, observaciones y aprobación. (El diseño fino llega en el boceto de la segunda parte.)                                                                                                            | e10      |
| C3  | **Listas de precios: % de aumento mensual e interanual** de cada lista y de cada artículo. Más adelante se comparan contra el **IPC del INDEC**.                                                                                                                                                                                                                                            | e04      |
| C4  | **La orden de compra completa y en un archivo (PDF) para mandar:** número, fecha y versión; local que pide (razón social, CUIT, dirección y horario de entrega, contacto); proveedor (razón social, CUIT); condición de pago; fecha de entrega; renglones (código del proveedor, descripción, cantidad, unidad, precio, subtotal); total; observaciones; quién la emitió y quién la aprobó. | e07      |
| C5  | **Registrar pago: de qué caja o cuenta sale la plata**, que quede asentado (las «Cajas y cuentas» de la razón social ya existen). Un panel de pago de sistema de gestión simple pero contundente.                                                                                                                                                                                           | e13      |
| C6  | **Usuario para Jessica** (encargada de administración) en staging, con el rol **Controller**. Va a revisar Proveedores, Facturas y Pagos con su propia guía (la arma Claude con Soy). Ella usa la contraseña con doble verificación: activala con ella.                                                                                                                                     | e02      |
| C7  | **Proveedor nuevo:** el nombre se guarda como se escribe en la factura (el 2/12 había uno en minúsculas, «alimentos creativos srl»).                                                                                                                                                                                                                                                        | 2/12     |

**Rediseño de Compras («menos pantallas, más botones»):** Soy encontró mucho salto de pantallas (e11, e14). Quiere filtros, botones de acción al lado de cada factura y una vista previa al costado, y que quede como criterio para todo el sistema. **No lo diseñes todavía:** llega en el boceto de la segunda parte.

### C1 en detalle: subir facturas con IA

Soy adelanta, **solo como prueba**, el agente de facturas que `.claude/rules/agents.md` deja para la Fase 5. **Escribí el ADR que lo adelanta** antes del código. La regla de los agentes se mantiene: **la IA propone y la persona decide.**

1. **Simple:** se sube una foto o un PDF y listo.
2. **Un modelo de IA, no un OCR.** El modelo lo recomienda **Imanol** (el que ya usa en Pollo Cocido). **Hablá con él antes de escribir código:** qué modelo, cuánto cuesta por factura y adónde viajan los datos.
3. **Pantalla partida:** la foto a la izquierda y lo que leyó a la derecha. Cada dato dudoso dice «Revisar» (con palabra). **Nada se guarda hasta que la persona confirma.** Siempre se puede corregir, aprobar y cargar a mano.
4. **Aprende de cada corrección:** lo que Compras corrige queda como ejemplo de ese proveedor.
5. **Medir antes de confiar:** el porcentaje de acierto por proveedor. Se habla de revisar menos recién con, por ejemplo, 95 % en 20 facturas seguidas.
6. **Modelo más barato después:** se arranca con uno más capaz y, cuando la medición lo permite, se pasa a uno más barato (menos tokens), midiendo siempre. Lo deciden vos e Imanol con los números.
7. **Lo mismo para los remitos** en Recepción, y para leer la constancia de ARCA (P4).
8. **Las facturas reales:** la prueba arranca con facturas inventadas. Las reales se guardan **solo en Supabase**, en un depósito privado de producción, cuando el sistema se «cierre» con la revisión de seguridad completa. **En GitHub nunca**, ni con el repositorio privado. La clave del modelo, solo en el servidor.

---

## 7. Precios y Carta

| #   | Qué                                                                                                                                                                                                                                                                        | De dónde |
| --- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| PC1 | **«+ Nuevo plato» siempre visible.** Hoy desaparece si todas las recetas de plato ya están en la carta (`candidates.length === 0`). Sin candidatas, al tocarlo: «Todas las recetas de plato ya están en la carta. Creá una receta nueva primero», con el enlace a Recetas. | f04      |
| PC2 | **«Deriva» pasa a llamarse «Suba del costo»** (en la planilla, en la ficha y en Configuración: «Suba máxima del costo»). Y pasa a rojo apenas supera el límite (regla 2).                                                                                                  | chat     |
| PC3 | **Guía de las pestañas nuevas** (Inicio, Cartas, Matriz, Alarmas, Ventas) con datos cargados, según la regla 1.                                                                                                                                                            | chat     |

El resto de Precios y Carta (Platos, repreciar, ficha del plato, precio del local, Configuración) **anduvo bien**.

---

## 8. Lo del 2/12: verificar y cerrar

Salieron del recorrido de Claude del 2/12. Algunos ya pueden estar corregidos: **revisá cada uno en staging** y corregí los que sigan.

1. Tablero «Vencen esta semana» 3 facturas contra Pagos «Por vencer» 0 (cuenta las vencidas).
2. «Requiere atención» nombra 9 y dice «10 en total».
3. Aprobaciones con unos 6.800 px de scroll.
4. Recetas con unos 420 px de scroll (15 tarjetas de rubros, casi todas «Sin recetas»): se resuelve con M7.
5. Facturas recién cargadas en $ 0,00 y que vencen el mismo día, sin aviso.
6. Número de comprobante partido en 3 renglones.
7. Superadministrador «Super Prueba (sin MFA)» en staging.
8. Configuración de la carta con el texto del boceto («Las casillas amarillas las completa Soy») y la tabla de políticas cortada.
9. Inicio del cocinero casi vacío (faltan las órdenes por recibir).
10. Palabras distintas para lo mismo: «Cancelar», «Anulada» y «Cancelada»; «Liberada» y «conforme»; «sin OC» y «orden».
11. CUIT con y sin guiones.
12. «Registrar pago» escondía el Medio 1.
13. Fechas cortadas en la ficha de factura.
14. Impresión y formato de la orden de pago: pendiente de probar por Soy (con A1).

---

## 9. Preguntas para vos

1. ¿Ya cargaste el correo de salida (SMTP y Vault, ADR-0072) en staging? Si no, los pedidos de lista siguen «en cola». **Respuesta de Soy (2026-12-14):** lo resuelve Joaco con Soy (pasos de la contraseña de aplicación de Gmail); Soy no lo hace solo.
2. ¿Cuándo podés tener staging con los datos de A1 para que Soy vuelva a probar Compras?
3. TapTapChef: ¿qué falta para leer todo, y cuándo lo ve Soy?

### Respuestas de Soy (2026-12-14)

- **P2, datos reales disfrazados:** ya mandó por WhatsApp las facturas y las listas de precios; el recetario también está. Se hace una sola carga y es la segunda prueba. No hace falta que junte nada más.
- **Producción** (plan pago de Supabase y de Vercel, quién aprueba cada publicación): no se resuelve ahora; se encara con Imanol cuando haga falta y **Soy participa**.
- **IIBB 3,5 % y comisión de los medios de pago 3 %:** cargarlos en Precios y Carta → Configuración.
- **Correo de salida:** Joaco se encarga de los pasos del Gmail con Soy.
- **C1, facturas con IA:** la charla con Imanol es el **lunes**. Soy quiere saber qué modelo, cuánto sale por factura y adónde viajan los datos. **Sin código hasta esa charla.**

---

## Prompt (copiar en Claude Code)

```text
Leé docs/estado.md, CLAUDE.md, .claude/rules/ (design, security, agents) y
docs/prompts/2026-12-08-revision-staging-soy.md completo. Es la revisión completa de
staging de Soy: todo lo que dice ya está decidido por él.

1. En modo plan, proponé cómo partirlo en PRs chicos, en este orden:
   a) Reglas 1 y 2 en CLAUDE.md y .claude/rules/design.md, con sus ADR; A1 (datos
      simulados en staging, aprobaciones pendientes de otras personas incluidas);
      A2 y A3 (lectura de PDF de facturas y listas).
   b) A4 (pantalla sin permiso y rol con vencimiento) y A5 (sesión de 30 minutos sin
      uso con contraseña y código al volver).
   c) Todo el sistema (S1 a S6) y Panel de control (P1 a P5).
   d) Materias primas y recetas (M1 a M10). M10 empieza por una evaluación: pedile el
      recetario a Soy.
   e) Compras (C2 a C7) y Precios y Carta (PC1 a PC3).
   f) C1 (facturas con IA): primero el ADR que adelanta este agente y la charla con
      Imanol; después la prueba.
   g) A6 (TapTapChef) sigue en paralelo, en su propia rama.
   h) Sección 8 (lo del 2/12): verificá cada punto en staging y sumá a algún PR los que
      sigan.
2. Para cada PR: base primero (migración, RLS, auditoría, pgTAP), después la pantalla,
   las tres pruebas de la regla 1 y las revisiones de db-reviewer, security-auditor y
   ui-reviewer.
3. No diseñes el rediseño de Compras ni las listas por defecto del catálogo: llegan
   aprobados en la segunda parte.
4. Lo muy técnico (modelo de IA, ARCA, nube): consultalo con Imanol, con copia a Soy.
5. Actualizá docs/estado.md con el plan y quién sigue.
```
