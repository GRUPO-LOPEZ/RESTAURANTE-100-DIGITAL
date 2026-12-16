# ADR-0098: los precios del recetario de Excel entran como un lote que aprueba el Controller

- **Fecha:** 2026-12-16
- **Estado:** propuesta, aprobada por Joaco en el plan del 2026-12-16.
- **Pedido:** Joaco, 2026-12-16: «mejorar la importación de recetas por Excel»: traer los precios (también los de los ingredientes de los platos) y avisar qué falta antes de confirmar.

## El problema

El Excel de Casa Nonnos trae el precio y el peso de la presentación de cada insumo, y el lector ya los leía. Pero la confirmación solo creaba las materias primas: sin producto de compra y sin precio. Quien importaba tenía que cargar a mano 161 productos y 161 precios, y los costos de los platos quedaban incompletos.

## Decisión

1. **Al confirmar las materias primas se crea un producto de compra por cada materia prima nueva que trae su presentación** («Envase de N g», sin proveedor: el Excel no lo trae; Compras lo asigna después). Las materias primas que ya existían no se tocan.
2. **Los precios viajan en UNA solicitud por importación** (`costing.approve_import_prices`), para el Controller de todo el grupo. Es lo que Joaco eligió contra 161 solicitudes sueltas o carga directa. Al aprobarla entran todos juntos en `costing.price_records` (una sola transacción: si uno ya no se puede registrar, no entra ninguno), para todos los locales, de origen «Importado de Excel» y sin factura.
3. **Antes de confirmar, la validación avisa qué falta:** materias primas sin presentación o sin precio, platos sin porciones y preparaciones sin peso total. Son avisos: no frenan.
4. **Los costos de las preparaciones del Excel no se importan:** son un cálculo del Excel. El motor de costos los calcula con los precios de las materias primas.
5. **Permisos:** confirmar pide `catalog.manage` (Compras); la solicitud de precios solo se crea si quien confirma también puede proponer precios. Aprueba el Controller. Quien no ve importes no ve los precios de la solicitud.

6. **Sin pase a Dirección General por variación grande:** estos precios son de productos recién creados, sin precio anterior, así que no hay contra qué comparar. Si mientras tanto aparece un precio vigente de la misma materia prima, la aprobación entera se corta y se vuelve a empezar.

## Lo que se decidió no hacer

- **No se importan proveedores:** el Excel los trae vacíos.
- **No se «enseñan las columnas»** a mano: espera los Excel de Ragú y Padella.
- **No se suma una cola de precios por factura:** la primera factura corrige el valor de prueba.

## Riesgos conocidos

- El Excel no dice si el precio incluye IVA: queda como «precio ingresado, sin factura».
- Los líquidos se miden en gramos, como hasta ahora. Hay que confirmar con un caso real que el costo por mililitro sale bien.
- Si entre la confirmación y la aprobación se carga otro precio de la misma materia prima, la aprobación falla entera y hay que importar de nuevo o cargarlos a mano.
- **Lote trabado:** si un producto deja de estar vigente antes de aprobar, el lote entero no se aprueba y no entra ningún precio (está probado). Hoy la salida es rechazarlo y cargar los precios a mano; una función para volver a proponer queda para cuando haga falta.
- **Sin permiso para proponer precios:** se crean los productos, no la solicitud, y el mensaje dice cuántos precios quedaron sin proponer.
