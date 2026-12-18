-- S6 de la revisión de staging de Soy (ADR-0085, decisiones de Joaco del 2026-12-09):
--   1. Motivos que se entienden, en todo el sistema: el 2/12 se aceptaban «jhjh» y «...». Una sola regla,
--      core.is_meaningful_text, que controla core.set_change_context cuando el cambio lo hace una persona (origen
--      manual). Por ahí pasan todas las funciones que piden motivo, y también el comentario de una decisión.
--   2. Comentar un pedido de aprobación sin decidirlo: workflow.approval_comments (solo inserción, auditada) y
--      workflow.comment_approval, que avisa a quien lo pidió. El pedido sigue pendiente.

-- ---------------------------------------------------------------------------
-- 1. Motivos que se entienden
-- ---------------------------------------------------------------------------
create or replace function core.is_meaningful_text(p_text text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  -- Palabras de 2 letras o más con alguna vocal. Pasa con 2 de esas palabras, o con 1 de 6 letras o más
  -- («Vacaciones»). No pasan «jhjh», «...», «asd» ni «xx xx».
  with words as (
    select w[1] as word
      from regexp_matches(lower(coalesce(p_text, '')), '[[:alpha:]]{2,}', 'g') as w
  ), real_words as (
    select word from words where word ~ '[aeiouáéíóúü]'
  )
  select count(*) >= 2 or coalesce(max(length(word)), 0) >= 6 from real_words
$$;
comment on function core.is_meaningful_text(text) is
  'Un motivo o comentario que se entiende (S6 de Soy, ADR-0085): al menos 2 palabras de 2 letras o más con vocal, o una de 6 letras o más. La misma regla que reasonField en el navegador.';
revoke execute on function core.is_meaningful_text(text) from public;
grant execute on function core.is_meaningful_text(text) to authenticated;

create or replace function core.set_change_context(p_reason text, p_origin text)
returns void
language plpgsql
set search_path = ''
as $$
begin
  if p_reason is null or length(btrim(p_reason)) = 0 or length(p_reason) > 500 then
    raise exception 'El motivo del cambio es obligatorio y puede tener hasta 500 caracteres.'
      using errcode = '22023';
  end if;
  if p_origin is null or p_origin not in ('manual', 'edge_function', 'agent', 'import', 'integration', 'seed', 'maintenance', 'auth') then
    raise exception 'Origen del cambio inválido. Valores posibles: manual, edge_function, agent, import, integration, seed, maintenance, auth.'
      using errcode = '22023';
  end if;
  -- Lo que escribe una persona tiene que entenderse (S6 de Soy). Los orígenes del sistema llevan textos fijos.
  if p_origin = 'manual' and not core.is_meaningful_text(p_reason) then
    raise exception 'Escribí un motivo que se entienda (por ejemplo, «Cambio de proveedor»).' using errcode = '22023';
  end if;

  perform set_config('app.change_reason', p_reason, true);
  perform set_config('app.change_source', p_origin, true);
  -- Toda la transacción es una misma operación: el número se fija la primera vez.
  if nullif(current_setting('app.operation_id', true), '') is null then
    perform set_config('app.operation_id', gen_random_uuid()::text, true);
  end if;
end
$$;
comment on function core.set_change_context(text, text) is
  'Fija el motivo (app.change_reason), el origen (app.change_source) y el número de operación (app.operation_id) del cambio, para la auditoría. Solo dura la transacción. Con origen manual, el motivo tiene que entenderse (core.is_meaningful_text, ADR-0085). Nunca decide permisos.';

-- ---------------------------------------------------------------------------
-- 2. Comentarios en los pedidos de aprobación
-- ---------------------------------------------------------------------------
create table workflow.approval_comments (
  id          uuid primary key default gen_random_uuid(),
  request_id  uuid not null references workflow.approval_requests (id) on delete restrict,
  group_id    uuid not null references org.groups (id) on delete restrict,
  author_id   uuid not null references core.actors (id) on delete restrict,
  body        text not null check (length(btrim(body)) between 1 and 500),
  created_at  timestamptz not null default now(),
  created_by  uuid references core.actors (id) on delete restrict,
  updated_at  timestamptz not null default now(),
  updated_by  uuid references core.actors (id) on delete restrict,
  deleted_at  timestamptz,
  deleted_by  uuid references core.actors (id) on delete restrict
);
create index approval_comments_request_idx on workflow.approval_comments (request_id, created_at);
create index approval_comments_group_idx on workflow.approval_comments (group_id);
create index approval_comments_author_idx on workflow.approval_comments (author_id);

comment on table workflow.approval_comments is
  'Comentarios en un pedido de aprobación, sin decidirlo (S6 de Soy, ADR-0085). Solo de inserción: un comentario no se cambia ni se borra.';
comment on column workflow.approval_comments.id is 'Identificador del comentario.';
comment on column workflow.approval_comments.request_id is 'Pedido de aprobación comentado.';
comment on column workflow.approval_comments.group_id is 'Grupo del pedido (para los permisos por alcance).';
comment on column workflow.approval_comments.author_id is 'Quién comentó.';
comment on column workflow.approval_comments.body is 'El comentario (hasta 500 caracteres, que se entienda).';
comment on column workflow.approval_comments.created_at is 'Cuándo se comentó.';
comment on column workflow.approval_comments.created_by is 'Quién lo creó (lo completa el trigger).';
comment on column workflow.approval_comments.updated_at is 'Última modificación (nunca cambia: solo inserción).';
comment on column workflow.approval_comments.updated_by is 'Quién lo modificó (nunca cambia: solo inserción).';
comment on column workflow.approval_comments.deleted_at is 'Borrado lógico (nunca se usa: solo inserción).';
comment on column workflow.approval_comments.deleted_by is 'Quién lo borró (nunca se usa: solo inserción).';

create or replace function workflow.reject_comment_change()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  raise exception 'Un comentario de aprobación no se cambia ni se borra.' using errcode = '42501';
end
$$;
comment on function workflow.reject_comment_change() is 'Trigger: los comentarios de aprobación son solo de inserción.';
revoke execute on function workflow.reject_comment_change() from public;

alter table workflow.approval_comments enable row level security;
revoke all on workflow.approval_comments from public, anon, authenticated, service_role;
grant select on workflow.approval_comments to authenticated;
create trigger set_control_columns before insert or update on workflow.approval_comments
  for each row execute function core.set_control_columns();
create trigger log_change after insert or update or delete on workflow.approval_comments
  for each row execute function audit.log_change();
create trigger reject_truncate before truncate on workflow.approval_comments
  for each statement execute function core.reject_truncate();
create trigger reject_change before update or delete on workflow.approval_comments
  for each row execute function workflow.reject_comment_change();
-- Se ven si se ve el pedido (la subconsulta respeta la política de los pedidos), como las decisiones.
create policy approval_comments_select on workflow.approval_comments for select to authenticated
  using (request_id in (select r.id from workflow.approval_requests r));

create or replace function workflow.comment_approval(p_request_id uuid, p_body text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := core.current_actor_id();
  v_req   workflow.approval_requests;
  v_body  text := btrim(coalesce(p_body, ''));
begin
  if not core.current_session_ok() then
    return core.deny('workflow.comment_approval', 'La sesión no puede operar.', null,
                     jsonb_build_object('request_id', p_request_id), null);
  end if;
  if length(v_body) = 0 or length(v_body) > 500 then
    raise exception 'Escribí el comentario (hasta 500 caracteres).' using errcode = '22023';
  end if;
  -- Lo comenta quien puede ver el pedido: la misma regla que la política approval_requests_select.
  select * into v_req from workflow.approval_requests r
   where r.id = p_request_id and r.deleted_at is null
     and ((r.requested_by = v_actor or r.subject_user_id = v_actor)
          or (r.brand_id is null and r.group_id in (select core.permitted_group_ids('approvals.view')))
          or (r.brand_id is not null and r.restaurant_id is null
              and r.brand_id in (select core.permitted_brand_ids('approvals.view')))
          or (r.restaurant_id in (select core.permitted_restaurant_ids('approvals.view'))));
  if v_req.id is null then
    return core.deny('workflow.comment_approval', 'El pedido no existe o no lo podés ver.', null,
                     jsonb_build_object('request_id', p_request_id), null);
  end if;
  if v_req.status <> 'pending' then
    return jsonb_build_object('result', 'already_resolved', 'message', 'El pedido ya estaba resuelto.');
  end if;

  perform core.set_change_context(v_body, 'manual');
  insert into workflow.approval_comments (request_id, group_id, author_id, body)
  values (v_req.id, v_req.group_id, v_actor, v_body);

  -- Quien pidió se entera (si no es quien comenta).
  if v_req.requested_by is distinct from v_actor
     and exists (select 1 from core.user_profiles u where u.id = v_req.requested_by and u.deleted_at is null) then
    insert into core.notifications (recipient_user_id, group_id, kind, title, body, link, request_id)
    values (v_req.requested_by, v_req.group_id, 'approval_commented', 'Comentaron tu pedido de aprobación',
            left(format('%s: «%s»', core.display_name(v_actor), v_body), 500), '/aprobaciones', v_req.id);
  end if;
  return jsonb_build_object('result', 'applied', 'message', 'Comentario guardado. El pedido sigue pendiente.');
end
$$;
comment on function workflow.comment_approval(uuid, text) is
  'Comenta un pedido de aprobación pendiente sin decidirlo (S6 de Soy, ADR-0085). Pide poder ver el pedido y un texto que se entienda; avisa en la campana a quien lo pidió. Un intento sobre un pedido que no se ve queda en el registro de seguridad.';
revoke execute on function workflow.comment_approval(uuid, text) from public;
grant execute on function workflow.comment_approval(uuid, text) to authenticated;
