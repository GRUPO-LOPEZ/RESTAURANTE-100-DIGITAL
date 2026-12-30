-- «Ver el historial de cocina» se confundía en la matriz con «Ver el historial», el de auditoría.
update core.permissions set name = 'Ver los registros de cocina' where code = 'production.view' and deleted_at is null;
