# ADR-0078: Cartas versionadas y carta para imprimir

- **Fecha:** 2026-12-04
- **Estado:** plan aprobado por Joaco (2026-12-04).
- **Pedido:** Fase 4, Prompt 7 (`docs/prompts/2026-11-23-precios-y-carta-modulo-3.md`): cartas versionadas por local, canal y horario, la pestaña Cartas y la carta para imprimir (mejora 5). Sigue a ADR-0074, ADR-0075 y ADR-0076. No depende de las ventas (Prompt 5B y 6, que esperan la estructura de TapTapChef).
- **Migraciones:**
  - `20261227110000_menu_cards_kinds.sql`: el aviso `menu_published`, aparte porque un valor nuevo de un enum no se usa en la misma transacción en que se crea;
  - `20261227120000_menu_cards.sql`.
- **Pruebas:**
  - pgTAP 450 (estructura, circuito, congelado, versiones, impacto e impresión), 451 (permisos por rol y alcance, lote, auditoría y horarios) y 452 (las reglas que sumaron las revisiones), más la 050 y la 430 actualizadas;
  - Vitest `tests/unit/menus.test.ts`;
  - Playwright `tests/e2e/cartas.spec.ts`.

## Contexto

Hasta ahora la carta de un local era «los platos que se venden ahí con su precio de hoy». No había una versión que se pudiera aprobar, imprimir y comparar con la anterior, ni una carta distinta para el mediodía o para PedidosYa.

## Decisiones de Joaco (2026-12-04)

1. **Aprobación en un paso.**
   - Quien arma la carta la manda a revisión: Dirección, Director de Marca o Controller, con `menu.manage_items`.
   - Dirección General la aprueba desde Aprobaciones y queda publicada en el mismo acto.
   - Nunca aprueba su propia carta: la base la saca de los aprobadores (`excluded_approvers`), como con los precios.
   - Permiso nuevo `menu.publish_menus` (sensible), solo de Dirección General. Lo pide el workflow `menu.publish_menu`.
2. **Los precios se congelan.** Al publicar, cada plato guarda:
   - el precio;
   - el nombre;
   - la descripción;
   - los alérgenos y el sin TACC.

   Si después se aprueba otro precio, la publicada no cambia y la pantalla avisa «Hay precios nuevos: armá una versión nueva».

3. **El horario sale de una lista del catálogo** (`menu.service_periods`): Todo el día, Mediodía, Noche y Menú ejecutivo, con «+ Agregar» en Configuración. No lleva horas exactas. Un grupo nuevo nace con los cuatro.
4. **Imprimir y sin mix.**
   - El PDF sale con «Imprimir / Guardar como PDF» del navegador, como las fichas técnicas. No se agrega ninguna librería.
   - El impacto es sin ventas: contribución y food cost promedio por plato, contra la versión publicada, en el local de la carta o en el elegido arriba. Va marcado «Sin mix de ventas».
   - Con la 5B pasa a ponderarse por lo que se vende.

## Cómo quedó

**Tablas** (todas con RLS, auditoría y comentarios):

| Tabla                     | Qué guarda                                                                                                                                         |
| ------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------- |
| `menu.service_periods`    | Los horarios de carta del grupo (lista del catálogo, nombre único sin mayúsculas ni tildes).                                                       |
| `menu.menus`              | La carta: marca, local (vacío = de toda la marca; con local = excepción de ese local), canal, horario, código `CARTA-<marca>-NNN` y nombre.        |
| `menu.menu_versions`      | Las versiones: número, estado (`core.version_status`), motivo, solicitud, quién la mandó, quién la publicó y cuándo se archivó.                    |
| `menu.menu_version_items` | Los platos de cada versión: sección, orden y descripción propia; y, congelado al publicar, nombre, descripción, precio, IVA, alérgenos y sin TACC. |

**Reglas que valida la base:**

- una sola carta por marca, local, canal y horario;
- una sola versión abierta (borrador o en revisión) y una sola publicada por carta;
- un borrador se cambia; en revisión, no; una publicada solo pasa a archivada; una archivada queda quieta; nada se borra;
- no se manda a aprobar una carta sin platos o con un plato sin precio en ese canal (el de PedidosYa, si no tiene, usa el de salón);
- al aprobar se vuelve a validar (un plato dado de baja o sin precio mientras esperaba frena la publicación);
- publicar archiva la versión anterior y avisa a los gerentes de los locales donde vale (`menu_published`);
- un rechazo o un retiro devuelven la versión a borrador.

**Reglas que sumaron las revisiones** (`db-reviewer`, `security-auditor` y `ui-reviewer`, 2026-12-04):

- **Combos y menús:** un plato con partes suma los alérgenos de todas sus recetas y es sin TACC solo si todas lo son. Si falta la receta publicada de una parte, queda «sin verificar» (nunca una lista vacía).
- **Lo congelado sale de la regla, no de quien aprueba:** al publicar, los alérgenos se calculan sin filtrar por lo que ve la sesión.
- **No aprueba quien armó o cambió el borrador**, además de quien lo mandó (`excluded_approvers` suma a quienes crearon, cambiaron o quitaron platos de esa versión).
- **En revisión no se toca nada**, tampoco desde la base: solo se escribe el congelado al aprobar.
- **Un plato dado de baja o que el local dejó de vender** no pasa a la versión nueva (se avisa cuál quedó afuera), no se manda y no se publica.
- **Secciones de una lista:** se eligen entre las de la marca (y los rubros de sus platos), con «+ Agregar sección»; la base escribe igual una sección que ya existe («postres» es «Postres»).
- **El aviso de carta publicada** va a los gerentes que ven la carta en el local donde vale, sin pedir márgenes; en una carta de la marca, no a los locales que tienen su propia carta publicada para ese canal y horario.
- **La carta impresa no lleva avisos internos:** si un plato tiene los alérgenos sin verificar, en el papel dice «Consultá los alérgenos con el personal»; el aviso para el equipo se ve en pantalla y no se imprime.
- El código de una carta no se reutiliza nunca, ni el de una dada de baja. La descripción propia no acepta `<` ni `>`.

**Funciones para la pantalla** (todas en la lista exacta de la pgTAP 050):

- `create_menu`, `new_menu_version`, `save_menu_draft` y `submit_menu_version`: escriben, con motivo y en una transacción (el lote entero o nada);
- `save_service_periods`: los horarios, con `menu.manage_policies`;
- `menus_overview`, `menu_sheet` y `menu_print`: leen. El impacto solo va a quien ve márgenes (Compras ve la carta, no el impacto). La carta para imprimir nunca lleva costos.

**Velocidad.** Los alérgenos del borrador se calculan para todos los platos en una sola consulta (`menu.versions_allergens`, con la misma regla de `recipes.version_allergens`, preparaciones incluidas) y el permiso de ver recetas se pide una sola vez. La ficha pasó de 3 s a 83 ms; la impresión tarda 50 ms y el listado 15 ms.

## Alternativas descartadas

- **Dos pasos (aprueba y después publica):** más clics sin más control; Joaco eligió uno.
- **Leer siempre el precio vigente:** la carta impresa no coincidiría con la aprobada.
- **Horario con horas exactas:** no hace falta para decidir la carta; puede sumarse después sin rehacer la tabla.
- **Una librería de PDF:** el navegador ya lo hace bien y no suma dependencias.

## Pendiente de decidir con Joaco

- **Descartar un borrador o dar de baja una carta:** hoy no hay forma (nada se borra). Un borrador abandonado deja la carta sin poder armar otra versión. Propuesta: «Descartar borrador» y baja lógica de la carta, con motivo.
- **Cambios en el plato mientras la carta espera:** si alguien de Dirección cambia el nombre o la descripción de un plato (en su ficha) mientras la carta está en revisión y después la aprueba, se publica su texto. Se excluye a quien cambió el borrador de la carta, no a quien cambió la ficha del plato.

## Riesgos

- El impacto sin mix puede leerse como plata real: va marcado y con su explicación.
- Una carta muy larga se desplaza dentro de su tarjeta; la página queda quieta (ADR-0051).
- La impresión de varias hojas depende del navegador: el encabezado con la versión se repite en cada hoja (como las fichas técnicas).
