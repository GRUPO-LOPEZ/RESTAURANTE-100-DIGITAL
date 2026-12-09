# Mejoras del sistema: rapidez, fortaleza, seguridad y forma de trabajo

Pedido de Luciano del 2026-12-09: revisar todo el sistema y proponer mejoras. **Luciano aprobó las 16 el mismo día.**

> **Para Joaco.** Son 8 prompts, uno por PR y en este orden. No frenan lo que estás haciendo: el Prompt 0 es una verificación de 5 minutos y el resto va después del PR que tengas abierto. Lo que agrega tecnología nueva (Sentry, en el Prompt 5) necesita tu aprobación por escrito en un ADR, como siempre: si no lo aprobás, proponé la alternativa.

## Las 16 mejoras aprobadas y en qué prompt van

| #   | Mejora                                                                                | Prompt |
| --- | ------------------------------------------------------------------------------------- | ------ |
| 1   | El menú lateral en una sola consulta (hoy son 49 por pantalla)                        | 1      |
| 2   | Pantallas de «cargando» al instante (hoy no hay ningún `loading.tsx` en 78 pantallas) | 2      |
| 3   | Guardar en memoria lo que casi no cambia (catálogos, rubros, locales)                 | 3      |
| 4   | Verificar que la app y la base estén en la misma región                               | 0      |
| 5   | Tope de velocidad dentro de las pruebas automáticas                                   | 4      |
| 6   | Aviso de errores en producción (Sentry o alternativa)                                 | 5      |
| 7   | Tarjeta «Salud del sistema» con las tareas automáticas                                | 5      |
| 8   | El contador de avisos no puede mostrar «0» cuando falló                               | 1      |
| 9   | Primera prueba de recuperar un respaldo, en staging, antes de producción              | 7      |
| 10  | Una sola lista de «antes de producción», con casillas                                 | 7      |
| 11  | Revisor de seguridad de Supabase y `npm audit` en GitHub Actions                      | 6      |
| 12  | Revisión completa de seguridad y prueba de ataque controlada                          | 7      |
| 13  | Achicar `docs/estado.md` (hoy 2.019 líneas que se leen en cada sesión)                | 8      |
| 14  | Skill `nueva-pantalla` con los 15 criterios de Soy                                    | 8      |
| 15  | Skill `prompt-para-joaco`                                                             | 8      |
| 16  | Skill `salida-a-produccion`                                                           | 7      |

**Orden recomendado:** 0 → 1 → 2 → 8 → 3 → 4. Después, el paquete «antes de producción»: 5 → 6 → 7.

---

## Prompt 0. ¿Dónde están la app y la base? (sin código, lo ve Joaco)

Pedido expreso de Luciano: **esto lo averigua Joaco.**

1. En Vercel (proyecto de staging): ¿en qué región corren las funciones? (Settings → Functions → Function Region.)
2. En Supabase (proyecto de staging): ¿en qué región está la base? (Project Settings → General.)
3. Si no son la misma o vecinas (lo ideal: las dos en San Pablo, `gru1` en Vercel y `sa-east-1` en Supabase), moverlas a la misma región. **En Vercel se cambia en la configuración; en Supabase, la región no se cambia sin crear un proyecto nuevo**: si la base está lejos, avisar antes de hacer nada.
4. Dejar anotado en `docs/estado.md` qué región tiene cada uno y que **producción se crea en la misma región que staging**.
5. Responderle a Luciano en una línea: «están en X e Y, quedan / se movieron».

**Por qué importa:** cada consulta cruza entre la app y la base. Entre EE. UU. y San Pablo son unos 120 ms ida y vuelta; en la misma región, menos de 5. Con las 49 consultas del menú (Prompt 1), es la diferencia entre una pantalla instantánea y una que se arrastra.

---

## Prompt 1. El menú en una consulta y avisos sin falso cero

**Rama:** `perf/menu-en-una-consulta`. Método de 6 pasos; modo plan.

**Lo que hay hoy:** `getMenus()` ([lib/auth/session.ts](../../lib/auth/session.ts)) hace **49 llamadas** a `core.has_permission_anywhere` y `core.permitted_group_ids`, una por permiso. Corren en paralelo, pero son 49 viajes a la base en **cada** pantalla (el `cache()` de React sirve solo dentro de una misma carga).

**Qué hacer:**

1. Una función nueva, `core.my_menu_permissions(p_permissions text[], p_group_wide text[]) returns jsonb` (o el nombre que te parezca), `security invoker`, `stable`, que devuelva `{ "users.view": true, ... }` en **una** llamada.
   - **Por dentro llama a las mismas `core.has_permission_anywhere` y `core.permitted_group_ids`.** No se duplica la lógica de permisos (regla de seguridad: una única función decide).
   - `search_path` vacío y `grant execute` solo a `authenticated`, como las demás.
2. `getMenus()` pasa a una sola llamada. Si falla, **todos los menús en `false`** (denegar por defecto), nunca en `true`.
3. **pgTAP:** para cada usuario de prueba (uno por rol), el resultado de la función nueva es **igual** al de las 49 llamadas sueltas. Así se prueba que no cambió ningún permiso.
4. **Contador de avisos** ([lib/data.ts:309](../../lib/data.ts)): hoy, si la consulta falla, devuelve `0` y la campana dice «sin avisos». Tiene que devolver `null` y la campana mostrar «—» con el motivo en el tooltip («No se pudieron leer los avisos»), según «Métricas confiables» de `design.md`.
5. **Medir antes y después:** tiempo de carga del Inicio y de Recetas en local, con el superadministrador de prueba. Ponerlo en el PR.

**Pruebas:** pgTAP nueva (igualdad por rol), Vitest del caso de error del contador y los Playwright de navegación que ya existen en verde.

---

## Prompt 2. Pantallas de «cargando» al instante

**Rama:** `perf/pantallas-de-carga`.

**Lo que hay hoy:** 78 pantallas y **ningún `loading.tsx`**. Al tocar un enlace no pasa nada visible hasta que el servidor termina, aunque `partialPrefetching` y `cacheComponents` ya están activos.

**Antes de escribir código:** leer en `node_modules/next/dist/docs/` lo de `loading.tsx`, Suspense, `cacheComponents` y `partialPrefetching`. Esta versión de Next cambia cosas (AGENTS.md).

**Qué hacer:**

1. Un componente `components/ui/skeleton.tsx` con los tokens (`bg-line/50`, sin colores propios, sin animación fuerte; respetar `prefers-reduced-motion`).
2. Tres esqueletos que copian la forma de los tres tipos de pantalla de `design.md`:
   - **A, panel:** encabezado, 4 indicadores y tarjetas;
   - **B, ficha:** encabezado en una línea, 4 indicadores, tarjetas en columnas y barra abajo;
   - **C, listado:** panel izquierdo de 250 px y tabla.
3. Un `loading.tsx` por sección (Inicio, Recetas, Materias primas, Proveedores, Compras, Facturas, Pagos, Costos, Precios y Carta, Reportes, Control, Administración), con el esqueleto que corresponde. **La barra lateral y la de arriba no se vuelven a dibujar**: el esqueleto va solo en el área principal.
4. Para lectores de pantalla: `aria-busy="true"` y un texto «Cargando…» `sr-only`.
5. Revisar los 4 `revalidatePath("/", "layout")`: borran todo lo guardado de todas las pantallas. Si alcanza con la ruta de la sección, achicarlos.

**Pruebas:** Playwright: al hacer clic en un enlace del menú, el esqueleto aparece en menos de 200 ms (con la red frenada a propósito) y sin saltos de diseño al llegar los datos. axe en verde. Ver en 1440 × 900 y 1715 × 843 que el esqueleto no genere scroll.

---

## Prompt 3. Guardar en memoria lo que casi no cambia

**Rama:** `perf/cache-de-catalogos`. **Lleva ADR.**

**Lo que hay hoy:** 0 usos de `"use cache"`. Rubros, unidades, medidas, listas del catálogo, marcas y locales se piden a la base en cada pantalla.

**Regla que no se negocia:** **nunca se comparte entre personas un dato guardado que dependa de los permisos de cada una.** La seguridad la sigue decidiendo la base (RLS).

**Qué hacer:**

1. Leer `node_modules/next/dist/docs/01-app/01-getting-started/08-caching.md` y `02-guides/authentication-with-cache-components.md`.
2. Listar qué lecturas se repiten más y cambian poco. Para cada una, decidir y anotar en el ADR:
   - **`"use cache: private"`** (por persona), si depende de lo que la persona puede ver. Es el caso por defecto;
   - compartido, **solo** si es igual para todos los usuarios del grupo y no tiene nada sensible (por ejemplo, las unidades de medida). Si hay duda, va privado.
3. Cada dato guardado lleva su `cacheTag`, y la acción que lo cambia lo renueva (`updateTag` o `revalidateTag`). Ejemplo: agregar un rubro renueva `catalog:rubros`.
4. Prohibido usar la clave `service_role` para llenar lo guardado.

**Pruebas:**

- Playwright: un usuario agrega un rubro y otro lo ve al recargar, sin esperar.
- Playwright: dos usuarios con alcances distintos (gerente de un local y gerente de otro) **no** ven lo guardado del otro.
- Revisión de `security-auditor` enfocada en este punto.

---

## Prompt 4. Tope de velocidad en las pruebas

**Rama:** `test/tope-de-velocidad`.

**Qué hacer:**

1. Un Playwright `velocidad.spec.ts` que recorre las pantallas principales (Inicio, Recetas, una ficha de receta, Materias primas, Costos, Proveedores, Facturas, Precios y Carta) con el superadministrador de prueba y mide desde el clic hasta que el contenido principal está visible.
2. **Tope:** 1 segundo en CI (base local). Si una pantalla pasa el tope, la prueba falla con el nombre de la pantalla y el tiempo.
3. Si alguna ya hoy no llega, **no se sube el tope**: se arregla la pantalla o se anota en el PR, con Luciano avisado.
4. Una medición en staging (a mano, con la guía) antes y después de los Prompts 1 a 3, para mostrarle a Soy la mejora en segundos.

---

## Prompt 5. Aviso de errores y «Salud del sistema»

**Rama:** `feat/salud-del-sistema`. **Lleva ADR** (tecnología nueva y tabla nueva). Skill `nueva-tabla`.

### 5.1 Aviso de errores en producción

Hoy, si una pantalla falla en producción, nadie se entera hasta que alguien avisa.

- **Propuesta:** Sentry (plan gratis alcanza al principio), con `instrumentation.ts` de Next. **La cuenta, a nombre de Soy** y Joaco como miembro.
- **Sin datos personales:** sin mail, sin nombre y sin el contenido de los formularios; solo el id interno del usuario, la pantalla y el error. Filtrar tokens y cookies.
- La clave de Sentry, en variables de entorno de Vercel. Nunca en el código.
- Activo en staging y producción; apagado en local y en CI.
- Si no aprobás Sentry, alternativa: guardar los errores del servidor en una tabla `ops.app_errors` y mostrarlos en la tarjeta del 5.2.

### 5.2 Tarjeta «Salud del sistema» (Panel de control, solo Superadministrador y Dirección)

Una fila por cada tarea automática, con la última vez que anduvo bien y su estado con palabra:

- ventas de TapTapChef (`sync-sales`);
- matriz de ingeniería de menú (9:30 UTC);
- cola de recálculo de costos (cada minuto);
- informes semanal y mensual;
- envío de mails (`dispatch-messages`);
- y cualquier otro `pg_cron` que exista.

**Reglas:**

- «Al día» si corrió en su plazo; «Atención» si se atrasó un ciclo; «Crítico» si se atrasaron dos o falló; «Sin datos» si nunca corrió (nunca «Al día» sin datos).
- Si pasa a «Crítico», aviso en la campana y mail a Dirección (una vez, no cada minuto).
- Lee de `cron.job_run_details` y de las tablas de corridas que ya existen, con una vista en `reporting` y `has_permission`.

**Pruebas:** pgTAP de la vista y los permisos, y Playwright de la tarjeta (con una tarea atrasada a propósito en el seed).

---

## Prompt 6. Controles de seguridad automáticos en GitHub Actions

**Rama:** `ci/revisiones-de-seguridad`.

1. En el job de la base: correr el revisor de seguridad y rendimiento de Supabase (los «advisors» / `splinter`) contra la base local del runner. **Falla si aparece un hallazgo de nivel ERROR** (tabla sin RLS, función con `search_path` abierto, vista que salta RLS, etc.). Los de nivel WARN se listan en el resumen.
2. Una pgTAP que recorra **todas** las tablas de **todos** los esquemas y falle si alguna no tiene RLS activo o, si es de negocio, no tiene el trigger de auditoría. Si ya existe, confirmarlo y no duplicarla.
3. `npm audit --omit=dev --audit-level=high` en el job de revisiones: lo que llega al usuario no puede tener vulnerabilidades altas. Las de desarrollo (hoy, `braces` en el linter) solo se avisan.

---

## Prompt 7. Paquete «antes de producción»

**Rama:** `docs/salida-a-produccion`. Va **antes** de cargar datos reales.

1. **`docs/salida-a-produccion.md`:** una sola lista con casillas que junte todo lo que hoy está suelto en `docs/estado.md` y en los ADR. Como mínimo:
   - sacar el superadministrador sin doble verificación (script, opción de Actions, secreto; en staging, quitar rol, desactivar cuenta y dar de baja permisos y rol; ADR-0037);
   - Content-Security-Policy completa y probada (hoy solo `frame-ancestors`, ver `next.config.ts`);
   - limpieza programada de los archivos subidos y nunca importados (medio 2 de seguridad);
   - cambiar el token personal de Supabase por el definitivo;
   - contar y resolver las solicitudes pendientes antes de aplicar migraciones (ADR de permisos);
   - bloqueo de cuenta con dispositivo de confianza;
   - plan de Supabase y de Vercel para producción (pendiente de Soy);
   - producción en la misma región que staging (Prompt 0);
   - las regiones, Sentry y la tarjeta de salud funcionando;
   - todo lo que encuentres al armar la lista y no esté acá.
2. **Skill `.claude/skills/salida-a-produccion/SKILL.md`:** recorre la lista, verifica cada casilla con una prueba o un comando (no de memoria) y **no deja avanzar** si falta una.
3. **Primera prueba de recuperar un respaldo, en staging:** restaurar a un punto en el tiempo (o desde el respaldo diario) en un proyecto aparte, contar las filas de las tablas principales, verificar que la auditoría esté entera y anotar cuánto tardó en `docs/estado.md` («Prueba de restauración mensual»).
4. **Revisión completa con `security-auditor`** de todo el sistema (no solo del último PR).
5. **Prueba de ataque controlada, en staging y con las cuentas de prueba:** con el token de cada rol, llamar directo a la API de Supabase (sin pasar por la pantalla) e intentar:
   - leer datos de otro local u otra marca;
   - leer costos con un rol que no los ve (cocinero);
   - aprobar algo propio;
   - escribir o borrar en `audit`;
   - llamar funciones de servidor sin permiso;
   - subir un archivo a otro local.

   Todo tiene que fallar. Lo que se pueda automatizar queda como pgTAP o Playwright; el resultado, en el PR.

---

## Prompt 8. Forma de trabajo: estado corto y skills nuevas

**Rama:** `docs/estado-corto-y-skills`.

1. **`docs/estado.md` corto:** hoy tiene 2.019 líneas y se lee al empezar cada sesión. Dejar solo lo vigente (unas 150 líneas como máximo):
   - en qué fase y prompt estamos;
   - qué está abierto, qué sigue y qué está bloqueado;
   - riesgos conocidos;
   - enlace a la historia.

   Todo lo terminado pasa **sin cambios** a `docs/historia/estado-hasta-2026-12.md`. No se borra nada. Agregar en `CLAUDE.md` la regla «estado.md se mantiene por debajo de 200 líneas; lo terminado pasa a la historia».

2. **Skill `nueva-pantalla`** (`.claude/skills/nueva-pantalla/SKILL.md`): antes de entregar cualquier pantalla, recorre:
   - los 15 criterios de Soy;
   - las 4 resoluciones (1440 × 900, 1600 × 900, 1715 × 843 y 1920 × 1080) sin scroll de página;
   - un rol que edita y uno que solo lee (la lectura no puede ser más alta);
   - listas llenas y datos reales de una corrida completa;
   - el celular (consulta, 44 px);
   - las capturas en `docs/capturas/`.

   Termina con `ui-reviewer`. Es de donde salen más correcciones de Soy.

3. **Skill `prompt-para-joaco`** (`.claude/skills/prompt-para-joaco/SKILL.md`), para la sesión de Luciano:
   - leer el código y preguntar lo ambiguo;
   - hacer el boceto si hay pantalla;
   - escribir los prompts en `docs/prompts/AAAA-MM-DD-<tema>.md`, uno por PR, con las decisiones arriba;
   - subirlos en una rama `docs/prompts-<tema>`;
   - anotar en `docs/estado.md`;
   - dejar el borrador del mail en Gmail (no enviado).

---

## Al terminar cada prompt

- Definición de terminado de `CLAUDE.md` completa.
- `docs/estado.md` actualizado.
- Resumen en simple para Luciano y Soy: qué se nota en la pantalla (por ejemplo, «el Inicio pasó de 1,8 s a 0,4 s»).
