# ADR-0107: qué está mal en una factura y cómo se corrige

- **Fecha:** 2027-01-02
- **Estado:** plan aprobado por Joaco.
- **Pedido:** Joaco: «si hay algún error o algo que controlar, que lo especifique bien, como la ficha de las recetas».

## Decisión

- Mientras la factura está cargada u observada, arriba de los renglones hay una franja con la cantidad de errores y de cosas para revisar, y «Ver cuáles».
- El panel agrupa por causa y dice qué pasa, de qué renglones se trata, cómo se corrige y, según el caso, lleva al tramo de la ficha o a la otra pantalla.
- Antes de controlar, la pantalla adelanta lo que el control va a marcar. Después, explica los controles que no pasaron.
- Las dudas de la lectura con IA pasan a este panel (antes, detrás de un ícono de ayuda).

## Sin cambios en la base

Qué pasa o no lo sigue decidiendo `purchasing.check_invoice`. `lib/invoice-issues.ts` solo explica. Lo que se adelanta antes de controlar repite reglas de la base: si cambian allá, hay que cambiarlo acá. La base manda.

## Pruebas

Vitest `invoice-issues` y Playwright `facturas` y `lector-de-facturas`.
