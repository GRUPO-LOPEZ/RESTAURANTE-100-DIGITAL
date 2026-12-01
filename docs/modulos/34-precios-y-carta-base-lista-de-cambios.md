# Precios y Carta, paso 1: la base y el motor (lista de cambios)

Resumen para Soy, en simple. Detalle técnico en [ADR-0074](../decisiones/0074-base-de-carta-y-motor-de-margenes.md).

Este paso no tiene pantallas: es lo que va a leer la pantalla de Platos (paso 2). Ya quedó probado con números.

## Qué ya sabe hacer el sistema

- **Plato de carta:** cada receta de tipo plato puede ser un plato de carta de una marca, con su **nombre de fantasía** (el de la carta y TapTapChef) y su **descripción**.
  - El código es automático, por ejemplo CAR-PAS-001.
  - Entra «en prueba», con su período de gracia.
  - Los alérgenos y la foto salen de la receta: no se cargan dos veces.
- **Precio de carta:** lo fija la marca, y un local puede tener el suyo.
  - **Lo proponen** el Director de Marca o el Controller. El Gerente solo puede proponer el de su local.
  - **Lo aprueba Dirección General**, nunca quien lo propuso. Se aprueba todo junto o de a uno.
  - **Cuando se aprueba**, el sistema guarda cuánto costaba el plato en cada local en ese momento, para avisar después si el costo se escapó.
  - **Un precio con fecha futura** no vale antes de su fecha.
- **Cuánto deja cada plato:**
  - **en cada local y canal**: el precio neto, los costos del canal (IIBB, comisiones, packaging), la contribución y el food cost;
  - **cuánto subió el costo** desde que se fijó el precio;
  - **el precio sugerido**: por food cost, por contribución mínima o para recuperar el margen, redondeado hacia arriba. Si la política pide más que el precio máximo, lo avisa y no elige solo.
- **Sin dato, no hay número:**
  - si la receta tiene el costo incompleto, el plato no muestra margen y dice por qué;
  - si faltan el IIBB y las comisiones del canal, muestra lo que puede (food cost) y dice qué falta;
  - si el rubro no tiene política, dice «Sin política: cargala en Configuración».
- **Local monotributo:** el precio de carta es lo que se cobra, sin IVA que restar, y el costo va con IVA.
- **Quién ve qué:**
  - Dirección, el Director de Marca, el Controller, el Gerente (su local), el Chef y el Auditor ven los márgenes;
  - Compras ve la carta y los precios, sin costos;
  - el Cocinero no ve el módulo.

## Lo que falta cargar (en la pestaña Configuración, paso 2)

- Los canales de cada local y sus condiciones (IIBB, comisiones y packaging).
- Las políticas por rubro (food cost objetivo y máximo, contribución mínima) y el redondeo.
- Los datos de cada local por mes (costos fijos, cubiertos esperados y utilidad objetivo).

Hasta que estén cargados, el sistema no inventa valores.
