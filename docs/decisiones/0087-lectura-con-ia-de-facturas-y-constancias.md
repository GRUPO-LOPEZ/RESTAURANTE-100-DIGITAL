# ADR-0087: Lectura con IA de facturas (prueba adelantada del agente de facturas)

- **Fecha:** 2026-12-09. Aceptada el 2026-12-18 (Joaco), con lo que contestó Imanol y con el paquete que mandó.
- **Estado:** aceptada. El código se escribe con este ADR, en este orden: base, función de servidor, pantalla.
- **Pedido:** C1 y P4 de `docs/prompts/2026-12-08-revision-staging-soy.md`.
- **Alcance de ahora:** **solo facturas de proveedores.** Los remitos de Recepción y la constancia de ARCA (P4) quedan para después, cuando las facturas midan bien.

## Contexto

- `.claude/rules/agents.md` deja los agentes para la Fase 5, cuando los datos que leen ya son confiables.
- Soy pide adelantar uno, **solo como prueba**: subir una factura en foto o PDF y que una IA complete los datos.
- **Lo que hay hoy:** la lectura de PDF de facturas y listas (A2 y A3, `pdfjs-dist`) solo saca el texto de los PDF que lo tienen. Con una foto o un PDF escaneado no lee nada. El esquema `ai` existe, pero solo con `ai.integration_permissions` (estructura, sin uso).
- **Imanol** entregó un paquete con la función de servidor, el formato fijo de lo que se lee, los controles con cuentas (sin IA), el validador de CUIT y un tope diario, con pruebas propias. Está en una carpeta aparte, fuera del repositorio. De ahí sale la copia adaptada.

## Opciones

1. **Esperar a la Fase 5.** Lo más seguro, pero Soy lo quiere probar ahora.
2. **Un OCR con reglas por proveedor.** Es frágil con formatos nuevos y Soy pidió un modelo de IA.
3. **Un modelo de IA que lee la imagen o el PDF y devuelve los datos con un formato fijo** (elegida), con las reglas de los agentes intactas: la IA propone y la persona decide.

## Decisión: opción 3

### Cómo funciona

1. En «+ Nueva factura» (el alta, no la factura abierta) se sube la foto o el PDF con el botón propio «Subir foto o PDF». Una foto hasta 7 MB, hasta 10 archivos y 15 MB en total. Varias fotos son las páginas de una misma factura, en orden.
2. **Una función de servidor** (Edge Function `leer-factura`, con la verificación de sesión prendida) manda el archivo al modelo. La clave vive solo ahí: nunca llega al navegador, al repositorio ni a los registros.
3. **El modelo devuelve datos con un formato fijo:** emisor, CUIT, tipo y número, fechas, renglones, alícuotas y totales, más una lista de dudas.
4. **El sistema controla lo que se puede verificar con cuentas, sin IA:** dígito del CUIT, fecha futura, vencimiento anterior a la emisión y que los renglones sumen el total. De ahí sale la lista «Revisar».
5. **Nada oficial se guarda hasta que la persona confirma.**
   - La lectura crea un **borrador** de factura y una **propuesta** en `ai.agent_proposals`.
   - El archivo va al depósito privado `purchasing-documents` recién al crear el borrador, nunca antes.
   - La factura abierta (pantalla partida) muestra la foto a la izquierda y los datos a la derecha, con el chip «La leyó la IA» y «Revisar» en cada dato dudoso.
   - Al guardar se recalculan los totales en el servidor y la base rechaza la factura repetida (CUIT, tipo, letra, punto de venta y número).
   - Siempre se puede corregir o cargar todo a mano. Si la lectura falla, se sigue a mano.

### Qué modelo y cuánto cuesta (dato de Imanol)

- **Claude Sonnet 5.5** (`claude-sonnet-5-5`): unos US$0,02 por factura. 500 al mes son unos 10 USD y 1.000 son unos 20 USD.
- **Claude Haiku 5.5** (`claude-haiku-5-5`) cuesta unas 20 veces menos, pero una vez confundió el vencimiento del pago con el del CAE. Se cambia con la variable `LECTOR_MODELO`, sin tocar código, solo si la medición lo permite.
- Antes de prender en producción: **20 a 30 facturas** medidas con el comando `medir` y repetidas con Haiku. Se anota acá el acierto, el costo y el tiempo.

### Adónde viajan los datos

- Al servicio de la API de Anthropic, en **EE. UU.**. Con `LECTOR_REGION=us` se procesa solo en EE. UU. (cuesta un 10 % más).
- Por defecto, Anthropic no entrena con lo que llega por la API y lo borra a los 30 días, salvo obligación legal.
- **Facturas reales:** que el CUIT y los importes salgan del país lo tienen que consultar Soy y su contador o abogado. **Hasta entonces, la prueba es con facturas inventadas** (regla 1 de Soy, ADR-0081). Nunca van facturas reales a GitHub ni a staging.

### La cuenta y la clave

- La cuenta de la API (platform.claude.com) es **de Soy, a su nombre y con su tarjeta**, con pago por uso y **un límite de gasto mensual puesto**.
- La clave es una por ambiente (staging y producción distintas) y vive en los secretos de la función. **Nunca por el chat, el repositorio ni un archivo del repositorio.** Solo una persona la carga.
- Hay un **tope diario** de lecturas, **fijo en la base** (no se cambia con una variable): 40 por persona y 200 en total por día (hora de Argentina), y como máximo 2 lecturas en curso por persona. Lo cuenta la base, bajo candado, con la sesión de quien lee. Si se pasa, el lector responde que llegó al tope y se carga a mano. Cambiarlo requiere una migración.
- **Quién cierra la lectura:** solo la función de servidor, con la clave de servidor (`ai_finish_invoice_reading`, ejecutable solo por `service_role`). La propuesta guarda quién la pidió en `requested_by`, porque `created_by` queda nulo bajo la clave de servidor. Unir la propuesta a la factura y confirmarla solo puede hacerlo esa misma persona.

### Reglas de los agentes que se mantienen

- **Cuenta técnica propia** del agente, con permisos mínimos.
- **Cada corrida queda en `ai.agent_runs`:** modelo, quién la pidió, local, resultado, duración, tokens, costo y error corto. **Nunca el contenido de la factura.**
- **El agente escribe solo en `ai`.** Nunca en `audit`, `core` ni `purchasing`: lo oficial lo escribe la persona al confirmar, por el camino de siempre, con su motivo y su auditoría.
- **Un permiso nuevo**, `purchasing.read_invoice_with_ai`, lo tienen los mismos roles que cargan facturas. La base lo valida, no la pantalla.

### Aprender y medir

- Cada propuesta guarda qué campos corrigió la persona (`corrected_fields`). Con eso se calcula el **acierto por proveedor y por dato**.
- «Revisar menos» se habla recién con, por ejemplo, 95 % de acierto en 20 facturas seguidas.

## Lo que queda afuera

- **ARCA** (leer la constancia, validar el CUIT en el padrón, `ws_sr_constancia_inscripcion` y `WSCDC`): Imanol lo pasa cuando lo tenga. **No se desarrolla por cuenta propia.** El validador de CUIT del paquete solo mira el dígito verificador.
- **Remitos y constancias:** después de medir las facturas.

## Consecuencias

- `.claude/rules/agents.md` suma una excepción: el agente de facturas se adelanta como prueba, con este ADR. Los demás agentes siguen en la Fase 5.
- **Base:** se crean `ai.agent_runs`, `ai.agent_proposals` y el contador del tope diario, con RLS, auditoría y pgTAP, antes de cualquier pantalla.
- **Costo nuevo por documento:** se mide desde el primer día en `ai.agent_runs`.
- **Stack:** el modelo (el SDK `@anthropic-ai/sdk`, versión fija) es una tecnología nueva. Este ADR es su justificación por escrito y la aprobación de Joaco.
- **Las pruebas automáticas nunca llaman a la API de verdad:** usan un modelo de mentira. La medición con el modelo real la corre una persona con su clave.
