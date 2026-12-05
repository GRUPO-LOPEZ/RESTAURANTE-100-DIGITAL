# ADR-0080: Matriz de ingeniería de menú, alarmas con ventas e informe mensual

- **Fecha:** 2026-12-05
- **Estado:** plan aprobado por Joaco (2026-12-05).
- **Pedido:** Fase 4, Prompt 6 (`docs/prompts/2026-11-23-precios-y-carta-modulo-3.md:359-389`), con las fórmulas y los casos del documento de Soy (`docs/fases/fase-4-precios-y-carta.md`, secciones 8 a 10 y 18) y el boceto aprobado (`docs/prompts/2026-11-23-boceto-precios-y-carta/Matriz.dc.html`). Sigue a ADR-0079 (ventas ordenadas y mapeo).
- **Migraciones:**
  - `20261229110000_menu_matrix_kinds.sql`: los avisos nuevos `menu_cover_margin_low` y `menu_monthly_report` (aparte, porque un valor de enum no se usa en la misma transacción en que se crea);
  - `20261229120000_menu_matrix.sql`: todo lo demás.
- **Pruebas:**
  - pgTAP 460 (la matriz: casos, cortes, canales, versiones, RLS) y 461 (alarmas con ventas, aviso del cubierto, informe mensual), más la 050, 430, 434, 440 y 441 actualizadas;
  - Vitest `tests/unit/matrix.test.ts` y `tests/unit/table-labels.test.ts`;
  - Playwright `tests/e2e/matriz.spec.ts`, más `precios-y-carta-inicio.spec.ts` y `mapeo.spec.ts` actualizadas.

## Contexto

Con la 5B, cada renglón de TapTapChef tiene su plato, su canal y las notas de crédito aplicadas. El Prompt 6 usa esas ventas para responder **qué platos convienen y cuáles no**:

- la matriz de Kasavana y Smith por local, rubro, canal y mes, con las lecturas de Pavesic, Omnes y complejidad;
- los indicadores con ventas en el Inicio y en la ficha del plato;
- las alarmas con ventas;
- el aviso de contribución por cubierto;
- el informe mensual.

## Decisiones de Joaco (2026-12-05)

1. **Un solo PR**, con los commits por partes (base, pantallas, staging).
2. **Disponible = días en carta.** Son los días del período en que el plato estuvo activo en el local, desde su alta hasta su baja. Un plato que estuvo menos del **80 %** de los días queda afuera. Un rubro con menos de **30 unidades** en el mes queda «Pocos datos». Los dos valores se cambian en Configuración.
3. **Los descuentos del ticket se reparten** entre sus platos, en proporción a lo que cobró cada uno.
4. **CM_CUBIERTO_BAJO es un aviso aparte**, como MAPEO_FALTANTE:
   - campana y mail semanal a Dirección;
   - el indicador del Inicio en Crítico;
   - solo para los locales con los datos del mes cargados.

## Decisiones de diseño

### Las ventas de un plato, una sola función

**`menu.item_sales(local, desde, hasta, plato)`** es interna y de solo lectura. Es la única que recorre `sales.pos_ticket_lines`; la matriz, los indicadores, la fuga por descuento y el informe leen de ella. Devuelve, por plato y canal:

- **unidades:** la cantidad por el factor del mapeo;
- **cobrado con IVA:** con los descuentos del ticket repartidos (decisión 3) y las anulaciones restadas;
- **lista:** lo que habría cobrado a precio de lista, con las unidades y lo cobrado **solo de los días con precio de lista** (`listed_units`, `listed_charged_amount`). Un día sin precio no entra en la comparación contra la lista (no se inventa);
- **neto sin IVA** y días con venta.

El canal sale del ticket o de `sales.pos_channel_map`. La fecha es la de la venta, en hora argentina.

### La matriz guardada

| Tabla                       | Qué guarda                                                                                                                                  | Cómo se cambia                         |
| --------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------- |
| `engineering_settings`      | La metodología del grupo: factor (0,70), disponibilidad (80 %), unidades del rubro (30), meses de caída (2), fuga (95 %, 10 u.)             | En Configuración, con motivo; auditada |
| `menu_engineering_runs`     | Una corrida por local y mes: versión, período, si el mes está cerrado, de dónde salió el costo, la metodología y la huella                  | Solo de inserción                      |
| `menu_engineering_results`  | Un renglón por plato, rubro y canal: unidades, participación, contribución, cuadrante, el anterior, Pavesic, motivo si quedó afuera, cortes | Solo de inserción                      |
| `monthly_report_deliveries` | A quién se mandó el informe mensual de cada mes (no se repite)                                                                              | Solo de inserción                      |

- **Versiones:** `menu.compute_matrix(local, mes)` calcula todo y guarda una versión nueva **solo si cambió algún número** (huella md5). Así entra una venta que llega tarde (regla 7.11) y la historia no se pisa. Las lecturas usan `menu.latest_run`.
- **Kasavana y Smith:**
  - el corte de popularidad es `factor / n`;
  - el corte de contribución es `Σ contribución total / Σ unidades` de los platos comparados (ponderado, regla 7.9);
  - `n` cuenta solo los platos que entran.
- **Quedan afuera, en este orden:**
  1. el plato en gracia (`listed_on` más los días de gracia de la política; caso 4);
  2. el que estuvo en la carta menos días que el mínimo;
  3. el plato sin costo confiable;
  4. todo el rubro si tiene un producto sin mapear (caso 15, la misma regla que la cobertura) o si vendió menos que el mínimo.
- **Perro estratégico (caso 5):** un emblema en Perro queda `strategic_dog` y nunca se sugiere su baja.
- **Canales por separado:** salón y delivery nunca se mezclan.
- **Costo:** en un mes cerrado, la foto de fin de mes (`costing.recipe_cost_snapshots`); en el mes en curso o si falta la foto, el vigente. La corrida dice cuál usó (`month_end`, `current` o `mixed`) y la pantalla lo muestra.
- **Pavesic:** contribución alta o baja contra food cost alto o bajo, comparados con los del rubro.
- **Omnes:** amplitud entre el precio máximo y el mínimo (alerta si pasa de 3), las 3 bandas y el precio medio ofrecido contra el vendido.
- **Complejidad:** platos activos del rubro (alerta si son más de 9 o menos de 5) y platos con un insumo que no usa ninguna otra receta activa.
- **Trabajo programado** `grupo-lf-carta-matriz`, todos los días a las 9:30 UTC (antes del control de alarmas de las 9:45): recalcula el mes en curso y el anterior de cada local con tienda.

### Lecturas para la app

Todas piden `sales.view`, `menu.view_margins` y `recipes.view_costs` en el local (`menu.can_see_matrix`); sin eso devuelven vacío.

- **`menu.matrix(local, mes, canal, rubro)`:** la última versión, con los cortes, la metodología, la acción por cuadrante, los meses con corrida, los canales que vendieron y los rubros con su estado.
- **`menu.matrix_compare(marca, mes, canal)`:** el mismo plato en cada local de la marca, con su cuadrante. Con «Todos mis locales» no se arma una matriz que mezcle locales.
- **`menu.sales_kpis(local, mes)`:** ventas netas, contribución total, food cost real, precio real contra lista y contribución por cubierto contra el objetivo del mes (`org.restaurant_month_targets`, con los comensales de los tickets), del mes y del anterior. Va en `menu.home_panel`.
- **`menu.item_sales_summary(plato, local)`:** para la ficha, lo vendido en el mes por canal y el cuadrante del último mes cerrado.

### Alarmas con ventas

Entran en `menu.alert_findings`, con la entrega de siempre (campana y mail, sin duplicarse):

| Alarma                | Cuándo                                                                                                                                                 | Severidad   |
| --------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------ | ----------- |
| `discount_leak`       | Precio real de los últimos 7 días cerrados por debajo del 95 % del de lista, con 10 u. o más, en un canal. Impacto: (lista − real) × unidades × 30 / 7 | Amarilla    |
| `popularity_drop`     | La participación cae 2 meses cerrados seguidos                                                                                                         | Amarilla    |
| `puzzle_low_exposure` | Enigma en el último mes cerrado                                                                                                                        | Información |
| `quadrant_change`     | Cambió de cuadrante contra el mes anterior                                                                                                             | Información |

**CM_CUBIERTO_BAJO (decisión 4):** `menu.check_cover_margin()` corre los lunes a las 11:00 UTC (`grupo-lf-carta-cubierto`). Si la contribución por cubierto del mes en curso (hasta ayer) queda debajo del objetivo, avisa a Dirección por la campana y por mail, una vez por semana y por local. Sin datos del mes cargados, no avisa.

### Informe mensual

`menu.send_monthly_reports()` corre el día 2 a las 11:00 UTC, las 8:00 de la Argentina (`grupo-lf-carta-informe-mensual`), con el mes cerrado. Es texto fijo, sin IA (`menu.monthly_report_text`):

- por rubro, los cuadrantes y lo que cambió;
- la acción por plato;
- las 5 decisiones con más impacto en plata;
- para la marca, el mismo plato en distinto cuadrante.

Va a quien recibe el informe semanal, por el mismo despacho de mails. Las fuentes nuevas de `purchasing.outbound_messages` son `menu_monthly_reports` y `menu_cover_notices`.

### Pantallas

- **Pestaña Matriz** (`app/precios-y-carta/matriz/page.tsx`), sin scroll:
  - canal y mes como botones;
  - los rubros a la izquierda con su estado («Pocos datos», «Sin mapear»);
  - el gráfico de burbujas (`components/menu/matrix-chart.tsx`), con los tonos fuertes, una forma por cuadrante y la tabla para lectores de pantalla;
  - «Cómo se calculó», «Qué hacer» y «Otras lecturas».

  La ve quien ve ventas y márgenes. Con «Todos mis locales», la comparación de cada marca. En el celular, la lista por cuadrante, sin gráfico.

- **Inicio:** una franja de un renglón, «Ventas de {mes}», debajo de los 5 indicadores. Muestra las ventas netas, la contribución total, el food cost real y la contribución por cubierto con su estado. No se sumaron 4 tarjetas: no entraban sin scroll (riesgo del plan). En un mes en curso no se compara con el anterior (4 días contra un mes entero darían −90 %).
- **Ficha del plato:** «Cómo se vende» suma lo vendido por canal, el precio real contra el de lista y el cuadrante con su movimiento.
- **Configuración:** «Metodología de la matriz», en la tarjeta de políticas, en el mismo lote con motivo.

### Ajustes de la revisión (db-reviewer y security-auditor)

- **Sin contribución calculable no es cero.** Si un canal no tiene condiciones cargadas a esa fecha, o falta la venta neta, el plato queda afuera con el estado `no_margin` («Sin contribución calculable»). No entra en `n` ni en los cortes. Un rubro sin corte de contribución queda «Pocos datos».
- **El descuento se reparte sobre el ticket entero**, aunque cruce la medianoche del borde del período (se leen los renglones con un día de margen). Un ajuste de nota de crédito (con comprobante) no es un descuento y no se reparte.
- **Las alarmas con ventas** (fuga por descuentos, cae la popularidad, Enigma y cambio de cuadrante) solo las ve y las recibe por mail quien tiene `sales.view` en el local (`menu.alert_needs_sales`, en la política de `menu.alerts`, en `menu.alerts_list` y en el mail diario). El aviso de contribución por cubierto, igual.
- **El informe mensual** compara solo los locales que ya pasaron el filtro (recibe el informe y ve ventas ahí), y `menu.matrix_compare` no devuelve nada (ni el nombre de la marca) si la sesión no ve ningún local de esa marca.
- **Staging:** la historia de ventas se marca por sus tickets («H…»), no por la fecha, y suma una versión de las condiciones de Centro desde dos meses antes (son de solo inserción).
- **Pendiente, documentado:** la fecha de baja de un plato retirado sale de su última modificación (`updated_at`). Si se edita después de retirarlo, la fecha se corre. Se resuelve con una columna `retired_on` cuando la carta registre bajas.

## Opciones descartadas

- **Calcular la matriz al abrir la pantalla.** Con 20.000 renglones por mes tarda más que los 300 ms y daría números distintos a los del informe. Se guarda y se lee.
- **Disponibilidad por días con venta.** Castiga al plato que vende poco y lo saca de la matriz, que es justo lo que la matriz tiene que mostrar.
- **Descuento del ticket en un producto aparte.** Infla el precio real de los platos y esconde la fuga.

## Riesgos

- **El primer mes de cada local** va a tener muchos rubros con «Pocos datos». Es lo esperado.
- **Sin foto de fin de mes,** el mes cerrado usa el costo vigente, y la pantalla lo dice.
- **El rubro con un producto sin mapear no arma matriz** hasta que se mapee, y se recalcula a la mañana siguiente.
