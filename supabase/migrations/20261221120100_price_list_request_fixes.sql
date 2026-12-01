-- Pedido automático de la lista nueva (ADR-0072): correcciones de la revisión de base y de seguridad.
--   1. pg_net cerrado a los roles de la API (lo usa solo el disparador) y fuera del esquema public.
--   2. El texto del mail sin saltos de línea ni nombres larguísimos en el asunto y el saludo.
--   3. No se pide la lista a un proveedor dado de baja o desactivado.
--   4. El despacho: cancela lo que ya no corresponde (la lista se reemplazó o se anuló, el proveedor se dio de baja),
--      sigue al correo actual del proveedor, pasa a «falló» lo trabado al quinto intento y se audita como edge_function.
--   5. mark_message solo marca pedidos de lista reservados.
--   6. La pantalla ve el mail de la lista vigente, y los contactos solo si también ve los proveedores.
-- La migración 20261221120000 ya está commiteada: no se edita.

-- ---------------------------------------------------------------------------
-- 1. pg_net: en extensions y sin permisos para anon, authenticated ni service_role
-- ---------------------------------------------------------------------------
-- Riesgo aceptado (ADR-0072): al crear la extensión, Supabase (su disparador grant_pg_net_access) les da a anon,
-- authenticated y service_role usage sobre net y execute sobre net.http_post. El esquema net es de supabase_admin:
-- una migración, que corre como postgres, no puede quitar esos permisos (el revoke no da error, pero no hace nada).
-- Las defensas que sí controlamos: net no se expone por la API (lo vigila tests/unit/supabase-config.test.ts) y
-- ninguna función nuestra llama a net salvo trigger_dispatch, que es interna (lo vigila pgTAP 425).
do $$
begin
  if (select e.extnamespace::regnamespace::text from pg_extension e where e.extname = 'pg_net') = 'public' then
    drop extension pg_net;
    create extension pg_net with schema extensions;
  end if;
end
$$;

-- ---------------------------------------------------------------------------
-- 2. El texto del pedido, sin caracteres de control y con largos acotados
-- ---------------------------------------------------------------------------
create function purchasing.plain_line(p_text text, p_max integer)
returns text
language sql
immutable
set search_path = ''
as $$
  select left(btrim(regexp_replace(coalesce(p_text, ''), '[[:cntrl:]]+', ' ', 'g')), p_max)
$$;
comment on function purchasing.plain_line(text, integer) is
  'Interna: un texto en un solo renglón (sin saltos ni caracteres de control) y de largo acotado, para el asunto y el saludo del mail.';
revoke execute on function purchasing.plain_line(text, integer) from public, anon, authenticated;

create or replace function purchasing.price_list_request_text(p_supplier_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'subject', left(format('Pedido de lista de precios — %s', purchasing.plain_line(g.name, 120)), 200),
    'body', format(
      E'Hola, %s:\n\nLa lista de precios que tenemos de ustedes vale desde el %s y ya venció. ¿Nos mandan la lista actualizada?\n\nSi les queda cómodo, pueden usar nuestra planilla modelo (Excel) o mandarla como siempre.\n\nGracias.\nCompras — %s',
      purchasing.plain_line(coalesce(s.trade_name, s.name), 120),
      coalesce(to_char((select l.valid_from from purchasing.price_lists l
                         where l.supplier_id = s.id and l.status = 'accepted' and l.deleted_at is null),
                       'DD/MM/YYYY'), 'la última vez'),
      purchasing.plain_line(g.name, 120)))
    from catalog.suppliers s
    join org.groups g on g.id = s.group_id
   where s.id = p_supplier_id
$$;

-- El correo al que va el pedido: el de pedidos si el proveedor eligió el correo como canal; si no, el de contacto.
create function purchasing.price_list_request_email(p_supplier_id uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(case when t.po_channel = 'email' then t.po_channel_target end, s.email)
    from catalog.suppliers s
    left join purchasing.supplier_terms t on t.supplier_id = s.id and t.deleted_at is null
   where s.id = p_supplier_id
$$;
comment on function purchasing.price_list_request_email(uuid) is
  'Interna: el correo al que va el pedido de la lista nueva (el de pedidos si el canal es correo; si no, el de contacto).';
revoke execute on function purchasing.price_list_request_email(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 3. Al vencer: solo proveedores activos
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
           purchasing.price_list_request_email(s.id) as email
      from purchasing.price_lists l
      join catalog.suppliers s on s.id = l.supplier_id
     where l.status = 'accepted' and l.deleted_at is null and l.expired_notified_at is null
       -- A un proveedor dado de baja o desactivado no se le pide nada (si se lo reactiva, se avisa ese día).
       and s.deleted_at is null and s.is_active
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
  'Trabajo diario: por cada lista aceptada de un proveedor activo que venció según su frecuencia, una sola vez: avisa a Compras y encola el pedido de la lista nueva por mail al proveedor (si tiene correo). Devuelve cuántas listas avisó.';

-- ---------------------------------------------------------------------------
-- 4. El despacho
-- ---------------------------------------------------------------------------
-- El aviso a Compras cuando un pedido no salió.
create function purchasing.notify_request_failed(p_message_id uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into core.notifications (recipient_user_id, group_id, kind, title, body, link)
  select u, m.group_id, 'price_list_expired',
         left(format('No pudimos mandar el pedido de lista a «%s»',
                     coalesce((select coalesce(s.trade_name, s.name)
                                 from purchasing.price_lists l join catalog.suppliers s on s.id = l.supplier_id
                                where l.id = m.source_id), 'el proveedor')), 200),
         'Pedíselo por WhatsApp o revisá su correo en la ficha del proveedor.',
         format('/listas-de-precios/%s', m.source_id)
    from purchasing.outbound_messages m
   cross join lateral purchasing.users_with_permission(m.group_id, 'purchasing.manage_price_lists') u
   where m.id = p_message_id
$$;
comment on function purchasing.notify_request_failed(uuid) is
  'Interna: avisa a Compras que el pedido de lista de un mensaje no salió (al quinto intento).';
revoke execute on function purchasing.notify_request_failed(uuid) from public, anon, authenticated, service_role;

-- La cola de pedidos de lista: el índice cubre solo lo que el despacho busca (las órdenes de compra en cola no lo
-- inflan).
drop index purchasing.outbound_messages_ready_idx;
create index outbound_messages_ready_idx on purchasing.outbound_messages (next_attempt_at)
  where status = 'queued' and deleted_at is null and source_table = 'price_lists' and channel = 'email';

create or replace function purchasing.next_messages_to_send(p_limit integer default 20)
returns table (id uuid, target text, subject text, body text)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid;
begin
  -- Un cambio con la clave de servidor declara su motivo y su origen (la función de envío).
  perform core.set_change_context('Envío del pedido de lista', 'edge_function');

  -- a) Lo que ya no corresponde se cancela: la lista se reemplazó o se anuló, o el proveedor se dio de baja, se
  --    desactivó o ya no tiene correo.
  update purchasing.outbound_messages m
     set status = 'cancelled'
    from purchasing.price_lists l
    join catalog.suppliers s on s.id = l.supplier_id
   where m.source_table = 'price_lists' and m.channel = 'email' and m.status = 'queued' and m.deleted_at is null
     and l.id = m.source_id
     and (l.status <> 'accepted' or l.deleted_at is not null or s.deleted_at is not null or not s.is_active
          or purchasing.price_list_request_email(s.id) is null);

  -- b) Si el proveedor cambió el correo, el pedido va al actual.
  update purchasing.outbound_messages m
     set target = purchasing.price_list_request_email(l.supplier_id)
    from purchasing.price_lists l
   where m.source_table = 'price_lists' and m.channel = 'email' and m.status = 'queued' and m.deleted_at is null
     and l.id = m.source_id
     and m.target is distinct from purchasing.price_list_request_email(l.supplier_id);

  -- c) Trabado al quinto intento (la función se cortó antes de marcarlo y venció la reserva): «falló» y aviso.
  for v_id in
    update purchasing.outbound_messages m
       set status = 'failed', last_error = coalesce(m.last_error, 'El envío se cortó sin respuesta')
     where m.source_table = 'price_lists' and m.channel = 'email' and m.status = 'queued' and m.deleted_at is null
       and m.attempts >= 5 and m.next_attempt_at <= now()
    returning m.id
  loop
    perform purchasing.notify_request_failed(v_id);
  end loop;

  -- d) Toma hasta p_limit y los reserva 10 minutos, sumando el intento: dos corridas no mandan lo mismo.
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
  'Para la función de envío (clave de servicio): cancela los pedidos que ya no corresponden, los lleva al correo actual del proveedor, pasa a «falló» lo trabado al quinto intento y toma hasta p_limit pedidos de lista por correo listos, sumando el intento y reservándolos 10 minutos. Las órdenes de compra y de pago no salen (decisión de Joaco).';

create or replace function purchasing.mark_message(p_id uuid, p_sent boolean, p_error text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_m purchasing.outbound_messages;
begin
  select * into v_m from purchasing.outbound_messages where id = p_id and deleted_at is null for update;
  -- Solo los pedidos de lista por correo que el despacho reservó (las órdenes de compra no salen).
  if v_m.id is null or v_m.status <> 'queued' or v_m.source_table <> 'price_lists' or v_m.channel <> 'email'
     or v_m.attempts = 0 then
    return jsonb_build_object('result', 'ignored');
  end if;
  perform core.set_change_context('Envío del pedido de lista', 'edge_function');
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
    perform purchasing.notify_request_failed(v_m.id);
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
  'Para la función de envío (clave de servicio): marca un pedido de lista reservado como enviado, o guarda el error (corto, sin datos de la cuenta) y programa el próximo intento; al quinto queda «falló» y avisa a Compras. Lo demás lo ignora.';

-- ---------------------------------------------------------------------------
-- 5. Para la pantalla: el mail de la lista vigente; los contactos, solo para quien ve proveedores
-- ---------------------------------------------------------------------------
create or replace function purchasing.price_list_request(p_supplier_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case when s.group_id in (select core.visible_group_ids('purchasing.view_price_lists')) then
    purchasing.price_list_request_text(s.id) || jsonb_build_object(
      'whatsapp', case when s.group_id in (select core.visible_group_ids('purchasing.view_suppliers'))
                    then coalesce(case when t.po_channel = 'whatsapp' then t.po_channel_target end, s.whatsapp) end,
      'email', case when s.group_id in (select core.visible_group_ids('purchasing.view_suppliers'))
                 then purchasing.price_list_request_email(s.id) end,
      -- El pedido de la lista vigente: el de una lista ya reemplazada no dice nada del vencimiento actual.
      'mail', (select jsonb_build_object('status', m.status, 'sent_at', m.sent_at, 'attempts', m.attempts,
                                         'created_at', m.created_at)
                 from purchasing.price_lists l
                 join purchasing.outbound_messages m on m.source_table = 'price_lists' and m.source_id = l.id
                                                    and m.deleted_at is null
                where l.supplier_id = s.id and l.status = 'accepted' and l.deleted_at is null
                order by m.created_at desc limit 1))
  end
    from catalog.suppliers s
    left join purchasing.supplier_terms t on t.supplier_id = s.id and t.deleted_at is null
   where s.id = p_supplier_id and s.deleted_at is null
$$;
comment on function purchasing.price_list_request(uuid) is
  'Para la ficha del proveedor y de la lista: el texto del pedido de la lista nueva, el WhatsApp y el correo a los que va (solo si la sesión ve los proveedores) y cómo va el pedido por mail de la lista vigente. Nulo si la sesión no ve las listas del grupo.';
