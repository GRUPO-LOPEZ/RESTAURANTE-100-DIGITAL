-- El correo de salida de cada local (P5 de Soy, ADR-0086). Personas del seed: ...0401 superadministrador, ...0402
-- Dirección General, ...0403 directora de Demo Pastas (marca), ...0404 gerente de ...0201, ...0409 cocinera.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(33);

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
    v := 'ERROR ' || sqlerrm;
  end;
  reset role;
  perform set_config('request.jwt.claims', '', true);
  return v;
end
$$;
create function pg_temp.u(p_n int) returns uuid language sql as $$
  select format('00000000-0000-4000-8000-%s', lpad(p_n::text, 12, '0'))::uuid
$$;
create function pg_temp.acc(p_name text) returns uuid language sql as $$
  select id from org.mail_accounts where name = p_name and deleted_at is null
$$;
create function pg_temp.save(p_user int, p_id uuid, p_data jsonb, p_password text, p_reason text default 'Correo de compras nuevo')
returns text language sql as $$
  select pg_temp.q(pg_temp.u(p_user), format('select org.save_mail_account(%L, %L, %L, %L, %L) ->> ''result''',
                                              p_id, pg_temp.u(1), p_data, p_password, p_reason))
$$;

-- ---------------------------------------------------------------------------------------------------------------------
-- Quién carga los correos
-- ---------------------------------------------------------------------------------------------------------------------
select is(pg_temp.save(401, null, '{"name": "Compras del grupo", "from_address": "compras@ejemplo.test", "username": "compras@ejemplo.test", "is_primary": true}', 'clave-de-aplicacion-1'),
  'applied', 'el Superadministrador da de alta el correo principal');
select is(pg_temp.save(401, null, '{"name": "Compras Pastas", "from_address": "pastas@ejemplo.test", "smtp_host": "inbucket", "smtp_port": 1025, "username": "pastas@ejemplo.test"}', 'clave-de-aplicacion-2'),
  'applied', 'y otro');
select is(pg_temp.save(402, null, '{"name": "De Direccion", "from_address": "d@ejemplo.test", "username": "d@ejemplo.test"}', 'otra-clave'),
  'applied', 'Dirección General también (org.mail_accounts)');
select is(pg_temp.save(403, null, '{"name": "De la marca", "from_address": "marca@ejemplo.test", "username": "marca@ejemplo.test"}', 'otra-clave'),
  'denied', 'la directora de una marca no carga correos (es del grupo)');
select is(pg_temp.save(404, null, '{"name": "Del gerente", "from_address": "g@ejemplo.test", "username": "g@ejemplo.test"}', 'otra-clave'),
  'denied', 'el gerente tampoco');
select alike(pg_temp.save(401, null, '{"name": "Sin clave", "from_address": "x@ejemplo.test", "username": "x@ejemplo.test"}', ''),
  'ERROR Escribí la contraseña de aplicación del correo.%', 'sin contraseña no se da de alta');
select alike(pg_temp.save(401, null, '{"name": "Mal remitente", "from_address": "no-es-un-correo", "username": "x@ejemplo.test"}', 'clave'),
  'ERROR Revisá los datos del correo%', 'un remitente que no es un correo no se guarda');
select alike(pg_temp.save(401, null, '{"name": "Compras Pastas", "from_address": "otra@ejemplo.test", "username": "x@ejemplo.test"}', 'clave'),
  'ERROR Ya hay un correo con ese nombre.%', 'el nombre no se repite');
select alike(pg_temp.save(401, null, '{"name": "Motivo basura", "from_address": "y@ejemplo.test", "username": "y@ejemplo.test"}', 'clave', ''),
  'ERROR%', 'sin motivo no se guarda');

-- ---------------------------------------------------------------------------------------------------------------------
-- La contraseña: en Vault, y en ningún otro lado
-- ---------------------------------------------------------------------------------------------------------------------
select is((select s.decrypted_secret from vault.decrypted_secrets s
            join org.mail_accounts a on a.vault_secret_id = s.id where a.id = pg_temp.acc('Compras del grupo')),
  'clave-de-aplicacion-1', 'la contraseña está en Vault');
select is((select count(*)::int from audit.audit_events e where e.table_name = 'mail_accounts'
            and (e.new_values::text like '%clave-de-aplicacion%' or e.old_values::text like '%clave-de-aplicacion%')),
  0, 'la auditoría no tiene la contraseña');
select is(pg_temp.q(pg_temp.u(401), 'select vault_secret_id::text from org.mail_accounts limit 1'),
  'ERROR permission denied for table mail_accounts', 'nadie lee el id del secreto');
select is(pg_temp.q(pg_temp.u(401), format('select count(*)::text from org.mail_account_credentials(%L)', pg_temp.acc('Compras del grupo'))),
  'ERROR permission denied for function mail_account_credentials', 'ni las credenciales, que son solo de la función de envío');
select is(pg_temp.q(pg_temp.u(401), format('select count(*)::text from vault.decrypted_secrets')),
  'ERROR permission denied for schema vault', 'ni Vault');
select ok(pg_temp.q(pg_temp.u(401), 'select count(*)::text from org.mail_accounts') = '3',
  'el Superadministrador ve las tres cuentas (sin la contraseña)');

-- Cambiar sin contraseña deja la anterior; con una nueva, la cambia y queda «sin probar».
select org.mark_mail_account(pg_temp.acc('Compras del grupo'), 'connected', null);
select is(pg_temp.save(401, pg_temp.acc('Compras del grupo'), '{"name": "Compras del grupo LF"}', ''),
  'applied', 'se cambia el nombre sin tocar la contraseña');
select is((select s.decrypted_secret || '/' || a.status from vault.decrypted_secrets s
            join org.mail_accounts a on a.vault_secret_id = s.id where a.id = pg_temp.acc('Compras del grupo LF')),
  'clave-de-aplicacion-1/connected', 'la contraseña y el estado siguen');
select is(pg_temp.save(401, pg_temp.acc('Compras del grupo LF'), '{}', 'clave-nueva-3', 'Cambio de la contraseña'),
  'applied', 'se cambia la contraseña');
select is((select s.decrypted_secret || '/' || a.status from vault.decrypted_secrets s
            join org.mail_accounts a on a.vault_secret_id = s.id where a.id = pg_temp.acc('Compras del grupo LF')),
  'clave-nueva-3/untested', 'con la nueva, vuelve a «sin probar»');

-- Una sola principal por grupo.
select is(pg_temp.save(401, pg_temp.acc('Compras Pastas'), '{"is_primary": true}', '', 'Pasa a ser el principal'),
  'applied', 'otra pasa a ser la principal');
select is((select string_agg(name, ',') from org.mail_accounts where is_primary and deleted_at is null),
  'Compras Pastas', 'y la anterior deja de serlo');

-- ---------------------------------------------------------------------------------------------------------------------
-- El correo de cada local
-- ---------------------------------------------------------------------------------------------------------------------
select is(pg_temp.q(pg_temp.u(404), format('select org.set_restaurant_mail_account(%L, %L, %L) ->> ''result''',
                                            pg_temp.u(201), pg_temp.acc('Compras del grupo LF'), 'Correo del local')),
  'applied', 'el gerente elige el correo de su local');
select is(pg_temp.q(pg_temp.u(404), 'select count(*)::text from org.mail_accounts'), '3',
  'y ve las cuentas del grupo para elegir');
select alike(pg_temp.q(pg_temp.u(404), format('select org.set_restaurant_mail_account(%L, %L, %L) ->> ''result''',
                                               pg_temp.u(202), pg_temp.acc('Compras del grupo LF'), 'Correo del local')),
  'ERROR No tenés permiso%', 'no el de otro local');
select is(pg_temp.q(pg_temp.u(409), 'select count(*)::text from org.mail_accounts'), '0', 'la cocinera no ve los correos');
select alike(pg_temp.q(pg_temp.u(401), format('select org.archive_mail_account(%L, %L) ->> ''result''',
                                               pg_temp.acc('Compras del grupo LF'), 'Ya no se usa')),
  'ERROR Lo usan estos locales: Demo Pastas Centro%', 'un correo en uso no se da de baja, y dice quién lo usa');
select alike(pg_temp.q(pg_temp.u(401), format('select org.archive_mail_account(%L, %L) ->> ''result''',
                                               pg_temp.acc('Compras Pastas'), 'Ya no se usa')),
  'ERROR Es el correo principal%', 'ni el principal');

-- ---------------------------------------------------------------------------------------------------------------------
-- Con qué cuenta sale cada mensaje
-- ---------------------------------------------------------------------------------------------------------------------
insert into purchasing.outbound_messages (id, group_id, channel, target, subject, body, source_table, source_id)
select pg_temp.u(48001), pg_temp.u(1), 'email', 'proveedor@ejemplo.test', 'Pedido de lista', 'Cuerpo', 'price_lists', l.id
  from purchasing.price_lists l limit 1;
select is((select mail_account_id from purchasing.message_mail_accounts(array[pg_temp.u(48001)])),
  pg_temp.acc('Compras Pastas'), 'un pedido de lista (sin local) sale por el principal');
-- Un mensaje de un local con correo propio sale por el suyo (una fuente con local: un aviso por factura).
select is(purchasing.message_restaurant('restaurants', pg_temp.u(201)), null::uuid,
  'una tabla fuera de los esquemas de mensajes no se consulta');
update org.mail_accounts set is_primary = false where is_primary;
select is((select mail_account_id from purchasing.message_mail_accounts(array[pg_temp.u(48001)])),
  null::uuid, 'sin principal ni correo del local, ninguno: queda en cola');

-- La lista de funciones con grant a authenticated (la 050) suma las nuevas; esta prueba lo deja anotado.
select ok(has_function_privilege('authenticated', 'org.can_manage_mail_account(uuid)', 'execute'),
  'probar la conexión lo pregunta la sesión de la persona');

-- La función de envío entra a org solo para pedir las credenciales y marcar el estado: ninguna tabla.
select ok(has_schema_privilege('service_role', 'org', 'usage'), 'la clave de servidor entra al esquema org');
select is((select count(*)::int from pg_class c join pg_namespace n on n.oid = c.relnamespace
            where n.nspname = 'org' and c.relkind in ('r', 'v', 'm')
              and (has_table_privilege('service_role', c.oid, 'select') or has_table_privilege('service_role', c.oid, 'insert')
                   or has_table_privilege('service_role', c.oid, 'update') or has_table_privilege('service_role', c.oid, 'delete'))),
  0, 'pero no lee ni escribe ninguna tabla de org');

select * from finish();
rollback;
