---
name: prompt-para-joaco
description: Para la sesión de Luciano (Soy). Convierte un pedido suyo (una revisión, una mejora o un módulo) en prompts listos para que Joaco los ejecute, uno por PR. Lee el código, pregunta lo ambiguo, hace el boceto si hay pantalla, sube los prompts en una rama docs/prompts-<tema>, anota en docs/estado.md y deja el borrador del mail en Gmail, sin enviar.
---

# Prompts para Joaco

Soy decide **qué**. Joaco y Claude Code deciden **cómo** y lo construyen. Esta skill deja el pedido de Soy escrito para que Joaco no tenga que adivinar nada.

## 1. Entender antes de escribir

- Leer `docs/estado.md`, las reglas de `.claude/rules/` y el código y las migraciones de lo que se va a tocar. **Verificar, no suponer:** cada afirmación sobre el sistema (por ejemplo, «no hay carga en 78 pantallas» o «el menú hace 49 consultas») sale de mirar el código, con la ruta y la línea.
- Lo que no esté claro se le **pregunta a Soy**, de a una pregunta y con opciones. No se inventan reglas de negocio.
- Si algo va contra una regla (seguridad, diseño o tecnología nueva), se dice y se propone la alternativa.

## 2. Boceto, si hay pantalla

- Un boceto simple, que Soy apruebe antes de escribir los prompts.
- Tiene que cumplir los 15 criterios de Soy (`.claude/rules/design.md`). El checklist de entrega está en la skill `nueva-pantalla`.

## 3. Los prompts

- Van en un archivo: `docs/prompts/AAAA-MM-DD-<tema>.md`.
- **Arriba, las decisiones:** qué aprobó Soy y cuándo, y qué queda para Joaco (por ejemplo, una tecnología nueva siempre va en un ADR que aprueba Joaco).
- Una tabla con cada pedido y el prompt donde va.
- **Un prompt por PR**, en el orden en que conviene hacerlos. Cada uno con:
  - rama;
  - lo que hay hoy (con rutas);
  - qué hacer, en pasos;
  - pruebas;
  - riesgos.
- Al final, «Al terminar cada prompt»: la definición de terminado de `CLAUDE.md`, `docs/estado.md` actualizado y un resumen en simple de lo que se nota en la pantalla.

## 4. Subirlos

- Una rama `docs/prompts-<tema>` desde `main`, con un commit en español: `docs(prompts): <tema>`.
- Push y PR solo con los documentos. Nada de código.

## 5. Anotar

- En `docs/estado.md`, en «Dónde estamos»: el archivo, la rama, el orden recomendado y qué es urgente. Sin pasar de 200 líneas.

## 6. Avisar a Joaco

- Un **borrador** de mail en Gmail para Joaco, **sin enviar**: lo revisa y lo manda Soy.
- En simple:
  - qué se pidió;
  - cuántos prompts son y en qué orden;
  - qué tiene que averiguar o aprobar Joaco primero;
  - y que no frena lo que está haciendo.
