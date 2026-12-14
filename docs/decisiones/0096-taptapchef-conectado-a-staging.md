# ADR-0096: TapTapChef conectado a staging

- **Fecha:** 2026-12-14
- **Estado:** autorizado por Soy y decidido el 2026-12-14 (ver «Decisiones»). Falta que TapTapChef arregle su error.
- **Cambia en parte:** ADR-0077 («Staging nunca llama a la API real»).
- **Pedido:** Soy dio permiso para conectar TapTapChef a staging, para probar con él que las ventas llegan y se ven bien (lo informó Joaco el 2026-12-14).

## Contexto

- El ADR-0077 dejó a staging sin la clave de TapTapChef y con tiendas de tipo «archivo» (ventas inventadas). La regla 1 de Soy (ADR-0081) pide que, en staging, los datos reales vayan disfrazados.
- El 2026-12-14 Joaco hizo pruebas contra la API real, solo de lectura, desde su computadora:
  - la clave es válida y ve **tres tiendas**: `ragu`, `italica` y `nonos`;
  - la API reconoce las tablas (una inventada da «No existe tabla»);
  - pero **toda consulta con una tienda y una tabla correctas** (`tickets` y `productosweb`, en las tres tiendas y en tres fechas) devuelve HTTP 400 con un «HTTP Error 404 Not Found» adentro. Es un error del lado de TapTapChef: se le mandó el detalle.
- Mientras no lo arreglen, conectar staging **no cambia nada**: fallaría igual.

## Decisiones (Soy, 2026-12-14)

1. **Las ventas reales se guardan tal cual** en staging, sin disfrazar. Es una excepción documentada a la regla de datos reales disfrazados (ADR-0081), solo para las ventas de TapTapChef.
2. **Opción A:** las tiendas de prueba de tipo «archivo» se dejan fallar cuando la función tiene la clave; en staging se usan solo las tiendas reales. No se cambia la función.
3. **Solo los superadministradores ven esas ventas en staging.**

## Lo que cambia

1. Joaco carga `TAPTAPCHEF_API_SECRET` en los secretos de las funciones de **staging**. La clave nunca pasa por el chat ni por el repositorio.
2. Dirección carga en la pestaña Ventas de staging las tiendas `ragu`, `italica` y `nonos` (permiso `sales.manage_stores`).
3. En staging se cargan en Vault `sales_sync_url` y `sales_sync_secret` y el secreto `SYNC_SECRET` (ya cargados en staging y en producción).

## Lo que hay que saber antes

- **Con la clave cargada, la función `sync-sales` no ofrece la fuente «archivo»** (`...(API_SECRET ? {} : { file: fileSource() })` en `supabase/functions/sync-sales/index.ts`). Las tiendas de prueba de staging pasan a dar error: es lo esperado (decisión 2).
- **Las ventas reales quedan guardadas en la base de staging.** Para que solo las vean los superadministradores (decisión 3), las tiendas reales se cargan en un local que ningún otro usuario de staging tenga en su alcance. Los demás usuarios de staging ven lo de prueba como hasta ahora. Se comprueba antes de cargarlas.

## Pendiente

- Que TapTapChef arregle el error 404 (mensaje enviado; sin respuesta todavía).
- Definir en cuál local de staging se cargan las tiendas reales para cumplir la decisión 3, y probarlo con un usuario que no sea superadministrador.
- Cuando se conecte, anotarlo en `docs/estado.md`.

## Riesgos

- Datos reales de ventas en un ambiente de prueba: se mitiga con la decisión 3 (solo superadministradores), que hay que comprobar con un usuario común antes de cargar las tiendas.
- Se pierde la fuente «archivo» en staging (decisión 2): las pruebas automáticas siguen con la base local.
- La clave es una sola para todos los ambientes que la usen: si se filtra, se rota en TapTapChef y se vuelve a cargar.
