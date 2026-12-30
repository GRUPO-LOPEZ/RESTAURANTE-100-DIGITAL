# Cocina y Producción, Prompt 1: la base

Decisiones: ADR-0100 a 0103. Plan: [cocina-plan](../fases/cocina-plan.md). Las pantallas de la tablet son del Prompt 3.

## En simple

Cada local dice qué partidas y turnos tiene, el Chef carga las temperaturas, las preparaciones tienen vida útil y cada persona que carga en la cocina elige su PIN.

## Pantallas

- **Panel de control → Cocina:** temperaturas por local. Cada valor queda «A validar» hasta confirmarlo con el bromatólogo.
- **Ficha del local → botón «Cocina»:** partidas, turnos, tablets registradas (dar de baja) y quién tiene PIN (borrarlo).
- **Ficha de receta → «Editar datos»:** vida útil y tipo de alimento, solo en preparaciones.
- **Mi cuenta → PIN de cocina:** 4 números, para quien puede cargar.

## Permisos (módulo «Cocina» en la matriz)

| Permiso                               | Quién                                                                            |
| ------------------------------------- | -------------------------------------------------------------------------------- |
| `production.view`                     | Jefe de Cocina, Chef, Gerente, Director de Marca, Auditor de procesos, Dirección |
| `record`, `print_labels`              | Usuario de carga, Cocinero, Jefe de Cocina, Chef, Gerente, Director de Marca     |
| `resolve_alerts`, `toggle_items`      | Jefe de Cocina, Chef, Gerente, Director de Marca                                 |
| `manage_templates`, `manage_settings` | Chef, Director de Marca                                                          |
| `manage_kitchen`                      | Chef, Gerente, Director de Marca                                                 |
| `manage_devices`                      | Jefe de Cocina, Chef, Gerente, Director de Marca                                 |

Dos roles nuevos: Usuario de carga (`data_entry`) y Auditor de procesos (`process_auditor`).

## Base

Esquema `production`: `restaurant_stations`, `restaurant_shifts`, `safety_defaults`, `safety_settings`, `devices`, `user_pins` y `device_sessions`. Las tres últimas no se leen desde la app: solo por funciones. En `recipes.recipe_versions`: `shelf_life_hours` y `food_safety_category`. Funciones de servidor: `kitchen` y `kitchen-pin`.

## Para publicar

- Cargar `PIN_PEPPER` en el ambiente (nunca por el chat ni en el repositorio).
- En staging, volver a correr `test-superadmin.sql` para que el superadministrador de prueba vea el módulo.

## Queda abierto

- El Jefe de Cocina puede administrar tablets, pero no entra a la ficha del local: lo hará desde la tablet (Prompt 3).

## Ajustes de la revisión

- **PIN:** pide la contraseña para elegirlo; el bloqueo crece (10 minutos, 1 hora, 24 horas).
- **Temperaturas:** cambiar un límite lo vuelve a dejar «A validar».
- **Aprobar una receta:** si cambió la vida útil o el tipo de alimento, quien aprueba ve el antes y el después.
- **Día de cocina:** el corte no pasa del comienzo del turno siguiente.
- **Menú:** quien ve la cocina sin entrar al Panel (Jefe de Cocina, Auditor de procesos) tiene el enlace «Temperaturas».
