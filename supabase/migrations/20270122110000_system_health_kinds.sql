-- Prompt 5.2 de las mejoras del sistema (ADR-0093): el aviso nuevo de «Salud del sistema». Va en su propia migración:
-- Postgres no deja usar un valor nuevo de un enum en la misma transacción que lo agrega.
alter type core.notification_kind add value 'system_task_critical';
