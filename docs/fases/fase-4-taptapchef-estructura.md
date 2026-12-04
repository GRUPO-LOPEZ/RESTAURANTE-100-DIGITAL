# Estructura real de la API de TapTapChef

> Consulta de prueba hecha por Joaco el 2026-12-04 desde su computadora, con la clave de producción, para la tienda «ragu» y la fecha de consolidación 2026-12-01 (Prompt 5B, ADR-0077). Acá van **solo nombres y tipos de campos, sin ningún valor**: lo generó un script que no copia datos. La API está en [fase-4-taptapchef-api.md](fase-4-taptapchef-api.md).
>
> - «lista vacía en esta fecha»: ese día no hubo registros, así que no se ve qué trae cada elemento.
> - «A | B»: el campo vino con los dos tipos en distintos registros.
> - Tiendas habilitadas para la clave: `ragu` (Ragú Bodegón), `italica` (Trattoria Padella) y `nonos` (Casa Nonnos).

```text
== turnos ==
HTTP 200 - OK
  turnos : lista
  turnos[] : objeto
  turnos[].groupid : texto
  turnos[].uploaddate : fecha y hora
  turnos[].createdate : fecha y hora
  turnos[].desde : fecha y hora
  turnos[].hasta : fecha y hora
  turnos[].turnoid : número entero
  turnos[].info : objeto
  turnos[].info.header : objeto
  turnos[].info.header.secuenciador : número entero
  turnos[].info.header.autor : texto
  turnos[].info.header.groupname : texto
  turnos[].info.header.timestamp : número entero
  turnos[].info.header.desde : número entero
  turnos[].info.header.hasta : número entero
  turnos[].info.header.name : texto
  turnos[].info.header.note : texto (vacío en esta muestra)
  turnos[].info.sales : objeto
  turnos[].info.sales.totalmonto : número entero
  turnos[].info.sales.totalcantidad : número entero
  turnos[].info.sales.cobrarmonto : número entero
  turnos[].info.sales.cobrarcantidad : número entero
  turnos[].info.sales.cobrostotalmonto : número entero
  turnos[].info.sales.cobrostotalcantidad : número entero
  turnos[].info.sales.cobrosefectivomonto : número entero
  turnos[].info.sales.cobrosefectivocantidad : número entero
  turnos[].info.sales.cobrosefectivoratio : número con decimales
  turnos[].info.sales.cobrosctactemonto : número entero
  turnos[].info.sales.cobrosctactecantidad : número entero
  turnos[].info.sales.cobrosctacteratio : número entero
  turnos[].info.sales.cobrostarjetasmonto : número entero
  turnos[].info.sales.cobrostarjetascantidad : número entero
  turnos[].info.sales.cobrostarjetasratio : número con decimales
  turnos[].info.sales.cobrosxmoneda : lista
  turnos[].info.sales.cobrosxmoneda[] : objeto
  turnos[].info.sales.cobrosxmoneda[].monedaid : número entero
  turnos[].info.sales.cobrosxmoneda[].monto : número entero
  turnos[].info.sales.cobrosxmoneda[].cantidad : número entero
  turnos[].info.sales.cobrosxmoneda[].monedaname : texto
  turnos[].info.sales.ventassalonmonto : número entero
  turnos[].info.sales.ventassaloncantidad : número entero
  turnos[].info.sales.ventassalonratio : número con decimales
  turnos[].info.sales.ventasdeliverymonto : número entero
  turnos[].info.sales.ventasdeliverycantidad : número entero
  turnos[].info.sales.ventasdeliveryratio : número entero
  turnos[].info.sales.ventastakeawaymonto : número entero
  turnos[].info.sales.ventastakeawaycantidad : número entero
  turnos[].info.sales.ventastakeawayratio : número entero
  turnos[].info.sales.ventaswebmonto : número entero
  turnos[].info.sales.ventaswebcantidad : número entero
  turnos[].info.sales.ventaswebratio : número con decimales
  turnos[].info.sales.ventasxweb : lista
  turnos[].info.sales.ventasxweb[] : objeto
  turnos[].info.sales.ventasxweb[].mesaid : número entero
  turnos[].info.sales.ventasxweb[].monto : número entero
  turnos[].info.sales.ventasxweb[].cantidad : número entero
  turnos[].info.sales.ventasxweb[].mesaname : texto
  turnos[].info.sales.salonseats : número entero
  turnos[].info.sales.avgpersalonseat : número con decimales
  turnos[].info.sales.avgpersalonticket : número con decimales
  turnos[].info.sales.abiertasmonto : número entero
  turnos[].info.sales.abiertascantidad : número entero
  turnos[].info.cash : lista
  turnos[].info.cash[] : objeto
  turnos[].info.cash[].id : número entero
  turnos[].info.cash[].name : texto
  turnos[].info.cash[].inicial : lista | lista vacía en esta fecha
  turnos[].info.cash[].inicialtotal : número entero
  turnos[].info.cash[].final : lista | lista vacía en esta fecha
  turnos[].info.cash[].finaltotal : número entero
  turnos[].info.cash[].ajustes : lista | lista vacía en esta fecha
  turnos[].info.cash[].ajustestotal : número entero
  turnos[].info.cash[].diffs : lista
  turnos[].info.cash[].diffs[] : objeto
  turnos[].info.cash[].diffs[].monedaid : número entero
  turnos[].info.cash[].diffs[].note : texto
  turnos[].info.cash[].diffs[].monto : número entero
  turnos[].info.cash[].diffs[].groupCount : número entero
  turnos[].info.cash[].diffs[].monedaname : texto
  turnos[].info.cash[].diffstotal : número entero
  turnos[].info.cash[].retiros : lista | lista vacía en esta fecha
  turnos[].info.cash[].retirostotal : número entero
  turnos[].info.cash[].alivios : lista | lista vacía en esta fecha
  turnos[].info.cash[].aliviostotal : número entero
  turnos[].info.cash[].vaciados : lista
  turnos[].info.cash[].vaciados[] : objeto
  turnos[].info.cash[].vaciados[].monedaid : número entero
  turnos[].info.cash[].vaciados[].note : número entero
  turnos[].info.cash[].vaciados[].monto : número entero
  turnos[].info.cash[].vaciados[].groupCount : número entero
  turnos[].info.cash[].vaciados[].monedaname : texto
  turnos[].info.cash[].vaciadostotal : número entero
  turnos[].info.cash[].transfers : lista | lista vacía en esta fecha
  turnos[].info.cash[].transferstotal : número entero
  turnos[].info.cash[].ingresos : lista | lista vacía en esta fecha
  turnos[].info.cash[].ingresostotal : número entero
  turnos[].info.cash[].egresos : lista | lista vacía en esta fecha
  turnos[].info.cash[].egresostotal : número entero
  turnos[].info.cash[].proveedores : lista | lista vacía en esta fecha
  turnos[].info.cash[].proveedorestotal : número entero
  turnos[].info.cash[].empleados : lista | lista vacía en esta fecha
  turnos[].info.cash[].empleadostotal : número entero
  turnos[].info.cash[].clientes : lista | lista vacía en esta fecha
  turnos[].info.cash[].clientestotal : número entero
  turnos[].info.cash[].cobranzas : lista
  turnos[].info.cash[].cobranzas[] : objeto
  turnos[].info.cash[].cobranzas[].monedaid : número entero
  turnos[].info.cash[].cobranzas[].monto : número entero
  turnos[].info.cash[].cobranzas[].groupCount : número entero
  turnos[].info.cash[].cobranzas[].monedaname : texto
  turnos[].info.cash[].cobranzastotal : número entero
  turnos[].info.cash[].gastos : lista | lista vacía en esta fecha
  turnos[].info.cash[].gastostotal : número entero
  turnos[].info.fiscal : objeto
  turnos[].info.fiscal.cantidad : número entero
  turnos[].info.fiscal.totalmonto : número entero
  turnos[].info.fiscal.neto : número con decimales
  turnos[].info.fiscal.ivaventas : número con decimales
  turnos[].info.fiscal.nofiscal : número entero
  turnos[].info.fiscal.ratio : número con decimales
  turnos[].info.cubiertos : lista | lista vacía en esta fecha
  turnos[].info.audit : objeto
  turnos[].info.audit.descuentos : objeto
  turnos[].info.audit.descuentos.monto : número entero
  turnos[].info.audit.descuentos.cantidad : número entero
  turnos[].info.audit.recargos : objeto
  turnos[].info.audit.recargos.monto : número entero
  turnos[].info.audit.recargos.cantidad : número entero
  turnos[].info.audit.killsalon : objeto
  turnos[].info.audit.killsalon.monto : número entero
  turnos[].info.audit.killsalon.cantidad : número entero
  turnos[].info.audit.killlogistics : objeto
  turnos[].info.audit.killlogistics.monto : número entero
  turnos[].info.audit.killlogistics.cantidad : número entero
  turnos[].info.audit.contraordenes : objeto
  turnos[].info.audit.contraordenes.monto : número entero
  turnos[].info.audit.contraordenes.cantidad : número entero
  turnos[].info.audit.killcobranzas : objeto
  turnos[].info.audit.killcobranzas.monto : número entero
  turnos[].info.audit.killcobranzas.cantidad : número entero
  turnos[].info.audit.histo : lista
  turnos[].info.audit.histo[] : objeto
  turnos[].info.audit.histo[].typeid : número entero
  turnos[].info.audit.histo[].createddate : número entero
  turnos[].info.audit.histo[].editeddate : número entero
  turnos[].info.audit.histo[].horario : texto
  turnos[].info.audit.histo[].monto : número entero
  turnos[].info.audit.histo[].note : texto | texto (vacío en esta muestra)
  turnos[].info.audit.histo[].info1 : texto
  turnos[].info.audit.histo[].info2 : texto | texto (vacío en esta muestra)
  turnos[].info.vtasxproducto : objeto
  turnos[].info.vtasxproducto.rubros : lista
  turnos[].info.vtasxproducto.rubros[] : objeto
  turnos[].info.vtasxproducto.rubros[].rubroid : número entero
  turnos[].info.vtasxproducto.rubros[].total : número entero
  turnos[].info.vtasxproducto.rubros[].cantidad : número entero
  turnos[].info.vtasxproducto.rubros[].groupCount : número entero
  turnos[].info.vtasxproducto.rubros[].rubroname : texto
  turnos[].info.vtasxproducto.rubros[].productos : lista
  turnos[].info.vtasxproducto.rubros[].productos[] : objeto
  turnos[].info.vtasxproducto.rubros[].productos[].productid : número entero
  turnos[].info.vtasxproducto.rubros[].productos[].productname : texto
  turnos[].info.vtasxproducto.rubros[].productos[].total : número entero
  turnos[].info.vtasxproducto.rubros[].productos[].cantidad : número entero

== tickets ==
HTTP 200 - OK
  tickets : lista
  tickets[] : objeto
  tickets[].groupid : texto
  tickets[].uploaddate : fecha y hora
  tickets[].ticketdate : fecha y hora
  tickets[].turnoid : número entero
  tickets[].mesaname : texto | texto con solo dígitos
  tickets[].tiponame : texto
  tickets[].total : número entero
  tickets[].comensales : número entero
  tickets[].ticketid : texto
  tickets[].factura : texto | texto (vacío en esta muestra)
  tickets[].nota : texto | texto (vacío en esta muestra)
  tickets[].tienda : texto (vacío en esta muestra) | texto con solo dígitos

== ventas ==
HTTP 200 - OK
  ventas : lista
  ventas[] : objeto
  ventas[].groupid : texto
  ventas[].uploaddate : fecha y hora
  ventas[].orderdate : fecha y hora
  ventas[].turnoid : número entero
  ventas[].mesaname : texto | texto con solo dígitos
  ventas[].tiponame : texto
  ventas[].productocode : texto | texto con solo dígitos
  ventas[].productoname : texto
  ventas[].cantidad : número entero
  ventas[].unitario : número entero
  ventas[].total : número entero
  ventas[].ticketid : texto
  ventas[].rubroname : texto | texto (vacío en esta muestra)
  ventas[].clienteid : número entero
  ventas[].notahead : texto | texto (vacío en esta muestra)
  ventas[].notabody : texto | texto (vacío en esta muestra)
  ventas[].headid : texto
  ventas[].bodyid : texto
  ventas[].tienda : texto (vacío en esta muestra) | texto con solo dígitos

== fiscales ==
HTTP 200 - OK
  fiscales : lista
  fiscales[] : objeto
  fiscales[].groupid : texto
  fiscales[].uploaddate : fecha y hora
  fiscales[].fiscaldate : fecha y hora
  fiscales[].turnoid : número entero
  fiscales[].micuit : texto con solo dígitos
  fiscales[].codigocte : texto
  fiscales[].factura : texto
  fiscales[].cuit : texto (vacío en esta muestra) | texto con solo dígitos
  fiscales[].razonsocial : texto | texto (vacío en esta muestra)
  fiscales[].totalneto : número con decimales | número entero
  fiscales[].totaliva : número con decimales | número entero
  fiscales[].total : número entero
  fiscales[].ticketid : texto
  fiscales[].cae : texto con solo dígitos
  fiscales[].caefecha : fecha

== cobros ==
HTTP 200 - OK
  cobros : lista
  cobros[] : objeto
  cobros[].groupid : texto
  cobros[].uploaddate : fecha y hora
  cobros[].chargedate : fecha y hora
  cobros[].turnoid : número entero
  cobros[].mesaname : texto | texto con solo dígitos
  cobros[].tiponame : texto
  cobros[].monedaname : texto
  cobros[].total : número entero
  cobros[].ticketid : texto
  cobros[].factura : texto | texto (vacío en esta muestra)

== productosweb ==
HTTP 200 - OK
  productos : lista
  productos[] : objeto
  productos[].rubro : texto
  productos[].codigo : texto con solo dígitos
  productos[].name : texto
  productos[].price : número entero
  productos[].price2 : número entero
  productos[].comments : texto (vacío en esta muestra)
  productos[].enabled : sí/no
  productos[].ventasinprecio : sí/no
```
