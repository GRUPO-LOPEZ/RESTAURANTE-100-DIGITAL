-- Los 4 indicadores de Pagos (boceto aprobado por Soy el 2026-12-09, regla 3 de Soy): lo vencido, lo que vence en 7 días,
-- el efectivo para confirmar y lo pagado en el mes, con su cantidad e importe. Del local elegido arriba o de todos los
-- que la sesión ve con purchasing.view_payments.

create function purchasing.payment_summary(p_restaurant_id uuid default null)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with places as (
    select x from core.permitted_restaurant_ids('purchasing.view_payments') x
     where p_restaurant_id is null or x = p_restaurant_id),
  due as (
    select d.due_state, d.balance_amount from reporting.v_payment_schedule d
     where d.restaurant_id in (select x from places)),
  pay as (
    select p.status, p.paid_on, p.payment_amount from purchasing.payments p
     where p.deleted_at is null and p.restaurant_id in (select x from places))
  select jsonb_build_object(
    'overdue_count', (select count(*) from due where due_state = 'bad'),
    'overdue_amount', (select coalesce(sum(balance_amount), 0) from due where due_state = 'bad'),
    'due_week_count', (select count(*) from due where due_state = 'warn'),
    'due_week_amount', (select coalesce(sum(balance_amount), 0) from due where due_state = 'warn'),
    'cash_count', (select count(*) from pay where status = 'to_confirm'),
    'cash_amount', (select coalesce(sum(payment_amount), 0) from pay where status = 'to_confirm'),
    'month_count', (select count(*) from pay
                     where status = 'registered' and paid_on >= date_trunc('month', recipes.today())::date),
    'month_amount', (select coalesce(sum(payment_amount), 0) from pay
                      where status = 'registered' and paid_on >= date_trunc('month', recipes.today())::date))
  where exists (select 1 from places)
$$;
comment on function purchasing.payment_summary(uuid) is
  'Los 4 indicadores de Pagos: cuántas facturas y por cuánto (saldo) están vencidas o vencen en 7 días, el efectivo por confirmar y lo pagado en el mes. Del local pedido o de todos los que la sesión ve con purchasing.view_payments; null si no ve ninguno.';
revoke execute on function purchasing.payment_summary(uuid) from public, anon;
grant execute on function purchasing.payment_summary(uuid) to authenticated;
