# ADR-0103: etiqueta del lote con impresora térmica, desde el navegador

- **Fecha:** 2026-12-28
- **Estado:** aceptada (Joaco). Equipo nuevo.

## Contexto

El lote se termina con la etiqueta: producto, cantidad, número, elaborado, vence, quién lo hizo y conservación. Soy pidió una impresora térmica chica en la cocina.

## Decisión

- **Impresión del navegador:** una página de 62 mm de ancho que se manda a la impresora con el diálogo de Android. Sin librería nueva.
- **Modelo de referencia:** Brother QL-820NWB (WiFi), que Brother anuncia compatible con su [servicio de impresión para Android](https://support.brother.com/g/s/es/dev/en/print/service/index.html) y con Mopria. Cualquier impresora que el sistema de la tablet reconozca sirve.

## Antes de comprar

- Confirmar precio y stock en Argentina. No se encontró stock local confirmado.
- Probar una etiqueta de 62 mm desde Chrome en la tablet del piloto. Eso no está verificado todavía.
- Ver que la etiqueta térmica aguante la heladera y la humedad hasta que venza el lote.

## Opciones descartadas

- **Conexión directa (USB o Bluetooth desde la página):** un toque menos, pero ata el sistema a una marca y a un navegador.
- **Elegir el modelo después:** el tamaño de la etiqueta define el diseño.

## Consecuencias

- El navegador no sabe si el papel salió: la persona confirma «Salió bien» o «Reimprimir», y cada reimpresión queda registrada.
- Imprimir suma un toque en el diálogo de Android.
