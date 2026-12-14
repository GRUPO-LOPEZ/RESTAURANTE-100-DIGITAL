# Probar la restauración de un respaldo

Para qué: saber, **antes de necesitarlo**, que un respaldo se puede recuperar, cuánto tarda y que no falta nada, sobre todo la auditoría. Es la casilla 5.1 de `docs/salida-a-produccion.md`. Se repite una vez por mes (casilla 5.3) y cada vez se anota en `docs/estado.md`, sección «Respaldos».

**Quién:** Joaco (o Soy, con Joaco al lado). Claude Code no se conecta a staging ni a producción, así que esto se hace en el panel de Supabase y con el cliente `psql`.

## Antes de empezar

- **Hace falta un plan pago de Supabase** para restaurar en otro proyecto y para recuperar a un punto en el tiempo. Con el plan gratis no hay respaldos que restaurar. Si staging está en el plan gratis, esta prueba queda bloqueada hasta que Soy decida el plan (casilla 3.1).
- Se restaura **siempre en un proyecto aparte**, nunca encima de staging ni de producción. El proyecto aparte se borra al terminar.
- Hay datos de prueba en staging, no reales: no hace falta tratarlos como secretos, pero la contraseña de la base sí.

## Pasos

1. **Anotar la hora de inicio** y el estado de staging antes de empezar. En la base de staging (desde el editor SQL de Supabase, solo lectura), guardar estos números:

   ```sql
   select 'recetas' as tabla, count(*) from recipes.recipes
   union all select 'ingredientes', count(*) from catalog.ingredients
   union all select 'precios', count(*) from costing.price_records
   union all select 'facturas', count(*) from purchasing.invoices
   union all select 'ordenes_de_compra', count(*) from purchasing.purchase_orders
   union all select 'usuarios', count(*) from core.user_profiles
   union all select 'eventos_de_auditoria', count(*) from audit.audit_events
   union all select 'sellos_de_auditoria', count(*) from audit.audit_seals;
   ```

2. **Restaurar.** En el panel de Supabase de staging: _Database → Backups_. Elegir el respaldo diario más reciente (o un punto en el tiempo, si está disponible) y **restaurarlo en un proyecto nuevo** (_Restore to a new project_). Anotar la hora en que se pidió y la hora en que el proyecto nuevo quedó «Healthy».
3. **Contar las mismas tablas en el proyecto restaurado** (la misma consulta). Tienen que coincidir con las del paso 1, salvo lo que se haya cargado en staging **después** del respaldo (por eso conviene hacerlo a primera hora, con staging quieto).
4. **Verificar que la auditoría esté entera,** en el proyecto restaurado:

   ```sql
   -- Solo el dueño de la auditoría puede verificar los sellos: el usuario postgres se pone ese rol un momento.
   -- Todo sello tiene que dar is_valid = true y found_events = expected_events.
   set role audit_owner;
   select count(*) as sellos, count(*) filter (where is_valid) as validos,
          count(*) filter (where found_events <> expected_events) as con_eventos_de_menos
     from audit.verify_seals();
   select count(*) as sellos, count(*) filter (where is_valid) as validos,
          count(*) filter (where found_events <> expected_events) as con_eventos_de_menos
     from audit.verify_security_seals();
   reset role;
   ```

   Esperado: `validos = sellos` y `con_eventos_de_menos = 0` en las dos.

5. **Entrar a la app contra el proyecto restaurado** es opcional (requiere cambiar claves en un entorno aparte); alcanza con los pasos 3 y 4.
6. **Borrar el proyecto restaurado** (_Settings → General → Delete project_). Confirmar que staging sigue intacto.

## Qué anotar en `docs/estado.md`, sección «Respaldos»

Una línea por prueba, con esta forma:

> **2026-MM-DD · prueba de restauración (staging).** Respaldo del … (diario / punto en el tiempo). Pedido a las HH:MM, proyecto listo a las HH:MM: **N minutos**. Tablas: iguales (o: diferencias explicadas por …). Auditoría: X sellos válidos de X, 0 eventos de menos. Quién: …

## Si algo no coincide

- **Faltan filas:** mirar la hora del respaldo contra lo cargado después. Si no se explica, es un hallazgo grave: avisar a Joaco antes de seguir.
- **Un sello inválido o con eventos de menos:** la auditoría del respaldo no está entera. No se da la casilla por hecha. Se abre un PR de seguridad y se repite la prueba con otro respaldo.
- **El plan no deja restaurar:** queda bloqueada por la casilla 3.1. No se tilda.
