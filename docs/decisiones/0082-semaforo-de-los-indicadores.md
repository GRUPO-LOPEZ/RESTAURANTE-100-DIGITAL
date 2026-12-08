# ADR-0082: El semáforo de los indicadores (fuera del parámetro, en rojo)

- **Fecha:** 2026-12-08
- **Estado:** decidido por Soy (revisión de staging del 2026-12-08); plan aprobado por Joaco (2026-12-08).
- **Pedido:** regla 2 de `docs/prompts/2026-12-08-revision-staging-soy.md`.
- **Reemplaza:** el «roja si > 1,5× umbral» de la deriva y el «roja si pasa el máximo por 5 puntos» del food cost (`docs/fases/fase-4-precios-y-carta.md`, tabla de alarmas; ADR-0076).
- **Migración:** `20261230120000_menu_alerts_red_out_of_policy.sql`.
- **Pruebas:**
  - Vitest `tests/unit/threshold.test.ts`;
  - pgTAP 434 y 461, actualizadas a la regla nueva (mismo control, con el color nuevo).

## Contexto

En Platos, «Perdió margen» salía en amarillo con el costo un 23,1 % arriba, cuando la suba máxima era del 10 %. Las alarmas de la carta recién se ponían rojas con 1,5 veces el límite, y el food cost con 5 puntos de más. Además, cada pantalla elegía su propio color.

## Decisión

| Estado              | Cuándo                                                                         |
| ------------------- | ------------------------------------------------------------------------------ |
| Verde «Al día»      | Dentro del parámetro                                                           |
| Amarillo «Atención» | Cerca del límite: dentro de la banda que se configura junto con cada parámetro |
| Rojo «Crítico»      | **Fuera del parámetro, siempre**, en todas las pantallas                       |
| Gris «Sin política» | El parámetro no está cargado. Nunca verde                                      |

- Siempre con palabra, nunca solo color.
- **Una sola pieza decide el color:**
  - `thresholdState` en `lib/metrics.ts`, para las pantallas;
  - en la base, las alarmas de la carta (`menu.alert_findings`).
  - Igual al límite está dentro.
- **Cada indicador lleva un tooltip** con su parámetro y dónde se cambia (`policy` de `Metric` y `Kpi`): «Máximo 32 % · se cambia en Precios y Carta → Configuración».
- **Lo rojo sube solo** a «Requiere atención» del Inicio: «N alarmas críticas de la carta», con su propio enlace a las alarmas. Lo cuenta la base (`menu.critical_alert_count`, con la RLS de las alarmas: márgenes, costos y, en las de ventas, `sales.view`).
- Las alarmas que no comparan contra un límite siguen amarillas: cambió el nombre en TapTapChef y cae la popularidad (una tendencia). Las de la matriz siguen informativas.

## En dos partes

1. **Este PR:** todo lo que pasó el parámetro va en rojo, en la base y en las pantallas:
   - alarmas de deriva, food cost alto, canal no rentable, precio inconsistente y fuga por descuentos;
   - «Perdió margen» y el food cost teórico de Platos.

   Las alarmas abiertas toman el color nuevo en el próximo control. La migración anota una revisión por grupo en la cola de siempre, y las que pasan a rojas avisan como cualquier otra.

2. **El PR siguiente:** la banda amarilla configurable (`warn_margin` junto a cada parámetro de la política, en Configuración) y las alarmas de «cerca del límite». La función ya la acepta (`warnMargin`); hoy no hay banda cargada, así que no hay amarillo por cercanía.

## Inventario de indicadores con parámetro

| Pantalla                  | Indicador                            | Parámetro                        | ¿Cumple?                                            |
| ------------------------- | ------------------------------------ | -------------------------------- | --------------------------------------------------- |
| Precios y Carta → Platos  | Food cost teórico                    | Máximo del rubro                 | Sí (este PR; antes, amarillo)                       |
| Precios y Carta → Platos  | Fuera de política / Perdieron margen | Política del rubro               | Sí (este PR)                                        |
| Precios y Carta → Alarmas | Alarmas de margen y de canal         | Política, condiciones de canal   | Sí (este PR)                                        |
| Precios y Carta → Inicio  | KPIs del Inicio                      | Política, objetivos del mes      | Revisar en el PR de Precios y Carta (PC1 a PC3)     |
| Compras                   | Variación de precio de factura       | Umbral de variación              | Revisar en el PR de Compras                         |
| Materias primas / Recetas | Desvío de rendimiento                | Umbral del ensayo                | Revisar en el PR de Materias primas y recetas       |
| Inicio / Calidad          | Faltantes (`missingState`)           | Sin parámetro: regla de la mitad | No aplica (no compara contra un límite configurado) |

Los que faltan se corrigen en el PR de su módulo, con su tooltip.

## Consecuencias

- Habrá más rojo que antes, y es lo buscado. La primera revisión después de publicar puede mandar varios avisos de alarmas que pasan a rojas (hasta 5 por persona en ese control; el resto queda en la bandeja y en el mail de las 8:00).
- Como la fuga por descuentos ahora avisa en la campana, el aviso pide lo mismo que la bandeja y el mail: las alarmas que salen de las ventas llegan solo a quien tiene `sales.view` en el local (`menu.notify_new_red` y el aviso de `menu.set_alert_status`, migración 20261230130000; lo encontró la auditoría de seguridad de este PR).
- Pendiente aparte: el tooltip no se abre con un toque en el celular (Radix lo cierra al tocar). Se arregla en el componente compartido, en otro PR.
- Una alarma pospuesta que pasa a roja también avisa (así era antes). Queda para decidir con Joaco si la posposición la calla.
- Todo indicador nuevo con parámetro usa `thresholdState` y `policy`; ninguna pantalla decide su color sola.
