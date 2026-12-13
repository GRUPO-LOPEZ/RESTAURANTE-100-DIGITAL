-- «Vencen esta semana» del tablero de Compras contaba también las facturas ya vencidas, y no coincidía con la
-- pestaña «Por vencer» de Pagos (que las separa en «Vencidas»). Ahora cuenta solo lo que vence de hoy a 7 días.
-- Las vencidas siguen a la vista como alarma («pagos vencidos»). Revisión de staging de Soy, punto 1 del 2/12.
create or replace function purchasing.purchasing_dashboard(p_restaurant_id uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_places  uuid[];
  v_groups  uuid[];
  v_amounts boolean;
  v_month   date := date_trunc('month', recipes.today())::date;
  v_result  jsonb;
  v_all     jsonb;
  v_lists   boolean;
begin
  select array_agg(x) into v_places from core.permitted_restaurant_ids('purchasing.view_dashboard') x
   where p_restaurant_id is null or x = p_restaurant_id;
  if v_places is null then
    return null;
  end if;
  select array_agg(distinct r.group_id) into v_groups from org.restaurants r where r.id = any (v_places);
  -- Ve importes quien ve los pagos de todos esos locales (el chef ve el tablero sin importes).
  v_amounts := not exists (select 1 from unnest(v_places) x
                            where x not in (select core.permitted_restaurant_ids('purchasing.view_payments')));
  -- La lista vencida es de todo el grupo: solo para quien ve listas (el chef no).
  v_lists := exists (select 1 from core.visible_group_ids('purchasing.view_price_lists') g where g = any (v_groups));
  select coalesce(jsonb_agg(jsonb_build_object('kind', a.kind, 'severity', a.severity, 'title', a.title,
                                               'link', a.link, 'since', a.since)
                            order by case a.severity when 'bad' then 0 when 'warn' then 1 else 2 end, a.since), '[]')
    into v_all
    from reporting.v_purchasing_alerts a
   where (a.restaurant_id = any (v_places) or (a.restaurant_id is null and a.group_id = any (v_groups)))
     -- Quien no ve importes no recibe las alarmas de plata.
     and (v_amounts or a.kind not in ('payment_due', 'payment_overdue', 'cash_to_confirm'))
     and (v_lists or a.kind <> 'price_list_expired');
  select jsonb_build_object(
    'can_see_amounts', v_amounts,
    'alerts', coalesce((select jsonb_agg(t.e order by t.i)
                          from jsonb_array_elements(v_all) with ordinality as t (e, i) where t.i <= 20), '[]'::jsonb),
    'alert_count', jsonb_array_length(v_all),
    'alert_kinds', coalesce((select jsonb_object_agg(k.kind, k.n)
                               from (select e ->> 'kind' as kind, count(*) as n from jsonb_array_elements(v_all) e
                                      group by 1) k), '{}'::jsonb),
    'observed', (select count(*) from purchasing.invoices i
                  where i.deleted_at is null and i.status = 'observed' and i.restaurant_id = any (v_places)),
    'open_orders', (select count(*) from purchasing.purchase_orders o
                     where o.deleted_at is null and o.restaurant_id = any (v_places)
                       and o.status in ('pending_approval', 'sent', 'with_news', 'partially_received')),
    'expired_lists', (select count(*) from purchasing.price_lists l
                       where l.deleted_at is null and l.status = 'accepted' and l.group_id = any (v_groups)
                         and purchasing.price_list_expired_internal(l.id)),
    'due_week', (select count(*) from reporting.v_payment_schedule d
                  where d.restaurant_id = any (v_places) and d.due_on between recipes.today() and recipes.today() + 7),
    'due_week_amount', case when v_amounts then (
                  select coalesce(sum(d.balance_amount), 0) from reporting.v_payment_schedule d
                   where d.restaurant_id = any (v_places) and d.due_on between recipes.today() and recipes.today() + 7) end,
    'unmapped', (select count(*) from purchasing.unmapped_articles u
                  where u.deleted_at is null and u.status = 'pending' and u.group_id = any (v_groups)),
    'spend', case when v_amounts then coalesce((
      select jsonb_agg(jsonb_build_object('label', x.label, 'kind', x.kind, 'amount', x.amount)
                       order by x.sort, x.amount desc)
        from (select coalesce(s.category_name, 'Sin rubro') as label,
                     case when s.used_in_recipes then 'recipes' else 'other' end as kind, sum(s.spend_amount) as amount,
                     0 as sort
                from reporting.v_purchase_spend s
               where s.restaurant_id = any (v_places) and s.issued_on >= v_month and s.bucket = 'product'
               group by coalesce(s.category_name, 'Sin rubro'), s.used_in_recipes
              union all
              select case s.bucket when 'freight' then 'Fletes y servicios' when 'perception' then 'Percepciones'
                                   else 'Otros' end,
                     s.bucket, sum(s.spend_amount), 1
                from reporting.v_purchase_spend s
               where s.restaurant_id = any (v_places) and s.issued_on >= v_month and s.bucket <> 'product'
               group by s.bucket) x), '[]'::jsonb) end,
    -- Las 4 materias primas que más pesan en la compra de los últimos 90 días, con la variación de su costo (en % desde
    -- su primer precio del período), para ver cuánto subieron los insumos.
    'cost_history', case when v_amounts then coalesce((
      select jsonb_agg(jsonb_build_object('ingredient_id', t.ingredient_id, 'name', ing.name, 'points', (
               select jsonb_agg(jsonb_build_object('on', h.valid_from, 'change_pct', h.change_pct) order by h.valid_from)
                 from (select y.valid_from,
                              round(100 * (avg(y.unit_cost_amount)
                                           / nullif(first_value(avg(y.unit_cost_amount)) over (order by y.valid_from), 0)
                                           - 1), 1) as change_pct
                         from reporting.v_ingredient_cost_history y
                        where y.ingredient_id = t.ingredient_id and y.restaurant_id = any (v_places)
                          and y.valid_from >= recipes.today() - 90 and y.valid_from <= recipes.today()
                        group by y.valid_from) h)) order by t.amount desc)
        from (select s.ingredient_id, sum(s.spend_amount) as amount
                from reporting.v_purchase_spend s
               where s.restaurant_id = any (v_places) and s.issued_on >= recipes.today() - 90
                 and s.ingredient_id is not null
               group by s.ingredient_id order by sum(s.spend_amount) desc limit 4) t
        join catalog.ingredients ing on ing.id = t.ingredient_id), '[]'::jsonb) end,
    'next_payments', coalesce((
      select jsonb_agg(jsonb_build_object(
               'invoice_id', d.invoice_id, 'label', purchasing.invoice_label(d.invoice_class, d.point_of_sale, d.number),
               'supplier', coalesce(s.trade_name, s.name), 'due_on', d.due_on, 'due_state', d.due_state,
               'balance', case when v_amounts then d.balance_amount end) order by d.due_on)
        from (select * from reporting.v_payment_schedule d0 where d0.restaurant_id = any (v_places)
               order by d0.due_on limit 5) d
        join catalog.suppliers s on s.id = d.supplier_id), '[]'::jsonb)
  ) into v_result;
  return v_result;
end
$$;
