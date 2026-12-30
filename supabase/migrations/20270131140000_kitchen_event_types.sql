-- Cocina y Producción (ADR-0101): los sucesos del PIN y de las tablets en el registro de seguridad.
-- Van solos: un valor nuevo de un enum no se puede usar en la misma transacción que lo crea.
set role audit_owner;
alter type audit.security_event_type add value 'kitchen_pin_set';
alter type audit.security_event_type add value 'kitchen_pin_cleared';
alter type audit.security_event_type add value 'kitchen_pin_failed';
alter type audit.security_event_type add value 'kitchen_pin_locked';
alter type audit.security_event_type add value 'kitchen_session_opened';
alter type audit.security_event_type add value 'kitchen_device_registered';
alter type audit.security_event_type add value 'kitchen_device_revoked';
reset role;
