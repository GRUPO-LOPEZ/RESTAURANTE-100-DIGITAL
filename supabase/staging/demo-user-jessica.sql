-- C6 de la revisión de staging de Soy: la cuenta de Jessica (encargada de administración) con el rol Controller, para
-- que revise Proveedores, Facturas y Pagos. SOLO STAGING Y DATOS FICTICIOS: el correo es de prueba (@ejemplo.test).
--
-- No es una migración ni va en seed.sql. Se corre desde Actions → Publicar en staging → «Crear la cuenta de Jessica»,
-- con la contraseña en el secreto STAGING_JESSICA_PASSWORD (nunca escrita acá). Se puede correr más de una vez: si la
-- cuenta ya está, no cambia nada (para cambiar la contraseña, se usa «Olvidé mi contraseña» desde la ficha o el panel).
--
-- El rol Controller exige doble verificación: en el primer ingreso la pantalla le pide activarla, y esa activación la
-- hace Jessica con su celular (junto a Joaco). Hasta entonces no entra a nada más.
-- Se niega a correr si la base tiene otro grupo que no sea el ficticio de prueba: en producción no hace nada.

\set ON_ERROR_STOP on

\getenv jessica_password JESSICA_PASSWORD
\if :{?jessica_password}
\else
  do $$ begin raise exception 'Falta JESSICA_PASSWORD (la contraseña de la cuenta de Jessica).'; end $$;
\endif
\getenv run_id GITHUB_RUN_ID
\if :{?run_id}
  \set change_reason 'Cuenta de Jessica con rol Controller en staging (C6; corrida ' :run_id ' de GitHub Actions)'
\else
  \set change_reason 'Cuenta de Jessica con rol Controller en staging (C6; a mano)'
\endif

-- La única sentencia que lleva la contraseña, y es una consulta: valida y calcula el hash con el costo de Supabase
-- Auth (10); de acá en adelante solo se usa el hash.
select length(:'jessica_password') >= 16
         and :'jessica_password' ~ '[A-Za-z]'
         and :'jessica_password' ~ '[0-9]' as password_ok,
       extensions.crypt(:'jessica_password', extensions.gen_salt('bf', 10)) as jessica_hash \gset
\unset jessica_password
\if :password_ok
\else
  do $$ begin raise exception 'JESSICA_PASSWORD tiene que tener al menos 16 caracteres, con letras y números.'; end $$;
\endif

begin;

do $$
begin
  if not exists (select 1 from org.groups where id = '00000000-0000-4000-8000-000000000001')
     or exists (select 1 from org.groups where id <> '00000000-0000-4000-8000-000000000001') then
    raise exception 'Esta base no es solo la del grupo ficticio de prueba: la cuenta de Jessica no se crea acá.';
  end if;
  if not exists (select 1 from core.roles where code = 'controller' and deleted_at is null) then
    raise exception 'No existe el rol Controller.';
  end if;
end
$$;

select 1 as change_context_set
  from (select core.set_change_context(:'change_reason', 'maintenance')) as x \gset

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
  confirmation_token, recovery_token, email_change_token_new, email_change
)
select '00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-000000000421', 'authenticated', 'authenticated',
       'jessica@ejemplo.test', :'jessica_hash', now(),
       '{"provider": "email", "providers": ["email"]}',
       jsonb_build_object('first_name', 'Jessica', 'last_name', 'Administración'),
       now(), now(), '', '', '', ''
 where not exists (select 1 from auth.users where id = '00000000-0000-4000-8000-000000000421');

insert into auth.identities (id, user_id, provider_id, provider, identity_data, last_sign_in_at, created_at, updated_at)
select gen_random_uuid(), '00000000-0000-4000-8000-000000000421', '00000000-0000-4000-8000-000000000421', 'email',
       jsonb_build_object('sub', '00000000-0000-4000-8000-000000000421', 'email', 'jessica@ejemplo.test',
                          'email_verified', true),
       null, now(), now()
 where not exists (select 1 from auth.identities where user_id = '00000000-0000-4000-8000-000000000421');

insert into core.user_memberships (user_id, group_id)
select '00000000-0000-4000-8000-000000000421', '00000000-0000-4000-8000-000000000001'
 where not exists (select 1 from core.user_memberships
                    where user_id = '00000000-0000-4000-8000-000000000421'
                      and group_id = '00000000-0000-4000-8000-000000000001');

insert into core.user_role_assignments (user_id, role_id, scope_type, group_id)
select '00000000-0000-4000-8000-000000000421', r.id, 'group', '00000000-0000-4000-8000-000000000001'
  from core.roles r
 where r.code = 'controller' and r.deleted_at is null
   and not exists (select 1 from core.user_role_assignments a
                    where a.user_id = '00000000-0000-4000-8000-000000000421' and a.role_id = r.id and a.deleted_at is null);

update core.user_profiles set job_title = 'Encargada de administración'
 where id = '00000000-0000-4000-8000-000000000421';

commit;

\echo 'Listo: jessica@ejemplo.test (Controller, con doble verificación a activar en el primer ingreso).'
