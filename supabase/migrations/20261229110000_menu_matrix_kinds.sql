-- Matriz de ingeniería de menú (Prompt 6, ADR-0080): los avisos nuevos. Van en su propia migración porque un valor
-- nuevo de un enum no se puede usar en la misma transacción en que se agrega.
alter type core.notification_kind add value 'menu_cover_margin_low';
alter type core.notification_kind add value 'menu_monthly_report';
