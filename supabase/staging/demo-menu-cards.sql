-- Cartas de la prueba de la Fase 4 (Prompt 7, ADR-0078). SOLO DATOS INVENTADOS. Lo incluye demo-menu.sql (\ir), dentro
-- de su transacción: tanto cuando carga todo como cuando la prueba ya estaba cargada y faltan solo las cartas.
-- Con las MISMAS funciones de la app y la sesión de cada persona de prueba:
--   - la Directora de Marca arma la «Carta de salón» de Demo Pastas (Salón · Todo el día), saca los platos sin precio y
--     la manda; la Directora General la aprueba: queda publicada;
--   - la Controller arma la «Carta de PedidosYa» y la manda: queda en revisión, para que Soy la apruebe como Directora
--     General (docs/guias/prueba-fase-4-soy.md).
-- Si Demo Pastas ya tiene cartas, no cambia nada.
do $$
declare
  v_group    constant uuid := '00000000-0000-4000-8000-000000000001';
  v_pastas   constant uuid := '00000000-0000-4000-8000-000000000101';
  v_gm       constant uuid := '00000000-0000-4000-8000-000000000402';  -- Directora General
  v_director constant uuid := '00000000-0000-4000-8000-000000000403';  -- Directora de Marca de Demo Pastas
  v_ctrl     constant uuid := '00000000-0000-4000-8000-000000000407';  -- Controller (grupo)
  v_reason   constant text := coalesce(nullif(current_setting('pru.reason', true), ''), 'Prueba de la Fase 4 para Soy');
  v_period   uuid;
  v_channel  uuid;
  v_res      jsonb;
  v_version  uuid;
  v_remove   jsonb;
  r          record;
begin
  if exists (select 1 from menu.menus where brand_id = v_pastas and deleted_at is null) then
    raise notice 'Demo Pastas ya tiene cartas: no se cambian.';
    return;
  end if;
  if not exists (select 1 from menu.menu_items where brand_id = v_pastas and deleted_at is null) then
    raise exception 'Demo Pastas no tiene platos de carta: falta la prueba de la Fase 4. No se cargó nada.';
  end if;
  select id into v_period from menu.service_periods
   where group_id = v_group and name = 'Todo el día' and is_active and deleted_at is null;
  if v_period is null then
    raise exception 'Falta el horario «Todo el día» del Grupo Demo. No se cargó nada.';
  end if;

  for r in select * from (values ('Carta de salón', true, v_director),
                                 ('Carta de PedidosYa', false, v_ctrl)) as x (name, salon, who) loop
    select id into v_channel from menu.sales_channels
     where group_id = v_group and deleted_at is null
       and (case when r.salon then is_base else code = 'PEDIDOSYA' end);
    if v_channel is null then
      raise exception 'Falta el canal de «%». No se cargó nada.', r.name;
    end if;
    perform set_config('request.jwt.claims',
                       json_build_object('sub', r.who, 'role', 'authenticated', 'aal', 'aal2')::text, true);
    v_res := menu.create_menu(v_pastas, null, v_channel, v_period, r.name, v_reason || ': carta nueva');
    if v_res ->> 'result' is distinct from 'applied' then
      raise exception 'No se pudo armar la «%»: %. No se cargó nada.', r.name, coalesce(v_res ->> 'message', 'sin respuesta');
    end if;
    v_version := (v_res ->> 'version_id')::uuid;
    -- Los platos sin precio en el canal no pueden ir (la base no deja mandarla): salen con motivo.
    select jsonb_agg(l.menu_item_id) into v_remove
      from menu.version_lines(v_version, false) l where l.list_value is null;
    if v_remove is not null then
      v_res := menu.save_menu_draft(v_version, jsonb_build_object('remove', v_remove),
                                    v_reason || ': sin precio todavía');
      if v_res ->> 'result' is distinct from 'applied' then
        raise exception 'No se pudo sacar los platos sin precio de la «%». No se cargó nada.', r.name;
      end if;
    end if;
    v_res := menu.submit_menu_version(v_version, v_reason || ': carta para revisar');
    if v_res ->> 'result' is distinct from 'applied' then
      raise exception 'No se pudo mandar a aprobar la «%». No se cargó nada.', r.name;
    end if;
    if r.salon then
      perform set_config('request.jwt.claims',
                         json_build_object('sub', v_gm, 'role', 'authenticated', 'aal', 'aal2')::text, true);
      v_res := workflow.decide_approval((v_res ->> 'request_id')::uuid, 'approved', v_reason || ': carta revisada');
      if v_res ->> 'result' is distinct from 'approved' then
        raise exception 'No se pudo aprobar la «%»: %. No se cargó nada.', r.name, coalesce(v_res ->> 'message', 'sin respuesta');
      end if;
    end if;
  end loop;
  perform set_config('request.jwt.claims', '', true);

  -- Control: una publicada y una en revisión.
  if (select string_agg(m.name || ':' || v.status::text, ', ' order by m.name)
        from menu.menus m join menu.menu_versions v on v.menu_id = m.id
       where m.brand_id = v_pastas and m.deleted_at is null)
     is distinct from 'Carta de PedidosYa:in_review, Carta de salón:published' then
    raise exception 'Las cartas no quedaron como dice la guía. No se cargó nada.';
  end if;
end
$$;
