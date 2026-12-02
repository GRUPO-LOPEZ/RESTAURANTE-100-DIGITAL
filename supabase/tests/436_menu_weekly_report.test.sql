-- Fase 4, Prompt 3 (ADR-0076): el informe semanal de la carta (C1, plantilla fija, sin IA). Quién lo recibe (Dirección,
-- Director de Marca y Gerente, que ven márgenes), una sección por local que ve, la cobertura de datos, la fecha de los
-- datos, las 3 acciones de la semana y una sola vez por persona y semana.
-- Personas: 402 y 412 Dirección, 403 Director de Marca (Pastas), 404 Gerente (Centro), 411 Gerente (Centro y Norte),
-- 405 Chef, 407 Controller, 408 Compras.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(12);

create function pg_temp.u(p_n int) returns uuid language sql as $$
  select format('00000000-0000-4000-8000-%s', lpad(p_n::text, 12, '0'))::uuid
$$;
create function pg_temp.mail(p_user int) returns text language sql as $$
  select m.body from purchasing.outbound_messages m join core.user_profiles p on lower(p.email) = lower(m.target)
   where m.source_table = 'menu_weekly_reports' and p.id = pg_temp.u(p_user)
$$;
create temporary table w as select date_trunc('week', recipes.today())::date - 7 as monday;

select is(menu.send_weekly_reports(), 5, 'los lunes sale el informe de la semana cerrada a 5 personas');
select is((select string_agg(p.email, ',' order by p.email collate "C")
             from menu.weekly_report_deliveries d join core.user_profiles p on p.id = d.user_id),
          'direccion2@ejemplo.test,direccion@ejemplo.test,director@ejemplo.test,gerente2@ejemplo.test,gerente@ejemplo.test',
          'a Dirección, al Director de Marca y a los Gerentes; no al Chef, al Controller ni a Compras');
select ok((select bool_and(d.week_start = (select monday from w)) from menu.weekly_report_deliveries d),
          'la semana informada es la que cerró (de lunes a domingo)');
select is((select count(*)::int from purchasing.outbound_messages where source_table = 'menu_weekly_reports'), 5,
          'un mail por persona, aunque vea varios locales');
select ok(pg_temp.mail(402) like format('Informe semanal de la carta. Semana del %s al %s. Datos al %%',
                                        to_char((select monday from w), 'DD/MM'),
                                        to_char((select monday from w) + 6, 'DD/MM/YYYY')),
          'empieza con la semana y la fecha de los datos');
select ok(pg_temp.mail(402) like '%Demo Pastas Centro (Demo Pastas)%' and pg_temp.mail(402) like '%Demo Pastas Norte (Demo Pastas)%'
          and pg_temp.mail(402) like '%Demo Parrilla Centro (Demo Parrilla)%',
          'Dirección: una sección por cada local');
select ok(pg_temp.mail(404) like '%Demo Pastas Centro%' and pg_temp.mail(404) not like '%Norte%'
          and pg_temp.mail(404) not like '%Parrilla%',
          'el Gerente de Centro: solo su local');
select ok(pg_temp.mail(404) like '%Cobertura: 15 platos en la carta; 4 sin costo confiable; 1 sin precio. Ventas: sin ventas todavía%',
          'la cobertura de datos de Centro: 15 platos, 4 sin costo confiable (los que usan la receta de la lasaña) y 1 sin precio');
select ok(pg_temp.mail(404) ~ E'Las 3 acciones de la semana:\n1\\. [^\n]+\n2\\. [^\n]+\n3\\. [^\n]+'
          and (select count(distinct m[1]) = 3
                 from regexp_matches(split_part(pg_temp.mail(404), 'Las 3 acciones de la semana:', 2),
                                     E'\\d\\. [^\n]*\\(([^)]+)\\)', 'g') m),
          'las 3 acciones de la semana, de 3 platos distintos');
select ok(exists (select 1 from core.notifications n where n.recipient_user_id = pg_temp.u(402)
                   and n.kind = 'menu_weekly_report' and n.link = '/precios-y-carta'),
          'y un aviso en la campana que lleva al Inicio');
select is(menu.send_weekly_reports(), 0, 'la misma semana no se manda dos veces');
select throws_ok($$select menu.send_weekly_reports(recipes.today() - extract(isodow from recipes.today())::int + 3)$$,
                 '23514', null, 'la semana empieza un lunes');

select * from finish();
rollback;
