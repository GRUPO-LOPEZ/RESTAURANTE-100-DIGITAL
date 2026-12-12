# Medir la velocidad en staging (antes y después)

Para mostrarle a Soy, en segundos, cuánto mejoraron las pantallas con los Prompts 1 a 3 de las mejoras (menú en una consulta, esqueletos de carga y guardado por persona). Lleva unos 15 minutos.

## Qué se compara

- **Antes:** la publicación de Vercel del commit `32985b2`, la última de `main` antes del Prompt 1. Vercel guarda cada publicación con su propia dirección y no hace falta volver a publicarla.
- **Después:** la dirección de staging de hoy.

Las dos usan la misma base de staging. La versión de antes no usa la función nueva del Prompt 1, así que funciona igual.

## Pasos

1. **Buscar la dirección de antes.** En Vercel, en el proyecto de staging, entrá a «Deployments» y buscá el que dice `32985b2` (o «Merge pull request #141»). Copiá su dirección: termina en `.vercel.app`.
2. **Usuario de prueba de staging:** usá uno con acceso a Recetas, Materias primas, Costos, Proveedores, Facturas y Precios y Carta (por ejemplo, la superadmin de prueba). **La clave no se escribe en ningún archivo ni en el chat:** la vas a tipear vos en la ventana.
3. **Medir antes**, desde la carpeta del proyecto:
   ```
   node scripts/medir-navegacion.mjs https://<dirección-de-antes>.vercel.app antes
   ```
   Se abre una ventana. Entrá con el usuario y la doble verificación. Cuando aparezca «Hola, …», el script recorre solo las pantallas 3 veces y escribe la mediana de cada una.
4. **Medir después**, igual, con la dirección de staging:
   ```
   node scripts/medir-navegacion.mjs https://<dirección-de-staging> despues
   ```
5. **Elegir el mismo local en las dos.** El selector de arriba tiene que mostrar el mismo local en las dos mediciones (por ejemplo, Demo Pastas Centro). Si no, una muestra más datos que la otra.
6. **Pasar los resultados** a Claude o anotarlos en `docs/estado.md`, en «Mejoras del sistema». Para Soy va la diferencia por pantalla, en segundos.

## Qué mide

- **El tiempo** va desde el clic en el menú hasta que llegó todo lo que la pantalla pidió (medio segundo sin pedidos pendientes).
- **La red está frenada** a la de un local: 150 ms de ida y vuelta, 5 Mbps.
- **No cuenta las preguntas a la base:** eso solo se puede contar en local. El 2026-12-11 dio de 57-68 a 7-20 por pantalla.

Las dos mediciones conviene hacerlas una detrás de la otra, a la misma hora y con la misma conexión.
