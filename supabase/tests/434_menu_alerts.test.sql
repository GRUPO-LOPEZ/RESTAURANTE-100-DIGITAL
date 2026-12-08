-- Fase 4, Prompt 3 (ADR-0076): las alarmas de la carta, sin ventas. Las reglas con los números del seed, el caso 7.7
-- (deriva 16,7 % y 13,3 % rojas, ADR-0082, y se resuelve sola al recuperar), sin política no hay alarma, un plato en
-- prueba no dispara las de margen, una sola abierta por plato, quién ve qué, las acciones con motivo, el tope de 5 en
-- la campana y el mail de las 8:00 sin repetir (2 puntos o 7 días).
-- Personas: 402 Dirección, 403 Director de Marca (Pastas), 404 Gerente (Centro 0201), 407 Controller, 408 Compras,
-- 409 Cocinero, 410 Auditor. Platos: 2001 Spaghetti, 2002 Ravioles, 2003 Ñoquis, 2004 Lasaña, 2005 Sorrentinos.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(51);

-- El historial de ventas del seed (Prompt 6, ADR-0080) es para la matriz: esta prueba arranca como antes de él, con
-- los 4 tickets de ayer de Pastas Centro.
set local session_replication_role = replica;
delete from menu.menu_engineering_results;
delete from menu.menu_engineering_runs;
delete from sales.pos_ticket_lines l using sales.pos_stores s
 where s.id = l.store_id and s.store_code = 'demo-pce' and l.ticket_ref not in ('T-1001', 'T-1002', 'T-1003', 'T-1004');
delete from sales.pos_tickets t using sales.pos_stores s
 where s.id = t.store_id and s.store_code = 'demo-pce' and t.external_id not in ('T-1001', 'T-1002', 'T-1003', 'T-1004');
delete from sales.pos_raw_payloads r using sales.pos_sync_requests q
 where q.id = r.sync_request_id and q.requested_date < sales.today() - 1;
delete from sales.pos_sync_requests q where q.requested_date < sales.today() - 1;
delete from sales.pos_channel_map where source = 'file' and type_name = 'PedidosYa';
delete from menu.menu_item_tags where menu_item_id = '00000000-0000-4000-8000-000000002019' and tag = 'flagship';
set local session_replication_role = origin;

create function pg_temp.q(p_user uuid, p_sql text)
returns text
language plpgsql
as $$
declare
  v text;
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_user, 'role', 'authenticated', 'aal', 'aal2')::text, true);
  set local role authenticated;
  begin
    execute p_sql into v;
  exception when others then
    v := 'ERROR ' || sqlstate;
  end;
  reset role;
  perform set_config('request.jwt.claims', '', true);
  return v;
end
$$;
create function pg_temp.u(p_n int) returns uuid language sql as $$
  select format('00000000-0000-4000-8000-%s', lpad(p_n::text, 12, '0'))::uuid
$$;
grant execute on function pg_temp.u(int) to authenticated;
-- La alarma no resuelta de un plato (por código) y tipo en un local.
create function pg_temp.a(p_code text, p_kind text, p_local int default 201) returns setof menu.alerts language sql as $$
  select a.* from menu.alerts a join menu.menu_items i on i.id = a.menu_item_id
   where i.code = p_code and a.kind = p_kind::menu.alert_kind and a.restaurant_id = pg_temp.u(p_local)
     and a.status <> 'resolved'
$$;
-- El control, para un plato de Pastas Centro.
create function pg_temp.ev(p_item int) returns integer language sql as $$
  select menu.evaluate_alerts(pg_temp.u(1), array[pg_temp.u(201)], array[pg_temp.u(p_item)])
$$;
-- El Recetario recalcula el Spaghetti en Centro: el costo queda un p_rate por encima del que tenía al fijar el precio.
create function pg_temp.drift_to(p_rate numeric) returns void language sql as $$
  update costing.recipe_cost_current
     set cost_per_portion = round((select c.cost_at_set_amount from menu.sale_price_costs c
                                     join menu.sale_prices p on p.id = c.sale_price_id
                                    where p.menu_item_id = pg_temp.u(2001) and p.restaurant_id is null
                                      and p.channel_id = menu.base_channel(pg_temp.u(1))
                                      and c.restaurant_id = pg_temp.u(201)) * (1 + p_rate), 4)
   where recipe_id = pg_temp.u(1107) and restaurant_id = pg_temp.u(201)
$$;
create temporary table ids (k text primary key, id uuid);
grant all on ids to authenticated;
create function pg_temp.k(p_k text) returns uuid language sql as $$ select id from ids where k = p_k $$;
grant execute on function pg_temp.k(text) to authenticated;

-- ---------------------------------------------------------------------------
-- 1. Las reglas, con el control del seed
-- ---------------------------------------------------------------------------
select is((select severity || '/' || observed_margin_value || '/' || threshold_margin_value
             from pg_temp.a('CAR-PAS-001', 'cost_drift')),
          'red/0.150000/0.100000', 'deriva 15 % con máxima 10 %: pasó la máxima, roja (regla 2, ADR-0082)');
select is((select string_agg(a.kind || ':' || a.severity, ',' order by a.kind)
             from menu.alerts a where a.menu_item_id = pg_temp.u(2001) and a.restaurant_id = pg_temp.u(201)),
          'cost_drift:red,food_cost_high:red,margin_below_floor:red,price_inconsistent:red',
          'el Spaghetti en Centro: deriva, food cost alto, contribución bajo el mínimo y precio inconsistente');
select is((select a.observed_margin_value || '/' || a.threshold_margin_value || '/' || ch.name
             from pg_temp.a('CAR-PAS-001', 'price_inconsistent') a join menu.sales_channels ch on ch.id = a.channel_id),
          '0.173554/0.150000/PedidosYa', 'PedidosYa a $ 14.200 contra $ 12.100 en salón: 17,4 % con máxima 15 %');
select is((select a.severity || '/' || a.value_unit || '/' || a.threshold_margin_value || '/' || ch.name
             from pg_temp.a('CAR-PAS-003', 'channel_unprofitable') a join menu.sales_channels ch on ch.id = a.channel_id),
          'red/amount/7000.000000/PedidosYa', 'los Ñoquis cumplen en salón y no en PedidosYa: canal no rentable, en rojo');
select is((select string_agg(distinct a.kind::text, ',') from menu.alerts a where a.restaurant_id = pg_temp.u(203)),
          'no_recipe', 'Parrilla Centro no tiene política: solo la alarma de costo, ninguna de margen');
select is((select count(*)::int from menu.alerts a where a.restaurant_id = pg_temp.u(202)
             and a.kind in ('margin_below_floor', 'channel_unprofitable')),
          0, 'Norte no tiene condiciones de canal: sin contribución no hay alarma de contribución');
select is((select string_agg(a.kind || '/' || coalesce(a.suggested_list_value::text, 'sin sugerido'), ',')
             from menu.alerts a where a.menu_item_id = pg_temp.u(2005) and a.restaurant_id = pg_temp.u(201)),
          'no_price/10600.0000', 'los Sorrentinos (en prueba): solo «sin precio», con el sugerido');
select is((select severity || '/' || summary from pg_temp.a('CAR-PAS-004', 'no_recipe')),
          'red/Costo incompleto en el Recetario: sin costo no hay margen.', 'la Lasaña: roja, con el motivo');
select throws_ok(format($s$insert into menu.alerts (group_id, brand_id, restaurant_id, menu_item_id, kind, severity, summary)
                          values (%L, %L, %L, %L, 'no_recipe', 'red', 'Otra')$s$,
                        pg_temp.u(1), pg_temp.u(101), pg_temp.u(201), pg_temp.u(2004)),
                 '23505', null, 'una sola abierta por plato, local y tipo');

-- ---------------------------------------------------------------------------
-- 2. Caso 7.7: la deriva roja, amarilla y resuelta
-- ---------------------------------------------------------------------------
select pg_temp.drift_to(0.166667);
select pg_temp.ev(2001);
select ok((select severity = 'red' and observed_margin_value between 0.1666 and 0.1668 and summary like '%16,7 %%'
             from pg_temp.a('CAR-PAS-001', 'cost_drift')),
          '7.7 el costo sube 16,7 % con máxima 10 %: roja');
select ok((select a.suggested_list_value = e.suggested_to_recover and a.suggested_action like 'Subí el precio a $%'
             from pg_temp.a('CAR-PAS-001', 'cost_drift') a,
                  menu.item_economics(pg_temp.u(2001), pg_temp.u(201), menu.base_channel(pg_temp.u(1)), recipes.today()) e),
          'sugiere el precio que recupera el food cost que tenía al fijarlo');
select ok(exists (select 1 from menu.alert_events e join pg_temp.a('CAR-PAS-001', 'cost_drift') a on a.id = e.alert_id
                   where e.severity = 'red' and e.reason like 'Cambió el valor:%'),
          'la historia guarda el cambio de valor');
select ok(not exists (select 1 from core.notifications n where n.kind = 'menu_alert' and n.created_at = now()),
          'ya era roja: cambia el valor, pero la campana no vuelve a avisar');
-- Lo que hace la migración de ADR-0082 con las amarillas abiertas: al reevaluarlas pasan a rojas y avisan.
set local session_replication_role = replica;
update menu.alerts set severity = 'yellow' where id = (select id from pg_temp.a('CAR-PAS-001', 'cost_drift'));
set local session_replication_role = origin;
select pg_temp.ev(2001);
select ok((select severity = 'red' from pg_temp.a('CAR-PAS-001', 'cost_drift'))
          and (select count(*) from menu.alert_events e join pg_temp.a('CAR-PAS-001', 'cost_drift') a on a.id = e.alert_id
                where e.severity = 'red' and e.reason like 'Cambió el valor:%') >= 2
          and exists (select 1 from core.notifications n where n.recipient_user_id = pg_temp.u(402)
                       and n.kind = 'menu_alert' and n.created_at = now() and n.title = 'Perdió margen: Spaghetti al fileto')
          and not exists (select 1 from core.notifications n where n.recipient_user_id = pg_temp.u(404)
                           and n.kind = 'menu_alert' and n.created_at = now()),
          'una amarilla abierta que sigue fuera del parámetro pasa a roja, queda en la historia y avisa a Dirección');
-- El aviso de este paso no se confunde con el de la reapertura de más abajo.
delete from core.notifications where kind = 'menu_alert' and created_at = now();
select pg_temp.drift_to(0.133333);
select pg_temp.ev(2001);
select ok((select severity = 'red' and observed_margin_value between 0.1332 and 0.1334
             from pg_temp.a('CAR-PAS-001', 'cost_drift')),
          '7.7 con 13,3 % sigue roja: sigue arriba de la máxima (regla 2, ADR-0082)');
select pg_temp.drift_to(0);
select pg_temp.ev(2001);
select ok(not exists (select 1 from pg_temp.a('CAR-PAS-001', 'cost_drift'))
          and exists (select 1 from menu.alerts a where a.menu_item_id = pg_temp.u(2001) and a.restaurant_id = pg_temp.u(201)
                       and a.kind = 'cost_drift' and a.status = 'resolved' and a.resolution = 'auto'),
          'recupera el costo de cuando fijó el precio: la alarma se resuelve sola');
select pg_temp.drift_to(0.166667);
select pg_temp.ev(2001);
select ok(exists (select 1 from core.notifications n where n.recipient_user_id = pg_temp.u(402) and n.kind = 'menu_alert'
                   and n.created_at = now() and n.title = 'Perdió margen: Spaghetti al fileto')
          and not exists (select 1 from core.notifications n where n.recipient_user_id = pg_temp.u(404)
                           and n.kind = 'menu_alert' and n.created_at = now()),
          'vuelve a pasar la máxima: se abre roja y la campana le avisa a Dirección en el momento (no al Gerente)');
select pg_temp.drift_to(0);
select pg_temp.ev(2001);

-- ---------------------------------------------------------------------------
-- 3. Un plato en prueba dentro de su gracia no dispara las de margen
-- ---------------------------------------------------------------------------
select core.set_change_context('Prueba de la gracia', 'maintenance');
update menu.menu_items set status = 'trial', listed_on = recipes.today() - 5 where id = pg_temp.u(2002);
select pg_temp.ev(2002);
select is((select count(*)::int from menu.alerts a where a.menu_item_id = pg_temp.u(2002)
             and a.restaurant_id = pg_temp.u(201) and a.status <> 'resolved'),
          0, 'los Ravioles pasan a prueba (5 días de 35): sus alarmas de margen se resuelven');

-- ---------------------------------------------------------------------------
-- 4. Quién ve qué
-- ---------------------------------------------------------------------------
select is(pg_temp.q(pg_temp.u(402), 'select count(*)::text from menu.alerts'), (select count(*)::text from menu.alerts),
          'Dirección ve todas las alarmas del grupo');
select is(pg_temp.q(pg_temp.u(404), 'select string_agg(distinct restaurant_id::text, '','') from menu.alerts'),
          pg_temp.u(201)::text, 'el Gerente de Centro ve solo las de su local');
select is(pg_temp.q(pg_temp.u(408), 'select count(*)::text from menu.alerts') || '/'
            || pg_temp.q(pg_temp.u(409), 'select count(*)::text from menu.alerts'),
          '0/0', 'Compras y el Cocinero no ven alarmas (hablan de márgenes y costos)');
select is(pg_temp.q(pg_temp.u(408), 'select count(*)::text from menu.alerts_list()') || '/'
            || pg_temp.q(pg_temp.u(408), 'select count(*)::text from menu.alert_events'),
          '0/0', 'tampoco por la función de la bandeja ni por la historia');
select is(pg_temp.q(pg_temp.u(410), 'select count(*)::text from menu.alerts'), (select count(*)::text from menu.alerts),
          'el Auditor las lee todas');
select is(pg_temp.q(pg_temp.u(406), 'select count(*)::text from menu.alerts') || '/'
            || pg_temp.q(pg_temp.u(406), 'select count(*)::text from menu.alerts_list()') || '/'
            || coalesce(pg_temp.q(pg_temp.u(406), format('select menu.home_panel(%L)::text', pg_temp.u(201))), 'null'),
          '0/0/null', 'el Jefe de cocina no ve alarmas ni el Inicio de la carta');
select is(pg_temp.q(pg_temp.u(410), format('select count(*)::text from menu.alert_assignees(%L)', pg_temp.u(201))), '0',
          'a quién asignar: vacío para quien no gestiona alarmas (el Auditor)');
select ok(pg_temp.q(pg_temp.u(402), format('select string_agg(user_id::text, '','') from menu.alert_assignees(%L)',
                                           pg_temp.u(203))) not like '%' || pg_temp.u(404)::text || '%',
          'y no ofrece a personas de otro local (el Gerente de Pastas Centro no aparece en Parrilla Centro)');
select is(pg_temp.q(pg_temp.u(402), 'select count(*)::text from menu.alert_deliveries') || '/'
            || pg_temp.q(pg_temp.u(402), 'select count(*)::text from menu.weekly_report_deliveries') || '/'
            || pg_temp.q(pg_temp.u(402), 'select count(*)::text from menu.alert_queue'),
          'ERROR 42501/ERROR 42501/ERROR 42501', 'los envíos y la cola no se leen desde la sesión de nadie');
select is(pg_temp.q(pg_temp.u(402), $s$update menu.alerts set status = 'resolved' returning 'x'$s$), 'ERROR 42501',
          'nadie cambia una alarma directo');

-- ---------------------------------------------------------------------------
-- 5. Reconocer, asignar, posponer y cerrar, con motivo
-- ---------------------------------------------------------------------------
insert into ids select 'noquis', id from pg_temp.a('CAR-PAS-003', 'channel_unprofitable');
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.set_alert_status(%L, 'seen', ' ')::text$s$, pg_temp.k('noquis'))),
          'ERROR 22023', 'sin motivo no se cambia');
select is(pg_temp.q(pg_temp.u(410), format($s$select menu.set_alert_status(%L, 'seen', 'Lo vi')->>'result'$s$,
                                           pg_temp.k('noquis'))),
          'denied', 'el Auditor lee pero no gestiona');
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.set_alert_status(%L, 'assigned', 'Que lo vea', null, %L)::text$s$,
                                           pg_temp.k('noquis'), pg_temp.u(409))),
          'ERROR 22023', 'no se asigna a quien no gestiona alarmas en el local');
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.set_alert_status(%L, 'assigned', 'Que lo vea el Gerente', null, %L)->>'result'$s$,
                                           pg_temp.k('noquis'), pg_temp.u(404))),
          'applied', 'el Director de Marca se la asigna al Gerente');
select is(pg_temp.q(pg_temp.u(404), format($s$select status || '/' || (assignee_id = %L) || '/' || audience
                                               from menu.alerts_list(%L) where id = %L$s$,
                                           pg_temp.u(404), pg_temp.u(201), pg_temp.k('noquis'))),
          'assigned/true/Dirección', 'el Gerente la ve asignada a él en su bandeja');
select is(pg_temp.q(pg_temp.u(404), format($s$select menu.set_alert_status(%L, 'snoozed', 'Más adelante', now() + interval '100 days')::text$s$,
                                           pg_temp.k('noquis'))),
          'ERROR 22023', 'no se pospone más de 90 días');
select is(pg_temp.q(pg_temp.u(404), format($s$select menu.set_alert_status(%L, 'snoozed', 'Lo vemos con la carta nueva', now() + interval '10 days')->>'result'$s$,
                                           pg_temp.k('noquis'))),
          'applied', 'el Gerente la pospone 10 días con motivo');
set local role audit_owner;
create temporary table snooze_audit as
  select record_id, reason, actor_user_id, sequence_number from audit.audit_events
   where table_schema = 'menu' and table_name = 'alerts' and action = 'update' and reason is not null;
reset role;
select is((select reason || '/' || (actor_user_id = pg_temp.u(404)) from snooze_audit
            where record_id = pg_temp.k('noquis') order by sequence_number desc limit 1),
          'Lo vemos con la carta nueva/true', 'la auditoría guarda quién y el motivo');
update menu.alerts set snoozed_until = now() - interval '1 minute' where id = pg_temp.k('noquis');
select pg_temp.ev(2003);
select is((select status::text from menu.alerts where id = pg_temp.k('noquis')), 'open',
          'vence el plazo y sigue fallando: vuelve a abrirse');
select is(pg_temp.q(pg_temp.u(403), format($s$select menu.set_alert_status(%L, 'resolved', 'Se va de la carta de PedidosYa')->>'result'$s$,
                                           pg_temp.k('noquis'))),
          'applied', 'el Director de Marca la cierra con motivo');
select pg_temp.ev(2003);
select ok(not exists (select 1 from pg_temp.a('CAR-PAS-003', 'channel_unprofitable')),
          'cerrada a mano: no se vuelve a abrir antes de 7 días');
update menu.alerts set resolved_at = now() - interval '8 days' where id = pg_temp.k('noquis');
select pg_temp.ev(2003);
select ok(exists (select 1 from pg_temp.a('CAR-PAS-003', 'channel_unprofitable') a where a.id <> pg_temp.k('noquis')),
          'a los 7 días, si sigue fallando, se abre otra');
select is((select string_agg(status::text, ',' order by entry_number) from menu.alert_events where alert_id = pg_temp.k('noquis')),
          'open,assigned,snoozed,open,resolved', 'la historia de la alarma, paso por paso');
select throws_ok(format($s$update menu.alert_events set reason = 'Otro' where alert_id = %L$s$, pg_temp.k('noquis')),
                 '42501', null, 'la historia no se cambia');

-- ---------------------------------------------------------------------------
-- 6. La campana: hasta 5 por persona en cada control
-- ---------------------------------------------------------------------------
select is((select max(n)::int from (select count(*) as n from core.notifications where kind = 'menu_alert'
                                     group by recipient_user_id, created_at) x),
          5, 'nadie recibe más de 5 avisos de alarmas en un mismo control (el seed abrió más de 5 rojas)');

-- ---------------------------------------------------------------------------
-- 7. El mail de las 8:00: sin repetir hasta que cambie más de 2 puntos o pasen 7 días
-- ---------------------------------------------------------------------------
-- Lo que ya se le había mandado al Gerente (las fechas se fuerzan solo en esta prueba: la tabla es de inserción).
alter table menu.alert_deliveries disable trigger insert_only;
insert into menu.alert_deliveries (group_id, alert_id, user_id, digest_id, observed_margin_value, created_at)
select pg_temp.u(1), a.id, pg_temp.u(404), gen_random_uuid(), x.v, now() - x.ago
  from (values ('CAR-PAS-004', 'no_recipe', null::numeric, interval '8 days'),
               ('CAR-PAS-007', 'no_recipe', null, interval '1 day'),
               ('CAR-PAS-001', 'price_inconsistent', 0.12, interval '1 day')) x(code, kind, v, ago)
 cross join lateral pg_temp.a(x.code, x.kind) a;
alter table menu.alert_deliveries enable trigger insert_only;
select ok(menu.deliver_alerts() > 0, 'sale el mail de las 8:00');
select is((select string_agg(i.code || ':' || a.kind, ',' order by i.code)
             from menu.alert_deliveries d join menu.alerts a on a.id = d.alert_id
             join menu.menu_items i on i.id = a.menu_item_id
            where d.user_id = pg_temp.u(404) and d.created_at = now()),
          'CAR-PAS-001:price_inconsistent,CAR-PAS-004:no_recipe,CAR-PAS-005:no_price,CAR-PAS-010:no_recipe,CAR-PAS-013:no_recipe',
          'al Gerente: lo nuevo, lo de hace 8 días y lo que cambió más de 2 puntos; no lo de ayer igual (CAR-PAS-007)');
select ok((select count(*) = 5 from menu.alert_deliveries d join menu.alerts a on a.id = d.alert_id
            where d.user_id = pg_temp.u(402) and d.created_at = now() and a.severity = 'red')
          and exists (select 1 from purchasing.outbound_messages m
                       where m.source_table = 'menu_alert_digests' and m.target = 'direccion@ejemplo.test'
                         and m.body like '%más en la bandeja de Alarmas.%'),
          'a Dirección: 5 críticas como máximo, y el resto queda en la bandeja');
select is((select count(*)::int from purchasing.outbound_messages m join core.user_profiles p on lower(p.email) = lower(m.target)
            where m.source_table = 'menu_alert_digests' and p.id in (pg_temp.u(407), pg_temp.u(410))),
          0, 'el Controller y el Auditor las ven en la pestaña, sin mail');
select menu.deliver_alerts();
select ok(not exists (select 1 from menu.alert_deliveries d where d.created_at = now()
                       group by d.alert_id, d.user_id having count(*) > 1)
          and (select count(*) = 1 from purchasing.outbound_messages m
                where m.source_table = 'menu_alert_digests' and m.target = 'gerente@ejemplo.test'),
          'una segunda corrida no repite ninguna alarma a nadie');
select is(purchasing.dispatchable('menu_alert_digests', 'email')::text || '/'
            || purchasing.dispatchable('purchase_orders', 'email')::text,
          'true/false', 'el despacho manda los mails de la carta (y sigue sin mandar las órdenes de compra)');

-- ---------------------------------------------------------------------------
-- 8. Cuándo cambió lo suficiente para volver a mandarla
-- ---------------------------------------------------------------------------
select is(concat_ws(',', menu.alert_value_moved('rate', 0.15, 0.165, 0.10), menu.alert_value_moved('rate', 0.15, 0.175, 0.10),
                    menu.alert_value_moved('amount', 5000, 5100, 7000), menu.alert_value_moved('amount', 5000, 5200, 7000)),
          'f,t,f,t', '2 puntos en un porcentaje; un 2 % del objetivo en pesos');

-- Decisión de Joaco (2026-12-02): si quien pospone o cierra no es de quien actúa, les llega a la campana.
create temporary table dir_alert as
  select a.id from menu.alerts a
   where a.restaurant_id = pg_temp.u(201) and a.status in ('open', 'seen') and 'brand_director' = any (menu.alert_audience(a.kind))
   limit 1;
select pg_temp.q(pg_temp.u(404), format($s$select menu.set_alert_status(%L, 'resolved', 'Lo hablamos con el chef')::text$s$,
                                        (select id from dir_alert)));
select is((select string_agg(p.email, ',' order by p.email collate "C")
             from core.notifications n join core.user_profiles p on p.id = n.recipient_user_id
            where n.kind = 'menu_alert' and n.link like '%alarma=' || (select id from dir_alert)::text || '%'
              and n.body like '%Motivo: Lo hablamos con el chef'),
          'direccion2@ejemplo.test,direccion@ejemplo.test,director@ejemplo.test',
          'el Gerente cierra una de Dirección: a Dirección le llega a la campana, con el motivo');

select * from finish();
rollback;
