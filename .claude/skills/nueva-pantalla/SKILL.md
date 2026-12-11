---
name: nueva-pantalla
description: Lista de control antes de entregar cualquier pantalla de Grupo LF, nueva o cambiada (los 15 criterios de Soy, las 4 resoluciones sin scroll, quien edita y quien solo lee, listas llenas, celular y capturas). Usala antes de abrir un PR que toque app/ o components/. De acá salen la mayoría de las correcciones de Soy.
---

# Antes de entregar una pantalla

Las reglas están en `.claude/rules/design.md`. Esta skill es el recorrido para comprobarlas **en la pantalla real**, no en el código. Si algo no se cumple, se corrige antes del PR. Si no se puede, se avisa en el PR y a Joaco.

## 1. Los 15 criterios de Soy

Para cada uno, «cumple» o «no aplica, porque …». Nunca «no sé».

1. Una pantalla por tarea, sin scroll de página. Lo que crece se desplaza dentro de su tarjeta.
2. Sin subpantallas ni pasos intermedios. El local sale del selector de arriba.
3. Las altas, en un modal corto (3 a 5 datos) que crea el borrador. Nunca se carga dos veces el mismo dato.
4. Paneles laterales y modales sin scroll, de 1024 px los que tienen datos.
5. Encabezado en una línea: «← Volver», nombre, lo que lo define, estado con palabra y acciones en fila.
6. Fichas: 4 indicadores, tarjetas en columnas que se editan donde se ven, y barra fija con contador, motivo, Descartar y Guardar cambios.
7. Listados: panel fijo de 250 px a la izquierda y la tabla con su propio scroll.
8. Planillas: celdas angostas para números y unidades, 8 renglones que crecen solos y «+ Agregar».
9. Hasta 5 opciones en botones; más, en un desplegable. Lo que se repite sale de una lista del catálogo.
10. Códigos automáticos y correlativos, que no cambian nunca.
11. Lo que el sistema ya sabe se completa solo (el local, la fecha, la alícuota, el CUIT).
12. Todo en español, también los controles del navegador: fechas dd/mm/aaaa y «Subir foto o PDF».
13. Los nombres importantes no se cortan con «…».
14. Lo que se imprime o se comparte lleva la versión y quién la aprobó.
15. Mismo lugar, mismo nombre: «+ Nuevo …» arriba a la derecha, «Guardar cambios» abajo a la derecha y «Ver los N» al pie.

Además:

- **Métricas confiables:** sin datos nunca hay verde, y lo que falta se muestra como «—» con el motivo. El color sale de `thresholdState`.
- **Carga:** el `Suspense` principal usa `<Loading kind="…" />` con la forma de la pantalla.

## 2. Medir en la pantalla real

- Levantar con `next start` (`next dev` no hidrata desde 127.0.0.1), con datos de una **corrida completa** (los números del seed solo no alcanzan) y **listas llenas** (por ejemplo, 5 productos o 15 rubros).
- **Cuatro resoluciones:** 1440 × 900, 1600 × 900, 1715 × 843 y 1920 × 1080.
  - Sin scroll de página: `noPageScroll` de `tests/e2e/helpers.ts`.
  - Dejar unos 20 px de margen, porque Linux (GitHub Actions) mide entre 8 y 10 px más.
- **Dos roles:** uno que edita y uno que solo lee. La pantalla de lectura no puede ser más alta que la de edición.
- **Celular (Pixel 7):** de consulta, con scroll permitido, controles de 44 px y tablas convertidas en tarjetas.
- **Teclado:** se recorre todo con Tab, con el foco visible.
- **axe:** en verde.

## 3. Pruebas

- Playwright con las 4 resoluciones (`DESK_SIZES`) y el celular, con un rol que edita y uno que solo lee.
- Si la pantalla depende de la fecha (`recipes.today() - N`), probar qué pasa en los bordes del mes.

## 4. Capturas

- En `docs/capturas/<tema>/`, nombradas `<pantalla>-<ancho>x<alto>-<rol>.png` y `<pantalla>-celular-<rol>.png`.
- Van en el PR, para que Soy vea lo mismo que se probó.

## 5. Cierre

- Pedir la revisión del subagente **`ui-reviewer`**. Los graves y los medios se corrigen; los menores se corrigen o se anotan en `docs/estado.md`.
- En el PR, contar en simple qué se va a notar en la pantalla.
