# ADR-0101: ingreso con nombre y PIN en la tablet compartida

- **Fecha:** 2026-12-28
- **Estado:** aceptada (Joaco).

## Contexto

En cada partida hay una tablet o un celular del local. Cada persona tiene que firmar lo que carga, sin escribir una contraseña larga con las manos ocupadas. Un PIN de 4 números es débil: no puede abrir la cuenta completa.

## Decisión: una sesión propia de cocina

- **Tablet registrada.** Alguien con `production.manage_devices` la registra para un local y una partida. La tablet guarda una llave al azar en una cookie httpOnly; la base guarda solo su huella. Se puede dar de baja a distancia.
- **PIN.** Cada persona lo elige en «Mi cuenta», ya ingresada con su contraseña. Nadie más lo ve; quien administra las tablets solo puede borrarlo. Se guarda con hash y un secreto del servidor: sin el secreto, una tabla filtrada no alcanza para adivinar los PIN.
- **Límites.** 5 errores bloquean el PIN 10 minutos (no la cuenta) y hay un tope por tablet. Todo queda en el registro de seguridad.
- **Sesión.** La abre una Edge Function nueva y la base la vence a los 15 minutos sin uso. El navegador nunca recibe un token de Supabase.
- **Permisos.** Las funciones de permisos no cambian para las sesiones normales. El contexto de cocina se marca en la transacción y `core.current_session_ok` devuelve falso si ve esa marca, así ningún permiso general lo deja pasar. La única puerta de cocina es una RPC que solo puede ejecutar `service_role`, con una lista cerrada de acciones: valida con `core.user_has_permission_for_scope` (cuenta activa, rol vigente, local abierto), rechaza a quien tiene un rol con doble verificación y fija a la persona para que la auditoría salga a su nombre. La partida la controla la RPC.
- **Sin PIN** los roles con doble verificación: usan su cuenta normal.

## Opciones descartadas

- **Sesión normal de Supabase recortada en la base:** se construye antes, pero la llave de la cuenta queda en la tablet y con ella se puede llamar a Auth (cambiar contraseña o mail), que la RLS no frena.
- **Contraseña completa:** lenta en la cocina; lo más probable es que terminen compartiendo un usuario.

## Consecuencias y riesgos

- Se toca `core.current_session_ok`, que usan todos los permisos: revisión de `security-auditor` y todas las pgTAP de permisos antes de fusionar.
- `service_role` suma una RPC. La lista exacta de lo que puede hacer se prueba en pgTAP.
- Cada carga de la tablet pasa por la función intermedia: hay que medir el tiempo.
- Quien tiene la tablet y conoce un PIN ajeno puede firmar como esa persona. Lo limitan el bloqueo, el cierre a los 15 minutos y que el PIN solo sirve para cargar cocina.
- El secreto del PIN se carga en los secretos de cada ambiente. Si se cambia, todos eligen el PIN de nuevo.

## Ajustes tras la revisión del Prompt 1 (2026-12-30)

- El bloqueo crece si se repite sin un ingreso bien hecho: 10 minutos, 1 hora y después 24 horas.
- Un PIN mal puesto no queda a nombre de la persona elegida: todavía no se sabe quién tocó la tablet.
- El freno por tablet (20 errores) deja un evento en el registro de seguridad.
- Elegir o cambiar el PIN pide la contraseña actual.
