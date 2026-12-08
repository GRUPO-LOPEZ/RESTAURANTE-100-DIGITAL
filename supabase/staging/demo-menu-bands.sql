-- La banda amarilla de la prueba de la Fase 4 (ADR-0083). SOLO DATOS INVENTADOS. Lo incluye demo-menu.sql (\ir), dentro
-- de su transacción: tanto cuando carga todo como cuando la prueba ya estaba cargada y falta solo la banda.
-- Con la MISMA función de la app (menu.save_settings) y la sesión de la Directora General, que carga el «Atención desde»
-- de cada límite:
--   - el grupo: suba del costo, atención desde 8 % (máxima 10 %);
--   - Pastas, Risottos y Vegetarianos: food cost atención desde 30 % (máximo 32 %) y contribución atención desde $ 6.500
--     (mínima $ 4.500); Carnes: 32 % (máximo 34 %) y $ 6.500 (mínima $ 5.000). En todos, diferencia entre canales
--     atención desde 12 % (máxima 15 %).
-- Con eso, un plato que cumple pero deja poco (por ejemplo, el Fettuccine pomodoro, que deja unos $ 6.300) sale
-- «Cerca del límite», en amarillo, con su alarma amarilla (sin campana: bandeja y mail de las 8:00). Los números de
-- staging pueden ser algo distintos: el paso de Actions imprime las alarmas amarillas que quedaron.
-- Si el grupo ya tiene alguna banda cargada, no cambia nada.
do $$
declare
  v_group  constant uuid := '00000000-0000-4000-8000-000000000001';
  v_centro constant uuid := '00000000-0000-4000-8000-000000000201';
  v_gm     constant uuid := '00000000-0000-4000-8000-000000000402';  -- Directora General
  v_reason constant text := coalesce(nullif(current_setting('pru.reason', true), ''), 'Prueba de la Fase 4 para Soy');
  v_res    jsonb;
  v_cats   jsonb;
begin
  if exists (select 1 from menu.pricing_policies
              where group_id = v_group and deleted_at is null
                and (warn_food_cost_rate is not null or warn_margin_amount is not null or warn_drift_rate is not null
                     or warn_channel_spread_rate is not null)) then
    raise notice 'El Grupo Demo ya tiene la banda amarilla: no se cambia.';
    return;
  end if;
  select jsonb_agg(jsonb_build_object('category_id', c.id, 'warn_food_cost_rate', x.warn_fc,
                                      'warn_margin_amount', 6500, 'warn_drift_rate', 0.08,
                                      'warn_channel_spread_rate', 0.12))
    into v_cats
    from (values ('PL-PAS', 0.30), ('PL-RIS', 0.30), ('PL-VEG', 0.30), ('PL-CAR', 0.32)) as x (code, warn_fc)
    join recipes.recipe_categories c
      on c.group_id = v_group and c.code = x.code and c.kind = 'menu' and c.parent_id is null
     and c.deleted_at is null and c.is_active;
  if coalesce(jsonb_array_length(v_cats), 0) <> 4 then
    raise exception 'Faltan los rubros de menú de la prueba de la Fase 4. No se cargó nada.';
  end if;
  perform set_config('request.jwt.claims',
                     json_build_object('sub', v_gm, 'role', 'authenticated', 'aal', 'aal2')::text, true);
  -- Las bandas de cada rubro (también la de la suba del costo, que se ve y se cambia por rubro), en un solo guardado con motivo.
  v_res := menu.save_settings(v_group, v_centro,
                              jsonb_build_object('categories', v_cats),
                              v_reason || ': «Atención desde» de cada límite');
  if v_res ->> 'result' is distinct from 'applied' then
    raise exception 'No se pudo cargar la banda amarilla: %. No se cargó nada.',
      coalesce(v_res ->> 'message', 'sin respuesta');
  end if;
  perform set_config('request.jwt.claims', '', true);
  perform core.set_change_context(v_reason, 'maintenance');
  -- Las alarmas toman el color en el control, como lo haría pg_cron un minuto después.
  perform menu.process_alert_queue();
end
$$;

-- Control: las alarmas amarillas de Centro, para comparar con la guía.
select i.display_name as plato, a.kind as alarma, a.severity as severidad, a.summary as que_paso
  from menu.alerts a join menu.menu_items i on i.id = a.menu_item_id
 where a.restaurant_id = '00000000-0000-4000-8000-000000000201' and a.status <> 'resolved'
   and a.severity = 'yellow'
 order by i.display_name;
