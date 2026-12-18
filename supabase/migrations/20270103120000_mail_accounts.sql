-- El correo de salida de cada local (P5 de la revisión de staging de Soy, ADR-0086). Hasta acá había un solo correo,
-- cargado como secreto de la función de envío (ADR-0072) y sin pantalla. Ahora:
--   * las cuentas viven en org.mail_accounts, sin la contraseña: la contraseña va a Vault (vault.secrets) y la tabla
--     guarda solo su id, que tampoco se muestra;
--   * una cuenta del grupo es la principal: la usan los mensajes que no son de un local (los pedidos de lista de
--     precios) y los de un local sin correo propio (decisión de Joaco del 2026-12-09);
--   * cada local elige su cuenta (org.restaurants.mail_account_id); una cuenta sirve para varios locales;
--   * las administra quien tiene el permiso nuevo org.mail_accounts en todo el grupo (Superadministrador y Dirección
--     General, decisión de Joaco del 2026-12-09); elegir la de un local, quien edita el local (org.manage del local);
--   * «Conectado» sale de probar la conexión (la función mail-check) y de cada envío.

-- ---------------------------------------------------------------------------------------------------------------------
-- La tabla
-- ---------------------------------------------------------------------------------------------------------------------
-- ---------------------------------------------------------------------------------------------------------------------
-- El permiso
-- ---------------------------------------------------------------------------------------------------------------------
do $$
begin
  perform core.set_change_context('Permiso de correos de salida (P5 de Soy, ADR-0086)', 'maintenance');
  insert into core.permissions (code, module, action, name, sort_order, description, is_sensitive) values
    ('org.mail_accounts', 'org', 'mail_accounts', 'Administrar los correos de salida', 60,
     'Cargar las cuentas de correo desde las que salen los mails de compras, su contraseña de aplicación y cuál es la principal del grupo.',
     true);
  insert into core.role_permissions (role_id, permission_id)
  select r.id, p.id
    from (values ('general_management'), ('superadmin')) as v (role_code)
    join core.roles r on r.code = v.role_code and r.deleted_at is null
    join core.permissions p on p.code = 'org.mail_accounts' and p.deleted_at is null;
end
$$;

create type org.mail_status as enum ('untested', 'connected', 'failing');
comment on type org.mail_status is 'Estado de una cuenta de correo: sin probar, conectada o que no conecta.';

create table org.mail_accounts (
  id                uuid primary key default gen_random_uuid(),
  group_id          uuid not null references org.groups (id) on delete restrict,
  name              text not null,
  from_address      text not null,
  smtp_host         text not null,
  smtp_port         integer not null,
  username          text not null,
  is_primary        boolean not null default false,
  vault_secret_id   uuid,
  status            org.mail_status not null default 'untested',
  status_checked_at timestamptz,
  status_detail     text,
  created_at        timestamptz not null default now(),
  created_by        uuid references core.actors (id) on delete restrict,
  updated_at        timestamptz not null default now(),
  updated_by        uuid references core.actors (id) on delete restrict,
  deleted_at        timestamptz,
  deleted_by        uuid references core.actors (id) on delete restrict,
  constraint mail_accounts_name_check check (length(btrim(name)) between 1 and 80),
  constraint mail_accounts_from_check check (from_address ~* '^[^@\s<>]+@[^@\s<>]+\.[^@\s<>]+$'
                                              and length(from_address) <= 200),
  -- Un nombre de servidor de verdad (con punto, sin IP ni nombres internos): la función de servidor se conecta a él y
  -- no tiene que servir para tantear la red interna. La única excepción es el Mailpit local (inbucket:1025).
  constraint mail_accounts_host_check check (
    (length(smtp_host) <= 200 and smtp_host ~ '^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$' and smtp_host !~ '^[0-9.]+$'
     and lower(smtp_host) !~ '(^|\.)(localhost|local|internal|localdomain)$' and smtp_port <> 1025)
    or (smtp_host = 'inbucket' and smtp_port = 1025)),
  constraint mail_accounts_port_check check (smtp_port in (25, 465, 587, 1025, 2525)),
  constraint mail_accounts_username_check check (length(btrim(username)) between 1 and 200),
  constraint mail_accounts_detail_check check (status_detail is null or length(status_detail) <= 300),
  unique (id, group_id)
);
create index mail_accounts_group_idx on org.mail_accounts (group_id);
create index mail_accounts_created_by_idx on org.mail_accounts (created_by);
create index mail_accounts_updated_by_idx on org.mail_accounts (updated_by);
create index mail_accounts_deleted_by_idx on org.mail_accounts (deleted_by);
-- Una sola principal por grupo, y nombres sin repetir.
create unique index mail_accounts_primary_key on org.mail_accounts (group_id) where is_primary and deleted_at is null;
create unique index mail_accounts_name_key on org.mail_accounts (group_id, lower(btrim(name))) where deleted_at is null;
comment on table org.mail_accounts is
  'Cuentas de correo de salida del grupo (P5 de Soy, ADR-0086): desde dónde salen los mails a proveedores y personas. La contraseña nunca está acá: vive en Vault y solo la lee la función de envío con la clave de servidor. Las administra quien administra todo el grupo; se dan de baja, no se borran.';
comment on column org.mail_accounts.id is 'Identificador de la cuenta.';
comment on column org.mail_accounts.group_id is 'Grupo.';
comment on column org.mail_accounts.name is 'Cómo se la llama: «Compras RAGU».';
comment on column org.mail_accounts.from_address is 'Remitente que ven los proveedores.';
comment on column org.mail_accounts.smtp_host is 'Servidor de salida (Gmail: smtp.gmail.com).';
comment on column org.mail_accounts.smtp_port is 'Puerto: 465 (TLS) o 587 (STARTTLS); 1025 solo para el correo de prueba local.';
comment on column org.mail_accounts.username is 'Usuario de la cuenta (en Gmail, el correo).';
comment on column org.mail_accounts.is_primary is 'La principal del grupo: la usan los mensajes que no son de un local y los locales sin correo propio.';
comment on column org.mail_accounts.vault_secret_id is 'Id del secreto en Vault con la contraseña. No se muestra a nadie: solo lo usa la base.';
comment on column org.mail_accounts.status is 'Sin probar, conectada o que no conecta: lo marcan «Probar conexión» y cada envío.';
comment on column org.mail_accounts.status_checked_at is 'Cuándo se marcó el estado.';
comment on column org.mail_accounts.status_detail is 'Por qué no conecta, resumido y sin datos de la cuenta.';
comment on column org.mail_accounts.created_at is 'Alta.';
comment on column org.mail_accounts.created_by is 'Quién la dio de alta.';
comment on column org.mail_accounts.updated_at is 'Último cambio.';
comment on column org.mail_accounts.updated_by is 'Quién la cambió por última vez.';
comment on column org.mail_accounts.deleted_at is 'Baja lógica.';
comment on column org.mail_accounts.deleted_by is 'Quién la dio de baja.';

alter table org.mail_accounts enable row level security;
revoke all on org.mail_accounts from public, anon, authenticated, service_role;
-- Se lee todo menos el id del secreto.
grant select (id, group_id, name, from_address, smtp_host, smtp_port, username, is_primary, status, status_checked_at,
              status_detail, created_at, created_by, updated_at, updated_by, deleted_at, deleted_by)
  on org.mail_accounts to authenticated;
-- La ve quien administra todo el grupo, y quien edita un local del grupo (para elegirla en su ficha).
create policy mail_accounts_select on org.mail_accounts for select to authenticated
  using (deleted_at is null
         and (group_id in (select core.permitted_group_ids('org.mail_accounts'))
              or exists (select 1 from org.restaurants r
                          where r.group_id = mail_accounts.group_id and r.deleted_at is null
                            and r.id in (select core.permitted_restaurant_ids('org.manage')))));
create trigger set_control_columns before insert or update on org.mail_accounts
  for each row execute function core.set_control_columns();
create trigger log_change after insert or update or delete on org.mail_accounts
  for each row execute function audit.log_change();
create trigger reject_truncate before truncate on org.mail_accounts
  for each statement execute function core.reject_truncate();

-- El correo de cada local: vacío, el principal del grupo.
alter table org.restaurants add column mail_account_id uuid;
alter table org.restaurants add constraint restaurants_mail_account_fkey foreign key (mail_account_id, group_id)
  references org.mail_accounts (id, group_id) on delete restrict;
create index restaurants_mail_account_idx on org.restaurants (mail_account_id) where mail_account_id is not null;
comment on column org.restaurants.mail_account_id is
  'Correo de salida del local (P5 de Soy). Vacío: el principal del grupo.';

-- ---------------------------------------------------------------------------------------------------------------------
-- Guardar una cuenta (alta o cambio). La contraseña va a Vault y nunca vuelve; vacía al editar, queda la anterior.
-- ---------------------------------------------------------------------------------------------------------------------
create function org.save_mail_account(p_id uuid, p_group_id uuid, p_data jsonb, p_password text, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_acc      org.mail_accounts;
  v_group    uuid;
  v_id       uuid;
  v_secret   uuid;
  v_password text := nullif(p_password, '');
begin
  if p_id is not null then
    select * into v_acc from org.mail_accounts where id = p_id and deleted_at is null for update;
    v_group := v_acc.group_id;
  else
    v_group := p_group_id;
  end if;
  if v_group is null or (p_id is not null and v_acc.id is null)
     or not core.has_permission_in_group('org.mail_accounts', v_group) then
    return core.deny('org.save_mail_account', 'No tenés permiso para cargar los correos de salida.', null,
                     jsonb_build_object('mail_account_id', p_id), v_group, null, null);
  end if;
  perform org.check_keys(coalesce(p_data, '{}'::jsonb),
                         array['name', 'from_address', 'smtp_host', 'smtp_port', 'username', 'is_primary']);
  if p_id is null and v_password is null then
    raise exception 'Escribí la contraseña de aplicación del correo.' using errcode = '22023';
  end if;
  if v_password is not null and (length(v_password) > 200 or v_password ~ '[[:cntrl:]]') then
    raise exception 'La contraseña no es válida.' using errcode = '22023';
  end if;
  perform core.set_change_context(p_reason, 'manual');
  -- Si pasa a ser la principal, la anterior deja de serlo (en la misma transacción).
  if coalesce((p_data ->> 'is_primary')::boolean, false) then
    update org.mail_accounts set is_primary = false
     where group_id = v_group and is_primary and deleted_at is null and id is distinct from p_id;
  end if;
  if p_id is null then
    v_secret := vault.create_secret(v_password, null, 'Contraseña de un correo de salida (org.mail_accounts)');
    insert into org.mail_accounts (group_id, name, from_address, smtp_host, smtp_port, username, is_primary,
                                   vault_secret_id)
    values (v_group, btrim(p_data ->> 'name'), lower(btrim(p_data ->> 'from_address')),
            lower(btrim(coalesce(nullif(p_data ->> 'smtp_host', ''), 'smtp.gmail.com'))),
            coalesce(nullif(p_data ->> 'smtp_port', '')::integer, 465), btrim(p_data ->> 'username'),
            coalesce((p_data ->> 'is_primary')::boolean, false), v_secret)
    returning id into v_id;
  else
    v_id := p_id;
    if v_password is not null then
      if v_acc.vault_secret_id is null then
        v_secret := vault.create_secret(v_password, null, 'Contraseña de un correo de salida (org.mail_accounts)');
      else
        perform vault.update_secret(v_acc.vault_secret_id, v_password);
        v_secret := v_acc.vault_secret_id;
      end if;
    else
      v_secret := v_acc.vault_secret_id;
    end if;
    update org.mail_accounts
       set name         = coalesce(nullif(btrim(p_data ->> 'name'), ''), name),
           from_address = coalesce(lower(nullif(btrim(p_data ->> 'from_address'), '')), from_address),
           smtp_host    = coalesce(lower(nullif(btrim(p_data ->> 'smtp_host'), '')), smtp_host),
           smtp_port    = coalesce(nullif(p_data ->> 'smtp_port', '')::integer, smtp_port),
           username     = coalesce(nullif(btrim(p_data ->> 'username'), ''), username),
           is_primary   = coalesce((p_data ->> 'is_primary')::boolean, is_primary),
           vault_secret_id = v_secret,
           -- Otra contraseña u otro servidor: hay que volver a probarla.
           status       = case when v_password is not null
                                    or p_data ? 'smtp_host' or p_data ? 'smtp_port' or p_data ? 'username'
                               then 'untested'::org.mail_status else status end,
           status_detail = case when v_password is not null
                                     or p_data ? 'smtp_host' or p_data ? 'smtp_port' or p_data ? 'username'
                                then null else status_detail end
     where id = v_id;
  end if;
  return jsonb_build_object('result', 'applied', 'id', v_id);
exception
  when unique_violation then
    raise exception 'Ya hay un correo con ese nombre.' using errcode = '23505';
  when check_violation then
    raise exception 'Revisá los datos del correo: el remitente, el servidor o el puerto.' using errcode = '23514';
end
$$;
comment on function org.save_mail_account(uuid, uuid, jsonb, text, text) is
  'Da de alta o cambia una cuenta de correo de salida (org.mail_accounts de grupo, con motivo). La contraseña va a Vault y nunca se devuelve; al editar, vacía deja la anterior. Marcar una como principal desmarca la anterior. Otra contraseña o servidor la deja «sin probar».';
revoke execute on function org.save_mail_account(uuid, uuid, jsonb, text, text) from public, anon;
grant execute on function org.save_mail_account(uuid, uuid, jsonb, text, text) to authenticated;

-- Dar de baja: no si es la principal o si un local la usa.
create function org.archive_mail_account(p_id uuid, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_acc   org.mail_accounts;
  v_users text;
begin
  select * into v_acc from org.mail_accounts where id = p_id and deleted_at is null for update;
  if v_acc.id is null or not core.has_permission_in_group('org.mail_accounts', v_acc.group_id) then
    return core.deny('org.archive_mail_account', 'No tenés permiso para dar de baja este correo.', null,
                     jsonb_build_object('mail_account_id', p_id), v_acc.group_id, null, null);
  end if;
  if v_acc.is_primary then
    raise exception 'Es el correo principal: elegí otro como principal antes de darlo de baja.' using errcode = '23514';
  end if;
  select string_agg(r.name, ', ' order by r.name) into v_users
    from org.restaurants r where r.mail_account_id = p_id and r.deleted_at is null;
  if v_users is not null then
    raise exception 'Lo usan estos locales: %. Elegiles otro correo antes de darlo de baja.', v_users
      using errcode = '23514';
  end if;
  perform core.set_change_context(p_reason, 'manual');
  -- La contraseña no es historia: al dar de baja se borra de Vault (la fila queda, sin secreto).
  update org.mail_accounts set vault_secret_id = null where id = p_id;
  delete from vault.secrets where id = v_acc.vault_secret_id;
  update org.mail_accounts set deleted_at = now(), deleted_by = core.current_actor_id() where id = p_id;
  return jsonb_build_object('result', 'applied', 'id', p_id);
end
$$;
comment on function org.archive_mail_account(uuid, text) is
  'Da de baja (lógica) una cuenta de correo de salida que no es la principal ni la usa un local. org.mail_accounts de grupo y motivo.';
revoke execute on function org.archive_mail_account(uuid, text) from public, anon;
grant execute on function org.archive_mail_account(uuid, text) to authenticated;

-- El correo de un local: quien edita el local. Null: el principal.
create function org.set_restaurant_mail_account(p_restaurant_id uuid, p_mail_account_id uuid, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_r org.restaurants;
begin
  select * into v_r from org.restaurants where id = p_restaurant_id and deleted_at is null for update;
  perform org.require(v_r.id is not null and core.has_permission('org.manage', p_restaurant_id),
                      'elegir el correo de este local');
  if p_mail_account_id is not null
     and not exists (select 1 from org.mail_accounts a
                      where a.id = p_mail_account_id and a.group_id = v_r.group_id and a.deleted_at is null) then
    raise exception 'Ese correo no es de este grupo.' using errcode = '22023';
  end if;
  perform core.set_change_context(p_reason, 'manual');
  update org.restaurants set mail_account_id = p_mail_account_id where id = p_restaurant_id;
  return jsonb_build_object('result', 'applied', 'restaurant_id', p_restaurant_id);
end
$$;
comment on function org.set_restaurant_mail_account(uuid, uuid, text) is
  'Elige el correo de salida de un local (quien edita el local, con motivo). Null: el principal del grupo.';
revoke execute on function org.set_restaurant_mail_account(uuid, uuid, text) from public, anon;
grant execute on function org.set_restaurant_mail_account(uuid, uuid, text) to authenticated;

-- Si la persona puede probar la conexión de una cuenta (la función mail-check lo pregunta con su sesión).
create function org.can_manage_mail_account(p_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from org.mail_accounts a
                  where a.id = p_id and a.deleted_at is null
                    and core.has_permission_in_group('org.mail_accounts', a.group_id));
$$;
comment on function org.can_manage_mail_account(uuid) is
  'Si la sesión administra el grupo de esa cuenta de correo (para «Probar conexión»).';
revoke execute on function org.can_manage_mail_account(uuid) from public, anon;
grant execute on function org.can_manage_mail_account(uuid) to authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- Solo para la clave de servidor (las funciones de envío y de prueba).
-- ---------------------------------------------------------------------------------------------------------------------
-- La cuenta con su contraseña descifrada. Nunca se otorga a una persona.
create function purchasing.mail_account_credentials(p_id uuid)
returns table (id uuid, from_address text, smtp_host text, smtp_port integer, username text, password text)
language sql
stable
security definer
set search_path = ''
as $$
  select a.id, a.from_address, a.smtp_host, a.smtp_port, a.username, s.decrypted_secret
    from org.mail_accounts a
    join vault.decrypted_secrets s on s.id = a.vault_secret_id
   where a.id = p_id and a.deleted_at is null;
$$;
comment on function purchasing.mail_account_credentials(uuid) is
  'Solo para la clave de servidor: los datos de una cuenta de correo con su contraseña de Vault, para mandar o probar.';
revoke execute on function purchasing.mail_account_credentials(uuid) from public, anon, authenticated;
-- Van en purchasing, como las demás de la función de envío: la clave de servidor no entra al esquema org (M5).
grant execute on function purchasing.mail_account_credentials(uuid) to service_role;

-- Marca el estado de una cuenta (después de probarla o de un envío).
-- El estado llega como texto: la clave de servidor no entra a org (M5) y no puede usar el tipo org.mail_status.
create function purchasing.mark_mail_account(p_id uuid, p_status text, p_detail text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_status org.mail_status;
begin
  if p_status not in ('connected', 'failing') then
    raise exception 'Estado de correo inválido.' using errcode = '22023';
  end if;
  v_status := p_status::org.mail_status;
  perform core.set_change_context('Estado del correo de salida', 'edge_function');
  update org.mail_accounts
     set status = v_status, status_checked_at = now(),
         status_detail = case when v_status = 'connected' then null else left(p_detail, 300) end
   where id = p_id and deleted_at is null
     and (status is distinct from v_status or status_checked_at is null
          or status_checked_at < now() - interval '1 hour'
          or status_detail is distinct from left(p_detail, 300));
end
$$;
comment on function purchasing.mark_mail_account(uuid, text, text) is
  'Solo para la clave de servidor: marca si una cuenta de correo conecta o no (con el motivo resumido).';
revoke execute on function purchasing.mark_mail_account(uuid, text, text) from public, anon, authenticated;
grant execute on function purchasing.mark_mail_account(uuid, text, text) to service_role;

-- El local de un mensaje: el del registro que lo originó, si esa tabla tiene local (por ejemplo, el aviso por factura
-- o el de la contribución por cubierto). Los pedidos de lista y los resúmenes por persona no tienen.
create function purchasing.message_restaurant(p_source_table text, p_source_id uuid)
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  -- Una lista explícita de las tablas de Compras que tienen local (las demás, como los pedidos de lista o los mails
  -- de la carta, salen por el principal). Una tabla nueva que encole mensajes de un local se suma acá.
  select case p_source_table
           when 'purchase_orders' then (select restaurant_id from purchasing.purchase_orders where id = p_source_id)
           when 'invoices'        then (select restaurant_id from purchasing.invoices where id = p_source_id)
           when 'receipts'        then (select restaurant_id from purchasing.receipts where id = p_source_id)
           when 'payments'        then (select restaurant_id from purchasing.payments where id = p_source_id)
           when 'payment_orders'  then (select restaurant_id from purchasing.payment_orders where id = p_source_id)
         end
$$;
comment on function purchasing.message_restaurant(text, uuid) is
  'Interna: el local del registro que originó un mensaje, si su tabla tiene local; si no, null.';
revoke execute on function purchasing.message_restaurant(text, uuid) from public, anon, authenticated;

-- Con qué cuenta sale cada mensaje: la del local, o la principal del grupo. Null: ninguna (queda en cola).
create function purchasing.message_mail_accounts(p_ids uuid[])
returns table (message_id uuid, mail_account_id uuid)
language sql
stable
security definer
set search_path = ''
as $$
  select m.id,
         coalesce((select r.mail_account_id from org.restaurants r
                    join org.mail_accounts a on a.id = r.mail_account_id and a.deleted_at is null
                   where r.id = purchasing.message_restaurant(m.source_table, m.source_id)),
                  (select a.id from org.mail_accounts a
                    where a.group_id = m.group_id and a.is_primary and a.deleted_at is null))
    from purchasing.outbound_messages m
   where m.id = any(p_ids);
$$;
comment on function purchasing.message_mail_accounts(uuid[]) is
  'Solo para la clave de servidor: la cuenta de correo con la que sale cada mensaje (la del local del mensaje o la principal del grupo; null si no hay ninguna).';
revoke execute on function purchasing.message_mail_accounts(uuid[]) from public, anon, authenticated;
grant execute on function purchasing.message_mail_accounts(uuid[]) to service_role;

-- Un mensaje tomado que no tiene con qué cuenta salir vuelve a la cola sin gastar el intento: así no termina en
-- «falló» mientras nadie cargó el correo (queda esperando, como antes de configurar el Gmail).
create function purchasing.release_messages(p_ids uuid[])
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform core.set_change_context('Envío sin correo de salida cargado', 'edge_function');
  update purchasing.outbound_messages
     set attempts = greatest(attempts - 1, 0), next_attempt_at = now() + interval '10 minutes'
   where id = any(p_ids) and status = 'queued' and deleted_at is null;
end
$$;
comment on function purchasing.release_messages(uuid[]) is
  'Solo para la clave de servidor: devuelve a la cola, sin gastar el intento, los mensajes que no tienen cuenta de correo con la que salir.';
revoke execute on function purchasing.release_messages(uuid[]) from public, anon, authenticated;
grant execute on function purchasing.release_messages(uuid[]) to service_role;
