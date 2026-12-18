-- Lector de facturas con IA (ADR-0087), parte 4: dos ajustes sobre la base ya fusionada.
-- 1) El control de «2 lecturas en curso» se hacía antes del candado: pedidos a la vez podían pasarlo. Ahora el candado va primero.
-- 2) La ficha necesita saber si la factura salió de una lectura y qué hay que revisar: función de lectura para quien la pidió
--    (la aplicación nunca entra al esquema ai).

create or replace function purchasing.ai_start_invoice_reading(p_restaurant_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  c_per_person constant integer := 40;   -- lecturas por persona y por día
  c_total      constant integer := 200;  -- lecturas por día, entre todos (ADR-0087)
  c_parallel   constant integer := 2;    -- lecturas en curso a la vez por persona
  c_minutes    constant integer := 10;   -- pasado este tiempo, una lectura en curso se da por cortada
  v_r      org.restaurants;
  v_actor  uuid := core.current_actor_id();
  v_today  date := (now() at time zone 'America/Argentina/Buenos_Aires')::date;
  v_person integer;
  v_total  integer;
  v_run    ai.agent_runs;
begin
  select * into v_r from org.restaurants where id = p_restaurant_id and deleted_at is null;
  if v_actor is null or v_r.id is null
     or not purchasing.can_in_restaurant('purchasing.read_invoice_with_ai', v_r.id)
     or not purchasing.can_in_restaurant('purchasing.manage_invoices', v_r.id) then
    return core.deny('purchasing.ai_start_invoice_reading', 'No tenés permiso para leer facturas con IA en este local.', null,
                     jsonb_build_object('restaurant_id', p_restaurant_id), v_r.group_id, v_r.brand_id, v_r.id);
  end if;

  perform core.set_change_context('Lectura de una factura con IA', 'agent');

  -- Primero el candado: las lecturas en curso y el tope se miran bajo el mismo, así dos pedidos a la vez no pasan los límites.
  perform pg_advisory_xact_lock(hashtext('ai.invoice_reader.daily_cap'));

  -- Una lectura que se quedó en curso (la función de servidor se cayó) se corta sola, y deja de ocupar un lugar.
  update ai.agent_runs
     set status = 'timeout', error_message = 'La lectura no terminó a tiempo.'
   where created_by = v_actor and status = 'running' and deleted_at is null
     and created_at < clock_timestamp() - make_interval(mins => c_minutes);
  if (select count(*) from ai.agent_runs where created_by = v_actor and status = 'running' and deleted_at is null) >= c_parallel then
    return jsonb_build_object('result', 'busy');
  end if;

  -- El tope se mira y se suma bajo el mismo candado.
  select coalesce(sum(uses) filter (where actor_id = v_actor), 0), coalesce(sum(uses), 0) into v_person, v_total
    from ai.daily_usage where usage_date = v_today and agent = 'invoice_reader';
  if v_person >= c_per_person or v_total >= c_total then
    return jsonb_build_object('result', 'daily_limit', 'scope', case when v_person >= c_per_person then 'person' else 'total' end);
  end if;
  insert into ai.daily_usage as u (usage_date, agent, actor_id, uses) values (v_today, 'invoice_reader', v_actor, 1)
  on conflict (usage_date, agent, actor_id) do update set uses = u.uses + 1;

  insert into ai.agent_runs (group_id, restaurant_id, agent, status)
  values (v_r.group_id, v_r.id, 'invoice_reader', 'running')
  returning * into v_run;
  return jsonb_build_object('result', 'ok', 'run_id', v_run.id);
end
$$;

comment on function purchasing.ai_start_invoice_reading(uuid) is
  'Empieza la lectura de una factura con IA: exige leer con IA y cargar facturas en el local, respeta el tope fijo (40 por persona y 200 en total por día, hora de Argentina) y deja la corrida en curso. Devuelve {result: ok, run_id}, {result: daily_limit} o {result: busy}.';

-- Qué leyó la IA de esta factura y qué hay que revisar. Solo para quien pidió la lectura y puede cargar facturas en el local.
create function purchasing.ai_invoice_reading(p_invoice_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_p ai.agent_proposals;
begin
  select * into v_p from ai.agent_proposals where invoice_id = p_invoice_id and deleted_at is null;
  if v_p.id is null or v_p.requested_by is distinct from core.current_actor_id()
     or not purchasing.can_in_restaurant('purchasing.manage_invoices', v_p.restaurant_id) then
    return jsonb_build_object('result', 'none');
  end if;
  return jsonb_build_object('result', 'ok', 'proposal_id', v_p.id, 'status', v_p.status, 'review', v_p.review, 'corrected_fields', v_p.corrected_fields);
end
$$;
comment on function purchasing.ai_invoice_reading(uuid) is
  'Si la factura salió de una lectura con IA y la pidió quien consulta: su estado y la lista de lo que había que revisar. Si no, {result: none}.';
revoke execute on function purchasing.ai_invoice_reading(uuid) from public;
grant execute on function purchasing.ai_invoice_reading(uuid) to authenticated;
