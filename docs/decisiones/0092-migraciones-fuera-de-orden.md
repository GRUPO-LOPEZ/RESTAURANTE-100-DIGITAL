# ADR-0092: migraciones fusionadas fuera de orden

- **Fecha:** 2026-12-12
- **Estado:** aceptada (decisión de Joaco)

## Qué pasó

El 2026-12-11 se fusionó primero el #147, con la migración `20270111120000_pay_observed_invoices.sql`, y después el #150 (M6), con `20270110120000_unmapped_reminder.sql`, que tiene un número menor. Staging ya tenía la `20270111…`. Al publicar, la base se negó a aplicar la de M6: «Found local migration files to be inserted before the last migration on remote database». Pide `--include-all` para aplicarla a propósito. Las dos migraciones no dependen una de la otra.

Es el pariente de ADR-0088: aquella vez dos PRs tomaron el **mismo** número; esta vez se fusionaron con los números **al revés**.

## Opciones

1. **Una casilla para publicar una vez con `--include-all` y un control en los PRs (elegida).**
2. Renumerar la migración de M6: ya está en `main`, y cambiarla pide otra excepción como la de ADR-0088.
3. Usar siempre `--include-all`: escondería un desorden que sí importe (una migración que depende de otra).

## Decisión

- «Publicar en staging» tiene la casilla «Aplicar también migraciones con número menor a la última publicada», apagada de entrada. Solo vale en una corrida manual. La publicación automática que sale después de cada fusión nunca la usa.
- Para M6: una corrida manual con la casilla, y después se publica como siempre.
- En «Pruebas», el control «Migraciones nuevas después de las de main» frena un PR cuya migración nueva tiene un número menor o igual que la última de `main`. Se renumera en la rama, antes de fusionar, cuando la migración todavía no se publicó.

## Consecuencias

- Al poner un PR al día con `main`, si entró antes otra migración con número mayor, el PR falla con el nombre de la migración a renumerar. Es a propósito.
- Producción, cuando exista, publica igual: el control de los PRs evita que llegue el desorden.
