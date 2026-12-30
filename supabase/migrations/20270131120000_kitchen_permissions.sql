-- Cocina y Producción, etapa C1 (ADR-0100): permisos, módulo de la matriz y los dos roles nuevos.

do $$
begin
  perform core.set_change_context('Permisos y roles de Cocina y Producción (ADR-0100)', 'maintenance');

  insert into core.permission_modules (code, name, sort_order) values ('production', 'Cocina', 200);

  insert into core.permissions (code, module, action, name, sort_order, description, is_sensitive) values
    ('production.view', 'production', 'view', 'Ver el historial de cocina', 10,
     'Ver los registros de seguridad de la cocina y cómo está armada: partidas, turnos y temperaturas.', false),
    ('production.record', 'production', 'record', 'Cargar registros de cocina', 20,
     'Cargar checklists, temperaturas y enfriados de las partidas del local.', false),
    ('production.print_labels', 'production', 'print_labels', 'Imprimir etiquetas de lote', 30,
     'Terminar un lote imprimiendo su etiqueta.', false),
    ('production.resolve_alerts', 'production', 'resolve_alerts', 'Resolver alertas de cocina', 40,
     'Ver y resolver las alertas y los pendientes del local.', false),
    ('production.toggle_items', 'production', 'toggle_items', 'Apagar ítems de un checklist', 50,
     'Prender o apagar ítems de los checklists del local, sin cambiar las plantillas.', false),
    ('production.manage_templates', 'production', 'manage_templates', 'Editar las plantillas de checklist', 60,
     'Crear versiones nuevas de las plantillas de checklist.', true),
    ('production.manage_settings', 'production', 'manage_settings', 'Cambiar las temperaturas de control', 70,
     'Cambiar los límites de temperatura y de enfriado de un local.', true),
    ('production.manage_kitchen', 'production', 'manage_kitchen', 'Armar la cocina del local', 80,
     'Habilitar partidas y cargar los turnos del local.', false),
    ('production.manage_devices', 'production', 'manage_devices', 'Administrar tablets y PIN de cocina', 90,
     'Registrar y dar de baja las tablets del local, y borrar el PIN de una persona para que elija otro.', true);

  insert into core.roles (code, name, description, level, requires_mfa, is_system) values
    ('data_entry', 'Usuario de carga',
     'Puede: cargar checklists, temperaturas y enfriados e imprimir etiquetas de su local. No puede: ver historial, recetas ni costos.',
     11, false, true),
    ('process_auditor', 'Auditor de procesos',
     'Puede: leer los registros de seguridad de la cocina. No puede: crear, editar ni aprobar. Puede ser una persona externa.',
     12, false, true);

  insert into core.role_permissions (role_id, permission_id)
  select r.id, p.id
    from (values
      ('data_entry', 'org.view'), ('data_entry', 'production.record'), ('data_entry', 'production.print_labels'),
      ('process_auditor', 'org.view'), ('process_auditor', 'production.view'),

      ('cook', 'production.record'), ('cook', 'production.print_labels'),

      ('head_chef', 'production.view'), ('head_chef', 'production.record'), ('head_chef', 'production.print_labels'),
      ('head_chef', 'production.resolve_alerts'), ('head_chef', 'production.toggle_items'),
      ('head_chef', 'production.manage_devices'),

      ('executive_chef', 'production.view'), ('executive_chef', 'production.record'),
      ('executive_chef', 'production.print_labels'), ('executive_chef', 'production.resolve_alerts'),
      ('executive_chef', 'production.toggle_items'), ('executive_chef', 'production.manage_templates'),
      ('executive_chef', 'production.manage_settings'), ('executive_chef', 'production.manage_kitchen'),
      ('executive_chef', 'production.manage_devices'),

      -- Nadie puede dar un rol con permisos que no tiene: el Gerente tiene todo lo del Jefe de Cocina y el Director de
      -- Marca todo lo del Chef, para poder dar esos roles (decisión de Joaco del 2026-12-28, ADR-0100).
      ('restaurant_manager', 'production.view'), ('restaurant_manager', 'production.record'),
      ('restaurant_manager', 'production.print_labels'), ('restaurant_manager', 'production.resolve_alerts'),
      ('restaurant_manager', 'production.toggle_items'), ('restaurant_manager', 'production.manage_kitchen'),
      ('restaurant_manager', 'production.manage_devices'),

      ('general_management', 'production.view'),

      ('brand_director', 'production.view'),
      ('brand_director', 'production.record'),
      ('brand_director', 'production.print_labels'),
      ('brand_director', 'production.resolve_alerts'),
      ('brand_director', 'production.toggle_items'),
      ('brand_director', 'production.manage_templates'),
      ('brand_director', 'production.manage_settings'),
      ('brand_director', 'production.manage_kitchen'),
      ('brand_director', 'production.manage_devices'),

      ('superadmin', 'production.view'), ('superadmin', 'production.record'), ('superadmin', 'production.print_labels'),
      ('superadmin', 'production.resolve_alerts'), ('superadmin', 'production.toggle_items'),
      ('superadmin', 'production.manage_templates'), ('superadmin', 'production.manage_settings'),
      ('superadmin', 'production.manage_kitchen'), ('superadmin', 'production.manage_devices')
    ) as v (role_code, permission_code)
    join core.roles r on r.code = v.role_code and r.deleted_at is null
    join core.permissions p on p.code = v.permission_code and p.deleted_at is null;
end
$$;
