-- C3 (revisión de staging de Soy): cuánto aumentó cada artículo de una lista contra la lista del mismo proveedor que
-- estaba vigente un mes antes y un año antes de la vigencia de esta. Sin lista de referencia o sin el artículo en ella,
-- el valor queda vacío («Sin datos»), nunca 0 %. Solo lectura: no hay tabla nueva ni auditoría.

create function purchasing.price_list_trends(p_price_list_id uuid)
returns table (purchase_product_id uuid, net_price numeric, month_ref_price numeric, monthly_pct numeric,
               year_ref_price numeric, yearly_pct numeric)
language sql
stable
security definer
set search_path = ''
as $$
  with l as (
    select pl.id, pl.supplier_id, pl.valid_from
      from purchasing.price_lists pl
     where pl.id = p_price_list_id and pl.deleted_at is null
       and pl.group_id in (select core.visible_group_ids('purchasing.view_price_lists'))),
  -- La lista vigente en una fecha: la aceptada o reemplazada más nueva con vigencia hasta esa fecha.
  refs as (
    select (select p.id from purchasing.price_lists p
             where p.supplier_id = l.supplier_id and p.deleted_at is null and p.id <> l.id
               and p.status in ('accepted', 'replaced') and p.valid_from <= (l.valid_from - interval '1 month')::date
             order by p.valid_from desc, p.created_at desc limit 1) as month_id,
           (select p.id from purchasing.price_lists p
             where p.supplier_id = l.supplier_id and p.deleted_at is null and p.id <> l.id
               and p.status in ('accepted', 'replaced') and p.valid_from <= (l.valid_from - interval '1 year')::date
             order by p.valid_from desc, p.created_at desc limit 1) as year_id,
           l.id
      from l),
  -- Un artículo repetido en la lista: vale su primer renglón, igual que en la lista de referencia.
  items as (
    select distinct on (i.purchase_product_id) i.purchase_product_id,
           purchasing.net_list_price(i.list_price, i.bonus1_pct, i.bonus2_pct, i.bonus_per_unit_amount) as net,
           r.month_id, r.year_id
      from refs r
      join purchasing.price_list_items i on i.price_list_id = r.id and i.deleted_at is null
     where i.purchase_product_id is not null
     order by i.purchase_product_id, i.line_order),
  priced as (
    select it.purchase_product_id, it.net,
           (select purchasing.net_list_price(x.list_price, x.bonus1_pct, x.bonus2_pct, x.bonus_per_unit_amount)
              from purchasing.price_list_items x
             where x.price_list_id = it.month_id and x.purchase_product_id = it.purchase_product_id
               and x.deleted_at is null order by x.line_order limit 1) as m,
           (select purchasing.net_list_price(x.list_price, x.bonus1_pct, x.bonus2_pct, x.bonus_per_unit_amount)
              from purchasing.price_list_items x
             where x.price_list_id = it.year_id and x.purchase_product_id = it.purchase_product_id
               and x.deleted_at is null order by x.line_order limit 1) as y
      from items it)
  -- Como price_line_check: sin referencia positiva no hay porcentaje.
  select p.purchase_product_id, p.net, p.m, case when p.m > 0 then round(100 * (p.net / p.m - 1), 2) end,
         p.y, case when p.y > 0 then round(100 * (p.net / p.y - 1), 2) end
    from priced p
$$;
comment on function purchasing.price_list_trends(uuid) is
  'Por artículo de la lista: su neto, el de la lista del proveedor vigente un mes antes y un año antes (aceptada o reemplazada) y la variación en % sobre el neto (después de bonificaciones). Un mes antes del 31/03 es el 28/02. Vacío si no hay referencia positiva. Solo si la sesión ve las listas del grupo.';
revoke execute on function purchasing.price_list_trends(uuid) from public, anon;
grant execute on function purchasing.price_list_trends(uuid) to authenticated;
