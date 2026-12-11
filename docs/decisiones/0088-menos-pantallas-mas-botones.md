# ADR-0088: menos pantallas, más botones (regla 3 de Soy)

- **Fecha:** 2026-12-11
- **Estado:** regla y boceto aprobados por Soy (2026-12-09). Decisiones de implementación de Joaco (2026-12-11). Plan aprobado por Joaco.
- **Origen:** boceto de Facturas y Pagos (`docs/prompts/2026-12-09-boceto-facturas-y-pagos/`), pasos e11 y e14 de la revisión de staging.
- **Regla:** criterio 16 de «Criterios de Soy» en `.claude/rules/design.md`.

## Contexto

En Compras, Soy encontró muchos saltos de pantalla: para revisar, dar conforme o pagar una factura había que entrar a la ficha, volver al listado y abrir otra pantalla. Esta regla vale para todo módulo nuevo y para corregir los que ya existen.

## Decisión

1. **La acción que toca va en el renglón.** Cada fila lleva un solo botón, con el verbo de lo que corresponde a su estado.
2. **La vista previa va al costado.** Al tocar una fila se abre un panel de 360 px que no tapa la tabla, con lo necesario para decidir y sus botones.
3. **La ficha completa se abre solo si hace falta,** con «Abrir completa».
4. **Lo que se hace con un registro, se hace desde su listado.** Después de la acción se queda donde estaba.
5. **Filtros en botones y 4 indicadores arriba,** con el semáforo de la regla 2 (ADR-0082).

## El ancho en 1440 con la barra lateral abierta

### Opciones

- **A. La barra se contrae sola en estas pantallas.** Gana 172 px, pero cambia la navegación sin que nadie lo pida.
- **B. Las columnas se acomodan (elegida).** Con la vista previa abierta, la tabla muestra solo lo necesario para elegir (nombre, comprobante, importe y acción). Con la vista previa cerrada, la tabla muestra todas las columnas.

### Cuentas

En 1440 quedan unos 886 px: 1440, menos 240 de la barra, menos 64 de márgenes y menos 250 del panel de agrupación. Entran la tabla corta (unos 520 px) y la vista previa (360). Nunca se achica letra ni controles por debajo de los mínimos (ADR-0051).

### Motivo

La barra queda como la dejó el usuario (ADR-0057), y la vista previa reemplaza columnas en lugar de sumarse.

## Decisiones de Joaco para Facturas y Pagos (2026-12-11)

- **Permiso nuevo `purchasing.pay_observed`,** para pagar una factura observada. Lo reciben los niveles 1 y 2 y Controller. La base lo valida y el pago queda auditado con motivo.
- **Una factura observada que se paga sigue observada.** Se le baja el saldo, pero no se esconde lo que no cerraba.
- **Varias facturas del mismo proveedor en una orden de pago:** ya lo hace `purchasing.register_payment_order` (ADR-0070). Falta la pantalla.

## Consecuencias

- El componente de vista previa (`components/ui/preview-pane.tsx`) se reutiliza en cada listado.
- Las pantallas de Facturas, Factura abierta y Pagos se rehacen en PRs separados, en ese orden, después de la base del permiso.
