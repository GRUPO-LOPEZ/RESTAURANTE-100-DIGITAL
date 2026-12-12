-- C7: la razón social del proveedor se guarda en mayúsculas, como en la factura; el nombre de fantasía, como se escribe.
-- Compras 408 da de alta proveedores en el grupo 1.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(8);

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

create temp table created (id uuid);
insert into created select pg_temp.q(pg_temp.u(408), $$ select purchasing.create_supplier(
  '00000000-0000-4000-8000-000000000001', '  alimentos creativos srl ', '', 'Alta de prueba')::text $$)::uuid;
select is((select s.name from catalog.suppliers s join created c on c.id = s.id),
  'ALIMENTOS CREATIVOS SRL', 'el alta guarda la razón social en mayúsculas y sin espacios de más');

update catalog.suppliers set trade_name = 'Alimentos Creativos' where id = (select id from created);
select is((select trade_name from catalog.suppliers where id = (select id from created)), 'Alimentos Creativos',
          'el nombre de fantasía queda como se escribe');

update catalog.suppliers set name = 'alimentos creativos s.r.l.' where id = (select id from created);
select is((select name from catalog.suppliers where id = (select id from created)), 'ALIMENTOS CREATIVOS S.R.L.',
          'cambiar la razón social también la pasa a mayúsculas');

select ok(exists (select 1 from audit.audit_events
                   where table_name = 'suppliers' and record_id = (select id from created) and action = 'insert'
                     and new_values ->> 'name' = 'ALIMENTOS CREATIVOS SRL'),
          'el alta queda en la auditoría con la razón social como se guardó');

select is((select count(*)::int from catalog.suppliers where deleted_at is null and name <> upper(btrim(name))), 0,
          'no queda ningún proveedor con la razón social en minúsculas (los del seed también se corrigieron)');

select is((select name from catalog.suppliers where id = pg_temp.u(902)), 'FRIGORÍFICO DEMO S.A.',
          'las letras con tilde también pasan a mayúsculas');

select has_trigger('catalog', 'suppliers', 'supplier_legal_name_upper', 'existe el trigger de la razón social');
select ok(not has_function_privilege('authenticated', 'catalog.supplier_legal_name_upper()', 'execute'),
          'la función del trigger no se puede llamar desde la app');

select * from finish();
rollback;
