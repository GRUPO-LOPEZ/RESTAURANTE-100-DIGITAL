# ADR-0087: Lectura con IA de facturas, remitos y constancias de ARCA (prueba adelantada del agente de facturas)

- **Fecha:** 2026-12-09
- **Estado:** propuesto. Falta la charla con Imanol (modelo, costo por documento y adónde viajan los datos) y la aprobación de Joaco. **No se escribe código antes.**
- **Pedido:** C1 y P4 de `docs/prompts/2026-12-08-revision-staging-soy.md`.

## Contexto

- `.claude/rules/agents.md` deja los agentes para la Fase 5, cuando los datos que leen ya son confiables.
- Soy pide adelantar uno, **solo como prueba**: subir una factura en foto o PDF y que una IA complete los datos.
  - Lo mismo para los remitos de Recepción.
  - Lo mismo para la constancia de ARCA de una razón social o de un proveedor (P4, primera etapa).
- **Lo que hay hoy:**
  - la lectura de PDF de facturas y listas (A2 y A3, `pdfjs-dist`) solo saca el texto de los PDF que lo tienen;
  - con una foto o un PDF escaneado no lee nada;
  - el esquema `ai` existe, pero solo con `ai.integration_permissions` (estructura, sin uso).
- **La segunda etapa del P4** es validar con el padrón de ARCA que el CUIT esté activo. Necesita el certificado digital de ARCA. Se decide aparte, también con Imanol.

## Opciones

1. **Esperar a la Fase 5.** Es lo más seguro, pero Soy lo quiere probar ahora.
2. **Un OCR** (reconocimiento de texto) con reglas por proveedor. Es frágil con formatos nuevos, y Soy pidió explícitamente un modelo de IA, no un OCR.
3. **Un modelo de IA que lee la imagen o el PDF y devuelve los datos estructurados** (recomendada), con las reglas de los agentes intactas: la IA propone y la persona decide.

## Decisión propuesta: opción 3

### Cómo funciona

1. Se sube la foto o el PDF con el botón propio («Subir foto o PDF»). El archivo va a Storage, en un depósito privado.
2. **Una función de servidor** (Edge Function) manda el archivo al modelo. La clave del modelo vive solo ahí: nunca llega al navegador ni al repositorio.
3. **El modelo devuelve datos con un formato fijo:** emisor, CUIT, tipo y número, fecha, renglones, alícuotas y totales. Cada dato viene con su nivel de confianza.
4. **Pantalla partida (C2):** la foto a la izquierda y lo que leyó a la derecha.
   - Cada dato dudoso dice «Revisar», con palabra.
   - El sistema controla solo lo que se puede verificar: el dígito del CUIT y que los renglones sumen el total.
5. **Nada se guarda hasta que la persona confirma.**
   - Lo leído es una **propuesta** en `ai.agent_proposals`, con el valor leído, el corregido y la fuente (el archivo).
   - Confirmar crea la factura por el camino de siempre, con su motivo y su auditoría.
   - Siempre se puede corregir, aprobar o cargar todo a mano.

### Reglas de los agentes que se mantienen

- **Cuenta técnica propia** en `core.service_accounts`, con permisos mínimos.
- **Cada corrida queda en `ai.agent_runs`:** modelo y versión, quién la pidió, archivo, resultado, duración, tokens, costo y errores.
- **Escribe solo en `ai`.** Nunca en `audit`, `core` ni `purchasing`: lo oficial lo escribe la persona al confirmar.

### Aprender y medir

- **Cada corrección queda como ejemplo de ese proveedor.** Con eso, las próximas lecturas de ese proveedor llevan ejemplos.
- **Porcentaje de acierto por proveedor y por dato:** se calcula comparando lo leído con lo confirmado.
- **Revisar menos** se habla recién con, por ejemplo, 95 % de acierto en 20 facturas seguidas.
- **Modelo:** se arranca con uno capaz y se pasa a uno más barato cuando los números lo permitan. Lo deciden Joaco e Imanol con la medición.

### Datos reales

- La prueba arranca con **facturas inventadas** (regla 1 de Soy, ADR-0081).
- Las reales van **solo** a un depósito privado de producción, cuando el sistema se cierre con la revisión de seguridad completa.
- **Nunca** van a GitHub ni a staging.

## A confirmar con Imanol (con copia a Soy)

1. **Modelo:** cuál recomienda (el que usa en Pollo Cocido) y si lee fotos y PDF escaneados directamente.
2. **Costo:** cuánto sale por factura típica (una o dos páginas) y por constancia de ARCA.
3. **Adónde viajan los datos:**
   - en qué región se procesan;
   - si el proveedor del modelo guarda los archivos o los usa para entrenar;
   - qué acuerdo de datos hay.
4. **Cuenta y clave:**
   - a nombre de quién va la cuenta del modelo (todas las cuentas van a nombre de Soy);
   - con qué límite de gasto mensual;
   - en qué secretos de Supabase vive la clave (desarrollo, staging y producción, separadas).
5. **ARCA, segunda etapa:**
   - el certificado digital para consultar el padrón: quién lo tramita;
   - dónde se guarda (Vault);
   - qué servicio web de ARCA conviene usar.

## Consecuencias

- `.claude/rules/agents.md` suma una excepción: el agente de facturas se adelanta como prueba, con este ADR. Los demás agentes siguen en la Fase 5.
- **Base:** se crean `ai.agent_runs` y `ai.agent_proposals`, con RLS, auditoría y pgTAP, antes de cualquier pantalla.
- **Costo nuevo por documento:** se mide desde el primer día (`ai.agent_runs`) y se muestra en el panel de control.
- **Stack:** el modelo es una tecnología nueva. Este ADR es su justificación por escrito y necesita la aprobación de Joaco.
