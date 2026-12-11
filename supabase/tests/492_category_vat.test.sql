-- M4 de la revisión de Soy: el IVA lo define el rubro. Se guarda en la ficha del rubro con motivo (y queda revisado), la
-- alícuota tiene que ser una de las de ARCA, la Cocinera no lo cambia, queda en la auditoría y la ficha lo devuelve.
-- Seed: Verduras y frutas (MP-VER, ...0701) y Harinas y pastas secas (...0705) al 10,5 %; el resto, al 21 %.
-- Personas: ...0408 compras, ...0409 cocinera.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(15);

create function pg_temp.u(n integer) returns uuid language sql as $$
  select ('00000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid
$$;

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

-- 1 y 2. El seed: el tomate y el arroz, al 10,5 %; el aceite, al 21 %.
select is((select vat_rate from catalog.ingredient_categories where id = pg_temp.u(701)), 10.5::numeric(4,1),
          'Verduras y frutas va al 10,5 %');
select is((select vat_rate from catalog.ingredient_categories where id = pg_temp.u(706)), 21::numeric(4,1),
          'Aceites y grasas, al 21 %');

-- 3. La tabla no acepta una alícuota que no existe.
select throws_ok($$update catalog.ingredient_categories set vat_rate = 19 where id = '00000000-0000-4000-8000-000000000706'$$,
                 '23514', null, 'una alícuota que no existe se rechaza');

-- 4 a 6. Un rubro sin revisar: Compras lo guarda con motivo y queda revisado y en la auditoría.
update catalog.ingredient_categories set vat_confirmed_at = null where id = pg_temp.u(706);
select is(pg_temp.q(pg_temp.u(408),
  $$select recipes.save_top_category('purchase', id, updated_at, '{"vat_rate": 10.5}', 'El aceite va al 10,5 % según ARCA') ->> 'result'
      from catalog.ingredient_categories where id = '00000000-0000-4000-8000-000000000706'$$),
  'applied', 'Compras cambia el IVA del rubro con motivo');
select is((select (vat_rate, vat_confirmed_at is not null)::text from catalog.ingredient_categories where id = pg_temp.u(706)),
          '(10.5,t)', 'queda en 10,5 % y revisado');
select ok(exists (select 1 from audit.audit_events
                   where table_name = 'ingredient_categories' and record_id = pg_temp.u(706)
                     and new_values ->> 'vat_rate' = '10.5' and reason = 'El aceite va al 10,5 % según ARCA'),
          'el cambio queda en la auditoría con su motivo');

-- 7. Una alícuota que no existe, desde la ficha.
select is(pg_temp.q(pg_temp.u(408),
  $$select recipes.save_top_category('purchase', id, updated_at, '{"vat_rate": 19}', 'Alícuota inventada') ->> 'result'
      from catalog.ingredient_categories where id = '00000000-0000-4000-8000-000000000706'$$),
  'ERROR El IVA es 0; 2,5; 5; 10,5; 21 o 27 %.', 'desde la ficha tampoco');

-- 8 y 9. La Cocinera no lo cambia.
select is(pg_temp.q(pg_temp.u(409),
  format($f$select recipes.save_top_category('purchase', %L, %L, '{"vat_rate": 27}', 'Cambio sin permiso') ->> 'result'$f$,
         pg_temp.u(706), (select updated_at from catalog.ingredient_categories where id = pg_temp.u(706)))),
  'denied', 'la Cocinera no cambia el IVA del rubro');
select is((select vat_rate from catalog.ingredient_categories where id = pg_temp.u(706)), 10.5::numeric(4,1),
          'y queda como estaba');

-- 10 y 11. La ficha devuelve el IVA y si está revisado.
select is(pg_temp.q(pg_temp.u(408),
  $$select (recipes.top_category_sheet('purchase', '00000000-0000-4000-8000-000000000701') ->> 'vat_rate')$$),
  '10.5', 'la ficha del rubro trae su IVA');
update catalog.ingredient_categories set vat_confirmed_at = null where id = pg_temp.u(701);
select is(pg_temp.q(pg_temp.u(408),
  $$select (recipes.top_category_sheet('purchase', '00000000-0000-4000-8000-000000000701') ->> 'vat_confirmed')$$),
  'false', 'y si no está revisado, lo dice');

-- 12 y 13. Tipos de las columnas.
select col_type_is('catalog', 'ingredient_categories', 'vat_rate', 'numeric(4,1)', 'el IVA es un número con un decimal');
select col_type_is('catalog', 'ingredient_categories', 'vat_confirmed_at', 'timestamp with time zone', 'la revisión es una fecha y hora');

-- 14. Un subrubro no tiene IVA propio: hereda el de su rubro.
select throws_ok($$insert into catalog.ingredient_categories (group_id, parent_id, name, vat_rate)
                    values ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000706', 'Aceites de oliva', 10.5)$$,
                 '23514', null, 'un subrubro no tiene IVA propio');

-- 15. El IVA llega como número, no como texto.
select matches(pg_temp.q(pg_temp.u(408),
  $$select recipes.save_top_category('purchase', id, updated_at, '{"vat_rate": "21"}', 'IVA escrito como texto') ->> 'result'
      from catalog.ingredient_categories where id = '00000000-0000-4000-8000-000000000706'$$),
  '^ERROR', 'un IVA escrito como texto se rechaza');

select * from finish();
rollback;
