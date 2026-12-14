# ADR-0094: controles de seguridad automáticos en GitHub Actions

- **Fecha:** 2026-12-13
- **Estado:** aceptada por Joaco (2026-12-13).
- **Pedido:** Prompt 6 de las mejoras del sistema (`docs/prompts/2026-12-09-mejoras-del-sistema.md`), aprobado por Soy el 2026-12-09.

## Qué se agrega

1. **Revisor de seguridad de Supabase** (`supabase db advisors`) contra la base local del runner, en el job de la base. Un hallazgo de nivel ERROR frena el PR; los WARN se listan en el resumen del job y no frenan.
2. **Prueba pgTAP 500** que recorre todas las tablas de **todos** los esquemas del proyecto (todo lo que no es de Postgres ni de Supabase): falla si alguna no tiene RLS, o si no audita y no está en la lista de excepciones con su motivo. La A9 de la 060 ya miraba RLS, pero con una lista fija de esquemas: un esquema nuevo quedaba afuera.
3. **`npm audit --omit=dev --audit-level=high`** en el job de lint y tipos: lo que llega al usuario no puede tener vulnerabilidades altas. Las de desarrollo solo se avisan.

## Lo que apareció

- `npm audit` encontró una **vulnerabilidad alta** (`unzipper` hasta 0.12.4, Zip Slip, GHSA-2756-j7rr-9464) que llega por `exceljs`, que lee las planillas que se suben. Se fijó `unzipper` en 0.12.5 con `overrides` en `package.json` (la alternativa, `npm audit fix --force`, bajaba `exceljs` a la 1.7). Las 817 pruebas de lógica, incluidas las importaciones, pasan.
- Quedan 5 moderadas de `glob`, dentro de `archiver` (también de `exceljs`); no frenan.

## Costos y límites

- **`npm audit` depende de una base de avisos que cambia sola:** un aviso nuevo sobre una dependencia puede poner rojo un PR que no tocó nada. Es lo buscado, pero se arregla con un PR de dependencias, no con un reintento.
- La lista de excepciones de auditoría de la 500 documenta lo que no audita fila por fila (colas, resultados calculados, copia del POS, listas fijas). Sumar una tabla ahí se revisa en el PR.
- Los pasos del revisor de Supabase se probaron por primera vez en GitHub: en la máquina de Joaco el hook del proyecto no deja correr ese comando.
