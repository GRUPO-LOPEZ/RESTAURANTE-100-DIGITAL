-- Los 4 indicadores de Facturas (boceto aprobado por Soy el 2026-12-09, regla 3 de Soy): para revisar (cargadas),
-- observadas, vencidas y lo que vence esta semana, con su cantidad e importe (el saldo). Del local elegido arriba o de
-- todos los que la sesión ve con purchasing.view_invoices.

create function purchasing.invoice_summary(p_restaurant_id uuid default null)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with places as (
    select x from core.permitted_restaurant_ids('purchasing.view_invoices') x
     where p_restaurant_id is null or x = p_restaurant_id),
  due as (
    select d.due_state, d.balance_amount from reporting.v_payment_schedule d
     where d.restaurant_id in (select x from places))
  select jsonb_build_object(
    'to_review', (select count(*) from purchasing.invoices i
                   where i.deleted_at is null and i.status = 'loaded' and i.restaurant_id in (select x from places)),
    'observed', (select count(*) from purchasing.invoices i
                  where i.deleted_at is null and i.status = 'observed' and i.restaurant_id in (select x from places)),
    'overdue_count', (select count(*) from due where due_state = 'bad'),
    'overdue_amount', (select coalesce(sum(balance_amount), 0) from due where due_state = 'bad'),
    'due_week_count', (select count(*) from due where due_state = 'warn'),
    'due_week_amount', (select coalesce(sum(balance_amount), 0) from due where due_state = 'warn'))
  where exists (select 1 from places)
$$;
comment on function purchasing.invoice_summary(uuid) is
  'Los 4 indicadores de Facturas: cuántas hay para revisar (cargadas) y observadas, y cuántas y por cuánto (saldo) están vencidas y vencen en 7 días. Del local pedido o de todos los que la sesión ve con purchasing.view_invoices; null si no ve ninguno.';
revoke execute on function purchasing.invoice_summary(uuid) from public, anon;
grant execute on function purchasing.invoice_summary(uuid) to authenticated;
