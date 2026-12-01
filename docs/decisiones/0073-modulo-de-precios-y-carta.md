# ADR-0073: Módulo de precios y carta: alcance y reutilización

- **Fecha:** 2026-12-01
- **Estado:** propuesto. Falta la aprobación de Joaco y sus respuestas a las preguntas P1 a P12 del plan.
- **Pedido:** Soy, `docs/fases/fase-4-precios-y-carta.md` y `docs/prompts/2026-11-23-precios-y-carta-modulo-3.md` (Prompt 0).
- **Plan:** `docs/fases/fase-4-plan.md`.
- **Sigue a:**
  - ADR-0029 (precios y razones sociales);
  - ADR-0032 (motor de costos);
  - ADR-0039 (edición directa y matriz de permisos);
  - ADR-0041 (códigos automáticos);
  - ADR-0049 (compras y facturas);
  - ADR-0072 (cola de mails).
- **Sin cambios en la base ni en la app:** solo documentos.

## Contexto

Soy pidió el módulo «Precios y Carta», que cierra la órbita Rentabilidad: receta → costo → precio de carta → venta → decisión.

Su documento propone un modelo con nombres `pc_…` en castellano, pensado sin ver el repositorio:

- platos con alérgenos propios;
- categorías;
- una foto diaria del costo;
- un registro de sincronización;
- un simulador.

También pide no duplicar datos maestros ni crear sistemas paralelos.

La base ya tiene, de las Fases 1 a 3, casi todo lo que el módulo necesita leer:

- recetas de tipo plato, con su rubro de menú, asignación a locales, alérgenos y fotos;
- el costo vigente por receta y local, con su confiabilidad y su historia;
- el IVA según la razón social;
- aprobaciones por otra persona;
- avisos, eventos (`cost.changed`), escenarios de costo, series de códigos y la cola de mails.

Las ventas llegan de TapTapChef. Su API es de solo lectura y tiene una clave por integrador, un rate limit por credencial y la fecha de llegada a la nube como filtro.

## Opciones

1. **Crear las tablas del documento tal cual** y sincronizarlas con las que ya existen.
2. **Completar lo que existe** y agregar solo lo comercial y las ventas, en dos esquemas nuevos.

## Decisión (propuesta)

Opción 2.

- **Plato de carta = receta `dish` + `menu.menu_items`.** El registro nuevo agrega lo comercial: código, nombre de fantasía, descripción, estado y estación.
  - Los alérgenos, el sin TACC y la foto salen de la versión publicada de la receta.
  - Las categorías son los rubros de menú `PL-*` que ya existen.
- **No se crean:**
  - `pc_platos` con alérgenos propios;
  - categorías;
  - `pc_costos_snapshot`, porque el costo y su historia ya están en `recipe_cost_current` y `recipe_cost_snapshots`;
  - `pc_sync_log`, porque lo cubren la cola `sales.pos_sync_requests` y lo crudo;
  - un segundo simulador, porque se amplía `costing.cost_scenarios`.
- **Esquemas nuevos:**
  - `menu`: carta, precios, políticas, canales, alarmas, matriz, decisiones y objetivos;
  - `sales`: lo que llega del POS, con lo crudo separado de lo normalizado.
- **Tabla nueva en `org`:** `restaurant_month_targets`, con los datos del local por mes para el CM por cubierto.
- **Un solo motor de cálculo:** funciones SQL de lectura que usan todas las pantallas, alarmas, informes, el simulador y la matriz.
  - Sin costo confiable, el motor devuelve vacío con el motivo, nunca 0.
  - El IVA se resuelve según la razón social del local, sin mezclar bases.
- **Los precios entran por aprobación** (`workflow`): aprueba Dirección General y nunca quien propuso. La base lo valida.
  - El precio de carta es **solo de inserción** y entra recién con su fecha de vigencia.
- **TapTapChef:**
  - una Edge Function con la clave solo en los secretos de producción;
  - **una cola única para el grupo** que respeta el rate limit;
  - consumo incremental por fecha de llegada (hoy y ayer);
  - idempotencia por id externo;
  - control de cada turno contra su informe;
  - nunca se escribe en TapTapChef.
- **Agentes de IA:** recién en la Fase 5. Los informes de esta fase salen con una plantilla fija de números.

## Consecuencias

- El módulo no recalcula costos. Si el costo de una receta está incompleto, el plato no muestra margen hasta que el Recetario lo resuelva.
- **El precio de carta se nombra sin `price` ni `amount`** (pregunta P1), porque `core.hide_costs` oculta toda clave que contenga esas palabras y Compras tiene que ver el precio de carta.
- La cola de mails de ADR-0072 pasa a servir también a los avisos del módulo (pregunta P5).
- El menú lateral suma una entrada en un lugar que ya está al límite. Se mide antes de agregarla (ADR-0057).
- La cantidad de locales que entran en la sincronización nocturna depende del rate limit (cuenta en el plan, punto 8).
- Se construye en 9 PRs y 3 etapas. La 4.1 no necesita ventas.
