# Precios y Carta, paso 7: cartas con versiones y carta para imprimir (lista de cambios)

Resumen para Soy, en simple. El detalle técnico está en [ADR-0078](../decisiones/0078-cartas-versionadas-y-carta-para-imprimir.md).

## Qué cambia

Cada marca puede tener sus cartas: una para toda la marca o una propia de un local, por canal (salón, PedidosYa) y por horario (todo el día, mediodía, noche, menú ejecutivo).

Cada carta tiene versiones. Se arma un borrador, se manda a aprobar y Dirección General la aprueba. En ese momento queda publicada y se puede imprimir.

## Dónde está

Hay una pestaña nueva, **Cartas**, en **Precios y Carta**. La pregunta que responde es «¿Qué carta vale en cada local y canal?».

- **El listado:** a la izquierda, los estados (publicadas, en revisión, borradores, sin publicar) con su cantidad. A la derecha, cada carta con dónde vale, canal, horario, versión publicada y estado en palabras.
- **«+ Nueva carta»:** un modal corto. Se elige dónde vale, el canal y el horario; el nombre se propone solo. Los platos de la marca entran solos.
- **La ficha de la carta:**
  - **4 indicadores:**
    - cuántos platos tiene;
    - la contribución promedio;
    - el food cost promedio;
    - cuántos platos están en prueba.
  - **Platos:** la planilla del borrador. Se quita o agrega un plato, se cambia la sección (de una lista, con «+ Agregar sección»), el orden o la descripción, y se guarda con motivo. Con cambios sin guardar, «Mandar a aprobar» espera.
  - **Qué cambia:** los platos que entran, los que salen y los que cambian de precio, contra la versión publicada.
  - **Platos en prueba:** cuántos días les quedan.
  - **Versiones:** todas, con quién aprobó cada una.
- **Configuración:** una tarjeta nueva, **Horarios de carta**, para agregar o dar de baja horarios.
- **Aprobaciones:** la carta aparece con su versión, cuántos platos lleva y qué cambia. Al aprobarla queda publicada.

## Cómo funciona

1. El Director de Marca, el Controller o Dirección arman la carta y la mandan a aprobar.
2. La aprueba Dirección General. Nunca la aprueba quien la mandó ni quien armó o cambió el borrador: lo controla la base.
3. Al publicarla, **se congelan** el precio, el nombre, la descripción y los alérgenos de cada plato. Así, la carta impresa es siempre la aprobada.
4. Si después cambia un precio, la carta publicada no cambia sola. Aparece el aviso **«Hay precios nuevos: armá una versión nueva»**.
5. Una versión publicada no se toca: para cambiarla se arma una versión nueva. Al publicar la nueva, la anterior queda archivada, con su historia.
6. Si Dirección la rechaza, vuelve a borrador para corregirla.
7. Al publicarse, les llega un aviso a los gerentes de los locales donde vale.

## La carta para imprimir

El botón **Imprimir** de la ficha lleva a la carta para imprimir. Se guarda como PDF con «Imprimir / Guardar como PDF».

- Va por sección. Cada plato tiene su nombre de fantasía, la descripción, el precio con IVA, los alérgenos y «Sin TACC» si corresponde. En un combo, los alérgenos de todas sus partes.
- Si un plato tiene los alérgenos sin verificar, en el papel dice «Consultá los alérgenos con el personal». El aviso para el equipo sale en la pantalla, no en el papel.
- Al pie de cada hoja dice la carta, la versión, quién la aprobó y la fecha.
- Un borrador sale marcado **«BORRADOR: no publicar»**.
- Nunca lleva costos ni márgenes.

## Lo que todavía no hace

- **El impacto es sin ventas.** Es el promedio simple por plato y va marcado «Sin mix de ventas». Cuando lleguen las ventas de TapTapChef (paso 5B), se va a ponderar por lo que se vende.
- **Los platos en prueba** muestran los días que les quedan. Cuánto vendieron llega con las ventas.

## Quién hace qué

| Rol                       | Ve las cartas             | Arma y manda | Aprueba y publica |
| ------------------------- | ------------------------- | ------------ | ----------------- |
| Dirección General         | Todas                     | Sí           | Sí (no las suyas) |
| Director de Marca         | Las de su marca           | Sí           | No                |
| Controller                | Todas                     | Sí           | No                |
| Gerente                   | La de la marca y su local | No           | No                |
| Chef ejecutivo            | Las de su marca           | No           | No                |
| Compras y Auditor         | Todas, sin márgenes\*     | No           | No                |
| Cocinero y jefe de cocina | No                        | No           | No                |

\* El Auditor ve los márgenes; Compras, no.
