# ADR-0102: avisos críticos al celular con notificaciones push web

- **Fecha:** 2026-12-28
- **Estado:** aceptada (Joaco). Tecnología nueva.

## Contexto

Una cocción por debajo del mínimo o un enfriado fuera de tiempo tienen que llegar al instante al celular del jefe de cocina y del chef. La campana y el mail se ven cuando la persona los mira.

## Decisión

- **Push web** con la app agregada a la pantalla de inicio: manifest, service worker y una suscripción por persona y dispositivo, con un botón «Activar avisos».
- Una alerta crítica encola el envío y lo dispara en el momento; una tarea por minuto reintenta. El texto no lleva datos sensibles.
- Campana y mail quedan como respaldo, siempre.
- **Nuevo en el proyecto:** una librería de envío en una Edge Function y un par de claves VAPID. La privada vive en los secretos del servidor.

## Opciones descartadas

- **Solo campana y mail:** no cumple el «al instante».
- **WhatsApp o SMS:** costo por mensaje y un proveedor nuevo. Soy lo dejó para después.
- **App nativa:** tienda, otro código y otro proceso de publicación.

## Consecuencias y riesgos

- En iPhone pide iOS 16.4 o más y la app instalada en la pantalla de inicio ([documentación de Apple](https://developer.apple.com/documentation/usernotifications/sending-web-push-notifications-in-web-apps-and-browsers)).
- **La entrega no está garantizada.** Por eso la alerta sigue en rojo en la tablet hasta que alguien la resuelve.
- El envío lo hacen los servicios de Google y Apple: sale del sistema el aviso cifrado y la dirección de la suscripción.
- Cada persona activa los avisos en su celular. Se prueba en los celulares reales antes del piloto.
- Si el push no se puede usar, el módulo sigue con la campana y el mail.
