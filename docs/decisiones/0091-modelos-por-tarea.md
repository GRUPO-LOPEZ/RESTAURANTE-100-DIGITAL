# ADR-0091: un modelo de Claude según la tarea

- **Fecha:** 2026-12-11
- **Estado:** aceptada (pedido de Soy, aprobado por Joaco)

## Contexto

Soy pidió usar los modelos de Claude según la tarea, para que el plan rinda: Opus para pensar y diseñar, Sonnet para construir, Haiku para lo automático y Fable 5.2 solo si algo se traba. Hasta ahora todo corría con el mismo modelo.

## Opciones

1. Cambiar de modelo a mano con `/model` en cada tarea: depende de acordarse.
2. **Modo `opusplan` y un modelo fijo por revisor (elegida):** Claude Code usa Opus en el modo plan y Sonnet al construir, sin pasos de más. Cada subagente declara su modelo.
3. Todo con Opus: lo más caro, y el uso se acaba a mitad de semana.

## Decisión

- `.claude/settings.json`: `"model": "opusplan"`. El modo plan ya se usa para todo lo que toca la base o más de un archivo (CLAUDE.md, método de trabajo), así que la arquitectura, los permisos y los costos se piensan con Opus y se construyen con Sonnet.
- Subagentes:

  | Subagente          | Modelo | Por qué                                                      |
  | ------------------ | ------ | ------------------------------------------------------------ |
  | `db-reviewer`      | Opus   | Cuida RLS, auditoría y migraciones: no se ahorra             |
  | `security-auditor` | Opus   | Ídem: permisos y secretos                                    |
  | `ui-reviewer`      | Sonnet | Revisión de pantallas contra reglas escritas                 |
  | `test-runner`      | Haiku  | Corre las pruebas y reporta el resultado literal, sin juzgar |

- **Fable 5.2:** a mano, con `/model`, cuando algo se traba y Opus no lo resuelve. No se activa solo.
- **Haiku para los agentes del sistema** (alertas, resúmenes, clasificación): se decide en la Fase 5, en el código de cada agente (`.claude/rules/agents.md`). No es parte de esta configuración.

## Consecuencias

- Joaco puede cambiar de modelo en cualquier momento con `/model`; la configuración es el punto de partida, no un límite.
- Si un revisor con un modelo más chico deja pasar hallazgos, se sube su modelo y se anota acá.
