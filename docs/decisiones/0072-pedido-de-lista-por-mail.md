# ADR-0072 — Pedido automático de la lista nueva por mail (Gmail) y por WhatsApp

- **Fecha:** 2026-11-27
- **Estado:** plan aprobado por Joaco (2026-11-27).
- **Pedido:** correcciones de Compras de Soy, parte E (`docs/prompts/2026-11-23-correcciones-compras.md`, decisiones 14 y 15).
- **Migración:** `20261221120000_price_list_request.sql`. Función de servidor: `supabase/functions/dispatch-messages`.

## Decisiones de Joaco (2026-11-27)

- El mail sale **desde el Gmail / Google Workspace de la empresa**, por SMTP con una contraseña de aplicación.
- **Solo sale el pedido de lista.** Las órdenes de compra y de pago siguen en la cola sin enviarse (decisión 9 de Soy).

## Decisión

1. **Encolar al vencer:** el trabajo diario (`notify_expired_price_lists`, 06:45 de la Argentina) sigue avisando a Compras y además encola **un** mail por lista vencida.
   - Va al correo de pedidos si el proveedor eligió el canal correo; si no, al de contacto.
   - Sin correo cargado, no encola nada, y el aviso a Compras dice «pedíselo por WhatsApp».
   - El texto es el mismo para el mail y para WhatsApp (`price_list_request_text`).
2. **El despacho:** la función de servidor `dispatch-messages` manda por SMTP con **`nodemailer` 10.6.1** (`npm:` de Deno; tecnología nueva).
   - Gmail usa el puerto 465 con TLS. En local, Mailpit.
   - Toma los mensajes con `next_messages_to_send`: los reserva 10 minutos y suma el intento, con `for update skip locked`.
   - Marca cada uno con `mark_message`.
   - Reintenta a los 15 minutos, 1 hora, 6 horas y 24 horas. Al quinto intento queda «falló» y avisa a Compras.
   - El error que se guarda es corto y nunca lleva la cuenta ni la contraseña.
   - **Solo toma pedidos de lista por correo.** `mark_message` ignora todo lo que no sea un pedido de lista reservado.
   - Antes de tomar, cancela lo que ya no corresponde (la lista se reemplazó o se anuló; el proveedor se dio de baja, se desactivó o se quedó sin correo) y lleva cada pedido al correo actual del proveedor.
   - Si la función se corta en el quinto intento, al vencer la reserva el pedido pasa a «falló» y avisa a Compras (no queda trabado en «en cola»).
   - **La entrega es «al menos una vez»:** el envío y la marca van separados. Si el mail salió y la marca falla, se reintenta la marca y no se lo da por fallido. Si tampoco sale, el pedido puede volver a mandarse una vez al vencer la reserva. Un pedido de lista repetido no hace daño.
   - Fuera de local, la conexión exige TLS (`requireTLS`): la contraseña nunca viaja sin cifrar, aunque se cambie el puerto.
   - No se le pide la lista a un proveedor dado de baja o desactivado.
   - El asunto y el saludo van en un solo renglón, sin caracteres de control (`plain_line`): un nombre no puede agregar cabeceras al mail.
3. **El disparador:** `pg_cron` cada 10 minutos (`grupo-lf-despachar-mensajes`) llama a `trigger_dispatch()`.
   - Si hay algo listo, hace un `net.http_post` (**`pg_net`**, extensión de Supabase nueva en el proyecto) a la función, con una clave propia del disparador.
   - La dirección y la clave están en **Vault** de cada ambiente (`dispatch_url`, `dispatch_secret`).
   - Sin ellas, no hace nada.
4. **La función solo responde al disparador:** compara `x-dispatch-secret` con `DISPATCH_SECRET` en tiempo constante y no usa la sesión (`verify_jwt = false`).
   - Fuera de local, una clave de menos de 32 caracteres no vale: todo pedido recibe 401. La dirección de la función es pública, y una clave corta se adivina probando.
   - Las comprobaciones (`guard.ts`) se prueban con Vitest; la función en marcha (405, 401 y 200), con Playwright; y el envío completo, contra Mailpit.
   - Usa la clave de servidor, que solo vive en la función.
   - Todo cambio declara motivo y origen (`core.set_change_context`), como exige la base para la clave de servidor.
5. **Los secretos no van en el repo:**
   - En staging y producción los carga Soy como secretos de la función: `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASS`, `SMTP_FROM` y `DISPATCH_SECRET`.
   - En local, la función usa Mailpit y una clave de prueba solo cuando corre contra la base local (`kong:8000`). No van en `config.toml`, porque `config push` podría subirlos a staging.
   - Sin `SMTP_HOST`, la función no manda nada.
6. **WhatsApp** (decisión 15): «Pedir por WhatsApp» abre `wa.me` con el número en formato argentino (549 + característica + número; se saca el 15) y el mismo texto. No hay API paga.
   - Se ve en el indicador de la ficha del proveedor y en la ficha de la lista cuando venció, junto al estado del pedido por mail («Pedido por mail el 27/11», «en cola», «reintentando», «No salió: revisá el correo del proveedor», «Sin correo cargado»).
   - La pantalla lo lee con `price_list_request`, que pide ver listas del grupo. El WhatsApp y el correo, además, piden ver los proveedores. El estado del mail es el de la lista vigente.
   - En la ficha del proveedor va solo «Pedir por WhatsApp», en un renglón, para no quitarle alto a las tarjetas; el estado del mail se ve en la ficha de la lista.

## Opciones descartadas

- **Una API de mail (Resend, SendGrid):** el mail no saldría de la cuenta de la empresa, como pidió Soy, y habría que verificar el dominio.
- **La API de Gmail con OAuth:** pide una aplicación en Google Cloud y un token que se renueva. La contraseña de aplicación por SMTP es más simple, alcanza para estos volúmenes y la carga Soy.
- **Un trabajo programado de GitHub Actions o una ruta de Vercel:** la clave de servidor tendría que vivir en otro lugar más. Con la función de servidor de Supabase, queda donde ya está.

## Cómo se configura en cada ambiente (una vez)

1. **Soy**, en la cuenta de Gmail de la empresa: activar la verificación en 2 pasos y crear una contraseña de aplicación («Grupo LF»).
2. **Soy**, en el panel de Supabase del ambiente (Edge Functions → Secrets), carga:
   - `SMTP_HOST = smtp.gmail.com`;
   - `SMTP_PORT = 465`;
   - `SMTP_USER`, la dirección;
   - `SMTP_PASS`, la contraseña de aplicación;
   - `SMTP_FROM = Compras Grupo LF <dirección>`;
   - `DISPATCH_SECRET`, un texto al azar de 32 caracteres o más, hecho con un generador (no una palabra ni una fecha).
3. **Soy o Joaco**, en el SQL del panel, sin pegar la clave en ningún chat:
   ```sql
   select vault.create_secret('https://<proyecto>.supabase.co/functions/v1/dispatch-messages', 'dispatch_url');
   select vault.create_secret('<el mismo DISPATCH_SECRET>', 'dispatch_secret');
   ```

## Riesgos

- Gmail limita los envíos (unos 500 por día en una cuenta común, 2.000 en Workspace). Con un pedido por lista vencida, no se llega.
- Si cambia la contraseña de la cuenta, la de aplicación deja de valer: los pedidos quedan en reintento y al quinto avisan a Compras.
- Hasta que Soy cargue los secretos, nada sale: los pedidos quedan en cola y la pantalla lo dice («en cola»).
- **`pg_net` (riesgo aceptado):** al instalar la extensión, Supabase les da a `anon`, `authenticated` y `service_role` permiso para usar `net.http_post`.
  - El esquema `net` es de `supabase_admin`, así que una migración no puede quitar ese permiso.
  - No es explotable mientras `net` no se exponga por la API, porque desde la app nadie corre SQL suelto. Lo vigilan dos pruebas:
    - `tests/unit/supabase-config.test.ts` falla si `net` aparece entre los esquemas de la API;
    - pgTAP 425 afirma que solo `trigger_dispatch`, que nadie de la API ejecuta, llama a `net`.
  - La extensión vive en `extensions`, no en `public`.
- **Un usuario de Compras podría usar el correo de la empresa para mandar un texto propio** (riesgo aceptado).
  - Cómo: pone el correo de otra persona en un proveedor y un texto en su nombre comercial, y espera a que la lista venza.
  - El volumen es bajo: un mail por lista vencida.
  - Queda auditado quién cambió el proveedor.
  - El nombre va en un solo renglón y con un largo máximo.
