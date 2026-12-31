-- Cocina 2B: tipos nuevos. Van solos porque un valor de enum no se usa en la misma transacción que lo agrega.
alter type core.notification_kind add value 'kitchen_alert';
comment on type core.notification_kind is
  'Tipo de aviso. kitchen_alert: algo de la cocina necesita atención (temperatura, enfriado, checklist o lote).';

alter type production.alert_kind add value 'cooling';
alter type production.alert_kind add value 'overdue_reading';
alter type production.alert_kind add value 'incomplete_checklist';
alter type production.alert_kind add value 'batch_discarded';
alter type production.alert_kind add value 'pending_batches';
