# ADR-0090: guardar en memoria lo que casi no cambia, solo por persona

- **Fecha:** 2026-12-11
- **Estado:** aceptada por Joaco («versión segura», 2026-12-11).
- **Pedido:** Prompt 3 de las mejoras del sistema (`docs/prompts/2026-12-09-mejoras-del-sistema.md`), aprobado por Soy el 2026-12-09.

## Qué averiguamos

La guía de esta versión de Next (`node_modules/next/dist/docs/`) cambia lo que se esperaba del pedido:

1. **`"use cache: private"` no guarda en el servidor entre pedidos.** En producción, dentro de un pedido reusa el mismo resultado, pero Next no lo guarda en el servidor para el pedido siguiente. Lo que queda es en el navegador de esa persona, durante el `stale` de `cacheLife`, y se pierde al recargar (`03-api-reference/01-directives/use-cache-private.md`). Por eso, en la práctica, **volver a una pantalla o pasar entre pantallas que leen lo mismo no vuelve a esperar a la base**.
2. **Guardar en el servidor y compartirlo** (`"use cache"` o `"use cache: remote"`) no permite leer las cookies. Habría que leer la base sin la sesión de la persona, y eso solo se puede de dos formas:
   - con la clave `service_role`, prohibida para esto y saltea la RLS;
   - sin sesión, como anónimo, pero la RLS deniega por defecto y no devuelve nada.

   Además, en Vercel esa memoria es «de mejor esfuerzo»: no se comparte entre instancias (`02-guides/authentication-with-cache-components.md`, paso 4).

## Opciones

1. **Privado, por persona** (`"use cache: private"`). Cada lectura se sigue haciendo con la sesión de la persona, así que la RLS no cambia.
2. Compartido, leyendo con `service_role`. Descartada: saltea la RLS y está prohibida (`.claude/rules/security.md`).
3. Compartido, como anónimo. Descartada: habría que abrir tablas al rol `anon`, en contra de «denegar por defecto».
4. No guardar nada. La descartamos porque la opción 1 ahorra viajes a la base sin ningún riesgo de mezclar datos entre personas.

## Decisión

La opción 1, con `cacheLife({ stale: 60 })`. Cada lectura lleva su etiqueta (`cacheTag`), y la acción que cambia el dato la renueva con `updateTag`, así quien hizo el cambio lo ve en la misma respuesta.

| Lectura                    | Archivo               | Etiqueta         | La renueva                                                                                          |
| -------------------------- | --------------------- | ---------------- | --------------------------------------------------------------------------------------------------- |
| `getMenus`                 | `lib/auth/session.ts` | `menus`          | roles, matriz de permisos y ficha de la persona (`app/roles/actions.ts`, `app/usuarios/actions.ts`) |
| `getMyScopes`, `getPlaces` | `lib/data.ts`         | `places`         | el Panel de control (`app/configuracion/structure-actions.ts`) y los roles de la persona            |
| `getActiveRestaurantId`    | `lib/data.ts`         | `active-place`   | el selector de local (`app/shell-actions.ts`)                                                       |
| `getUnits`                 | `lib/catalog.ts`      | `catalog:units`  | las listas de la configuración del catálogo (`save_settings_list`)                                  |
| `getCategories`            | `lib/catalog.ts`      | `catalog:rubros` | Rubros (`app/rubros/actions.ts`), las listas del catálogo y los días de vigencia del rubro          |

**Nunca se guarda:**

- la sesión, el bloqueo y el MFA (`getMySession`, `requireOperable`);
- los avisos (`getUnreadCount`, `getAccountNotices`), porque cambian solos;
- los costos;
- los datos de una ficha;
- el permiso de una acción. Eso lo decide siempre la base, en el momento.

**Regla para lo que venga:** si hay duda, privado. Compartido, nunca, mientras la lectura dependa de la RLS. Una prueba de Vitest falla si aparece `"use cache"` sin `: private` o si se guarda algo de la lista prohibida.

## Riesgo aceptado

Si otra persona le quita un permiso a alguien, el menú de esa persona puede seguir mostrando la opción hasta 60 s: `updateTag` renueva solo el navegador de quien hace el cambio, no el de la persona afectada (por eso desactivar, suspender e invitar no llaman a `refreshAccess`; no cambiaría nada). Es solo la interfaz, y el corte real sigue siendo al instante en la base: al entrar a la pantalla, `requireMenu` (`lib/auth/menu-access.ts`) y la RLS la frenan. Lo mismo pasa con un local nuevo: los demás lo ven en menos de un minuto. Al salir y entrar con otra cuenta cambian las cookies y Next descarta lo guardado en el navegador (lo prueba `tests/e2e/guardado-por-persona.spec.ts`).
