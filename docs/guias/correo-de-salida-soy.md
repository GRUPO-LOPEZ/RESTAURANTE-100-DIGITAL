# Guía para Soy: cargar el correo de salida de Compras

Los pedidos de lista de precios a los proveedores (y, más adelante, los demás mails de Compras) salen **desde un Gmail de la empresa**. Cada local puede tener su correo, o usar el **correo principal del grupo** (ADR-0086). Esta guía explica cómo crear la clave que el sistema necesita y dónde cargarla. Se hace una vez por correo y lleva unos 10 minutos.

> **Importante:** la clave que vas a crear sirve para mandar mails en nombre de la empresa. **No la mandes por WhatsApp, mail ni chat**, ni a Joaco: la pegás vos directamente en el sistema. Ahí se guarda cifrada y nadie la vuelve a ver, ni siquiera en la pantalla.

## Qué necesitás

- El Gmail o Google Workspace de la empresa desde el que van a salir los mails (por ejemplo, `compras@tuempresa.com.ar`), con su contraseña.
- El celular de esa cuenta a mano (para la verificación en 2 pasos).
- Tu usuario del sistema. Pueden cargar correos el Superadministrador y Dirección General.

## Paso 1: activar la verificación en 2 pasos (si ya está, saltealo)

Google solo deja crear la clave si la cuenta tiene la verificación en 2 pasos.

1. Entrá a [myaccount.google.com](https://myaccount.google.com) con la cuenta de la empresa.
2. A la izquierda, **Seguridad**.
3. En «Cómo acceder a Google», **Verificación en 2 pasos** → **Activar**, y seguí los pasos con el celular.

## Paso 2: crear la contraseña de aplicación

Es una clave de 16 letras que sirve solo para mandar mails desde el sistema. **No es la contraseña de la cuenta**, y se puede borrar cuando quieras sin tocar el Gmail.

1. Entrá a [myaccount.google.com/apppasswords](https://myaccount.google.com/apppasswords) (con la misma cuenta).
2. En «Nombre de la app» escribí **Grupo LF** y tocá **Crear**.
3. Google muestra la clave en un recuadro amarillo, con 4 grupos de 4 letras. **Dejá esa ventana abierta**: Google la muestra una sola vez.

Si la página dice «La opción que buscas no está disponible»:

- la verificación en 2 pasos no está activa (volvé al paso 1), o
- la cuenta es de Google Workspace y el administrador lo tiene bloqueado: en [admin.google.com](https://admin.google.com) → Seguridad → **Contraseñas de aplicación**, hay que permitirlas.

## Paso 3: cargarla en el sistema

1. Entrá al sistema → **Panel de control** → solapa **Correos**.
2. Arriba a la derecha, **+ Nuevo correo**. Completá:

   | Campo                    | Qué va                                                         |
   | ------------------------ | -------------------------------------------------------------- |
   | Nombre                   | Cómo lo reconocés: «Compras del grupo», «Compras RAGU»         |
   | Remitente                | La dirección desde la que sale: `compras@tuempresa.com.ar`     |
   | Servidor                 | Ya viene `smtp.gmail.com`, puerto 465. No lo cambies con Gmail |
   | Usuario                  | La misma dirección de Gmail                                    |
   | Contraseña de aplicación | Las 16 letras del paso 2, sin los espacios                     |
   | Principal del grupo      | Sí, si es el primero o el que usan los locales sin correo      |

3. **Motivo** (por ejemplo, «Correo de compras del grupo») y **Guardar**.
4. Ya podés cerrar la ventana de Google con la clave. No hace falta anotarla en ningún lado: si algún día se pierde, se crea otra.

## Paso 4: probar la conexión

En la fila del correo, **Probar conexión**. El sistema entra al Gmail sin mandar nada y muestra:

- **Conectado**, en verde, con la fecha: listo.
- **No conecta**, en rojo, con el motivo. Lo más común:
  - «Invalid login» o «Username and Password not accepted»: la clave está mal copiada o el usuario no es la misma cuenta donde la creaste. Editá el correo y pegá la clave de nuevo.
  - Se borró la clave en Google o se cambió la contraseña de la cuenta: Google anula las contraseñas de aplicación. Creá una nueva (paso 2) y cargala editando el correo.

Cada envío también actualiza este estado: si un día Google deja de aceptar la clave, el correo pasa a «No conecta» y los mails quedan esperando (no se pierden).

## Paso 5: elegir el correo de cada local (opcional)

Si todos los locales usan el principal, no hace falta nada más. Para que un local mande desde otro correo:

1. Cargá ese correo (pasos 2 a 4).
2. Abrí la ficha del local → **Correo de salida** → elegilo → motivo → **Guardar cambios**.

Un mismo correo puede servir para varios locales. Los mails que no son de un local (por ejemplo, los pedidos de lista de precios) salen siempre por el principal.

## Cambiar o dar de baja un correo

- **Cambiar la clave:** editá el correo y escribí la nueva en «Contraseña de aplicación». Si la dejás vacía, queda la anterior. Al cambiarla vuelve a «Sin probar»: tocá Probar conexión.
- **Dar de baja:** no se puede mientras sea el principal o lo use algún local. El sistema dice cuáles: cambialos primero.
- **Si la clave se filtró:** en [myaccount.google.com/apppasswords](https://myaccount.google.com/apppasswords) borrá «Grupo LF» (deja de servir al instante), creá una nueva y cargala.

## Límites de Gmail

Gmail deja mandar unos 500 mails por día desde una cuenta común y 2.000 desde Google Workspace. Con un pedido por lista vencida, no se llega ni cerca.

## Para Joaco: el paso de despliegue (una vez por ambiente)

- Hasta que no haya un correo cargado, los mails quedan en cola y **no se pierde ninguno**: salen solos en los 10 minutos siguientes a cargarlo.
- Los secretos `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASS` y `SMTP_FROM` de la función `dispatch-messages` ya no se usan fuera de la máquina de desarrollo. Una vez que el principal esté «Conectado», se borran en el panel de Supabase del ambiente (Edge Functions → Secrets). `DISPATCH_SECRET` y los secretos `dispatch_url` y `dispatch_secret` de Vault se quedan como están (ADR-0072).
