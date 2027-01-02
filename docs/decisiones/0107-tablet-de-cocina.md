# 0107 · La tablet de cocina sin sesión de la app

- **Fecha:** 2027-01-02
- **Opciones:** (a) una sesión de la app por persona; (b) una sesión compartida de la tablet; (c) sin sesión, con llave de tablet y PIN, y todo a través de una función de servidor.
- **Decisión:** (c), como fija el ADR-0101. La app guarda las dos llaves en cookies `httpOnly` y `SameSite=Strict` limitadas a `/cocina`.
- **Motivo:** la carga en cocina nunca usa un token de una cuenta; si se pierde, se da de baja y no queda nada abierto.
- **Consecuencias:** cada toque pasa por la app y por la función. Registrar una tablet sí pide sesión y respeta el bloqueo por inactividad.
- **Días por turno:** se guardan en el turno (`weekdays`) para que un local cerrado no reciba avisos (decisión de Joaco).
