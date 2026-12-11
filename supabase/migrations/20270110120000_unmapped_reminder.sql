-- M6 de la revisión de staging de Soy (c08, decisión de Joaco del 2026-12-11): los artículos sin mapear no se olvidan.
-- 1. «Requiere atención» del Inicio cuenta los pendientes, solo para quien los puede mapear (catalog.map_articles).
-- 2. Recordatorio en la campana cuando un artículo cumple 2 días sin mapear (una vez por artículo, en el trabajo diario).

-- 1. Cuántos artículos pendientes ve la sesión. Security invoker: la RLS de la cola decide qué grupos ve. Quien no
-- mapea (Compras ve la cola, pero no la resuelve) recibe null: no es una tarea suya.
create function purchasing.pending_unmapped_count()
returns integer
language sql
stable
security invoker
set search_path = ''
as $$
  select case when core.has_permission_anywhere('catalog.map_articles')
              then (select count(*)::integer
                      from purchasing.unmapped_articles a
                     where a.status = 'pending' and a.deleted_at is null)
         end;
$$;
comment on function purchasing.pending_unmapped_count() is
  'Para «Requiere atención» del Inicio (M6): cuántos artículos sin mapear pendientes ve la sesión. Null si la sesión no tiene catalog.map_articles en ningún alcance. Security invoker: la RLS de purchasing.unmapped_articles decide.';
revoke execute on function purchasing.pending_unmapped_count() from public;
grant execute on function purchasing.pending_unmapped_count() to authenticated;

-- 2. El recordatorio. Toma los artículos que cumplieron 2 días entre la corrida de ayer y la de hoy (de 48 a 72 horas):
-- así cada artículo se recuerda una sola vez. Un aviso por grupo, con el total de los que cumplieron. Si la corrida se
-- repite el mismo día, no vuelve a avisar.
create function purchasing.remind_unmapped_articles(p_now timestamptz default null)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_now   timestamptz := coalesce(p_now, now());
  v_group record;
  v_count integer := 0;
begin
  for v_group in
    select a.group_id, count(*)::integer as n
      from purchasing.unmapped_articles a
     where a.status = 'pending' and a.deleted_at is null
       and a.created_at <= v_now - interval '2 days'
       and a.created_at > v_now - interval '3 days'
     group by a.group_id
  loop
    continue when exists (select 1 from core.notifications n
                           where n.kind = 'unmapped_article' and n.group_id = v_group.group_id
                             and n.title like '%sin mapear hace 2 días'
                             and n.created_at > now() - interval '20 hours');
    insert into core.notifications (recipient_user_id, group_id, kind, title, body, link)
    select u, v_group.group_id, 'unmapped_article',
           case when v_group.n = 1 then 'Un artículo sigue sin mapear hace 2 días'
                else format('%s artículos siguen sin mapear hace 2 días', v_group.n) end,
           'Mientras no se mapeen, sus facturas no se pueden controlar ni sus precios llegan a los costos.',
           '/materias-primas/sin-mapear'
      from purchasing.users_who_map(v_group.group_id) u;
    v_count := v_count + 1;
  end loop;
  return v_count;
end
$$;
comment on function purchasing.remind_unmapped_articles(timestamptz) is
  'Recordatorio (M6): avisa a quienes mapean (catalog.map_articles) los artículos que cumplieron 2 días sin mapear, una vez por artículo y un aviso por grupo. La corre el trabajo diario de compras. Devuelve cuántos grupos avisó.';
revoke execute on function purchasing.remind_unmapped_articles(timestamptz) from public;

select cron.schedule('grupo-lf-compras-diario', '45 9 * * *',
                     'select purchasing.notify_expired_price_lists(); select purchasing.notify_due_payments(); select purchasing.remind_unmapped_articles()');
