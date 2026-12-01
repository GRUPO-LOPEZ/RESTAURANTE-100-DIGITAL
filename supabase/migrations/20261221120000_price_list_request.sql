-- Pedido automático de la lista nueva (ADR-0072; decisiones 14 y 15 de Soy): cuando una lista vence, se encola un mail
-- al proveedor y una función de servidor lo manda desde el Gmail de la empresa. Solo salen los pedidos de lista: las
-- órdenes de compra y de pago siguen en cola (decisión de Joaco, 2026-11-27). Por WhatsApp, la app arma el mensaje.

-- ---------------------------------------------------------------------------
-- 1. La cola suma lo que hace falta para despachar
-- ---------------------------------------------------------------------------
alter table purchasing.outbound_messages
  add column attempts        smallint not null default 0,
  add column last_error      text,
  add column sent_at         timestamptz,
  add column next_attempt_at timestamptz not null default now(),
  add constraint outbound_messages_attempts_check check (attempts between 0 and 5),
  add constraint outbound_messages_last_error_check check (last_error is null or length(last_error) <= 300),
  add constraint outbound_messages_sent_check check ((status = 'sent') = (sent_at is not null));
alter table purchasing.outbound_messages drop constraint outbound_messages_source_table_check;
alter table purchasing.outbound_messages add constraint outbound_messages_source_table_check
  check (source_table in ('purchase_orders', 'payments', 'payment_orders', 'price_lists'));
-- Lo que está listo para salir (el despacho lo busca cada 10 minutos).
create index outbound_messages_ready_idx on purchasing.outbound_messages (next_attempt_at)
  where status = 'queued' and deleted_at is null;
comment on column purchasing.outbound_messages.attempts is 'Intentos de envío (hasta 5; al quinto queda «falló»).';
comment on column purchasing.outbound_messages.last_error is
  'El último error de envío, corto y sin datos de la cuenta de correo.';
comment on column purchasing.outbound_messages.sent_at is 'Cuándo salió.';
comment on column purchasing.outbound_messages.next_attempt_at is
  'Desde cuándo se puede intentar (el próximo intento después de un error, o la reserva mientras se manda).';
comment on column purchasing.outbound_messages.source_table is
  'Tabla del registro que lo originó: purchase_orders, payments, payment_orders o price_lists (el pedido de la lista nueva).';
comment on table purchasing.outbound_messages is
  'Mensajes que el sistema manda a los proveedores desde la cuenta de la empresa. Hoy sale solo el pedido de la lista nueva (ADR-0072); las órdenes de compra y de pago quedan en cola (decisión de Joaco). Nunca se mandan desde el usuario de quien pidió.';

-- ---------------------------------------------------------------------------
-- 2. El texto del pedido (el mismo para el mail y para WhatsApp)
-- ---------------------------------------------------------------------------
create function purchasing.price_list_request_text(p_supplier_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'subject', left(format('Pedido de lista de precios — %s', g.name), 200),
    'body', format(
      E'Hola, %s:\n\nLa lista de precios que tenemos de ustedes vale desde el %s y ya venció. ¿Nos mandan la lista actualizada?\n\nSi les queda cómodo, pueden usar nuestra planilla modelo (Excel) o mandarla como siempre.\n\nGracias.\nCompras — %s',
      coalesce(s.trade_name, s.name),
      coalesce(to_char((select l.valid_from from purchasing.price_lists l
                         where l.supplier_id = s.id and l.status = 'accepted' and l.deleted_at is null),
                       'DD/MM/YYYY'), 'la última vez'),
      g.name))
    from catalog.suppliers s
    join org.groups g on g.id = s.group_id
   where s.id = p_supplier_id
$$;
comment on function purchasing.price_list_request_text(uuid) is
  'Interna: el asunto y el texto del pedido de la lista nueva a un proveedor (el mismo para el mail y para WhatsApp).';
revoke execute on function purchasing.price_list_request_text(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 3. Al vencer: el aviso a Compras (como antes) y el pedido por mail al proveedor
-- ---------------------------------------------------------------------------
create or replace function purchasing.notify_expired_price_lists()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_list  record;
  v_count integer := 0;
  v_text  jsonb;
begin
  perform core.set_change_context('Aviso de lista de precios vencida', 'maintenance');
  for v_list in
    select l.id, l.group_id, l.supplier_id, l.valid_from, coalesce(s.trade_name, s.name) as supplier_name,
           -- El correo de pedidos si el proveedor lo eligió como canal; si no, el de contacto.
           coalesce(case when t.po_channel = 'email' then t.po_channel_target end, s.email) as email
      from purchasing.price_lists l
      join catalog.suppliers s on s.id = l.supplier_id
      left join purchasing.supplier_terms t on t.supplier_id = s.id and t.deleted_at is null
     where l.status = 'accepted' and l.deleted_at is null and l.expired_notified_at is null
       and purchasing.price_list_expired_internal(l.id)
     for update of l skip locked
  loop
    if v_list.email is not null then
      v_text := purchasing.price_list_request_text(v_list.supplier_id);
      insert into purchasing.outbound_messages (group_id, channel, target, subject, body, source_table, source_id)
      values (v_list.group_id, 'email', v_list.email, v_text ->> 'subject', v_text ->> 'body', 'price_lists',
              v_list.id);
    end if;
    insert into core.notifications (recipient_user_id, group_id, kind, title, body, link)
    select u, v_list.group_id, 'price_list_expired',
           left(format('Venció la lista de precios de «%s»', v_list.supplier_name), 200),
           case when v_list.email is not null
             then format('Vale desde el %s. Le pedimos la nueva por mail a %s.',
                         to_char(v_list.valid_from, 'DD/MM/YYYY'), v_list.email)
             else format('Vale desde el %s. El proveedor no tiene correo: pedíselo por WhatsApp.',
                         to_char(v_list.valid_from, 'DD/MM/YYYY'))
           end,
           format('/proveedores/%s', v_list.supplier_id)
      from purchasing.users_with_permission(v_list.group_id, 'purchasing.manage_price_lists') u;
    update purchasing.price_lists set expired_notified_at = now() where id = v_list.id;
    v_count := v_count + 1;
  end loop;
  return v_count;
end
$$;
comment on function purchasing.notify_expired_price_lists() is
  'Trabajo diario: por cada lista aceptada que venció según la frecuencia del proveedor, una sola vez: avisa a Compras y encola el pedido de la lista nueva por mail al proveedor (si tiene correo). Devuelve cuántas listas avisó.';
revoke execute on function purchasing.notify_expired_price_lists() from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 4. El despacho (solo la función de servidor, con la clave de servicio)
-- ---------------------------------------------------------------------------
-- La función de envío entra con la clave de servicio: necesita usar el esquema (solo eso; cada función tiene su permiso).
grant usage on schema purchasing to service_role;

-- Toma hasta p_limit mensajes listos y los reserva 10 minutos (suma el intento): dos corridas no mandan lo mismo. Solo
-- los pedidos de lista por correo.
create function purchasing.next_messages_to_send(p_limit integer default 20)
returns table (id uuid, target text, subject text, body text)
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- Suma el intento: un cambio con la clave de servidor declara su motivo y su origen.
  perform core.set_change_context('Envío del pedido de lista', 'maintenance');
  return query
  with picked as (
    select m.id from purchasing.outbound_messages m
     where m.status = 'queued' and m.deleted_at is null and m.next_attempt_at <= now()
       and m.source_table = 'price_lists' and m.channel = 'email' and m.attempts < 5
     order by m.next_attempt_at, m.created_at
     limit least(greatest(coalesce(p_limit, 20), 1), 50)
     for update skip locked)
  update purchasing.outbound_messages m
     set attempts = m.attempts + 1, next_attempt_at = now() + interval '10 minutes'
    from picked
   where m.id = picked.id
  returning m.id, m.target, m.subject, m.body;
end
$$;
comment on function purchasing.next_messages_to_send(integer) is
  'Para la función de envío (clave de servicio): toma hasta p_limit pedidos de lista por correo listos para salir, suma el intento y los reserva 10 minutos. Las órdenes de compra y de pago no salen (decisión de Joaco).';
revoke execute on function purchasing.next_messages_to_send(integer) from public, anon, authenticated;
grant execute on function purchasing.next_messages_to_send(integer) to service_role;

-- Cómo terminó un envío: salió, o el error y el próximo intento (15 min, 1 h, 6 h, 24 h). Al quinto, «falló» y aviso.
create function purchasing.mark_message(p_id uuid, p_sent boolean, p_error text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_m        purchasing.outbound_messages;
  v_supplier text;
begin
  select * into v_m from purchasing.outbound_messages where id = p_id and deleted_at is null for update;
  if v_m.id is null or v_m.status <> 'queued' then
    return jsonb_build_object('result', 'ignored');
  end if;
  perform core.set_change_context('Envío del pedido de lista', 'maintenance');
  if coalesce(p_sent, false) then
    update purchasing.outbound_messages
       set status = 'sent', sent_at = now(), last_error = null
     where id = v_m.id;
    return jsonb_build_object('result', 'applied', 'status', 'sent');
  end if;
  if v_m.attempts >= 5 then
    update purchasing.outbound_messages
       set status = 'failed', last_error = left(nullif(btrim(p_error), ''), 300)
     where id = v_m.id;
    select coalesce(s.trade_name, s.name) into v_supplier
      from purchasing.price_lists l join catalog.suppliers s on s.id = l.supplier_id
     where l.id = v_m.source_id;
    insert into core.notifications (recipient_user_id, group_id, kind, title, body, link)
    select u, v_m.group_id, 'price_list_expired',
           left(format('No pudimos mandar el pedido de lista a «%s»', coalesce(v_supplier, 'el proveedor')), 200),
           'Pedíselo por WhatsApp o revisá su correo en la ficha del proveedor.',
           format('/listas-de-precios/%s', v_m.source_id)
      from purchasing.users_with_permission(v_m.group_id, 'purchasing.manage_price_lists') u;
    return jsonb_build_object('result', 'applied', 'status', 'failed');
  end if;
  update purchasing.outbound_messages
     set last_error = left(nullif(btrim(p_error), ''), 300),
         next_attempt_at = now() + case v_m.attempts when 1 then interval '15 minutes' when 2 then interval '1 hour'
                                                     when 3 then interval '6 hours' else interval '24 hours' end
   where id = v_m.id;
  return jsonb_build_object('result', 'applied', 'status', 'queued');
end
$$;
comment on function purchasing.mark_message(uuid, boolean, text) is
  'Para la función de envío (clave de servicio): marca un mensaje como enviado, o guarda el error (corto, sin datos de la cuenta) y programa el próximo intento; al quinto queda «falló» y avisa a Compras.';
revoke execute on function purchasing.mark_message(uuid, boolean, text) from public, anon, authenticated;
grant execute on function purchasing.mark_message(uuid, boolean, text) to service_role;

-- ---------------------------------------------------------------------------
-- 5. El disparador: cada 10 minutos, si hay algo para mandar, llama a la función de envío
-- ---------------------------------------------------------------------------
-- La dirección de la función y su clave están en Vault de cada ambiente (se cargan una vez, sin pasar por el repo:
-- ver docs/modulos/33). Sin ellas, no hace nada.
create extension if not exists pg_net;

create function purchasing.trigger_dispatch()
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_url    text;
  v_secret text;
begin
  if not exists (select 1 from purchasing.outbound_messages m
                  where m.status = 'queued' and m.deleted_at is null and m.next_attempt_at <= now()
                    and m.source_table = 'price_lists' and m.channel = 'email') then
    return false;
  end if;
  select decrypted_secret into v_url from vault.decrypted_secrets where name = 'dispatch_url';
  select decrypted_secret into v_secret from vault.decrypted_secrets where name = 'dispatch_secret';
  if v_url is null or v_secret is null then
    return false;
  end if;
  perform net.http_post(url := v_url, body := '{}'::jsonb,
                        headers := jsonb_build_object('content-type', 'application/json',
                                                      'x-dispatch-secret', v_secret),
                        timeout_milliseconds := 30000);
  return true;
end
$$;
comment on function purchasing.trigger_dispatch() is
  'Trabajo cada 10 minutos: si hay pedidos de lista para mandar y el ambiente tiene en Vault dispatch_url y dispatch_secret, llama a la función de envío (dispatch-messages). Si no, no hace nada.';
revoke execute on function purchasing.trigger_dispatch() from public, anon, authenticated;

select cron.schedule('grupo-lf-despachar-mensajes', '*/10 * * * *', 'select purchasing.trigger_dispatch()');

-- ---------------------------------------------------------------------------
-- 6. Para la pantalla: el pedido de un proveedor (texto, contactos y cómo va el mail)
-- ---------------------------------------------------------------------------
create function purchasing.price_list_request(p_supplier_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case when s.group_id in (select core.visible_group_ids('purchasing.view_price_lists')) then
    purchasing.price_list_request_text(s.id) || jsonb_build_object(
      'whatsapp', coalesce(case when t.po_channel = 'whatsapp' then t.po_channel_target end, s.whatsapp),
      'email', coalesce(case when t.po_channel = 'email' then t.po_channel_target end, s.email),
      'mail', (select jsonb_build_object('status', m.status, 'sent_at', m.sent_at, 'attempts', m.attempts,
                                         'created_at', m.created_at)
                 from purchasing.outbound_messages m
                 join purchasing.price_lists l on l.id = m.source_id
                where m.source_table = 'price_lists' and l.supplier_id = s.id and m.deleted_at is null
                order by m.created_at desc limit 1))
  end
    from catalog.suppliers s
    left join purchasing.supplier_terms t on t.supplier_id = s.id and t.deleted_at is null
   where s.id = p_supplier_id and s.deleted_at is null
$$;
comment on function purchasing.price_list_request(uuid) is
  'Para la ficha del proveedor y de la lista: el texto del pedido de la lista nueva, el WhatsApp y el correo a los que va, y cómo va el último pedido por mail. Nulo si la sesión no ve las listas del grupo.';
revoke execute on function purchasing.price_list_request(uuid) from public, anon;
grant execute on function purchasing.price_list_request(uuid) to authenticated;
