# ADR-0096: TapTapChef conectado a staging

- **Fecha:** 2026-12-14
- **Estado:** autorizado por Soy; el detalle de cómo se hace lo decide Joaco (ver «Pendiente»).
- **Cambia en parte:** ADR-0077 («Staging nunca llama a la API real»).
- **Pedido:** Soy dio permiso para conectar TapTapChef a staging, para probar con él que las ventas llegan y se ven bien (lo informó Joaco el 2026-12-14).

## Contexto

- El ADR-0077 dejó a staging sin la clave de TapTapChef y con tiendas de tipo «archivo» (ventas inventadas). La regla 1 de Soy (ADR-0081) pide que, en staging, los datos reales vayan disfrazados.
- El 2026-12-14 Joaco hizo pruebas contra la API real, solo de lectura, desde su computadora:
  - la clave es válida y ve **tres tiendas**: `ragu`, `italica` y `nonos`;
  - la API reconoce las tablas (una inventada da «No existe tabla»);
  - pero **toda consulta con una tienda y una tabla correctas** (`tickets` y `productosweb`, en las tres tiendas y en tres fechas) devuelve HTTP 400 con un «HTTP Error 404 Not Found» adentro. Es un error del lado de TapTapChef: se le mandó el detalle.
- Mientras no lo arreglen, conectar staging **no cambia nada**: fallaría igual.

## Lo que cambia

1. Joaco carga `TAPTAPCHEF_API_SECRET` en los secretos de las funciones de **staging**. La clave nunca pasa por el chat ni por el repositorio.
2. Dirección carga en la pestaña Ventas de staging las tiendas `ragu`, `italica` y `nonos` (permiso `sales.manage_stores`).
3. En staging se cargan en Vault `sales_sync_url` y `sales_sync_secret` y el secreto `SYNC_SECRET` (ya cargados en staging y en producción).

## Lo que hay que saber antes

- **Con la clave cargada, la función `sync-sales` no ofrece la fuente «archivo»** (`...(API_SECRET ? {} : { file: fileSource() })` en `supabase/functions/sync-sales/index.ts`). Las tiendas de prueba de staging, que son de tipo «archivo», pasarían a dar error. Hay que elegir:
  - **A.** Dejarlas fallar y usar solo las tiendas reales en staging.
  - **B.** Cambiar la función para que ofrezca «archivo» también con la clave cuando el ambiente no es producción. Hace falta una marca de ambiente en los secretos de la función. Se hace en un PR aparte, con prueba.
- **Las ventas reales quedan guardadas en la base de staging**, que ven más personas que la de producción.

## Pendiente

- Que TapTapChef arregle el error 404 (mensaje enviado; sin respuesta todavía).
- Joaco y Soy deciden:
  - si en staging se guardan las ventas reales tal cual o se disfrazan los datos de personas (nombres de clientes, medios de pago) antes de guardarlas;
  - A o B para las tiendas de prueba;
  - quién puede ver staging mientras tenga ventas reales.
- Cuando se decida, se actualiza este ADR y se anota en `docs/estado.md`.

## Riesgos

- Datos reales de ventas en un ambiente de prueba: se mitiga con la decisión de arriba y limitando quién entra.
- Se pierde la fuente «archivo» en staging si se elige A.
- La clave es una sola para todos los ambientes que la usen: si se filtra, se rota en TapTapChef y se vuelve a cargar.
