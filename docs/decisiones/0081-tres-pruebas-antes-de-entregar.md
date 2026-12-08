# ADR-0081: Tres pruebas antes de entregarle un módulo a Soy

- **Fecha:** 2026-12-08
- **Estado:** decidido por Soy (revisión de staging del 2026-12-07 y 2026-12-08); plan aprobado por Joaco (2026-12-08).
- **Pedido:** regla 1 de `docs/prompts/2026-12-08-revision-staging-soy.md`. Vale hasta terminar todos los módulos.

## Contexto

En la revisión de staging, Soy no pudo probar facturas, listas de precios, órdenes de compra ni pagos porque no había nada cargado (pasos e01, e06, e09 y e12 de su guía). Además, la lectura del PDF de una factura falló con un archivo que las pruebas no tenían. Las pruebas automáticas estaban en verde, pero con los datos del seed y no con datos parecidos a los reales.

## Opciones

1. Seguir como hasta ahora: pruebas automáticas con el seed y entrega en staging.
2. **Tres pruebas antes de entregar** (decisión de Soy).

## Decisión

Un módulo no está terminado sin estas tres pruebas:

1. **Con datos inventados, por parte.** Cada parte se prueba al terminarla, con datos realistas que inventa Claude: proveedores, facturas, listas, órdenes, pagos, recetas y platos. Van al seed o a los scripts de `supabase/staging/`.
2. **Con datos reales disfrazados.** Con el módulo completo, se le piden a Soy los datos reales que hacen falta (facturas, listas, recetas, ventas). Se usan con los nombres, CUIT y datos personales cambiados; los precios, formatos y cantidades quedan iguales.
   - Los archivos reales **nunca** van al repositorio, ni disfrazados.
   - Staging sigue sin datos reales (regla de ambientes de `.claude/rules/security.md`).
3. **La entrega a Soy, con datos para ver.** Recién con todo probado, en staging con datos cargados y con su guía de prueba. **Nunca una pantalla vacía.**

Queda en la «Definición de terminado» de `CLAUDE.md`.

## Consecuencias

- Cada PR de módulo trae su script de datos de staging. Si a staging le falta algo, el PR no se le pasa a Soy.
- La prueba 2 depende de que Soy mande los archivos: se piden apenas se empieza el módulo, no al final.
- Los archivos reales se trabajan fuera del repositorio y se borran después de disfrazarlos.
