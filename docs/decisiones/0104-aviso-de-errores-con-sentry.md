# ADR-0104: aviso de errores con Sentry

- **Fecha:** 2026-12-28
- **Estado:** propuesta, a aprobar por Joaco.
- **Pedido:** Prompt 5.1 de las mejoras del sistema, aprobado por Soy el 2026-12-09.

## El problema

Si una pantalla falla en staging o producción, nadie se entera hasta que alguien avisa.

## Opciones

1. **Sentry** (servicio externo): avisa por mail y agrupa los errores. Elegida.
2. **Tabla propia `ops.app_errors`** y una tarjeta en «Salud del sistema»: no suma un proveedor, pero hay que construir los avisos y no ve los errores del navegador sin más trabajo.

## Decisión propuesta

- Paquete `@sentry/nextjs`, con versión fija, iniciado desde `instrumentation.ts` e `instrumentation-client.ts`.
- Activo solo si está la variable `NEXT_PUBLIC_SENTRY_DSN`: se carga en Vercel para staging y producción. En local y en CI no está, y no se manda nada.
- **Sin datos personales:** `sendDefaultPii: false` y un filtro antes de enviar que quita cookies, encabezados, cuerpo de los pedidos, parámetros de la dirección y correos. Del usuario va solo el id interno.
- Sin grabación de sesiones y sin medición de rendimiento.
- Cuenta a nombre de Soy, con datos en Estados Unidos, como staging.
- No se corre el asistente de instalación (`wizard`): el código se escribe a mano.

## Consecuencias

- Los errores, con la pantalla y el texto del error, salen a un tercero. Un mensaje de error puede citar un dato de la base: el filtro quita correos y tokens, no puede garantizar todo.
- El plan gratis, hasta donde sabemos, admite un solo usuario. Sumar a Joaco puede requerir un plan pago.
- No cubre las funciones de servidor de Supabase: queda para otro cambio.
- La casilla 4.2 de `docs/salida-a-produccion.md` se marca cuando un error de prueba llegue sin mail ni cookies.
