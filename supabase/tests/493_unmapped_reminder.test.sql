-- M6 (revisión de staging de Soy, c08): los artículos sin mapear en «Requiere atención» del Inicio y el recordatorio a
-- los 2 días. Personas del seed: ...0405 chef (mapea), ...0408 compras (ve la cola, no mapea), ...0409 cocinero.
begin;
create extension if not exists pgtap with schema extensions;

select plan(9);

create function pg_temp.q(p_user uuid, p_sql text)
returns text
language plpgsql
as $$
declare
  v text;
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', p_user, 'role', 'authenticated', 'aal', 'aal2')::text, true);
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

-- Arranca sin pendientes viejos ni avisos de recordatorio: la prueba no depende de lo que dejó el seed.
update purchasing.unmapped_articles set status = 'discarded', resolved_at = now() where status = 'pending';
delete from core.notifications where kind = 'unmapped_article';

-- 1. El conteo del Inicio.
select is(pg_temp.q(pg_temp.u(405), 'select purchasing.pending_unmapped_count()'), '0',
          'el chef, sin pendientes: 0 (un cero real, no «sin datos»)');

insert into purchasing.unmapped_articles (group_id, supplier_id, raw_name, found_in)
values (pg_temp.u(1), pg_temp.u(904), 'Lentejas M6 x 5 kg', 'price_list'),
       (pg_temp.u(1), pg_temp.u(904), 'Arvejas M6 x 5 kg', 'price_list');

select is(pg_temp.q(pg_temp.u(405), 'select purchasing.pending_unmapped_count()'), '2',
          'el chef cuenta los 2 pendientes');
select is(pg_temp.q(pg_temp.u(408), 'select purchasing.pending_unmapped_count()'), null,
          'Compras ve la cola pero no mapea: no es su tarea, null');
select is(pg_temp.q(pg_temp.u(409), 'select purchasing.pending_unmapped_count()'), null,
          'el cocinero: null');

update purchasing.unmapped_articles set status = 'discarded', resolved_at = now() where raw_name = 'Arvejas M6 x 5 kg';
select is(pg_temp.q(pg_temp.u(405), 'select purchasing.pending_unmapped_count()'), '1',
          'uno descartado deja de contarse');

-- 2. El recordatorio: al día siguiente no avisa; a los 2 días, una vez; el mismo día no repite.
select is(purchasing.remind_unmapped_articles(now() + interval '1 day'), 0, 'con 1 día no recuerda');
select is(purchasing.remind_unmapped_articles(now() + interval '50 hours'), 1, 'a los 2 días recuerda al grupo');
select ok(exists (select 1 from core.notifications
                   where kind = 'unmapped_article' and recipient_user_id = pg_temp.u(405)
                     and title = 'Un artículo sigue sin mapear hace 2 días' and link = '/materias-primas/sin-mapear'),
          'el chef recibe «Un artículo sigue sin mapear hace 2 días»');
select is(purchasing.remind_unmapped_articles(now() + interval '51 hours'), 0, 'la misma jornada no repite');

select * from finish();
rollback;
