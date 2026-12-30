# Salida a producción: la lista única

Todo lo que hoy estaba suelto en `docs/estado.md` y en las decisiones (`docs/decisiones/`) y tiene que estar resuelto **antes de cargar datos reales**. La recorre la skill `salida-a-produccion`: verifica cada casilla con un comando, una prueba o una pantalla (nunca de memoria) y **no deja avanzar si falta una**.

Cómo se lee: `[ ]` pendiente · `[x]` hecha y verificada (con fecha y evidencia al lado). Quién: **J** Joaco · **S** Soy · **C** Claude Code (en desarrollo, nunca en staging ni producción).

Última revisión de la lista: 2026-12-13.

## 1. Cuentas, claves y accesos

- [ ] **1.1 Sacar el superadministrador de prueba sin doble verificación** (ADR-0037). **J.**
  - Código: borrar `supabase/dev/test-superadmin.sql`, la opción `load_test_admin` y el paso «Crear el superadministrador de prueba» de `deploy-staging.yml`, y el secreto `STAGING_TEST_ADMIN_PASSWORD`.
  - Staging, en este orden: quitarle el rol a la persona, desactivar la cuenta, dar de baja (borrado lógico) los permisos del rol y el rol. La historia se conserva.
  - Verifica: `rg "test-superadmin|load_test_admin|STAGING_TEST_ADMIN" -g '!docs/**'` no encuentra nada; en staging, `select count(*) from core.user_role_assignments` de esa persona con `deleted_at is null` da 0.
- [ ] **1.2 Token de Supabase definitivo** (ADR-0018). **S y J.**
  - Soy crea una organización aparte solo para staging, se transfiere `grupo-lf-staging`, y el `SUPABASE_ACCESS_TOKEN` pasa a salir de una cuenta técnica a nombre de Soy que solo es miembro de esa organización.
  - Lo mismo en Vercel: un equipo por ambiente, con el token de cada uno limitado a su equipo.
  - Verifica: captura de la pantalla de miembros de cada organización; el token del secreto de GitHub no lista proyectos de otra organización (lo comprueba J con la API de Supabase).
- [ ] **1.3 Acciones de GitHub fijadas por SHA, no por etiqueta** (`@v4`, ADR-0018). **C.**
  - Verifica: `rg "uses: .*@v[0-9]" .github/workflows` no encuentra nada.
- [ ] **1.4 Solicitudes pendientes resueltas antes de aplicar migraciones de permisos.** **J.**
  - Verifica: en la base de producción, `select count(*) from workflow.approval_requests where status = 'pending'` da 0 antes de cada `db push`; queda anotado en el PR de la publicación.

## 2. Seguridad de la app

- [ ] **2.1 Content-Security-Policy completa y probada** (ADR-0014, ADR-0061). Hoy solo hay `frame-ancestors 'none'` en `next.config.ts`. **C.**
  - Tiene que contemplar las teselas del mapa en `img-src` (ADR-0061) y las funciones de Supabase.
  - Verifica: una prueba de Playwright recorre las pantallas principales y falla ante cualquier violación de CSP en la consola; el encabezado se ve con `curl -sI` contra `next start`.
- [ ] **2.2 Límite de frecuencia para los eventos de «operación rechazada»** (ADR-0014, punto 6). **C.**
  - Verifica: pgTAP que genera más eventos que el tope desde una sola sesión y comprueba que se frena.
- [ ] **2.3 Dirección de vuelta de la invitación fijada con una variable del servidor** (ADR-0014, punto 6). **C.**
  - Verifica: prueba que manda `Origin` falso y comprueba que el enlace sale con la dirección de la variable.
- [ ] **2.4 Bloqueo de cuenta a propósito: dispositivo de confianza, CAPTCHA y límites** (ADR-0017 punto 6, ADR-0014 puntos 1 y 2). **J decide, C construye.**
  - Verifica: Playwright: la persona con su dispositivo de confianza entra con la cuenta bloqueada; otro navegador, no.
- [ ] **2.5 Los otros riesgos de ADR-0014 decididos** (punto 3: primer factor de doble verificación; punto 4: quién aprueba una reactivación; punto 5: enlace mágico y recuperación de contraseña). **J.**
  - Verifica: cada punto tiene una línea «decidido: …» con fecha en la ADR.
- [ ] **2.6 Archivos subidos y nunca importados** (medio 2, ADR-0027). Limpieza programada en el servidor y una regla de cuánto se guardan. **J decide, C construye.**
  - Verifica: pgTAP: un archivo sin importación, más viejo que el plazo, se marca para borrar; uno con importación, no.
- [ ] **2.7 Límite por IP de los ingresos** (ADR-0018, «a verificar en staging»): mandar `x-client-ip` y `x-forwarded-for` falsos y ver qué IP queda registrada. **J.**
  - Verifica: la IP del registro de seguridad es la real, no la del encabezado falso.
- [ ] **2.8 Prueba de ataque controlada, en staging, sin fallas** (esta lista, sección 5). **J.**
  - Antes, una vez: Joaco carga el secreto `STAGING_PUBLISHABLE_KEY` en el ambiente `staging` (ADR-0095). La misma prueba corre en cada CI como pgTAP `501_attack_by_api`.
  - Verifica: Actions → «Ataque controlado» en verde, con la salida pegada en el PR.
- [ ] **2.9 Revisión completa de seguridad** con el subagente `security-auditor`, de todo el sistema, sin hallazgos graves abiertos. **C.**
  - Primera pasada (2026-12-13): sin hallazgos graves. Verificó RLS en todas las tablas, `search_path` fijo en toda `security definer`, `anon` sin funciones ni tablas, auditoría sin update ni delete, los 4 buckets privados, sin `service_role` en el navegador y sin claves en el historial.
  - **Quedó sin revisar** (hace falta una segunda pasada dedicada antes de tildar): que cada función `security definer` valide su permiso adentro, que cada tabla de negocio audite, que las vistas y funciones de costos respeten `costing.view_costs`, la regla de «aprueba otra persona» y las versiones inmutables en todos los módulos, los bloqueos y límites de `auth-login` e `invite-user`, la validación de entrada de cada acción de servidor y los workflows y scripts.
  - Verifica: el informe de la segunda pasada está en `docs/estado.md` y cada hallazgo grave tiene su casilla acá o su PR fusionado.
- [ ] **2.10 Dependencias de producción sin vulnerabilidades altas** (Prompt 6, ADR-0094). La primera pasada encontró `unzipper` (Zip Slip) por `exceljs`; el arreglo es el `overrides` del PR #173. **C.**
  - Verifica: `npm audit --omit=dev --audit-level=high` sin altas, en el CI.
- [ ] **2.11 Database Webhooks de producción** (`supabase_functions.hooks`): confirmar que no hay ninguno expuesto. **J.**
  - Verifica: en el panel de Supabase, _Database → Webhooks_ vacío (o cada uno anotado con su motivo).

## 3. Ambientes, planes y publicación

- [ ] **3.1 Plan de Supabase y de Vercel para producción** (ADR-0018). Supabase pausa los proyectos del plan gratis y el plan Hobby de Vercel es para uso no comercial. **S.**
  - Verifica: captura del plan de cada organización.
- [ ] **3.2 Producción en San Pablo** (`sa-east-1` y `gru1`, Prompt 0; staging está en Oregón y no se mueve). **J.**
  - Verifica: `docs/guias/` anota la región de cada proyecto y la captura de Supabase la confirma.
- [ ] **3.3 Flujo de publicación a producción con aprobación de Soy.** Hoy solo existe `deploy-staging.yml`. **C construye, S aprueba.**
  - Verifica: un `workflow_dispatch` con un ambiente de GitHub `produccion` que exige el visto bueno de Soy; en una corrida de ensayo sin secretos de producción se detiene en la aprobación.
- [ ] **3.4 Nunca se conecta Claude Code a producción** (`.claude/rules/security.md`). **C.**
  - Verifica: `.mcp.json` solo apunta a la base local y la prueba de Vitest que lo vigila está en verde.

## 4. Operación del sistema

- [ ] **4.1 «Salud del sistema» funcionando en producción** (ADR-0093, PR #171): todas las tareas pasan de «Sin datos» a «Al día» después de su primer ciclo. **J.**
  - Verifica: captura de `/configuracion/salud` con 0 críticas y 0 sin datos tras 24 horas.
- [ ] **4.2 Aviso de errores (Sentry) recibiendo un error de prueba**, sin datos personales (Prompt 5.1). **J y S.**
  - Verifica: el error de prueba aparece en Sentry sin mail ni cookies.
- [ ] **4.3 TapTapChef en producción:** `sales_sync_secret` y `sales_sync_url` en Vault (A6). **J.**
  - Verifica: una consulta al POS termina en `done` (`sales.pos_sync_requests`).
- [ ] **4.4 Correo por local** (P5): Soy carga el correo principal, después se borran los secretos `SMTP_*` y se publica `mail-check`. **S y J.**
  - Verifica: llega un mail de prueba desde la cuenta del local; `SMTP_*` no existe en los secretos.
- [ ] **4.5 SMTP y Vault de ADR-0072 cargados** (hoy pendiente en staging, para Joaco). **J.**
  - Verifica: un pedido de prueba sale por mail.

## 5. Respaldos

- [ ] **5.1 Primera prueba de restauración hecha en staging**, con el tiempo anotado en `docs/estado.md` («Prueba de restauración mensual»). **J.** Guía: `docs/guias/restaurar-un-respaldo.md`.
  - Verifica: filas de las tablas principales iguales (±lo escrito entre el respaldo y la prueba) y `audit.verify_seals()` y `audit.verify_security_seals()` sin cortes.
  - **Pide un plan pago de Supabase** para restaurar en otro proyecto y para recuperar a un punto en el tiempo: queda bloqueada hasta la casilla 3.1.
- [ ] **5.2 Exportación semanal del esquema `audit`** a un almacenamiento separado (`.claude/rules/security.md`). **C construye, J verifica.**
  - Verifica: el archivo de la última semana existe en el almacenamiento y tiene eventos hasta hace menos de 7 días.
- [ ] **5.3 Una prueba de restauración por mes,** anotada en `docs/estado.md`. **J.**

## 6. Datos reales

- [ ] **6.1 Las tres pruebas de Soy** (ADR-0081): con datos inventados por parte, con sus datos reales disfrazados (pedírselos; nunca al repositorio) y en staging con datos cargados y guía. **S.**
  - Verifica: Soy deja el visto bueno escrito de cada una.
- [ ] **6.2 El seed y los datos demo no existen en producción** (`supabase/seed.sql`, `supabase/staging/`). **J.**
  - Verifica: en producción no existe el grupo ficticio de prueba (`select count(*) from org.groups where name = 'Grupo Demo'` da 0).

## 7. Cocina y Producción (ADR-0100 a 0103)

- [ ] **7.1 Temperaturas y regla del enfriado validadas por un bromatólogo.** **S.**
  - Verifica: documento firmado y, en la base de producción, ningún umbral vigente con la marca «a validar».
- [ ] **7.2 Tablets del local registradas y las de prueba dadas de baja** (ADR-0101). **J y S.**
  - Verifica: la ficha del local muestra solo las tablets reales, cada una con su partida.
- [ ] **7.3 Secreto del PIN y claves VAPID cargados en producción** (ADR-0101 y 0102), distintos de los de staging. **J.**
  - Verifica: los nombres de los secretos existen en el ambiente y un ingreso con PIN funciona.
- [ ] **7.4 El aviso push llega a los celulares reales** del jefe de cocina y del chef (ADR-0102). **J y S.**
  - Verifica: una alerta de prueba llega a cada celular con la pantalla bloqueada.
- [ ] **7.5 Etiqueta impresa y legible** después de pasar por la heladera lo que dura el lote (ADR-0103). **S.**
  - Verifica: foto de la etiqueta al vencer.
- [ ] **7.6 Subrecetas del piloto con vida útil y tipo de alimento** publicados. **S.**
  - Verifica: una consulta no devuelve ninguna subreceta de las partidas habilitadas sin esos dos datos.

## Cómo se mantiene

- Una decisión nueva que deja algo «para antes de producción» **se suma acá en el mismo PR**, con su forma de verificarlo.
- Una casilla solo se tilda con evidencia (comando, prueba, captura o enlace a una corrida). La skill `salida-a-produccion` la pide.
