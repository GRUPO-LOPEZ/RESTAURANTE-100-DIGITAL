# ADR-0074: Base de carta y precios, y el motor de márgenes

- **Fecha:** 2026-12-01
- **Estado:** plan aprobado por Joaco (2026-12-01).
- **Pedido:** Fase 4, Prompt 1 (`docs/prompts/2026-11-23-precios-y-carta-modulo-3.md`). Sigue a ADR-0073 y al plan `docs/fases/fase-4-plan.md` (P1 a P12 aprobadas).
- **Migración:** `20261222120000_menu_base.sql`.
- **Pruebas:** pgTAP 430 (base, roles, aprobación), 431 (motor), 432 (rendimiento); Vitest `tests/unit/menu-math.test.ts`.

## Contexto

El módulo «Precios y Carta» necesita su base antes de cualquier pantalla:

- platos de carta;
- canales y sus condiciones;
- políticas;
- precios de carta aprobados por Dirección General;
- los datos del local por mes;
- un motor de márgenes que lean todas las pantallas, las alarmas y la matriz.

Todo tiene que apoyarse en lo que ya existe: recetas de tipo plato, el costo vigente por receta y local, las aprobaciones y los códigos.

## Decisiones

1. **Esquema `menu`, con 8 tablas, más `org.restaurant_month_targets`** (P6).
   - Las tablas de precios de carta, costo al fijar y condiciones de canal son **solo de inserción** (caso 13).
   - Las demás tienen las columnas de control, auditoría y borrado lógico, como todo el sistema.
2. **Los permisos se crean en su prompt.** Este PR crea seis:
   - `menu.view`;
   - `menu.view_margins` (sensible);
   - `menu.manage_items`;
   - `menu.propose_prices`;
   - `menu.approve_prices` (sensible);
   - `menu.manage_policies` (sensible).

   Los demás llegan con las alarmas, las cartas, el simulador y las ventas, para que la matriz de permisos no muestre permisos que todavía no hacen nada. El superadmin recibe los de los roles que administra (regla G2).

3. **El precio de carta es `list_value`** (P1), porque `core.hide_costs` oculta toda clave con `cost`, `price`, `margin` o `amount`, y Compras tiene que ver el precio de carta.
4. **Aprobación en lote** (P2):
   - **Una solicitud por plato,** con el tipo `menu.approve_price`, unidas por un `batch_id`.
   - **Un solo aviso por lote.**
   - **«Aprobar todo»** (`menu.decide_price_batch`) decide en una sola transacción, y cada decisión pasa por `workflow.decide_approval`. Quien propuso nunca aprueba: la base lo valida.
   - **No hay dos pendientes** para el mismo plato, alcance y canal.
5. **El costo al fijar el precio se guarda por local** (`menu.sale_price_costs`), porque un precio de marca vale en locales con costos distintos. Es la base de la deriva.
6. **Las políticas se editan,** con la auditoría como historia. Hay una fila por nivel y canal, y se resuelven **campo por campo**: cada dato sale del nivel más específico que lo tenga.
   - «Tiene política» quiere decir que hay food cost o contribución cargados. La deriva o el redondeo del grupo no alcanzan (mejora 6).
7. **Canales:**
   - la migración solo crea «Salón», el canal base, en cada grupo, y un grupo nuevo lo recibe al crearse;
   - los demás canales y sus condiciones los carga Soy;
   - **un canal sin precio propio usa el de salón con sus costos** (P12).
8. **El motor es una sola capa en la base** (`menu.item_economics`), que leen `item_margins`, `item_channel_margins` y, más adelante, las alarmas y la matriz.
   - **Sin costo confiable no hay número:** queda vacío y con el motivo.
   - **El IVA va según la razón social:** el costo del Recetario ya viene sin IVA o con IVA según la condición del local, y el motor nunca mezcla bases.
   - **Quién ve los márgenes:** solo quien tiene `menu.view_margins` y además `recipes.view_costs`. Quien solo ve la carta (Compras) recibe el precio y nada de costos.
9. **Una copia de las cuentas puras en TypeScript** (`lib/menu-math.ts`), para que la planilla de repreciación recalcule mientras se edita.
   - La fuente de verdad es la base.
   - Las dos se prueban con los mismos casos: los de Soy, monotributo, redondeo, sugeridos y conflicto, deriva y food cost ponderado.
10. **Rendimiento:** `item_margins` de un local con 80 platos tarda 167 ms en local (la regla es menos de 300).
    - **Lo que lo bajó de 298 ms:**
      - las cuentas puras van sin `set search_path`, para que Postgres las incorpore a la consulta;
      - las funciones internas de resolución son invoker, cerradas a `public` y llamadas solo desde funciones definer;
      - el contexto del local (IVA, condiciones y canal base) se calcula una vez por consulta.
    - Toda función `security definer` sigue fijando su `search_path` (prueba A9).

## Lo que queda para después

- La estación de cocina del plato (Prompt 6, con la matriz de complejidad).
- El nivel «carta» de las políticas (Prompt 7).
- Las alarmas y el aviso al dar conforme una factura (Prompt 3).
- Las pantallas (Prompt 2).
- Después de fusionar: volver a correr «Crear el superadministrador de prueba» en staging, porque hay permisos nuevos.
