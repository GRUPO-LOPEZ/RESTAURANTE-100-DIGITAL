-- Un valor nuevo de un tipo no se puede usar en la misma transacción que lo agrega: va solo.
set role audit_owner;
alter type audit.security_event_type add value 'kitchen_device_locked';
reset role;
