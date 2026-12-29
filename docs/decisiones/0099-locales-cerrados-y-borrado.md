# ADR-0099: los locales cerrados se ocultan y un local vacío se puede borrar

- **Fecha:** 2026-12-28
- **Estado:** plan aprobado por Joaco.

## El problema

«Cerrar el local» solo cambiaba el estado: el local seguía en el selector, en las listas y en los tableros. Y un local creado por error no se podía sacar.

## Decisiones de Joaco

- Un local cerrado no se ve en ningún lado salvo el Panel de control, **tampoco lo que tiene cargado**. Para verlo se reabre.
- Borrar un local vacío lo hacen solo Superadministrador y Dirección General.

**Consecuencia:** una factura sin pagar de un local cerrado deja de verse y no se puede pagar hasta reabrirlo. No se pierde nada.

## Cómo se hace

- La regla vive en `core.restaurant_reachable`. La aplican `core.permitted_restaurant_ids` y `core.user_has_permission_for_scope` (por la que pasan `has_permission`, `purchasing.can_in_restaurant` y los destinatarios de avisos).
- **Excepciones:** los permisos `org.*` (ver y reabrir), `audit.*` (la historia no se oculta) y `users.*`, `roles.*`, `approvals.*`, `workflows.*` (poder quitarle el rol a alguien).
- El selector (`core.my_scopes`, `core.my_active_restaurant`) y las listas para elegir local muestran solo los abiertos.
- **Borrar** es lógico (`deleted_at`), por `org.set_deleted`, que ya existía y hoy dejaba borrar un local con datos. Ahora pide `org.transfer` en el grupo (lo tienen exactamente esos dos roles) y que el local esté vacío.
- «Vacío»: ninguna fila en las tablas que apuntan al local, sin contar las de su ficha (áreas, historial de razón social), el último local elegido ni los costos que calcula el motor. Una tabla nueva frena el borrado sin tocar la función.
- El número y el código no se reutilizan.

## Lo que queda afuera

- Cerrar y reabrir siguen pidiendo `org.manage`: Dirección General no lo tiene (como antes), así que puede borrar un local vacío pero no cerrarlo.
- El cálculo de fondo de costos y de la matriz sigue corriendo para un local cerrado; sus resultados no se ven.

## Sumado después de las revisiones

- Comparar lo que alguien tiene (suspender, quitar un rol) no mira si el local está abierto: `core.user_holds_permission_for_scope`.
- Las cartas piden permiso de marca: un trigger impide escribir la de un local cerrado y no se ofrece en el alta.
- Un local borrado tampoco se ve con los permisos `org.*`. Sus áreas se borran y se restauran con él.
- En «vacío», los roles y membresías ya quitados no cuentan.

## Para decidir

- **Traspaso de marca:** el local viejo queda cerrado, así que su historia (también facturas sin pagar) se oculta.
- **Marca inactiva:** sus locales abiertos se siguen viendo.
- El permiso de borrar es `org.transfer`: si se le da a otro rol desde la matriz, también puede borrar.

## Menores sin cubrir

Siguen aceptando un local cerrado, por tener permiso de marca o de grupo: el resumen de ensayos, la vista previa del impacto de un precio, la política de precios y la configuración de ventas.
