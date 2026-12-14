# ADR-0095: paquete «antes de producción»

- **Fecha:** 2026-12-13
- **Estado:** propuesta, a aprobar por Joaco.
- **Pedido:** Prompt 7 de las mejoras del sistema (`docs/prompts/2026-12-09-mejoras-del-sistema.md`), aprobado por Soy el 2026-12-09.

## El problema

Lo que falta resolver para producción estaba repartido entre `docs/estado.md` y unas 15 decisiones («pendiente antes de producción»). Nadie podía contestar «¿estamos listos?» sin releer todo. Además, nunca se probó restaurar un respaldo ni atacar la API de verdad, saltando la pantalla.

## Decisión

1. **Una sola lista con casillas:** `docs/salida-a-produccion.md`. Cada casilla dice de qué decisión sale, quién la hace y **cómo se verifica** (un comando, una prueba o una evidencia). Una decisión nueva que deja algo para producción lo suma ahí, en el mismo PR.
2. **Una skill que la recorre:** `.claude/skills/salida-a-produccion/`. Verifica cada casilla y **frena** si falta una. Lo que vive en staging o en las cuentas lo comprueba Joaco y trae la evidencia: Claude Code no se conecta a esos ambientes.
3. **Prueba de ataque en dos capas:**
   - **pgTAP `501_attack_by_api`** (en cada corrida de CI): recorre **todas** las tablas de todos los esquemas con la sesión de cada rol y comprueba que no se ve nada de otro local ni de otra marca, que la cocinera no ve ninguna columna de plata, que nadie escribe ni lee la auditoría desde la API, que `anon` no ejecuta ninguna función, que la cocinera no puede suspender ni darse un rol y que nadie sube archivos a otro grupo en ningún bucket. Cada comprobación tiene su **control** (con un rol que sí ve todo, la misma búsqueda encuentra datos) para que un «no se ve nada» no sea vacío. Aprobar lo propio ya lo prueba la 060 (A2) y no se duplica.
   - **`scripts/ataque-controlado.mjs` y el workflow `Ataque controlado`** (a mano, solo desde `main`): los mismos ataques, pero con el token de cuentas de prueba contra la API real de staging. Solo hace lecturas y escrituras que tienen que ser rechazadas. Si un ataque funciona, termina en rojo y lo lista.
4. **Restauración de un respaldo:** una guía (`docs/guias/restaurar-un-respaldo.md`) para Joaco, con el conteo de tablas y la verificación de los sellos de auditoría, y una prueba mensual anotada en `docs/estado.md`.

## Por qué así

- **Qué se descartó:** automatizar la restauración desde Actions. Restaurar en otro proyecto se hace desde el panel de Supabase y exigiría un token con alcance sobre las organizaciones, justo lo que la casilla 1.2 quiere acotar. Una guía con un resultado anotado alcanza una vez por mes.
- **Candado del ataque:** el script solo acepta la base local o `https://<referencia de staging>.supabase.co`, y el workflow compara esa referencia con `supabase/config.toml` y el secreto, igual que `deploy-staging.yml`. Nunca apunta a producción. Usa solo cuentas sin doble verificación de nivel bajo (Cocinero, Jefe de Cocina, Chef): ninguna puede hacer daño aunque un ataque funcionara.
- **Una excepción documentada:** `core.user_memberships` se ve por **persona** (`core.visible_user_ids`): si alguien trabaja en dos locales, quien ve a esa persona ve sus dos pertenencias. No es un dato del otro local.

## Lo que hay que hacer para usarlo

- **Joaco, una sola vez:** cargar en el ambiente `staging` de GitHub el secreto `STAGING_PUBLISHABLE_KEY` (la clave **publicable** de staging, la que ya usa la app en el navegador; no es la `service_role`). `STAGING_DEMO_PASSWORD` y `STAGING_PROJECT_REF` ya existen.
- Lanzar **Actions → Ataque controlado → Run workflow** (rama `main`) y pegar el resultado en el PR.

## Límites

- El ataque a staging no prueba los roles con doble verificación (no puede generar el código): esos roles los cubre la pgTAP 501 en local.
- El plan de Supabase decide si la restauración se puede probar: con el plan gratis no hay respaldos que restaurar.
