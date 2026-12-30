-- Cocina, correcciones de la revisión del Prompt 1: día de cocina con turno de mañana, bloqueo que crece, quién
-- figura en un PIN mal puesto, tope por tablet y partida dada de baja.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = extensions, public;

select plan(11);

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
    v := 'ERROR ' || sqlstate || ' ' || sqlerrm;
  end;
  reset role;
  perform set_config('request.jwt.claims', '', true);
  return v;
end
$$;
create function pg_temp.u(p_n int) returns uuid language sql as $$
  select format('00000000-0000-4000-8000-%s', lpad(p_n::text, 12, '0'))::uuid
$$;
create function pg_temp.h(p_text text) returns text language sql as $$
  select encode(extensions.digest(p_text, 'sha256'), 'hex')
$$;
create function pg_temp.station() returns uuid language sql as $$
  select s.station_id from production.restaurant_stations s
    join catalog.kitchen_stations k on k.id = s.station_id and k.name = 'Caliente'
   where s.restaurant_id = pg_temp.u(201) and s.deleted_at is null
$$;
create function pg_temp.gate(p_action text, p_args jsonb default '{}', p_device text default 'tablet') returns text language plpgsql as $$
declare
  v jsonb;
begin
  v := production.kitchen_gate(p_action, pg_temp.h(p_device), p_args);
  perform set_config('request.jwt.claims', '', true);
  return v ->> 'result';
end
$$;
create function pg_temp.open(p_user int, p_pin text, p_session text) returns text language sql as $$
  select pg_temp.gate('open', jsonb_build_object('user_id', pg_temp.u(p_user), 'pin_hash', pg_temp.h(p_pin),
                                                 'session_hash', pg_temp.h(p_session)))
$$;
create function pg_temp.set_pin(p_user int, p_pin text) returns text language sql as $$
  select pg_temp.q(pg_temp.u(p_user), format('select production.set_my_pin(%L) ->> %L', pg_temp.h(p_pin), 'result'))
$$;


-- Noche de 22 a 06 y mañana de 06 a 14: a las 06:30 ya es el día nuevo.
select core.set_change_context($c$Turnos de la prueba$c$, $c$manual$c$);
update production.restaurant_shifts set deleted_at = now() where restaurant_id = pg_temp.u(201);
insert into production.restaurant_shifts (group_id, restaurant_id, name, starts_at, ends_at)
select group_id, id, x.name, x.starts_at, x.ends_at from org.restaurants,
       (values ($c$Noche$c$, time $c$22:00$c$, time $c$06:00$c$), ($c$Mañana$c$, time $c$06:00$c$, time $c$14:00$c$)) x(name, starts_at, ends_at)
 where id = pg_temp.u(201);
select is(production.kitchen_day(pg_temp.u(201), timestamptz $c$2027-03-05 05:59-03$c$), date $c$2027-03-04$c$, $c$antes del turno de mañana es la noche anterior$c$);
select is(production.kitchen_day(pg_temp.u(201), timestamptz $c$2027-03-05 06:30-03$c$), date $c$2027-03-05$c$, $c$ya empezada la mañana es el día nuevo$c$);

select is(pg_temp.set_pin(409, $c$1234$c$), $c$applied$c$, $c$la Cocinera elige su PIN$c$);
select is(pg_temp.q(pg_temp.u(406), format($c$select production.register_device(%L, %L, %L, %L) ->> %L$c$,
            pg_temp.u(201), pg_temp.station(), $c$<b>$c$, pg_temp.h($c$otra$c$), $c$result$c$)) like $c$ERROR 22023%$c$, true,
          $c$el nombre de la tablet no lleva < ni >$c$);
select is(pg_temp.q(pg_temp.u(406), format($c$select production.register_device(%L, %L, %L, %L) ->> %L$c$,
            pg_temp.u(201), pg_temp.station(), $c$Tablet$c$, pg_temp.h($c$tablet$c$), $c$result$c$)), $c$applied$c$, $c$tablet registrada$c$);

select pg_temp.open(409, $c$0000$c$, $c$s$c$ || g) from generate_series(1, 5) g;
select ok((select locked_until - now() = interval $c$10 minutes$c$ from production.user_pins where user_id = pg_temp.u(409)),
          $c$el primer bloqueo dura 10 minutos$c$);
select ok(not exists (select 1 from audit.audit_events where table_name = $c$user_pins$c$ and action = $c$update$c$
                        and actor_user_id = pg_temp.u(409)), $c$un PIN mal puesto no queda a nombre de la persona$c$);
update production.user_pins set locked_until = now() - interval $c$1 second$c$ where user_id = pg_temp.u(409);
select pg_temp.open(409, $c$0000$c$, $c$t$c$ || g) from generate_series(1, 5) g;
select ok((select locked_until - now() = interval $c$1 hour$c$ from production.user_pins where user_id = pg_temp.u(409)),
          $c$el segundo seguido dura 1 hora$c$);
update production.user_pins set locked_until = now() - interval $c$1 second$c$ where user_id = pg_temp.u(409);
select is(pg_temp.open(409, $c$1234$c$, $c$buena$c$), $c$ok$c$, $c$con el PIN bien entra$c$);
select is((select lock_count from production.user_pins where user_id = pg_temp.u(409)), 0, $c$y la cuenta de bloqueos vuelve a cero$c$);

update production.devices set failed_count = 19, failed_since = now() where token_hash = pg_temp.h($c$tablet$c$);
select pg_temp.open(409, $c$0000$c$, $c$z$c$);
select is(pg_temp.open(409, $c$1234$c$, $c$y$c$), $c$device_locked$c$, $c$20 errores frenan la tablet$c$);

select * from finish();
rollback;
