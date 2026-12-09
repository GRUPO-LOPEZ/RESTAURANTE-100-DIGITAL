# ADR-0084: pantalla «Sin permiso», rol hasta una fecha y bloqueo a las 8 horas sin uso

- **Fecha:** 2026-12-09
- **Estado:** decidido por Joaco (2026-12-09), sobre los puntos A4 y A5 de la revisión de staging de Soy (2026-12-08). Plan aprobado por Joaco.
- **Migración:** `20270101120000_role_valid_until_in_sheet.sql`.
- **Pruebas:**
  - pgTAP 411;
  - Vitest `idle.test.ts`, `menu-access.test.ts` y `user-sheet.test.ts`;
  - Playwright `sin-permiso-y-sesion.spec.ts`.

## Contexto

- **A4.** Quien entraba a una pantalla sin permiso volvía al Inicio sin ningún aviso. Soy pidió que diga cuál es la pantalla, qué permiso hace falta y que se lo pida al jefe: «No tenés acceso a **Pagos**. Necesitás el permiso **Ver pagos**. Pedíselo a tu jefe». Se pide de palabra: sin WhatsApp ni botones. El jefe da el rol desde la ficha de la persona, para siempre o hasta una fecha.
- **A5.** Soy pidió cerrar la sesión a los 30 minutos sin uso.

## Decisión

### A4

- `lib/auth/menu-access.ts` dice, para cada menú, el nombre de la pantalla y el permiso o los permisos que la abren. Es un `Record` sobre los menús de `getMenus`: un menú nuevo sin su entrada no compila. Los nombres de los permisos salen de `core.permissions`.
- `requireMenu` manda a `/sin-permiso?pantalla=<menú>`. El menú sigue mostrando solo lo propio.
- La ficha de la persona ofrece «Para siempre | Hasta una fecha» al dar un rol. La fecha vale hasta el final de ese día en Argentina, desde hoy y hasta 2 años. `core.save_user_sheet` la recibe (`valid_until` en `roles_add`) y la pasa a `core.assign_role`, que ya la guardaba, la auditaba y la llevaba a la aprobación. La lista de roles dice «hasta el 31/12/2026» y, a 7 días o menos, «Vence pronto».

### A5: bloqueo, no cierre

Joaco decidió, en este orden:

1. que después de la falta de uso **no se vuelva a pedir el código**;
2. que la sesión **no se cierre**;
3. que se bloquee a las **8 horas sin uso** (una jornada), no a los 30 minutos.

Por eso es un **bloqueo de pantalla**:

- la sesión de Supabase, ya verificada con el código, sigue viva;
- a las 8 horas sin uso, toda pantalla y toda acción de servidor van a `/bloqueada`, que pide solo la contraseña;
- la contraseña se controla con la misma Edge Function del ingreso (`auth-login`), así que los intentos fallidos cuentan para bloquear la cuenta al quinto (ADR-0010). La sesión que abre esa prueba se cierra enseguida;
- «Salir» cierra la sesión del todo y la próxima vez pide contraseña y código.

Cómo se mide:

- la cookie `lf-actividad` guarda la hora del último uso. La renuevan el proxy en cada pantalla y el navegador (`components/idle-watcher.tsx`) mientras la persona usa la pantalla, como mucho una vez por minuto;
- el proxy pone la cookie httpOnly `lf-bloqueo` al pasar las 8 horas, y solo la saca la acción de desbloqueo;
- el ingreso empieza a contar de nuevo y «Salir» borra las dos;
- una sola regla, `lib/auth/idle.ts`, para el proxy y el navegador.

## Riesgos aceptados

- **Protege la computadora que quedó abierta, no el robo de cookies.** Quien tiene la computadora y sabe usar las herramientas del navegador puede borrar las cookies del bloqueo, o llamar a una acción de servidor por su id desde la misma pantalla bloqueada (Next las identifica por id, no por ruta; desde las demás rutas el proxy las frena). Mientras está bloqueada, el token de la pestaña sirve para leer la base directo hasta que vence (1 hora). La RLS sigue limitando lo que ve cada cuenta.
- **8 horas es más que lo que pidió Soy** (30 minutos): una computadora compartida del local queda usable con la cuenta de quien la dejó abierta durante la jornada. Es la decisión de Joaco, para no cortar el trabajo. Se cambia en `IDLE_MINUTES`.
- Para staging y producción, Supabase ofrece además `[auth.sessions] inactivity_timeout`, que corta la sesión en el servidor, pero es del plan pago. Queda para cuando se defina el plan con Soy.
