# Boceto de Facturas y Pagos y regla 3: «menos pantallas, más botones» (aprobado por Soy el 2026-12-09)

Es la **primera entrega de la segunda parte** de la revisión de staging ([2026-12-08-revision-staging-soy.md](../2026-12-08-revision-staging-soy.md)). Trae el diseño de C2 (pantalla de la factura) y de C5 (registrar el pago), y el rediseño de Compras que ese documento dejaba pendiente.

**Soy ya lo aprobó**, con las tres mejoras de la sección 3. No hace falta volver a preguntarle.

## Archivos

| Archivo           | Pantalla                                                            |
| ----------------- | ------------------------------------------------------------------- |
| `Main.dc.html`    | 1 · Facturas: acción en el renglón y vista previa al costado        |
| `Factura.dc.html` | 2 · Factura abierta: la foto a la izquierda, los datos a la derecha |
| `Pagos.dc.html`   | 3 · Pagos: elegir facturas y pagar en la misma pantalla             |
| `canvas.json`     | Cómo se ubican las tres pantallas y las notas                       |

- Son bocetos de 1440 × 900, hechos con un lienzo de diseño. Soy te pasa el enlace para verlos.
- Los HTML se pueden leer como especificación. Los colores van escritos en `#hex` porque es un boceto: en el código van los tokens (`bg-ok text-ok-ink`, etc.), como siempre.
- **Todos los datos son inventados.**

---

## 1. Regla 3: menos pantallas, más botones (para todo el sistema)

Soy encontró mucho salto de pantallas en Compras (pasos e11 y e14). La regla vale para todo módulo nuevo y para corregir los que ya existen:

1. **La acción que toca va en el renglón.** Cada fila de un listado lleva un botón con el verbo de lo que hay que hacer ahora («Revisar», «Dar conforme», «Pagar», «Ver qué pasa»). Una acción por fila, la que corresponde al estado.
2. **Vista previa al costado.** Al tocar una fila se abre un panel a la derecha, de unos 360 px, con lo necesario para decidir y sus botones. La tabla sigue a la vista y no se pierden filtros ni página.
3. **La ficha completa, solo si hace falta.** Desde la vista previa, con «Abrir completa».
4. **Lo que se hace con un registro, se hace desde su listado.** Por ejemplo, pagar, aprobar u observar no llevan a otra pantalla.
5. **Después de una acción se queda donde estaba.** La fila cambia de estado y se pasa a la siguiente.
6. **Filtros en botones y 4 indicadores arriba,** con el semáforo de la regla 2.

Sumala a `.claude/rules/design.md` como criterio 16 de «Criterios de Soy», con su ADR.

---

## 2. Las tres pantallas

### Pantalla 1. Facturas

- **Encabezado:** «Facturas», con «Cargar a mano» y «+ Subir factura (foto o PDF)» a la derecha.
- **4 indicadores:** Para revisar, Observadas, Vencidas («Crítico») y Vencen esta semana.
- **Panel izquierdo de proveedores**, con su cantidad (criterio 7), y los filtros en botones.
- **Tabla con la acción en el renglón:** «Ver qué pasa», «Revisar», «Dar conforme», «Pagar» o «Ver la OP», según el estado.
- **Vista previa al costado:**
  - miniatura de la foto;
  - los controles contra el remito y la lista (✓ cantidad, ✕ precio de más), cada uno con su palabra;
  - el aviso rojo de lo que no cierra;
  - un comentario;
  - los botones «Pedir nota de crédito», «Dar conforme igual», «Pagar» y «Abrir completa».

### Pantalla 2. Factura abierta

- **Encabezado en una línea:** «← Facturas», «Factura A 0003-00004567», proveedor y el chip «La leyó la IA».
- **A la izquierda, la factura escaneada grande** (unos 560 px), con zoom y girar. El dato dudoso queda marcado también en la foto.
- **A la derecha:**
  - el aviso violeta: «La leyó la IA. 2 datos para revisar…». Nada se guarda hasta que la persona confirma (C1);
  - los datos de la factura en grilla: proveedor, CUIT, comprobante, fecha, vencimiento, CAE y total. Lo dudoso lleva el chip «Revisar»;
  - el botón segmentado **«Con factura / Sin factura»**;
  - los renglones, con scroll propio: código del proveedor, descripción tal como viene, **nuestra materia prima**, reconocida por el código del proveedor (M3), cantidad, precio, importe y estado («Pasa», «$ 60 de más», «Revisar»). Un artículo que no conoce dice «No la conoce: vincular»;
  - las notas y observaciones.
- **Barra fija abajo:** contador, motivo obligatorio, «Observar», «Dar conforme» y «Confirmar datos».

### Pantalla 3. Pagos

- **4 indicadores:** Vencidas, Vencen esta semana, Efectivo para confirmar y Pagado este mes.
- **Panel izquierdo de proveedores, con su saldo.**
- **En el medio, las facturas del proveedor**, con una casilla para elegir las que se pagan y las notas de crédito aplicadas.
- **A la derecha, el panel «Pagar»** (unos 400 px):
  - **«De dónde sale la plata»:** botones con las cajas y cuentas de la razón social (por ejemplo, Banco CC, Banco CA y Caja del local), con su saldo;
  - **«Cómo se paga»:** Transferencia, Efectivo, Cheque, E-cheq y Tarjeta, en botones;
  - importe y fecha (hoy, dd/mm/aaaa), y «+ Pagar parte con otro medio»;
  - retenciones, lo que queda a cuenta y el total de la orden;
  - motivo obligatorio;
  - **«Pagar y generar la orden de pago OP-0013»**. La OP sale para imprimir o mandar, con versión y quién la aprobó (criterio 14).

---

## 3. Las tres decisiones de Soy (2026-12-09)

1. **Se pagan varias facturas del mismo proveedor juntas, con una sola orden de pago.** Hoy se aplica de a una. La OP agrupa las facturas elegidas y las notas de crédito, en una sola transacción.
2. **La factura observada no se paga por error.**
   - En Pagos aparece **sin elegir**, y dice por qué («Observada: $ 90 de más»).
   - **Solo la puede pagar quien tiene un permiso mayor.** Es un permiso aparte, del tipo `purchasing.pay_observed` (el nombre lo definís vos), que se asigna a los roles de nivel más alto.
   - **La base lo valida, no la pantalla.** El pago de una observada queda auditado, con un motivo obligatorio.
3. **El contador de la factura abierta baja solo.** Arranca en «Quedan 2 por revisar» y baja con cada dato confirmado. En 0 se habilita «Confirmar datos». Hasta entonces el botón está apagado y su tooltip dice por qué.

---

## 4. Lo que tenés que resolver vos

- **El ancho en 1440:** en el boceto, la barra lateral está contraída para que las tablas entren sin scroll. Proponé vos cómo hacerlo con la barra abierta: que las columnas se acomoden, o que la barra se contraiga sola en estas pantallas. Nunca achicando la letra ni los controles por debajo de los mínimos (ADR-0051).
- **El celular:** en estas pantallas, el celular es solo de consulta (ver facturas y aprobar). No hace falta diseñar la carga ni el pago para el celular.
- **Probar con las tres pruebas de la regla 1.** La entrega a Soy va con facturas, notas de crédito y pagos cargados.

---

## Prompt (copiar en Claude Code)

```text
Leé docs/estado.md, CLAUDE.md, .claude/rules/design.md y
docs/prompts/2026-12-09-boceto-facturas-y-pagos/README.md completo, con los tres
.dc.html de esa carpeta. Es el boceto de Facturas y Pagos, ya aprobado por Soy.
Reemplaza el diseño de C2 y C5 de docs/prompts/2026-12-08-revision-staging-soy.md.

1. En modo plan, proponé los PRs, en este orden:
   a) Regla 3 en .claude/rules/design.md (criterio 16), con su ADR.
   b) Base: pago de varias facturas en una OP (una transacción), el permiso aparte
      para pagar observadas validado en la base y auditado con motivo, y pgTAP para
      cada rol (quien tiene el permiso, quien no, y quien solo lee).
   c) Pantalla de Facturas (acción en el renglón y vista previa al costado).
   d) Factura abierta (foto a la izquierda, contador que baja solo). Encajala con C1:
      el aviso de la IA y los «Revisar» salen de lo que propone el agente.
   e) Pagos (elegir facturas, caja o cuenta, medio, OP).
2. Proponé cómo entran las tablas en 1440 × 900 con la barra lateral abierta.
3. Probalo en 1440 × 900, 1600 × 900, 1715 × 843 y 1920 × 1080, con un rol que
   edita y uno que solo lee, con las tres pruebas de la regla 1 y las revisiones de
   db-reviewer, security-auditor y ui-reviewer.
4. Actualizá docs/estado.md.
```
