# Cocina y Producción · 3A: la tablet

**En simple:** la cocinera entra en la tablet con su PIN, completa el checklist, toma temperaturas, enfría y etiqueta.

## Pantallas

| Dónde               | Qué hace                                                                                                            |
| ------------------- | ------------------------------------------------------------------------------------------------------------------- |
| `/cocina/registrar` | Con la cuenta de quien administra tablets: local, partida y nombre. Al terminar cierra su sesión                    |
| `/cocina`           | «¿Quién está cargando?», inicio de la partida, checklist, temperatura, preparaciones, enfriado, etiqueta y descarte |

A los 15 minutos sin tocar vuelve a «¿Quién está cargando?». Sin conexión muestra un cartel rojo y no guarda nada.

## Cómo se protege

- `/cocina` es la única pantalla sin sesión. La llave de la tablet y la de la persona van en cookies que el navegador no puede leer.
- La app llama a la función `kitchen` con la clave pública. La función solo acepta listas cerradas de lecturas y cargas.
- `production.kitchen_view` y `production.kitchen_record` solo las ejecuta la función de servidor. No devuelven costos ni fórmulas.

## Días por turno

Cada turno marca sus días (L M M J V S D; de entrada, los 7). Un día que no se trabaja no muestra checklists ni genera avisos.

## Pendiente

- **A preguntar:** la tablet ofrece toda preparación publicada del grupo, la marca o el local, aunque no esté asignada al local.
- El cierre de un turno que termina entre las 23 y la medianoche deja de verse en la tablet a las 00:00.
- Si alguien entra con su cuenta en una tablet registrada y no sale, la cuenta queda abierta detrás de `/cocina` hasta el bloqueo de las 8 horas.
- La impresora de 62 mm se prueba con el equipo real.
- Corregir una temperatura ya guardada desde la tablet (la base lo permite; falta el botón).
