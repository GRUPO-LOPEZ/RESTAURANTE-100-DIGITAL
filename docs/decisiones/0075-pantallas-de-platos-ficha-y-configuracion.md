# ADR-0075: Pantallas de Platos, ficha del plato y Configuración

- **Fecha:** 2026-12-01
- **Estado:** plan aprobado por Joaco (2026-12-01).
- **Pedido:** Fase 4, Prompt 2 (`docs/prompts/2026-11-23-precios-y-carta-modulo-3.md`), con el boceto aprobado (`docs/prompts/2026-11-23-boceto-precios-y-carta/`). Sigue a ADR-0073 y ADR-0074.
- **Migración:** `20261223120000_menu_screens.sql`.
- **Pruebas:**
  - pgTAP 433;
  - Vitest `tests/unit/menu.test.ts`;
  - Playwright `tests/e2e/precios-y-carta.spec.ts`.

## Contexto

La base del Prompt 1 dejó listos los platos de carta, los precios con aprobación y el motor. Faltaban las pantallas del boceto aprobado:

- Platos, con la repreciación en planilla;
- la ficha del plato;
- el alta en modal;
- Configuración.

También faltaban tres decisiones que salen de la revisión del Prompt 1 y del boceto:

- cómo vuelve un local al precio de la marca;
- qué canales usa cada local;
- cómo se sabe qué es «sin TACC».

## Decisiones

1. **Volver al precio de la marca** (decisión de Joaco, 2026-12-01):
   - **El registro:** una fila del local en `menu.sale_prices` con `follows_brand` y sin precio. Cierra la excepción desde su fecha, y a partir de ahí el local cobra el de la marca y le llegan sus cambios.
   - **Cómo se pide:** se propone igual que un precio y lo aprueba Dirección General.
   - **Cómo se resuelve el precio:** por canal. En cada canal, la excepción del local salvo que su última fila vuelva a la marca; si no, el de la marca.
2. **Canal en uso** («Lo usa» del boceto):
   - es `in_use` en las condiciones del canal, que siguen siendo solo de inserción;
   - salón se usa siempre;
   - la ficha y los botones de Platos muestran solo los canales en uso.
3. **El IIBB y el medio de pago son del local:**
   - valen para todos sus canales;
   - la comisión del canal y el packaging son por canal;
   - una fila nueva (desde hoy) solo para los canales que cambian.
4. **Sin TACC** (P3):
   - `catalog.allergens.is_gluten` marca cuál alérgeno es el gluten, uno por grupo;
   - «Sin TACC» = ese alérgeno verificado como libre en la versión publicada de la receta;
   - si el grupo no lo marcó, la ficha lo dice;
   - elegirlo desde Configuración del catálogo queda para después: hoy lo marca el seed o una migración.
5. **Políticas por alcance:** `menu.resolve_policy_scope` resuelve la política sin necesidad de un plato, para sugerir el precio en el alta. `resolve_policy` la usa.
6. **Escrituras de pantalla en una transacción:**
   - **`menu.save_item_sheet`:** nombre, descripción, estado y etiquetas;
   - **`menu.save_settings`:** políticas, redondeo, condiciones del local y emblemas. Valida todos los permisos antes de cambiar nada;
   - **`menu.create_menu_item_with_price`:** crea el plato y propone su precio, o no crea nada.
7. **Pantallas:**
   - **Platos** (tipo C):
     - panel izquierdo de rubros de menú;
     - 4 indicadores;
     - planilla con el precio editable en la celda, que recalcula contribución y food cost con `lib/menu-math.ts`;
     - «Enviar a aprobación» con motivo.
     - El Gerente propone la excepción de su local; el Director de Marca y el Controller, el precio de la marca.
   - **Ficha del plato** (tipo B sin scroll):
     - 4 indicadores y 6 tarjetas;
     - se editan donde se ven el nombre de fantasía, la descripción y las etiquetas;
     - «Poner un precio para este local» y «Volver al precio de la marca» van en un modal corto, a aprobación.
   - **Configuración** (tipo B sin scroll):
     - políticas por rubro, con casillas amarillas mientras están vacías;
     - redondeo con botones;
     - emblemas por marca;
     - canales del local, con «Lo usa», comisión y packaging, más el IIBB y el medio de pago;
     - «+ Agregar canal».
   - **Fuera del módulo:**
     - **`/aprobaciones`:** un resumen propio de cada precio de carta, y una tarjeta por lote con «Aprobar los N» y «Rechazar los N» (`menu.decide_price_batch`). La decisión de a uno sigue igual;
     - **ficha de receta:** la fila «Precio y margen» en el resumen (mejora 4);
     - **ficha del local:** «Datos del mes» (P6).
8. **Food cost teórico sin ventas:** Σ costo / Σ neto de los platos con los dos datos, donde cada plato pesa igual. Lo aclara el indicador; con ventas (Prompt 6) será el ponderado por lo vendido.

## Consecuencias

- **Menú lateral:** «Precios y Carta» va en «Gestión y análisis». Con todos los menús son 21 accesos; contraído, entran en 28 px.
- **Pestañas:** solo se ven Platos y Configuración. Las demás aparecen con su prompt.
- **«Cómo se vende»:** la tarjeta de la ficha dice «Sin ventas todavía» hasta la etapa 4.2.
- **Seed:** 10 platos más de Pastas, para probar con 15 en un rubro.
