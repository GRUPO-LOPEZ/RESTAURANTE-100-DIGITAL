# ADR-0085: títulos, anchos, tablas, selector, búsqueda y aprobaciones (S1 a S6 de Soy)

- **Fecha:** 2026-12-09
- **Estado:** decidido por Soy (revisión de staging del 2026-12-08, sección 3) y por Joaco (2026-12-09: motivos, anchos y comentarios). Plan aprobado por Joaco.
- **Cambia:** ADR-0046 (h1 de 20 px en las fichas).
- **Migraciones:** `20270102120000_approval_commented_kind.sql` y `20270102120100_meaningful_reasons_and_comments.sql`.

## Decisión

| #   | Qué                                                                                                                                                                                                                                                                                                                                                                                        |
| --- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| S1  | El título de pantalla mide **28 px** (`2xl`), también en las fichas, y el de tarjeta **20 px** (`xl`). Misma tipografía, peso 600. Si en 1715 × 843 algo no entra, se achica el espacio de las listas, **nunca la letra**.                                                                                                                                                                 |
| S2  | El panel lateral mide **1024 px** (antes 512), nunca más que la ventana. Los modales con datos (mapear un artículo), `size="wide"`, 1024 px. **Las altas cortas siguen angostas** (decisión de Joaco: un formulario de 4 datos a 1024 px se lee peor).                                                                                                                                     |
| S3  | Todo listado se desplaza **dentro de su tabla**: `AppShell fill`, la cadena `min-h-0` y `DataTable scroll`. Se sumaron el Historial, las recetas, sus importaciones, los artículos sin mapear y el detalle de Calidad.                                                                                                                                                                     |
| S4  | El selector de local mide 288 px, para que entre el nombre entero. El «Aplicado» verde **sale de la vista**: queda para el lector de pantalla. «Aplicando…», «Sin aplicar» y los errores siguen a la vista.                                                                                                                                                                                |
| S5  | La lupa, más grande. La búsqueda encuentra una materia prima también por **el código de su proveedor** (`purchase_products.supplier_sku` y `purchasing.article_aliases.supplier_sku`), con la RLS de cada tabla.                                                                                                                                                                           |
| S6  | **Motivos que se entienden, en todo el sistema** (decisión de Joaco): `core.is_meaningful_text` pide 2 palabras con vocal, o una de 6 letras o más. La controla `core.set_change_context` cuando el origen es una persona (`manual`), así vale para todas las funciones que piden motivo y para el comentario de una decisión. El navegador usa la misma regla (`lib/meaningful-text.ts`). |
| S6  | **Aprobar, Rechazar y Comentar** en cada pedido. Comentar no decide: queda en `workflow.approval_comments` (solo inserción, auditada, se ve si se ve el pedido) y avisa a quien lo pidió (`approval_commented`). Quien ve el pedido y no puede decidirlo, igual lo puede comentar.                                                                                                         |

## Riesgos

- La regla del motivo rechaza textos cortos que antes pasaban: un motivo de una palabra corta («Error», «Ok») ya no sirve. Es lo pedido.
- Es una regla sobre letras, no sobre sentido: «asdasd» pasa. Frena lo que Soy vio (`jhjh`, `...`) sin trabar a quien escribe rápido.

## Decisiones de Joaco del 2026-12-09 (después de la revisión)

- **A quién avisa un comentario:** solo a quien pidió el cambio. La persona afectada (por ejemplo, a quien le dan el rol) no recibe aviso.
- **Anchos:** todas las ventanas «Ver los N …» que muestran datos van al doble de ancho (`ActionModal` con variante link). Las altas cortas quedan como estaban.
- **Motivos en las pantallas:** todas las que piden motivo usan la misma regla y el mismo aviso que la base (`reasonMessage` en `lib/meaningful-text.ts`), en lugar de su control propio de «al menos 3 letras».
