# Pedido automático de la lista nueva: lista de cambios (PR E)

Resumen para Soy, en simple. La decisión técnica está en [ADR-0072](../decisiones/0072-pedido-de-lista-por-mail.md).

## Qué cambia

- **Cuando la lista de un proveedor vence, el sistema le pide la nueva por mail**, desde el Gmail de la empresa. Sale sola, una vez por lista.
  - Si el proveedor eligió el correo para los pedidos, va a ese correo; si no, al de contacto.
  - Si no tiene correo cargado, no sale nada y Compras recibe el aviso de pedírsela por WhatsApp.
  - Si el mail no sale (por ejemplo, porque cambió la contraseña de la cuenta), lo reintenta solo; al quinto intento le avisa a Compras.
- **«Pedir por WhatsApp»:** en la ficha del proveedor y en la de la lista vencida, un botón abre WhatsApp con el mensaje ya escrito. Solo falta apretar Enviar.
- **En la ficha de la lista se ve cómo va el pedido por mail:** «Pedido por mail el 27/11», «en cola», «reintentando» o «No salió: revisá el correo del proveedor».
- **Las órdenes de compra y de pago todavía no salen por mail:** siguen en cola, como se decidió.
- **Si ya no hace falta, no sale:** si se acepta la lista nueva, se anula la vencida o se da de baja el proveedor antes de que el mail salga, el pedido se cancela solo. Si se cambia el correo del proveedor, va al nuevo.

## Lo que tiene que hacer Soy (una vez)

Nunca por chat ni por mail: son claves de la cuenta de la empresa.

1. En la cuenta de Gmail de la empresa, activar la **verificación en 2 pasos**.
2. En la misma cuenta, crear una **contraseña de aplicación** («Grupo LF»).
3. En el panel de Supabase (staging y, cuando corresponda, producción) → Edge Functions → **Secrets**, cargar:
   - `SMTP_HOST` = `smtp.gmail.com`
   - `SMTP_PORT` = `465`
   - `SMTP_USER` = la dirección de Gmail
   - `SMTP_PASS` = la contraseña de aplicación
   - `SMTP_FROM` = `Compras Grupo LF <la dirección>`
   - `DISPATCH_SECRET` = un texto al azar de 32 caracteres o más (de un generador)
4. En el editor SQL del mismo panel, guardar en Vault dónde está la función y esa misma clave. Los comandos están en el ADR-0072, «Cómo se configura en cada ambiente».

Hasta que esto esté cargado, los pedidos quedan en cola y la pantalla dice «en cola».
