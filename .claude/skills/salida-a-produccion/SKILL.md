---
name: salida-a-produccion
description: Recorre la lista única de docs/salida-a-produccion.md casilla por casilla, verifica cada una con un comando, una prueba o una evidencia (nunca de memoria) y NO deja avanzar a producción si falta una. Usala antes de crear el proyecto de producción, antes de cargar datos reales y antes de cada publicación a producción.
---

# Salida a producción

La lista está en `docs/salida-a-produccion.md`. Esta skill es el recorrido para comprobarla. **Una casilla sin evidencia está pendiente**, aunque alguien diga que ya se hizo.

## Reglas que no se rompen

- **Claude Code trabaja solo en desarrollo.** Nunca se conecta a staging ni a producción, no lee `.env*` y no ve claves (`.claude/rules/security.md`). Lo que vive allá lo comprueba Joaco y trae la evidencia.
- **No se tilda de memoria.** Cada casilla tiene su «Verifica:». Se corre eso, o se pide la prueba, y se pega el resultado.
- **No se debilita una verificación para que pase.** Si una casilla no se puede comprobar como está escrita, se dice y se cambia la lista en un PR aparte.
- **Si falta una casilla, se frena.** Se dice cuál, quién la hace y qué evidencia falta. No se «sigue igual» ni se «lo vemos después».

## Pasos

1. **Leer la lista entera** y contar: `[x]` hechas, `[ ]` pendientes, por sección.
2. **Revisar que esté al día:** buscar decisiones nuevas con «antes de producción», «pendiente» o «bloqueante» que no estén en la lista.
   - `rg -i "antes de producción|bloqueante para|pendiente.*producción" docs/decisiones docs/estado.md`
   - Lo que aparezca y no esté, se suma a la lista **antes** de seguir.
3. **Casillas que Claude puede comprobar en desarrollo** (las que dicen **C**): correr el «Verifica:». Por ejemplo, buscar con `rg` las acciones por etiqueta, mirar los encabezados con `curl -sI` contra `next start`, o correr la pgTAP o el Playwright que corresponde. Pegar el resultado.
4. **Casillas de staging, de cuentas o de planes** (**J** o **S**): pedir la evidencia con las palabras exactas del «Verifica:» (captura, salida de una corrida de Actions, una consulta de solo lectura). Si no llega, queda pendiente.
5. **Actualizar la lista:** tildar `[x]` solo con fecha y evidencia al lado (enlace a la corrida, a la captura o al PR).
6. **Veredicto**, en español simple, con dos listas cortas:
   - **Falta (frena):** cada casilla pendiente, con quién y qué evidencia.
   - **Hecha, con evidencia:** cuántas.

   Solo si «Falta» está **vacía** se dice «se puede avanzar». Si no, se dice «no se puede avanzar» y por qué.

## Antes de cada publicación a producción (después de la primera)

Repetir 3 y 4 solo para lo que cambia seguido: región, planes, claves (1.2), solicitudes pendientes (1.4), «Salud del sistema» (4.1), una prueba de restauración del mes (5.3) y el ataque controlado (2.8) si hubo migraciones nuevas.

## Resumen para Soy

Terminar con 3 renglones que se entiendan sin saber programar: cuántas casillas están hechas, cuáles faltan y qué necesita de Soy (planes, aprobaciones, cuentas).
