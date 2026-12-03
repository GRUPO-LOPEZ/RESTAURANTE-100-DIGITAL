# Precios y Carta, paso 5A: las ventas de TapTapChef (lista de cambios)

Resumen para Soy, en simple. El detalle técnico está en [ADR-0077](../decisiones/0077-ventas-de-taptapchef-y-cola-con-limite.md).

## Qué cambia

El sistema ya sabe pedirle las ventas a TapTapChef. Lo hace solo, de noche y durante el día. Guarda lo que llega tal cual y arma los tickets de cada local.

Todavía no cruza las ventas con los platos de la carta. Eso llega en el paso 5B, cuando Joaco pase cómo vienen las otras tablas de TapTapChef.

## Dónde está

Hay una pestaña nueva, **Ventas**, en **Precios y Carta**. La pregunta que responde es «¿Llegan las ventas de cada local?».

- **4 indicadores:**
  - cuántos locales están al día;
  - cuándo fue la última sincronización;
  - cuántas consultas esperan en la cola y en cuánto tiempo se terminan;
  - cuántas consultas fallaron en los últimos 7 días.
- **Locales:** cada local tiene su **ID de tienda** de TapTapChef, si sincroniza, el último ticket y su estado en palabras:
  - «Al día»;
  - «Sin ventas todavía»;
  - «Con errores»;
  - «Vencido»;
  - «Pausado»;
  - «Sin ID de tienda».
- **Sincronización:**
  - el límite de la credencial: una consulta cada 10 o cada 60 segundos, según lo que informe TapTapChef;
  - cada cuántas horas se piden las ventas del día, o solo de noche;
  - desde cuántas horas sin ventas un local se da por vencido. Dice cuánto lleva la noche con los locales que hay.
- **Equivalencias de canal:** cada tipo de venta de TapTapChef («Salon», «Delivery»…) va a un canal de la carta. Un tipo nuevo llega sin canal y avisa.

Los cambios se guardan juntos, abajo, con un motivo, y quedan en la historia.

## Quién hace qué

- **Ven la pestaña:** Dirección, Director de Marca, Gerente (su local), Chef, Controller y Auditor. Compras, el Jefe de cocina y los cocineros no la ven.
- **Cambian la sincronización y las equivalencias:** Dirección y el Controller.
- **Carga el ID de tienda:** solo Dirección. Los demás lo ven, pero no lo cambian (un ID equivocado trae las ventas de otro local).

## Avisos

A Dirección, al Director de Marca y al Controller les llega un aviso en la campana:

- **Por mail también:**
  - si TapTapChef no autoriza un local o falta la clave;
  - si una consulta falla 4 veces seguidas;
  - si un local pasa el plazo sin ventas nuevas («Vencido»), aunque TapTapChef conteste que no hay nada. Se avisa una vez, y otra vez si se vuelve a vencer después de recuperarse.
- **Solo en la campana:** cuando llega un tipo de venta que no tiene canal.

## Qué falta para usarlo de verdad

1. **Joaco:** consultar cada tabla de TapTapChef con la clave de producción y pasar solo los nombres y tipos de los campos. También el límite de consultas de la credencial y el ID de tienda de cada local.
2. **Soy:** cargar en producción la clave de TapTapChef y las dos claves del disparador. Joaco le pasa los pasos.
3. **Dirección:** cargar el ID de tienda de cada local en la pestaña Ventas.

## Lo que no cambia

- En staging nunca se llama a TapTapChef: las ventas de prueba son inventadas.
- La clave de TapTapChef nunca se muestra ni se guarda fuera de los secretos de producción.
