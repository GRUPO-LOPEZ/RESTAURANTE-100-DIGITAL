# ADR-0088: dos migraciones con el mismo número

- **Fecha:** 2026-12-11
- **Estado:** aceptada por Joaco (excepción puntual).

## Qué pasó

Dos PRs armados en paralelo, el #139 (el menú en una sola consulta) y el #142 (M4, el IVA del rubro), tomaron el mismo número de migración: `20270106120000`. Cada uno pasaba solo. Juntos en main, `supabase db reset` falla porque se repite la versión en `schema_migrations`, y todas las pruebas de main fallaron. Ninguna de las dos llegó a staging ni a producción: la publicación se salteó.

## Opciones

1. **Renombrar una, con una excepción puntual en el control de CI.** El control «Migraciones de main sin cambios» acepta solo ese renombre exacto, sin cambios en el contenido (R100).
2. Fusionar salteando el control con permisos de administrador. No deja registro en el repositorio.
3. Agregar una migración nueva. No sirve: el choque está en las dos que ya existen.

## Decisión

La opción 1. `20270106120000_category_vat.sql` pasa a `20270107120000_category_vat.sql`, con el mismo contenido. Las dos migraciones no dependen una de la otra, así que el orden no cambia nada.

## Para que no se repita

Antes de fusionar un PR con migración, mirar que su número no esté ya en main. Si dos ramas en paralelo suman migraciones, la segunda en fusionarse se pone al día con main y, si choca, renumera **antes** de entrar.

Si alguien ya recreó su base local con main roto, tiene que volver a recrearla.
