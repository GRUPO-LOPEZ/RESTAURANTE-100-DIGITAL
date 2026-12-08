# ADR-0083: «Atención desde», la banda amarilla de cada límite

- **Fecha:** 2026-12-08
- **Estado:** decidido por Joaco (2026-12-08), sobre la regla 2 de Soy; plan aprobado por Joaco.
- **Completa:** ADR-0082 (el rojo fuera del parámetro).
- **Migración:** `20261231120000_menu_warn_bands.sql`.
- **Pruebas:**
  - pgTAP 437;
  - Vitest `threshold.test.ts` y `menu.test.ts`;
  - Playwright `precios-y-carta.spec.ts`;
  - ensayo de `supabase/staging/demo-menu-bands.sql` en una copia local de staging.

## Contexto

La regla 2 de Soy pide que el amarillo signifique «cerca del límite», con una banda que se configure junto con cada parámetro y no un 10 % fijo para todo. El ADR-0082 dejó el rojo, pero ningún límite tenía su banda.

## Opciones

1. **Un margen en % del límite** (por ejemplo, 10 %: con un máximo de 32 %, amarillo desde 28,8 %). Sirve igual para montos y porcentajes, pero obliga a hacer la cuenta.
2. **«Atención desde»:** el valor desde el que el plato sale amarillo, en la misma unidad que el límite. Por ejemplo, food cost máximo 32 %, atención desde 30 %.

## Decisión

- **Opción 2** (Joaco). La política suma cuatro columnas opcionales:
  - `warn_food_cost_rate`, menor que el máximo;
  - `warn_margin_amount`, mayor que la mínima;
  - `warn_drift_rate`, menor que la suba máxima;
  - `warn_channel_spread_rate`, menor que la diferencia máxima entre canales.

  Cada una se resuelve como su límite, del nivel más específico que la tenga. La tabla no acepta una banda del lado equivocado de su límite. Si la banda resuelta queda del lado equivocado (porque viene de otro nivel), no cuenta. Por eso la banda de la suba del costo se carga por rubro, que es donde Configuración la muestra.

- **Una sola regla del color:**
  - `thresholdState` con `warnAt` en `lib/metrics.ts`, en las pantallas;
  - `menu.band_severity` en la base, para las alarmas.

  Tienen los mismos casos de prueba: igual al límite está dentro, y el «Atención desde» ya es amarillo.

- **Las alarmas de margen y de canal se abren en amarillo cerca del límite**, sin campana: van a la bandeja de Alarmas y al mail de las 8:00, en «Para mirar». Son la suba del costo, el food cost alto, la contribución bajo la mínima, el canal no rentable y el precio inconsistente. Si pasan el límite, se vuelven rojas y ahí suenan (Joaco).
- **Una alarma pospuesta no suena en la campana**, aunque pase a roja (Joaco). Quien la pospuso ya la vio. Cuando vence la posposición vuelve a abrirse y, si sigue roja, suena una vez (si no, nunca sonaría: el control avisa solo cuando cambia el color).
- **Pantallas:**
  - Platos marca la fila «Cerca del límite» en amarillo;
  - «Fuera de política» sale en Atención si no hay ningún plato en rojo y hay alguno cerca;
  - los tooltips suman «atención desde …»;
  - la ficha del plato deja de comparar a mano y usa `thresholdState`;
  - en Configuración, el «desde» va debajo de cada límite, en la misma celda. Cuatro columnas más no entraban en la tarjeta de políticas, que ocupa 3/5 del ancho en 1440 px. Desde 1700 px lleva la palabra «desde» al costado; debajo, la palabra tampoco entra (cortaba la última columna en 1440 y 1600) y va el signo «≥» (o «≤» en la contribución). Una banda del lado equivocado marca su casilla y dice qué límite falló.

## Consecuencias

- Habrá alarmas amarillas en la bandeja y en el mail. Con la contribución, la banda vale también en cada canal. En el ensayo de staging, con «desde $ 6.500», cinco platos quedaron amarillos en PedidosYa.
- `item_economics` e `item_margins` se recrearon con las tres bandas del plato, copiadas de su versión vigente. Las pgTAP 431 y 432 controlan que los números y el tiempo no cambien.
- `save_policy`, que ninguna pantalla usa, no maneja las bandas. Para cargarlas: `save_settings`, que usa `upsert_policy`.
