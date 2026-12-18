# ADR-0086: el correo de salida de cada local, con la contraseña en Vault

- **Fecha:** 2026-12-09
- **Estado:** decidido por Joaco (2026-12-09), sobre el punto P5 de la revisión de staging de Soy (2026-12-08). Plan aprobado por Joaco.
- **Migración:** `20270103120000_mail_accounts.sql`.
- **Pruebas:**
  - pgTAP 480 (33), más la 030, 040, 050 y 080 actualizadas;
  - Vitest `mail-accounts.test.ts`;
  - Playwright `correos.spec.ts`, contra Mailpit.
- **Guía para Soy:** `docs/guias/correo-de-salida-soy.md`.

## Contexto

- Hasta acá había un solo correo de salida: los secretos `SMTP_*` de la función `dispatch-messages` (ADR-0072). No se veía en ninguna pantalla y lo cargaba Soy en el panel de Supabase.
- Soy pidió (P5):
  - elegir el correo de cada local desde su ficha;
  - que un mismo correo sirva para varios locales;
  - ver solo si está conectado;
  - que la contraseña siga siendo un secreto.

## Decisiones de Joaco (2026-12-09)

- **Correo principal del grupo:** una cuenta se marca como principal. La usan los mensajes que no son de un local (los pedidos de lista de precios) y los locales sin correo propio.
- **Quién administra:**
  - las cuentas, quien administra todo el grupo. Al construirlo se vio que eso era solo el Superadministrador, y Joaco pidió sumar a Dirección General: permiso nuevo `org.mail_accounts`, de grupo, para los dos (no `org.manage`, que les abría toda la estructura);
  - el correo de un local, quien edita el local (`org.manage` del local).
- **«Probar conexión»:** entra al servidor sin mandar nada y guarda el estado con la fecha.

## Decisión

### La base

- **`org.mail_accounts`:** nombre, remitente, servidor, puerto (25, 465, 587, 1025, 2525), usuario y estado (`untested`, `connected`, `failing`) con fecha y motivo.
  - **La contraseña va a Vault** (`vault.create_secret` / `update_secret`). La tabla guarda solo `vault_secret_id`, y el grant de lectura por columnas lo deja afuera: nadie lo lee, ni Dirección.
  - Una sola principal por grupo (índice único parcial); marcar otra desmarca la anterior.
  - Cambiar la contraseña, el servidor, el puerto o el usuario la vuelve a «Sin probar».
  - La ven quien tiene `org.mail_accounts` en el grupo y quien administra algún local del grupo (para elegirla).
- **`org.restaurants.mail_account_id`:** la cuenta del local, del mismo grupo (FK compuesta). Vacía: la principal.
- **Funciones para personas:**
  - `save_mail_account`, `archive_mail_account` y `set_restaurant_mail_account`, con motivo y auditoría;
  - la baja se rechaza si la cuenta es la principal o la usa un local, y dice cuáles.
- **Funciones solo para la clave de servidor:**
  - `purchasing.mail_account_credentials` (la contraseña descifrada) y `purchasing.mark_mail_account`;
  - `purchasing.message_mail_accounts` (la cuenta de cada mensaje: la del local, sacada de la fila de origen, o la principal) y `release_messages` (devuelve a la cola sin gastar el intento);
  - van en `purchasing`, como el resto de la función de envío: la clave de servidor no entra al esquema `org` (M5; lo controlan la 030 y la 040). Una primera versión le daba `usage` sobre `org` y esas pruebas lo frenaron.
- **No se agregó `outbound_messages.restaurant_id`** (desvío del plan): el local se calcula al despachar desde la fila que originó el mensaje.

### Las funciones de servidor

- **`dispatch-messages`:** agrupa los mensajes por cuenta, pide las credenciales de cada una, manda y marca el estado de la cuenta («Conectado» si salió alguno). Un mensaje sin cuenta vuelve a la cola sin gastar intentos. Solo en la máquina de desarrollo hay respaldo: Mailpit.
- **`mail-check`, nueva:** la llama la app con la sesión de la persona; la base decide si puede (`org.can_manage_mail_account`). Hace `verify()` y devuelve solo el estado y el motivo, con el usuario y la contraseña ocultos (`safeError`).
- **TLS:** en el 465, TLS directo; en otro puerto, fuera de local, STARTTLS obligatorio (`_shared/mail.ts`).

### Las pantallas

- **Panel de control → Correos:** la tabla con el estado (con palabra), qué locales lo usan, «Probar conexión», «Editar» y «Dar de baja». El alta, en un modal corto de dos columnas, con el servidor y el puerto de Gmail en «Más datos». Al editar, la contraseña no se muestra: vacía, queda la que estaba.
- **Ficha del local → «Correo de salida»**, en la tarjeta «El local»: cuál usa y su estado, y «Cambiar» con motivo.
  - **Desvío del plan:** va **aparte del guardado de la ficha**, como «Cerrar el local». Para que fuera en el mismo lote había que redefinir `org.save_restaurant_sheet`, que también cambia el PR 5 (#133): el último que se fusionara pisaría al otro. Se puede sumar al lote después de fusionar el PR 5.

## Opciones descartadas

- **Guardar la contraseña cifrada en la tabla:** la clave de cifrado tendría que vivir en algún lado. Vault ya la maneja Supabase, y el proyecto ya lo usa (`dispatch_url`).
- **Un secreto de la función por local:** lo carga Soy en el panel de Supabase, sin pantalla ni estado, y no escala a muchos locales.
- **OAuth de Gmail:** pide una aplicación en Google Cloud y un token que se renueva; la contraseña de aplicación alcanza (ADR-0072).

## Despliegue (una vez por ambiente)

- Mientras no haya un correo cargado, los mensajes quedan en cola: no se pierde ninguno.
- Soy carga el principal desde el Panel (la guía). Cuando quede «Conectado», se borran los secretos `SMTP_*` de `dispatch-messages`. `DISPATCH_SECRET` y los secretos de Vault `dispatch_url` y `dispatch_secret` siguen (ADR-0072).
- Hay que publicar la función nueva `mail-check`.

## Riesgos

- **Vault en staging y producción:** `vault.create_secret` corre dentro de una función security definer del dueño de la base; en local funciona. Confirmarlo en staging antes de que Soy cargue el correo.
- **Quien carga la cuenta elige el servidor y el puerto:** la función de servidor se conecta a ese destino. Solo lo hacen el Superadministrador y Dirección, y los puertos están limitados a los de correo.
