-- Regla 2 de Soy (ADR-0082), segunda parte: las alarmas que pasaron a rojas avisan en la campana, así que el aviso
-- inmediato tiene que pedir lo mismo que la bandeja y el mail de las 8:00.
--
-- 1. menu.notify_new_red y el aviso de menu.set_alert_status: las alarmas que salen de las ventas (por ejemplo, la
--    fuga por descuentos, que ahora es roja) llegan solo a quien tiene sales.view en el local, como la política
--    alerts_select, menu.alerts_list y el mail diario (ADR-0080). Antes la fuga era amarilla y nunca disparaba la
--    campana; ahora sí, y sin este filtro le mostraba precios cobrados y unidades vendidas a quien no ve ventas.
-- 2. menu.critical_alert_count: cuántas alarmas rojas abiertas de la carta ve la sesión en un local, para «Requiere
--    atención» del Inicio. Es security invoker: cuenta sobre menu.alerts con su RLS (márgenes, costos y ventas), sin
--    traer la lista entera.

create or replace function menu.notify_new_red(p_alert_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  a  menu.alerts;
  r  org.restaurants;
  u  uuid;
begin
  select * into a from menu.alerts where id = p_alert_id;
  select * into r from org.restaurants where id = a.restaurant_id;
  for u in select x.id from menu.alert_recipients(a.restaurant_id, menu.alert_audience(a.kind)) x(id)
            where not menu.alert_needs_sales(a.kind)
               or core.user_has_permission_for_scope(x.id, 'sales.view', 'restaurant', r.group_id, r.brand_id, r.id)
  loop
    if (select count(*) from core.notifications n
         where n.recipient_user_id = u and n.kind = 'menu_alert' and n.created_at = now()) < 5 then
      insert into core.notifications (recipient_user_id, group_id, kind, title, body, link)
      select u, a.group_id, 'menu_alert',
             left(format('%s: %s', menu.alert_kind_label(a.kind), i.display_name), 200),
             left(format('%s. %s', r.name, a.summary), 500),
             format('/precios-y-carta/alarmas?local=%s', a.restaurant_id)
        from menu.menu_items i
       where i.id = a.menu_item_id;
    end if;
  end loop;
end
$$;
comment on function menu.notify_new_red(uuid) is
  'Interna: avisa en la campana una alarma roja nueva (o que pasó a roja) a quien actúa, hasta 5 por persona en cada control (el resto queda en la bandeja y en el mail de las 8:00). Las que salen de las ventas, solo a quien tiene sales.view en el local (ADR-0080).';
revoke execute on function menu.notify_new_red(uuid) from public;

create or replace function menu.set_alert_status(p_alert_id uuid, p_status menu.alert_status, p_reason text,
                                      p_snoozed_until timestamptz default null, p_assignee_id uuid default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  a     menu.alerts;
  r     org.restaurants;
  v_me  uuid := core.current_actor_id();
begin
  select * into a from menu.alerts where id = p_alert_id and deleted_at is null for update;
  if a.id is null then
    raise exception 'La alarma no existe.' using errcode = 'P0002';
  end if;
  if not core.has_permission('menu.manage_alerts', a.restaurant_id) or not menu.can_see_margins(a.restaurant_id) then
    return core.deny('menu.set_alert_status', 'No tenés permiso para gestionar las alarmas de este local.', null,
                     jsonb_build_object('alert_id', a.id), a.group_id, a.brand_id, a.restaurant_id);
  end if;
  if p_reason is null or length(btrim(p_reason)) < 3 then
    raise exception 'Escribí el motivo.' using errcode = '22023';
  end if;
  if a.status = 'resolved' then
    raise exception 'La alarma ya está resuelta.' using errcode = '22023';
  end if;
  if p_status = 'open' then
    raise exception 'Una alarma se abre sola: se puede reconocer, asignar, posponer o cerrar.' using errcode = '22023';
  end if;
  if p_status = 'snoozed' and (p_snoozed_until is null or p_snoozed_until <= now()
                               or p_snoozed_until > now() + interval '90 days') then
    raise exception 'Elegí hasta cuándo posponerla (hasta 90 días).' using errcode = '22023';
  end if;
  if p_status = 'assigned' then
    select * into r from org.restaurants where id = a.restaurant_id;
    -- Quien la recibe tiene que poder gestionarla y verla (márgenes y costos en el local).
    if p_assignee_id is null
       or not core.user_has_permission_for_scope(p_assignee_id, 'menu.manage_alerts', 'restaurant', r.group_id,
                                                 r.brand_id, r.id)
       or not core.user_has_permission_for_scope(p_assignee_id, 'menu.view_margins', 'restaurant', r.group_id,
                                                 r.brand_id, r.id)
       or not core.user_has_permission_for_scope(p_assignee_id, 'recipes.view_costs', 'restaurant', r.group_id,
                                                 r.brand_id, r.id) then
      raise exception 'Elegí a alguien que gestione las alarmas de este local.' using errcode = '22023';
    end if;
  end if;
  perform core.set_change_context(btrim(p_reason), 'manual');
  update menu.alerts
     set status = p_status,
         assignee_id = case when p_status = 'assigned' then p_assignee_id else assignee_id end,
         snoozed_until = case when p_status = 'snoozed' then p_snoozed_until end,
         resolved_at = case when p_status = 'resolved' then now() end,
         resolution = case when p_status = 'resolved' then 'manual' end,
         status_reason = left(btrim(p_reason), 300)
   where id = a.id;
  insert into menu.alert_events (group_id, alert_id, status, severity, observed_margin_value, reason)
  values (a.group_id, a.id, p_status, a.severity, a.observed_margin_value, left(btrim(p_reason), 300));
  -- Decisión de Joaco (2026-12-02): si la pospone o la cierra alguien que no es de quien actúa en ese tipo (por
  -- ejemplo, el Gerente una de Dirección), a quienes actúan les llega a la campana, con el motivo: no frena a nadie y
  -- nadie se entera tarde.
  if p_status in ('snoozed', 'resolved')
     and not exists (select 1 from menu.alert_recipients(a.restaurant_id, menu.alert_audience(a.kind)) x(id)
                      where x.id = v_me) then
    insert into core.notifications (recipient_user_id, group_id, kind, title, body, link)
    select x.id, a.group_id, 'menu_alert',
           left(format('%s %s: %s', coalesce(nullif(btrim(concat_ws(' ', p.first_name, p.last_name)), ''), 'Alguien'),
                       case p_status when 'snoozed' then 'pospuso' else 'cerró' end,
                       menu.alert_kind_label(a.kind) || ' de ' || i.display_name), 200),
           left(format('%s. %s Motivo: %s', rs.name,
                       case when p_status = 'snoozed'
                            then format('Hasta el %s.', to_char(p_snoozed_until at time zone 'America/Argentina/Buenos_Aires', 'DD/MM/YYYY'))
                            else 'Vuelve a abrirse a los 7 días si sigue fallando.' end,
                       btrim(p_reason)), 500),
           format('/precios-y-carta/alarmas?local=%s&alarma=%s&estado=%s', a.restaurant_id, a.id,
                  case p_status when 'snoozed' then 'pospuestas' else 'resueltas' end)
      from menu.alert_recipients(a.restaurant_id, menu.alert_audience(a.kind)) x(id)
      join menu.menu_items i on i.id = a.menu_item_id
      join org.restaurants rs on rs.id = a.restaurant_id
      left join core.user_profiles p on p.id = v_me
     -- Las alarmas que salen de las ventas, solo a quien ve ventas en el local (ADR-0080).
     where not menu.alert_needs_sales(a.kind)
        or core.user_has_permission_for_scope(x.id, 'sales.view', 'restaurant', rs.group_id, rs.brand_id, rs.id);
  end if;
  return jsonb_build_object('result', 'applied', 'status', p_status);
end
$$;
comment on function menu.set_alert_status(uuid, menu.alert_status, text, timestamptz, uuid) is
  'Reconocer, asignar (a quien gestiona alarmas en el local), posponer (hasta 90 días) o cerrar una alarma, con motivo y auditoría. Pide menu.manage_alerts y ver márgenes en el local. Una cerrada a mano que sigue fallando vuelve a abrirse a los 7 días. Si la pospone o la cierra alguien que no es de quien actúa en ese tipo, les avisa a ellos en la campana, con el motivo (las que salen de las ventas, solo a quien tiene sales.view en el local, ADR-0080).';
revoke execute on function menu.set_alert_status(uuid, menu.alert_status, text, timestamptz, uuid) from public;
grant execute on function menu.set_alert_status(uuid, menu.alert_status, text, timestamptz, uuid) to authenticated;

create function menu.critical_alert_count(p_restaurant_id uuid)
returns integer
language sql
stable
security invoker
set search_path = ''
as $$
  select count(*)::integer
    from menu.alerts a
   where a.restaurant_id = p_restaurant_id
     and a.severity = 'red'
     and a.status in ('open', 'seen')
     and a.deleted_at is null;
$$;
comment on function menu.critical_alert_count(uuid) is
  'Para «Requiere atención» del Inicio (regla 2 de Soy, ADR-0082): cuántas alarmas rojas abiertas de la carta ve la sesión en el local. Security invoker: la RLS de menu.alerts decide (márgenes, costos y, en las de ventas, sales.view).';
revoke execute on function menu.critical_alert_count(uuid) from public;
grant execute on function menu.critical_alert_count(uuid) to authenticated;
