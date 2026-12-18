-- Base del lector de facturas con IA (ADR-0087).
-- La función de servidor `leer-factura` manda la foto o el PDF al modelo y devuelve una PROPUESTA. Acá queda el registro:
-- cada corrida (ai.agent_runs, sin el contenido de la factura), cada propuesta (ai.agent_proposals) y el tope diario
-- (ai.daily_usage). El agente escribe solo en `ai`: la factura oficial la crea y la confirma la persona por el camino de
-- siempre. La aplicación nunca entra al esquema `ai`: todo se escribe por funciones de `purchasing`.
--
-- Quién hace qué (revisión de db-reviewer y security-auditor):
--   * EMPEZAR la lectura (la persona, con su sesión): chequea el permiso, el tope fijo y deja la corrida «en curso».
--   * CERRARLA (solo la función de servidor, con la clave de servidor): los números y la propuesta salen de lo que
--     respondió el modelo, no del navegador. Así nadie fabrica corridas ni costos.
--   * UNIR con el borrador y CONFIRMAR (la persona): anotan qué corrigió, para medir el acierto.
-- Respuestas: todas las funciones devuelven {result: 'ok' | 'denied' | 'daily_limit' | 'busy', ...}.

-- ---------------------------------------------------------------------------
-- 1. Permiso
-- ---------------------------------------------------------------------------
do $$
begin
  perform core.set_change_context('Permiso del lector de facturas con IA (ADR-0087)', 'maintenance');
  insert into core.permissions (code, module, action, name, sort_order, description, is_sensitive) values
    ('purchasing.read_invoice_with_ai', 'purchasing', 'read_invoice_with_ai', 'Leer facturas con IA', 125,
     'Subir la foto o el PDF de una factura para que la IA proponga los datos. El archivo viaja a un servicio externo (Anthropic, EE. UU.). Lo que lee es solo una propuesta: la factura la confirma la persona.',
     true);
  insert into core.role_permissions (role_id, permission_id)
  select r.id, p.id
    from (values
      ('purchasing', 'purchasing.read_invoice_with_ai'),
      ('superadmin', 'purchasing.read_invoice_with_ai')
    ) as v (role_code, permission_code)
    join core.roles r on r.code = v.role_code and r.deleted_at is null
    join core.permissions p on p.code = v.permission_code and p.deleted_at is null;
end
$$;

-- ---------------------------------------------------------------------------
-- 2. Tipos
-- ---------------------------------------------------------------------------
create type ai.agent_code as enum ('invoice_reader');
comment on type ai.agent_code is 'Agentes de IA que existen. Por ahora solo el lector de facturas (ADR-0087).';
create type ai.run_status as enum ('running', 'ok', 'error', 'timeout');
comment on type ai.run_status is 'Cómo va una corrida: running (en curso), ok (terminó y dejó una propuesta), error (falló) o timeout (se cortó sin terminar).';
create type ai.proposal_status as enum ('proposed', 'draft_created', 'confirmed');
comment on type ai.proposal_status is 'Cómo va una propuesta: proposed (recién leída), draft_created (hay un borrador con estos datos) o confirmed (la persona confirmó la factura).';

-- ---------------------------------------------------------------------------
-- 3. Corridas del agente
-- ---------------------------------------------------------------------------
create table ai.agent_runs (
  id            uuid primary key default gen_random_uuid(),
  group_id      uuid not null references org.groups (id) on delete restrict,
  restaurant_id uuid not null,
  agent         ai.agent_code not null,
  status        ai.run_status not null default 'running',
  model         text check (model is null or char_length(model) <= 80),
  file_count    smallint check (file_count is null or file_count between 0 and 10),
  input_tokens  integer check (input_tokens is null or input_tokens >= 0),
  output_tokens integer check (output_tokens is null or output_tokens >= 0),
  cost_usd      numeric(12, 6) check (cost_usd is null or cost_usd between 0 and 10),
  duration_ms   integer check (duration_ms is null or duration_ms >= 0),
  error_message text check (error_message is null or char_length(error_message) <= 300),
  created_at    timestamptz not null default now(),
  created_by    uuid references core.actors (id) on delete restrict,
  updated_at    timestamptz not null default now(),
  updated_by    uuid references core.actors (id) on delete restrict,
  deleted_at    timestamptz,
  deleted_by    uuid references core.actors (id) on delete restrict,
  foreign key (restaurant_id, group_id) references org.restaurants (id, group_id) on delete restrict,
  constraint agent_runs_ok_has_numbers check (status <> 'ok' or (model is not null and duration_ms is not null)),
  constraint agent_runs_failed_has_reason check (status not in ('error', 'timeout') or error_message is not null)
);
comment on table ai.agent_runs is
  'Cada vez que un agente de IA trabajó: quién lo pidió (created_by), en qué local, con qué modelo, cuánto costó y cómo terminó. Nunca guarda el contenido de lo que leyó. Lo escribe solo la base, por funciones.';
comment on column ai.agent_runs.id is 'Identificador de la corrida.';
comment on column ai.agent_runs.group_id is 'Grupo al que pertenece el local.';
comment on column ai.agent_runs.restaurant_id is 'Local donde se pidió la lectura.';
comment on column ai.agent_runs.agent is 'Qué agente corrió.';
comment on column ai.agent_runs.status is 'En curso, ok, error o timeout (se cortó: pasados 10 minutos sin terminar, se cierra sola).';
comment on column ai.agent_runs.model is 'Modelo de IA que respondió (por ejemplo, claude-sonnet-5-5).';
comment on column ai.agent_runs.file_count is 'Cuántos archivos (fotos o páginas) se mandaron a leer.';
comment on column ai.agent_runs.input_tokens is 'Tokens de entrada que cobró el modelo.';
comment on column ai.agent_runs.output_tokens is 'Tokens de salida que cobró el modelo.';
comment on column ai.agent_runs.cost_usd is 'Costo estimado de la corrida, en dólares (USD), con 6 decimales: una lectura cuesta centavos y se suma de a miles.';
comment on column ai.agent_runs.duration_ms is 'Cuánto tardó la corrida, en milisegundos.';
comment on column ai.agent_runs.error_message is 'Motivo corto del error (hasta 300 caracteres): un código o una frase fija de la función, nunca texto de la factura.';
comment on column ai.agent_runs.created_at is 'Cuándo empezó la corrida.';
comment on column ai.agent_runs.created_by is 'Quién pidió la lectura.';
comment on column ai.agent_runs.updated_at is 'Última modificación.';
comment on column ai.agent_runs.updated_by is 'Quién hizo la última modificación (vacío si la hizo la función de servidor).';
comment on column ai.agent_runs.deleted_at is 'Borrado lógico: nunca se borra de verdad.';
comment on column ai.agent_runs.deleted_by is 'Quién la dio de baja.';
create index agent_runs_restaurant_idx on ai.agent_runs (restaurant_id, created_at desc) where deleted_at is null;
create index agent_runs_group_idx on ai.agent_runs (group_id) where deleted_at is null;
create index agent_runs_created_by_idx on ai.agent_runs (created_by, created_at desc) where deleted_at is null;
create index agent_runs_running_idx on ai.agent_runs (created_by) where status = 'running' and deleted_at is null;

create trigger set_control_columns before insert or update on ai.agent_runs
  for each row execute function core.set_control_columns();
create trigger log_change after insert or update or delete on ai.agent_runs
  for each row execute function audit.log_change();

-- Sin política y sin permisos para la aplicación, a propósito (denegar por defecto): solo escriben las funciones. Cuando
-- haga falta mostrar las corridas será por una función o una vista de `reporting`, con su permiso.
alter table ai.agent_runs enable row level security;
revoke all on ai.agent_runs from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 4. Propuestas del agente
-- ---------------------------------------------------------------------------
create table ai.agent_proposals (
  id               uuid primary key default gen_random_uuid(),
  group_id         uuid not null references org.groups (id) on delete restrict,
  restaurant_id    uuid not null,
  run_id           uuid not null references ai.agent_runs (id) on delete restrict,
  requested_by     uuid not null references core.actors (id) on delete restrict,
  kind             text not null check (kind in ('invoice')),
  proposal         jsonb not null check (jsonb_typeof(proposal) = 'object' and pg_column_size(proposal) < 65536),
  review           jsonb not null default '[]'::jsonb check (jsonb_typeof(review) = 'array' and pg_column_size(review) < 16384),
  status           ai.proposal_status not null default 'proposed',
  invoice_id       uuid references purchasing.invoices (id) on delete restrict,
  corrected_fields jsonb check (corrected_fields is null or (jsonb_typeof(corrected_fields) = 'array' and pg_column_size(corrected_fields) < 4096)),
  created_at       timestamptz not null default now(),
  created_by       uuid references core.actors (id) on delete restrict,
  updated_at       timestamptz not null default now(),
  updated_by       uuid references core.actors (id) on delete restrict,
  deleted_at       timestamptz,
  deleted_by       uuid references core.actors (id) on delete restrict,
  foreign key (restaurant_id, group_id) references org.restaurants (id, group_id) on delete restrict,
  constraint agent_proposals_invoice_when_created check (status = 'proposed' or invoice_id is not null),
  constraint agent_proposals_confirmed_has_corrections check (status <> 'confirmed' or corrected_fields is not null)
);
comment on table ai.agent_proposals is
  'Lo que la IA leyó de un documento, como PROPUESTA: la persona la revisa y confirma. Guarda el valor leído y, al confirmar, qué campos corrigió la persona (para medir el acierto por proveedor). No es un dato oficial. La auditoría no copia lo leído (proposal y review) para no duplicar precios y CUIT.';
comment on column ai.agent_proposals.id is 'Identificador de la propuesta.';
comment on column ai.agent_proposals.group_id is 'Grupo al que pertenece el local.';
comment on column ai.agent_proposals.restaurant_id is 'Local donde se pidió la lectura.';
comment on column ai.agent_proposals.run_id is 'La corrida que la produjo.';
comment on column ai.agent_proposals.requested_by is 'Quién pidió la lectura. La propuesta la deja la función de servidor (sin persona en la sesión), así que no sale de created_by.';
comment on column ai.agent_proposals.kind is 'Qué se leyó. Por ahora solo invoice (factura de proveedor).';
comment on column ai.agent_proposals.proposal is 'Los datos que leyó la IA, tal cual (emisor, CUIT, comprobante, fechas, renglones, impuestos y totales). Hasta 64 KB.';
comment on column ai.agent_proposals.review is 'Lista «Revisar»: los campos dudosos, cada uno con su motivo en palabras. Hasta 16 KB.';
comment on column ai.agent_proposals.status is 'Recién leída, con borrador de factura creado, o confirmada por la persona.';
comment on column ai.agent_proposals.invoice_id is 'El borrador o la factura que se creó con esta propuesta (una propuesta por factura).';
comment on column ai.agent_proposals.corrected_fields is 'Los campos que la persona corrigió antes de confirmar (lista de nombres). Vacía: la IA acertó todo.';
comment on column ai.agent_proposals.created_at is 'Cuándo se leyó.';
comment on column ai.agent_proposals.created_by is 'Quién la creó: vacío cuando la dejó la función de servidor.';
comment on column ai.agent_proposals.updated_at is 'Última modificación.';
comment on column ai.agent_proposals.updated_by is 'Quién hizo la última modificación (vacío si la hizo la función de servidor).';
comment on column ai.agent_proposals.deleted_at is 'Borrado lógico: nunca se borra de verdad.';
comment on column ai.agent_proposals.deleted_by is 'Quién la dio de baja.';
create index agent_proposals_run_idx on ai.agent_proposals (run_id) where deleted_at is null;
create unique index agent_proposals_invoice_uidx on ai.agent_proposals (invoice_id)
  where invoice_id is not null and deleted_at is null;
create index agent_proposals_restaurant_idx on ai.agent_proposals (restaurant_id, created_at desc) where deleted_at is null;
create index agent_proposals_group_idx on ai.agent_proposals (group_id) where deleted_at is null;
create index agent_proposals_requested_by_idx on ai.agent_proposals (requested_by) where deleted_at is null;

create trigger set_control_columns before insert or update on ai.agent_proposals
  for each row execute function core.set_control_columns();
-- Lo leído (proposal, review) no se copia a la auditoría: tiene CUIT y precios de compra, y quien lee la auditoría no
-- necesariamente puede ver costos.
create trigger log_change after insert or update or delete on ai.agent_proposals
  for each row execute function audit.log_change('proposal', 'review');

alter table ai.agent_proposals enable row level security;
revoke all on ai.agent_proposals from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 5. Tope diario
-- ---------------------------------------------------------------------------
create table ai.daily_usage (
  usage_date date not null,
  agent      ai.agent_code not null,
  actor_id   uuid not null references core.actors (id) on delete restrict,
  uses       integer not null default 0 check (uses >= 0),
  primary key (usage_date, agent, actor_id)
);
comment on table ai.daily_usage is
  'Técnica: cuántas lecturas pidió cada persona en el día (hora de Argentina), para respetar el tope y no gastar de más. No se lee desde la app ni se audita; cada lectura queda en ai.agent_runs, que sí se audita.';
comment on column ai.daily_usage.usage_date is 'Día, en hora de Argentina.';
comment on column ai.daily_usage.agent is 'Agente que cuenta.';
comment on column ai.daily_usage.actor_id is 'Persona que pidió las lecturas.';
comment on column ai.daily_usage.uses is 'Lecturas reservadas ese día (incluye las que fallaron: igual gastaron).';
create index daily_usage_actor_idx on ai.daily_usage (actor_id);
alter table ai.daily_usage enable row level security;
revoke all on ai.daily_usage from public, anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 6. Funciones: todo se escribe por acá, y viven en `purchasing` (la aplicación nunca entra a `ai`)
-- ---------------------------------------------------------------------------
-- Empieza una lectura de la persona de la sesión: chequea el permiso en el local, el tope fijo (por persona y total), que
-- no tenga otra en curso, y deja la corrida «en curso». Los topes están acá y no los decide quien llama.
create function purchasing.ai_start_invoice_reading(p_restaurant_id uuid)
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

  -- Una lectura que se quedó en curso (la función de servidor se cayó) se corta sola, y deja de ocupar un lugar.
  update ai.agent_runs
     set status = 'timeout', error_message = 'La lectura no terminó a tiempo.'
   where created_by = v_actor and status = 'running' and deleted_at is null
     and created_at < clock_timestamp() - make_interval(mins => c_minutes);
  if (select count(*) from ai.agent_runs where created_by = v_actor and status = 'running' and deleted_at is null) >= c_parallel then
    return jsonb_build_object('result', 'busy');
  end if;

  -- El tope se mira y se suma bajo un mismo candado: dos lecturas a la vez no pasan el límite.
  perform pg_advisory_xact_lock(hashtext('ai.invoice_reader.daily_cap'));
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
revoke execute on function purchasing.ai_start_invoice_reading(uuid) from public;
grant execute on function purchasing.ai_start_invoice_reading(uuid) to authenticated;

-- Cierra la corrida con lo que respondió el modelo. SOLO la función de servidor (clave de servidor): el navegador no
-- puede inventar tokens, costos ni propuestas. p_actor_id es quien pidió la lectura.
create function purchasing.ai_finish_invoice_reading(
  p_run_id        uuid,
  p_actor_id      uuid,
  p_status        text,
  p_model         text,
  p_file_count    integer,
  p_input_tokens  integer,
  p_output_tokens integer,
  p_cost_usd      numeric,
  p_duration_ms   integer,
  p_error         text,
  p_proposal      jsonb,
  p_review        jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_run      ai.agent_runs;
  v_proposal ai.agent_proposals;
begin
  select * into v_run from ai.agent_runs where id = p_run_id and deleted_at is null for update;
  if v_run.id is null or v_run.created_by is distinct from p_actor_id or v_run.status <> 'running' then
    raise exception 'Esa lectura no existe, no es de esa persona o ya terminó.' using errcode = '22023';
  end if;
  if p_status not in ('ok', 'error') then
    raise exception 'El resultado tiene que ser ok o error.' using errcode = '22023';
  end if;
  if p_status = 'ok' and (p_proposal is null or jsonb_typeof(p_proposal) <> 'object'
                          or (p_review is not null and jsonb_typeof(p_review) <> 'array')) then
    raise exception 'Una lectura que salió bien tiene que traer la propuesta y la lista de dudas.' using errcode = '22023';
  end if;

  perform core.set_change_context('Cierre de la lectura de una factura con IA', 'edge_function');

  update ai.agent_runs
     set status = p_status::ai.run_status, model = p_model, file_count = p_file_count, input_tokens = p_input_tokens,
         output_tokens = p_output_tokens, cost_usd = p_cost_usd, duration_ms = p_duration_ms,
         error_message = case when p_status = 'error' then left(coalesce(nullif(btrim(p_error), ''), 'Error sin detalle'), 300) end
   where id = v_run.id;

  if p_status = 'ok' then
    insert into ai.agent_proposals (group_id, restaurant_id, run_id, requested_by, kind, proposal, review)
    values (v_run.group_id, v_run.restaurant_id, v_run.id, v_run.created_by, 'invoice', p_proposal, coalesce(p_review, '[]'::jsonb))
    returning * into v_proposal;
  end if;
  return jsonb_build_object('result', 'ok', 'proposal_id', v_proposal.id);
end
$$;
comment on function purchasing.ai_finish_invoice_reading(uuid, uuid, text, text, integer, integer, integer, numeric, integer, text, jsonb, jsonb) is
  'Solo la función de servidor (clave de servidor): cierra la lectura en curso de esa persona con modelo, tokens, costo, duración y error, y deja la propuesta si salió bien. Devuelve {result: ok, proposal_id}.';
revoke execute on function purchasing.ai_finish_invoice_reading(uuid, uuid, text, text, integer, integer, integer, numeric, integer, text, jsonb, jsonb) from public;
grant execute on function purchasing.ai_finish_invoice_reading(uuid, uuid, text, text, integer, integer, integer, numeric, integer, text, jsonb, jsonb) to service_role;

-- Une la propuesta con el borrador de factura que la persona creó a partir de ella.
create function purchasing.ai_link_invoice(p_proposal_id uuid, p_invoice_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_p   ai.agent_proposals;
  v_inv purchasing.invoices;
begin
  select * into v_p from ai.agent_proposals where id = p_proposal_id and deleted_at is null for update;
  select * into v_inv from purchasing.invoices where id = p_invoice_id and deleted_at is null;
  if v_p.id is null or v_p.requested_by is distinct from core.current_actor_id() or v_p.status <> 'proposed'
     or v_inv.id is null or v_inv.restaurant_id <> v_p.restaurant_id
     or v_inv.created_by is distinct from v_p.requested_by or v_inv.status <> 'loaded'
     or exists (select 1 from ai.agent_proposals o where o.invoice_id = v_inv.id and o.deleted_at is null)
     or not purchasing.can_in_restaurant('purchasing.manage_invoices', v_p.restaurant_id) then
    return core.deny('purchasing.ai_link_invoice', 'No podés unir esa propuesta con esa factura.', null,
                     jsonb_build_object('proposal_id', p_proposal_id, 'invoice_id', p_invoice_id),
                     v_p.group_id, null, v_p.restaurant_id);
  end if;
  perform core.set_change_context('Factura creada a partir de una lectura con IA', 'agent');
  update ai.agent_proposals set status = 'draft_created', invoice_id = v_inv.id where id = v_p.id;
  return jsonb_build_object('result', 'ok');
end
$$;
comment on function purchasing.ai_link_invoice(uuid, uuid) is
  'Une una propuesta recién leída con la factura recién cargada por la misma persona, en el mismo local y todavía sin tocar. Una propuesta por factura.';
revoke execute on function purchasing.ai_link_invoice(uuid, uuid) from public;
grant execute on function purchasing.ai_link_invoice(uuid, uuid) to authenticated;

-- La persona confirmó la factura: queda anotado qué campos corrigió, para medir el acierto.
create function purchasing.ai_confirm_invoice(p_proposal_id uuid, p_corrected_fields jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_p   ai.agent_proposals;
  v_inv purchasing.invoices;
begin
  select * into v_p from ai.agent_proposals where id = p_proposal_id and deleted_at is null for update;
  select * into v_inv from purchasing.invoices where id = v_p.invoice_id and deleted_at is null;
  if v_p.id is null or v_p.status <> 'draft_created' or v_p.requested_by is distinct from core.current_actor_id()
     or v_inv.id is null or v_inv.status = 'cancelled'
     or not purchasing.can_in_restaurant('purchasing.manage_invoices', v_p.restaurant_id) then
    return core.deny('purchasing.ai_confirm_invoice', 'No podés confirmar esa propuesta.', null,
                     jsonb_build_object('proposal_id', p_proposal_id), v_p.group_id, null, v_p.restaurant_id);
  end if;
  if p_corrected_fields is null or jsonb_typeof(p_corrected_fields) <> 'array'
     or jsonb_array_length(p_corrected_fields) > 40
     or exists (select 1 from jsonb_array_elements(p_corrected_fields) e
                 where jsonb_typeof(e) <> 'string' or char_length(e #>> '{}') > 40) then
    raise exception 'Los campos corregidos tienen que ser una lista de hasta 40 nombres cortos.' using errcode = '22023';
  end if;
  perform core.set_change_context('Factura confirmada después de una lectura con IA', 'agent');
  update ai.agent_proposals set status = 'confirmed', corrected_fields = p_corrected_fields where id = v_p.id;
  return jsonb_build_object('result', 'ok');
end
$$;
comment on function purchasing.ai_confirm_invoice(uuid, jsonb) is
  'Marca la propuesta como confirmada y guarda qué campos corrigió la persona (lista de hasta 40 nombres). Solo quien pidió la lectura, con la factura unida y no cancelada.';
revoke execute on function purchasing.ai_confirm_invoice(uuid, jsonb) from public;
grant execute on function purchasing.ai_confirm_invoice(uuid, jsonb) to authenticated;
