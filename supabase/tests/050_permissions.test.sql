-- Fase 1 · M5: has_permission, lectura por la API con RLS, escrituras por funciones,
-- datos del local (P10) y "un registro borrado no se edita" (P13).
-- Pruebas obligatorias del Módulo Maestro que cubre: 1 (pgTAP), 4, 5, 9, 10, y adicionales A3, A4 y A8 (pgTAP).
-- Personas del seed: ...0401 superadmin (grupo), ...0402 dirección (grupo), ...0403 director (marca ...101),
-- ...0404 gerente (local ...201), ...0405 chef (marca ...101), ...0406 jefe de cocina (...201), ...0407 controller,
-- ...0408 compras, ...0409 cocinero (...201), ...0410 auditor, ...0411 gerente de ...201 y ...202, ...0499 cuenta técnica.
begin;
create extension if not exists pgtap with schema extensions;

select plan(73);

-- Corre una consulta como una persona (o sin sesión si p_user es nulo) y devuelve el resultado
-- como texto, o "ERROR <código>" si falla. Vuelve siempre a postgres.
create function pg_temp.q(p_user uuid, p_sql text, p_aal text default 'aal2')
returns text
language plpgsql
as $$
declare
  v text;
begin
  perform set_config('request.jwt.claims',
    case when p_user is null then '{"role": "anon"}'
         else json_build_object('sub', p_user, 'role', 'authenticated', 'aal', p_aal)::text end, true);
  execute case when p_user is null then 'set local role anon' else 'set local role authenticated' end;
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
-- Llama a una función que no devuelve nada: "ok" si anduvo.
create function pg_temp.call(p_user uuid, p_call text, p_aal text default 'aal2')
returns text
language sql
as $$ select pg_temp.q(p_user, format('select ''ok'' from (select %s) as s', p_call), p_aal) $$;

create function pg_temp.u(p_n int) returns uuid language sql as $$
  select format('00000000-0000-4000-8000-%s', lpad(p_n::text, 12, '0'))::uuid
$$;

-- ---------------------------------------------------------------------------
-- Qué abre la API (ADR-0005): la lista exacta. Si cambia, esta prueba se actualiza a propósito.
-- ---------------------------------------------------------------------------
create function pg_temp.business_schemas() returns text[] language sql as $$
  select array['core', 'org', 'audit', 'workflow', 'catalog', 'recipes', 'costing', 'purchasing',
               'inventory', 'production', 'ai', 'reporting', 'imports', 'integration', 'menu', 'sales', 'ops']
$$;
select is(
  (select array_agg(n.nspname || '.' || p.proname order by n.nspname || '.' || p.proname collate "C")
     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = any (pg_temp.business_schemas()) and has_function_privilege('authenticated', p.oid, 'execute')),
  array['catalog.archive_category', 'catalog.archive_unit', 'catalog.archive_yield_process', 'catalog.can_manage_photo', 'catalog.category_usage',
        'catalog.convert_quantity', 'catalog.create_category', 'catalog.create_ingredient', 'catalog.create_purchase_product',
        'catalog.create_supplier', 'catalog.create_unit', 'catalog.create_yield_process', 'catalog.ingredient_sheet_state', 'catalog.ingredient_unit_options', 'catalog.ingredient_usage', 'catalog.manageable_photo_folders', 'catalog.photo_ingredient_id', 'catalog.preview_ingredient_code', 'catalog.process_usage',
        'catalog.propose_waste', 'catalog.propose_yield_standard', 'catalog.quick_ingredient', 'catalog.record_yield_test', 'catalog.remove_ingredient_photo', 'catalog.rename_category', 'catalog.rename_yield_process', 'catalog.save_ingredient_sheet', 'catalog.save_settings_list',
        'catalog.search_components', 'catalog.set_aliases', 'catalog.set_allergen_status', 'catalog.set_category_stale_days',
        'catalog.set_ingredient_active', 'catalog.set_ingredient_photo', 'catalog.set_requires_thawing', 'catalog.set_unit_conversion', 'catalog.settings_list', 'catalog.settings_lists', 'catalog.similar_ingredients', 'catalog.standard_yield', 'catalog.thawing_change_pending', 'catalog.to_base_quantity',
        'catalog.unit_in_use', 'catalog.update_ingredient', 'catalog.update_purchase_product', 'catalog.update_supplier', 'catalog.visible_photo_paths', 'catalog.yield_alert_threshold', 'catalog.yield_summary',
        'core.add_member', 'core.apply_permission_matrix', 'core.assign_role', 'core.audit_export', 'core.audit_history', 'core.can_invite',
        'core.can_view_scope', 'core.can_view_user', 'core.close_user_sessions', 'core.current_aal',
        'core.current_actor_id', 'core.current_actor_subject', 'core.current_session_ok', 'core.disable_user',
        'core.has_permission', 'core.has_permission_anywhere', 'core.has_permission_for_scope',
        'core.has_permission_in_brand', 'core.has_permission_in_group', 'core.is_assignment_current', 'core.is_meaningful_text',
        'core.lift_suspension', 'core.mark_notifications_read', 'core.my_account', 'core.my_active_restaurant', 'core.my_menu_permissions', 'core.my_scopes',
        'core.my_session', 'core.permission_matrix', 'core.permitted_brand_ids', 'core.permitted_group_ids',
        'core.permitted_restaurant_ids', 'core.request_reactivation',
        'core.request_role_permission_change', 'core.restaurant_reachable', 'core.revoke_role', 'core.save_user_sheet',
        'core.set_active_restaurant', 'core.suspend_user', 'core.system_health', 'core.unlock_user', 'core.update_my_profile',
        'core.user_detail', 'core.user_sheet_state', 'core.users_control_panel', 'core.users_dashboard', 'core.users_overview',
        'core.visible_assignment_ids', 'core.visible_brand_ids', 'core.visible_group_ids', 'core.visible_user_ids',
        'costing.approval_price_impact', 'costing.archive_scenario', 'costing.category_price_summary', 'costing.create_scenario', 'costing.data_quality', 'costing.data_quality_items', 'costing.data_quality_places', 'costing.home_board', 'costing.ingredient_line_cost', 'costing.ingredient_net_cost', 'costing.ingredient_product_prices', 'costing.log_report', 'costing.preview_price', 'costing.preview_price_impact', 'costing.preview_sheet_lines', 'costing.price_impact', 'costing.price_origins', 'costing.price_view_brand_ids', 'costing.price_view_group_ids',
        'costing.propose_price', 'costing.quality_places', 'costing.recalc_status', 'costing.recipe_cost', 'costing.recipe_cost_lines', 'costing.remove_scenario_override', 'costing.report_cost_changes', 'costing.report_exports', 'costing.report_ingredients', 'costing.report_list', 'costing.report_places', 'costing.report_quality', 'costing.report_recipes', 'costing.report_usage', 'costing.report_yields', 'costing.require_report_recipe', 'costing.resolve_price', 'costing.resolve_prices', 'costing.restaurant_cost_summary', 'costing.restaurant_costs', 'costing.scaled_cost', 'costing.scenario_changes', 'costing.scenario_ingredients', 'costing.scenario_recipe_lines', 'costing.scenario_recipes', 'costing.scenario_result', 'costing.set_scenario_override', 'costing.update_price_settings', 'costing.update_yield_alert',
        'imports.cancel_job', 'imports.confirm_ingredients', 'imports.confirm_recipes', 'imports.create_job',
        'imports.file_brand_id', 'imports.file_group_id', 'imports.job_summary', 'imports.stage_rows', 'imports.validate_job',
        'imports.visible_job_ids', 'inventory.movement_list',
        'menu.alert_assignees', 'menu.alert_needs_sales', 'menu.alerts_list',
        'menu.can_see_margins', 'menu.can_see_matrix', 'menu.category_counts', 'menu.create_channel', 'menu.create_menu', 'menu.create_menu_item',
        'menu.create_menu_item_with_price', 'menu.critical_alert_count', 'menu.decide_price_batch', 'menu.home_panel', 'menu.item_channel_margins', 'menu.item_margins',
        'menu.item_price_history', 'menu.item_sales_summary', 'menu.item_sheet', 'menu.matrix', 'menu.matrix_compare', 'menu.menu_print', 'menu.menu_sheet', 'menu.menus_overview',
        'menu.new_item_candidates', 'menu.new_menu_version', 'menu.propose_prices',
        'menu.restaurant_channels', 'menu.sales_kpis', 'menu.save_item_sheet', 'menu.save_menu_draft', 'menu.save_menu_item', 'menu.save_policy',
        'menu.save_service_periods', 'menu.save_settings',
        'menu.set_alert_status', 'menu.set_channel_terms', 'menu.set_menu_item_components', 'menu.set_menu_item_tag', 'menu.settings',
        'menu.submit_menu_version', 'menu.visible_brand_ids',
        'org.add_legal_entity_document', 'org.archive_mail_account', 'org.brand_code', 'org.brand_word', 'org.can_manage_mail_account', 'org.can_read_document', 'org.can_see_legal_entity', 'org.can_upload_document', 'org.close_restaurant',
        'org.code_word', 'org.create_area', 'org.create_brand', 'org.create_legal_entity', 'org.create_restaurant', 'org.document_status',
        'org.legal_entity_sheet_state', 'org.peek_brand_code', 'org.peek_restaurant', 'org.reopen_restaurant',
        'org.request_transfer', 'org.restaurant_code', 'org.restaurant_name', 'org.restaurant_sheet_state',
        'org.save_legal_entity_accounts', 'org.save_legal_entity_sheet', 'org.save_mail_account', 'org.save_restaurant_sheet', 'org.set_deleted',
        'org.set_month_targets', 'org.set_restaurant_legal_entity', 'org.set_restaurant_mail_account', 'org.update_area',
        'org.update_brand', 'org.update_group', 'org.update_legal_entity', 'org.update_restaurant',
        'production.clear_pin', 'production.decide_batch', 'production.kitchen_access', 'production.my_pin', 'production.register_device', 'production.resolve_alert',
        'production.revoke_device', 'production.save_checklist_template', 'production.save_kitchen', 'production.save_push_subscription', 'production.save_thresholds', 'production.set_checklist_item', 'production.set_my_pin',
        'production.thresholds',
        'purchasing.accept_price_list', 'purchasing.add_credit_debit_note', 'purchasing.add_invoice_attachment', 'purchasing.add_payment_attachment',
        'purchasing.add_price_list_attachment', 'purchasing.add_receipt_attachment', 'purchasing.ai_confirm_invoice', 'purchasing.ai_fill_invoice', 'purchasing.ai_invoice_reading', 'purchasing.ai_link_invoice', 'purchasing.ai_start_invoice_reading', 'purchasing.apply_payment_credit', 'purchasing.approve_invoice',
        'purchasing.can_read_own_document',
        'purchasing.can_upload_document', 'purchasing.cancel_invoice', 'purchasing.cancel_order', 'purchasing.cash_to_confirm', 'purchasing.close_receipt', 'purchasing.confirm_cash_payment', 'purchasing.correct_price_list',
        'purchasing.create_invoice', 'purchasing.create_price_list',
        'purchasing.create_supplier', 'purchasing.discard_article', 'purchasing.document_parts',
        'purchasing.expected_delivery', 'purchasing.import_suppliers', 'purchasing.invoice_access', 'purchasing.invoice_label', 'purchasing.invoice_list', 'purchasing.invoice_payments', 'purchasing.invoice_status_matches', 'purchasing.invoice_summary', 'purchasing.invoice_supplier_counts', 'purchasing.invoiceable_orders', 'purchasing.link_article', 'purchasing.list_frequency_days',
        'purchasing.net_list_price', 'purchasing.normalize_name', 'purchasing.normalize_sku',
        'purchasing.order_catalog', 'purchasing.order_document', 'purchasing.order_lines',
        'purchasing.order_list', 'purchasing.order_receipts', 'purchasing.order_supplier_counts', 'purchasing.order_supplier_info', 'purchasing.payable_invoices', 'purchasing.payment_order_detail', 'purchasing.payment_order_list', 'purchasing.payment_order_supplier_counts', 'purchasing.payment_schedule_list', 'purchasing.payment_summary', 'purchasing.payment_supplier_counts', 'purchasing.pending_unmapped_count', 'purchasing.price_list_changes', 'purchasing.price_list_expired',
        'purchasing.price_list_list', 'purchasing.price_list_preview', 'purchasing.price_list_request', 'purchasing.price_list_supplier_counts', 'purchasing.price_list_trends', 'purchasing.purchasing_dashboard', 'purchasing.receipt_detail', 'purchasing.receivable_orders',
        'purchasing.receivable_suppliers', 'purchasing.record_order_news', 'purchasing.register_payment', 'purchasing.register_payment_order', 'purchasing.request_lower_po_approval', 'purchasing.resolve_article',
        'purchasing.run_invoice_checks', 'purchasing.save_invoice', 'purchasing.save_order_draft', 'purchasing.save_supplier_sheet', 'purchasing.set_supplier_active',
        'purchasing.start_receipt', 'purchasing.start_receipt_without_order', 'purchasing.submit_order', 'purchasing.supplier_account', 'purchasing.supplier_list', 'purchasing.supplier_rubro_counts',
        'purchasing.supplier_sheet_state', 'purchasing.visible_document_paths', 'purchasing.void_payment', 'purchasing.void_payment_order', 'purchasing.void_price_list',
        'recipes.add_media', 'recipes.archive_category', 'recipes.archive_recipe', 'recipes.can_upload_media',
        'recipes.category_overview', 'recipes.category_usage', 'recipes.cooking_loss',
        'recipes.create_category', 'recipes.create_recipe', 'recipes.create_top_category', 'recipes.create_variant',
        'recipes.critical_path', 'recipes.deactivate_top_category', 'recipes.issue_summary', 'recipes.kitchen_card',
        'recipes.media_recipe_id', 'recipes.new_version', 'recipes.preview_code', 'recipes.publish_issues', 'recipes.reactivate_top_category',
        'recipes.recipe_usage', 'recipes.remove_media', 'recipes.rename_category', 'recipes.request_review', 'recipes.save_draft', 'recipes.save_sheet', 'recipes.save_top_category', 'recipes.scale_version', 'recipes.search_subrecipes',
        'recipes.set_assignment',
        'recipes.set_components', 'recipes.set_steps', 'recipes.top_category_sheet', 'recipes.update_recipe', 'recipes.variant_diff', 'recipes.version_allergens',
        'recipes.version_diff', 'recipes.version_measure_diff', 'recipes.viewable_recipe_ids', 'recipes.visible_media_paths',
        'recipes.visible_version_ids',
        'recipes.withdraw_review', 'recipes.workable_recipe_ids', 'sales.coverage', 'sales.create_item_from_product', 'sales.item_pos_products', 'sales.save_mappings',
        'sales.save_sync_settings', 'sales.sync_overview', 'sales.unmapped_products', 'workflow.cancel_request',
        'workflow.comment_approval', 'workflow.decide_approval', 'workflow.inbox'],
  'authenticated solo puede llamar a estas funciones (en los 16 esquemas de negocio)'
);
select is(
  (select array_agg(n.nspname || '.' || c.relname order by n.nspname || '.' || c.relname collate "C")
     from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = any (pg_temp.business_schemas()) and c.relkind in ('r', 'p', 'v', 'm')
      and has_table_privilege('authenticated', c.oid, 'select')),
  array['catalog.allergens', 'catalog.ingredient_aliases', 'catalog.ingredient_allergens',
        'catalog.ingredient_categories', 'catalog.ingredient_media', 'catalog.ingredient_unit_conversions', 'catalog.ingredient_yield_profiles',
        'catalog.ingredient_yield_tests', 'catalog.ingredients', 'catalog.kitchen_equipment', 'catalog.kitchen_sectors',
        'catalog.kitchen_stations', 'catalog.practical_measures', 'catalog.purchase_products', 'catalog.suppliers',
        'catalog.unit_conversions', 'catalog.units', 'catalog.yield_processes',
        'core.notifications', 'core.permission_modules', 'core.permissions', 'core.role_permissions', 'core.roles', 'core.user_memberships',
        'core.user_role_assignments', 'costing.cost_scenarios', 'costing.price_records', 'costing.price_settings', 'costing.recipe_cost_current', 'costing.recipe_cost_snapshots', 'imports.import_errors', 'imports.import_jobs', 'imports.import_prices',
        'imports.import_staging_rows', 'inventory.stock_movements', 'menu.alert_events', 'menu.alerts', 'menu.channel_terms', 'menu.engineering_settings', 'menu.invoice_drift_notices', 'menu.menu_engineering_results', 'menu.menu_engineering_runs', 'menu.menu_item_components', 'menu.menu_item_tags',
        'menu.menu_items', 'menu.menu_version_items', 'menu.menu_versions', 'menu.menus', 'menu.pricing_policies', 'menu.sale_price_costs', 'menu.sale_prices', 'menu.sales_channels', 'menu.service_periods', 'org.areas', 'org.brands',
        'org.groups', 'org.legal_entities', 'org.legal_entity_accounts', 'org.legal_entity_activities', 'org.legal_entity_documents', 'org.provinces',
        'org.restaurant_legal_entities', 'org.restaurant_month_targets', 'org.restaurants', 'org.time_zones',
        'production.alert_events', 'production.alerts', 'production.batches', 'production.checklist_answers', 'production.checklist_runs', 'production.checklist_template_items', 'production.checklist_templates', 'production.cooling_logs', 'production.labels',
        'production.restaurant_checklist_items', 'production.restaurant_shifts', 'production.restaurant_stations', 'production.safety_defaults', 'production.safety_settings', 'production.temperature_readings',
        'purchasing.article_aliases', 'purchasing.attachments', 'purchasing.credit_debit_notes',
        'purchasing.invoice_checks', 'purchasing.invoice_lines', 'purchasing.invoice_orders',
        'purchasing.invoice_taxes', 'purchasing.invoices', 'purchasing.outbound_messages', 'purchasing.payment_allocations', 'purchasing.payment_orders', 'purchasing.payments',
        'purchasing.price_list_items', 'purchasing.price_lists', 'purchasing.purchase_order_events',
        'purchasing.purchase_orders', 'purchasing.receipt_lines', 'purchasing.supplier_categories', 'purchasing.supplier_customer_numbers', 'purchasing.supplier_payment_accounts',
        'purchasing.supplier_payment_terms', 'purchasing.supplier_terms', 'purchasing.unmapped_articles', 'recipes.recipe_assignments', 'recipes.recipe_categories',
        'recipes.recipe_components', 'recipes.recipe_media', 'recipes.recipe_step_dependencies', 'recipes.recipe_steps', 'recipes.recipe_versions',
        'recipes.recipes', 'recipes.top_categories', 'sales.pos_channel_map', 'sales.pos_fiscal_docs', 'sales.pos_mappings',
        'sales.pos_products', 'sales.pos_shifts', 'sales.pos_stores', 'sales.pos_sync_requests', 'sales.pos_ticket_lines',
        'sales.pos_tickets', 'sales.sync_settings', 'workflow.approval_comments', 'workflow.approval_decisions',
        'workflow.approval_workflows'],
  'authenticated solo puede leer estas tablas enteras (y nada de audit ni de cuentas técnicas)'
);
-- Personas y solicitudes se leen por columna: sin los datos de administración ni el "antes" de
-- una solicitud (respuesta 2 de Joaco, ADR-0015).
select is(
  (select array_agg(a.attname::text order by a.attname::text collate "C") from pg_attribute a
    where a.attrelid = 'core.user_profiles'::regclass and a.attnum > 0 and not a.attisdropped
      and has_column_privilege('authenticated', a.attrelid, a.attnum, 'select')),
  array['area_id', 'created_at', 'created_by', 'deactivated_at', 'deleted_at', 'deleted_by', 'email',
        'first_name', 'id', 'job_title', 'last_name', 'locked_until', 'status', 'suspended_at',
        'updated_at', 'updated_by', 'username'],
  'de las personas se leen estas columnas: no el primer ni el último acceso, quién invitó, el local elegido ni los motivos'
);
select is(
  (select array_agg(a.attname::text order by a.attname::text collate "C") from pg_attribute a
    where a.attrelid = 'workflow.approval_requests'::regclass and a.attnum > 0 and not a.attisdropped
      and not has_column_privilege('authenticated', a.attrelid, a.attnum, 'select')),
  array['previous_values', 'proposed_changes'],
  'de las solicitudes se lee todo menos el antes y lo propuesto, que pueden traer precios (salen por la bandeja; ADR-0029)'
);
select is(
  (select count(*)::int from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = any (pg_temp.business_schemas())
      and case when c.relkind = 'S' then has_sequence_privilege('authenticated', c.oid, 'usage,select,update') else false end),
  0, 'authenticated no usa ninguna secuencia de negocio'
);
select is(
  (select count(*)::int from pg_policies
    where schemaname in ('core', 'org') and (coalesce(qual, '') || coalesce(with_check, '')) like '%has_permission_anywhere%'),
  0, 'ninguna política usa has_permission_anywhere (solo sirve para menús)'
);

-- ---------------------------------------------------------------------------
-- Prueba obligatoria 1: sin sesión no se consulta información privada
-- ---------------------------------------------------------------------------
select is(pg_temp.q(null, 'select count(*)::text from org.restaurants'), 'ERROR 42501', '1. sin sesión no se leen locales');
select is(pg_temp.q(null, 'select count(*)::text from core.user_profiles'), 'ERROR 42501', '1. sin sesión no se leen personas');
select is(pg_temp.q(null, 'select core.has_permission(''org.view'', ''00000000-0000-4000-8000-000000000201'')::text'),
  'ERROR 42501', '1. sin sesión no se pueden llamar las funciones');
select is(
  pg_temp.q('11111111-1111-1111-1111-111111111111', 'select count(*)::text from org.restaurants'),
  '0', '1. un token sin persona registrada no ve nada'
);

-- ---------------------------------------------------------------------------
-- has_permission: alcance por grupo, marca y restaurante
-- ---------------------------------------------------------------------------
select is(pg_temp.q(pg_temp.u(401), 'select core.has_permission(''org.view'', null)::text'), 'false',
  'restaurante nulo da falso, aunque sea superadmin');
select is(pg_temp.q(pg_temp.u(401), 'select count(*)::text from org.restaurants'), '4', 'superadmin (grupo) ve los 4 locales');
select is(pg_temp.q(pg_temp.u(409), 'select string_agg(id::text, '','') from org.restaurants'),
  '00000000-0000-4000-8000-000000000201', 'el cocinero ve solo su local');
select is(pg_temp.q(pg_temp.u(409), 'select count(*)::text from org.areas'), '3', 'el cocinero ve las 3 áreas de su local');
select is(pg_temp.q(pg_temp.u(409), 'select count(*)::text from org.brands') || '/' || pg_temp.q(pg_temp.u(409), 'select count(*)::text from org.groups'),
  '1/1', 'el cocinero ve el nombre de su marca y de su grupo, y nada más');
select is(pg_temp.q(pg_temp.u(403), 'select string_agg(right(id::text, 3), '','' order by id) from org.restaurants'),
  '201,202', 'el director de marca ve los locales de su marca');
select is(pg_temp.q(pg_temp.u(403), 'select core.has_permission_in_brand(''org.manage'', ''00000000-0000-4000-8000-000000000102'')::text'),
  'false', 'el director de marca no tiene permisos en otra marca');

-- Prueba 9: usuario con dos restaurantes opera solo en los suyos.
select is(pg_temp.q(pg_temp.u(411), 'select string_agg(right(id::text, 3), '','' order by id) from org.restaurants'),
  '201,202', '9. el gerente de dos locales ve solo sus dos locales');
select is(pg_temp.call(pg_temp.u(411), 'org.update_restaurant(''00000000-0000-4000-8000-000000000202'', ''{"phone": "11 4444-5555"}'', ''Prueba'')'),
  'ok', '9. el gerente de dos locales edita su segundo local');
select is(pg_temp.call(pg_temp.u(411), 'org.update_restaurant(''00000000-0000-4000-8000-000000000203'', ''{"phone": "11 4444-5555"}'', ''Prueba'')'),
  'ERROR 42501', '9. el gerente de dos locales no edita un local que no es suyo');

-- Prueba 5: dirección ve lo consolidado según permisos.
select is(pg_temp.q(pg_temp.u(402), 'select count(*)::text from org.restaurants'), '4', '5. dirección ve todos los locales del grupo');
select is(pg_temp.q(pg_temp.u(402), 'select count(*)::text from core.user_profiles'), '23', '5. dirección ve a todas las personas (users.view de grupo)');
select is(
  pg_temp.q(pg_temp.u(402), 'select (core.has_permission(''approvals.decide'', ''00000000-0000-4000-8000-000000000203'')
                                     and not core.has_permission(''org.manage'', ''00000000-0000-4000-8000-000000000203''))::text'),
  'true', '5. dirección aprueba en todo el grupo pero no administra la estructura (según su matriz)');

-- ---------------------------------------------------------------------------
-- Adicional A8 (parte de base): los roles con MFA no operan sin doble verificación
-- ---------------------------------------------------------------------------
select is(pg_temp.q(pg_temp.u(404), 'select count(*)::text from org.restaurants', 'aal1'), '0', 'A8. el gerente sin doble verificación (aal1) no ve nada');
select is(pg_temp.q(pg_temp.u(401), 'select core.has_permission(''org.view'', ''00000000-0000-4000-8000-000000000201'')::text', 'aal1'),
  'false', 'A8. el superadmin sin doble verificación no tiene ningún permiso');
select is(pg_temp.q(pg_temp.u(407), 'select count(*)::text from org.restaurants', 'aal1'), '0', 'A8. Controller sin doble verificación no ve nada');
select is(pg_temp.q(pg_temp.u(409), 'select count(*)::text from org.restaurants', 'aal1'), '1', 'A8. el cocinero (sin MFA obligatorio) entra con contraseña sola');
select is(pg_temp.q(pg_temp.u(404), 'select core.current_session_ok()::text', 'aal1'), 'false', 'A8. la sesión del gerente sin MFA no puede operar');

-- ---------------------------------------------------------------------------
-- Prueba 4: gerente no edita fuera de su restaurante
-- ---------------------------------------------------------------------------
select is(pg_temp.call(pg_temp.u(404), 'org.update_restaurant(''00000000-0000-4000-8000-000000000202'', ''{"name": "Otro"}'', ''Prueba'')'),
  'ERROR 42501', '4. el gerente no edita otro local de su marca');
select is(pg_temp.call(pg_temp.u(404), 'org.update_area(''00000000-0000-4000-8000-000000000331'', ''{"name": "Otra"}'', ''Prueba'')'),
  'ERROR 42501', '4. el gerente no edita un área de otro local');
select is(pg_temp.call(pg_temp.u(404), 'org.create_area(''00000000-0000-4000-8000-000000000203'', ''Barra'', ''Prueba'')'),
  'ERROR 42501', '4. el gerente no crea áreas en otro local');
select is(pg_temp.q(pg_temp.u(404), 'insert into org.areas (group_id, restaurant_id, name) values (''00000000-0000-4000-8000-000000000001'', ''00000000-0000-4000-8000-000000000201'', ''Directo'') returning ''ok'''),
  'ERROR 42501', '4. nadie escribe directo en las tablas, ni en su propio local');
select is(pg_temp.call(pg_temp.u(404), 'org.update_restaurant(''00000000-0000-4000-8000-000000000201'', ''{"zone": "Centro Renovado"}'', ''Cambio de cartel'')'),
  'ok', 'el gerente sí edita su propio local');
select is((select name from org.restaurants where id = pg_temp.u(201)), 'Demo Pastas Centro Renovado', 'el cambio del gerente quedó guardado');
select ok(
  (select actor_user_id = pg_temp.u(404) and reason = 'Cambio de cartel' and source = 'manual'
      and actor_roles @> '[{"role": "restaurant_manager", "restaurant_id": "00000000-0000-4000-8000-000000000201"}]'
     from audit.audit_events where record_id = pg_temp.u(201) and action = 'update'
    order by sequence_number desc limit 1),
  'el historial guarda quién, el motivo, el origen y con qué roles se hizo el cambio'
);
select is(pg_temp.call(pg_temp.u(404), 'org.update_restaurant(''00000000-0000-4000-8000-000000000201'', ''{"status": "inactive"}'', ''Prueba'')'),
  'ERROR 42501', 'el gerente no puede cerrar su local (eso se decide en la marca)');
select is(pg_temp.call(pg_temp.u(404), 'org.set_deleted(''restaurants'', ''00000000-0000-4000-8000-000000000201'', true, ''Prueba'')'),
  'ERROR 42501', 'el gerente no puede borrar su local');
select is(pg_temp.call(pg_temp.u(409), 'org.update_area(''00000000-0000-4000-8000-000000000311'', ''{"name": "Cocina 2"}'', ''Prueba'')'),
  'ERROR 42501', 'el cocinero no edita la estructura');
select is(pg_temp.q(pg_temp.u(403), 'select (org.create_restaurant(''00000000-0000-4000-8000-000000000101'', ''Sur'', ''restaurant'', ''Apertura'') is not null)::text'),
  'true', 'el director de marca crea un local en su marca');
select is(pg_temp.q(pg_temp.u(403), 'select org.create_restaurant(''00000000-0000-4000-8000-000000000102'', ''Intruso'', ''restaurant'', ''Prueba'')::text'),
  'ERROR 42501', 'el director de marca no crea locales en otra marca');
select is(pg_temp.call(pg_temp.u(404), 'org.update_restaurant(''00000000-0000-4000-8000-000000000201'', ''{"brand_id": "00000000-0000-4000-8000-000000000102"}'', ''Prueba'')'),
  'ERROR 22023', 'mover un local de marca no es una edición: se rechaza el campo');

-- ---------------------------------------------------------------------------
-- Adicional A4: revocar un rol corta el acceso en la siguiente consulta.
-- También una cuenta bloqueada o con bloqueo temporal deja de operar.
-- ---------------------------------------------------------------------------
update core.user_role_assignments set deleted_at = now() where user_id = pg_temp.u(409);
select is(pg_temp.q(pg_temp.u(409), 'select count(*)::text from org.restaurants'), '0', 'A4. al cocinero le quitaron el rol: en la consulta siguiente ya no ve nada');
update core.user_profiles set status = 'deactivated', deactivated_at = now() where id = pg_temp.u(408);
select is(pg_temp.q(pg_temp.u(408), 'select count(*)::text from org.restaurants'), '0', 'una cuenta bloqueada no ve nada');
update core.user_profiles set locked_until = now() + interval '10 minutes' where id = pg_temp.u(410);
select is(pg_temp.q(pg_temp.u(410), 'select count(*)::text from org.restaurants'), '0', 'una cuenta con bloqueo temporal no ve nada');

-- ---------------------------------------------------------------------------
-- Prueba obligatoria 10: una cuenta técnica no supera sus permisos (no tiene ninguno hasta la Fase 5)
-- ---------------------------------------------------------------------------
select is(pg_temp.q(pg_temp.u(499), 'select (select count(*) from org.restaurants) + (select count(*) from core.user_profiles) + (select count(*) from core.roles)')::text,
  '0', '10. la cuenta técnica no ve locales, personas ni el catálogo');
select is(pg_temp.call(pg_temp.u(499), 'org.update_area(''00000000-0000-4000-8000-000000000311'', ''{"name": "Bot"}'', ''Prueba'')'),
  'ERROR 42501', '10. la cuenta técnica no cambia la estructura');
select is(pg_temp.q(pg_temp.u(499), 'select count(*)::text from core.service_accounts'), 'ERROR 42501', '10. la cuenta técnica no lee core.service_accounts');

-- ---------------------------------------------------------------------------
-- Adicional A3: ni el superadministrador altera el historial desde la app
-- ---------------------------------------------------------------------------
select is(pg_temp.q(pg_temp.u(401), 'delete from audit.audit_events returning ''borrado'''), 'ERROR 42501', 'A3. el superadmin no borra el historial desde la app');
select is(pg_temp.q(pg_temp.u(401), 'update audit.audit_events set reason = ''x'' returning ''cambiado'''), 'ERROR 42501', 'A3. el superadmin no modifica el historial desde la app');
select is(pg_temp.q(pg_temp.u(401), 'select count(*)::text from audit.audit_events'), 'ERROR 42501', 'A3. el historial no se lee directo: se va a leer por una función con alcance');

-- ---------------------------------------------------------------------------
-- Ver personas (users.view por alcance)
-- ---------------------------------------------------------------------------
select is(pg_temp.q(pg_temp.u(404), 'select string_agg(right(id::text, 3), '','' order by id) from core.user_profiles'),
  '404,406,411,414,501,502,503,504,505,506,507,508', 'el gerente ve a las personas con roles en su local (y a sí mismo)');
select is(pg_temp.q(pg_temp.u(406), 'select string_agg(right(id::text, 3), '','' order by id) from core.user_profiles'),
  '406', 'el jefe de cocina solo se ve a sí mismo');
select is(pg_temp.q(pg_temp.u(406), 'select count(*)::text from core.roles'), '12', 'cualquier persona activa ve el catálogo de roles');

-- ---------------------------------------------------------------------------
-- P13: un registro borrado no se edita; primero se restaura
-- ---------------------------------------------------------------------------
update org.areas set deleted_at = now() where id = pg_temp.u(312);
select throws_ok(format($$update org.areas set name = 'Salón 2' where id = %L$$, pg_temp.u(312)),
  '42501', null, 'P13. un área borrada no se edita');
select throws_ok(format($$update org.areas set name = 'Salón 2', deleted_at = null where id = %L$$, pg_temp.u(312)),
  '42501', null, 'P13. restaurar y cambiar a la vez se rechaza: son dos pasos');
update org.areas set deleted_at = null where id = pg_temp.u(312);
update org.areas set name = 'Salón 2' where id = pg_temp.u(312);
select is(
  (select array_agg(action::text order by sequence_number) from audit.audit_events where record_id = pg_temp.u(312) and action <> 'insert'),
  array['soft_delete', 'restore', 'update'],
  'P13. restaurar y después editar quedan como dos pasos en el historial'
);

-- ---------------------------------------------------------------------------
-- P10: datos opcionales del local
-- ---------------------------------------------------------------------------
select throws_ok(format($$update org.restaurants set tax_id = '20-12345678-9' where id = %L$$, pg_temp.u(204)),
  '23514', null, 'P10. el CUIT tiene que ser de 11 dígitos sin guiones');
select throws_ok(format($$update org.restaurants set time_zone = 'Marte/Base' where id = %L$$, pg_temp.u(204)),
  '23503', null, 'P10. la zona horaria tiene que existir (tabla de referencia)');
select is(pg_temp.q(pg_temp.u(403), 'select code from org.restaurants where name = ''Demo Pastas Sur'''), 'PASTAS-003',
  'P10. el código del local lo arma la base, en mayúsculas (ADR-0061)');
select ok((select time_zone = 'America/Argentina/Buenos_Aires' from org.restaurants where name = 'Demo Pastas Sur'),
  'P10. sin zona horaria, el local queda en Buenos Aires');
select throws_ok(
  format($$insert into org.restaurants (group_id, brand_id, name, predecessor_id) values (%L, %L, 'Sucesor 1', %L), (%L, %L, 'Sucesor 2', %L)$$,
         pg_temp.u(1), pg_temp.u(102), pg_temp.u(204), pg_temp.u(1), pg_temp.u(102), pg_temp.u(204)),
  '23505', null, 'un local tiene a lo sumo un sucesor (ADR-0007)');

-- ---------------------------------------------------------------------------
-- Lectura de asignaciones y membresías (cada rol ve lo suyo o su alcance)
-- ---------------------------------------------------------------------------
select is(pg_temp.q(pg_temp.u(406), 'select count(*)::text from core.user_role_assignments'), '1', 'el jefe de cocina ve solo su asignación');
select is(pg_temp.q(pg_temp.u(404), 'select string_agg(right(user_id::text, 3), '','' order by user_id) from core.user_role_assignments where deleted_at is null'),
  '404,406,411,414,501,502,503,504,505,506,507,508', 'el gerente ve las asignaciones vigentes de su local');
select is(pg_temp.q(pg_temp.u(404), 'select count(*)::text from core.user_role_assignments', 'aal1'), '0', 'el gerente sin doble verificación no ve asignaciones');
select is(pg_temp.q(pg_temp.u(406), 'select count(*)::text from core.user_memberships'), '2', 'el jefe de cocina ve solo sus membresías (el grupo y su local)');

-- Una asignación vencida no hace visible a la persona.
insert into core.user_role_assignments (user_id, role_id, scope_type, group_id, brand_id, restaurant_id, valid_from, valid_until)
select pg_temp.u(407), r.id, 'restaurant', pg_temp.u(1), pg_temp.u(101), pg_temp.u(201), now() - interval '10 days', now() - interval '1 day'
  from core.roles r where r.code = 'cook';
select is(pg_temp.q(pg_temp.u(404), 'select count(*)::text from core.user_profiles where id = ''00000000-0000-4000-8000-000000000407'''),
  '0', 'una asignación vencida en el local no hace visible a esa persona');

-- has_permission_for_scope no se deja engañar con ids mezclados.
select is(pg_temp.q(pg_temp.u(403), 'select core.has_permission_for_scope(''org.manage'', ''restaurant'', ''00000000-0000-4000-8000-000000000001'', ''00000000-0000-4000-8000-000000000101'', ''00000000-0000-4000-8000-000000000203'')::text'),
  'false', 'un local de otra marca no queda cubierto pasando la marca propia');

-- ---------------------------------------------------------------------------
-- Escrituras que sí se pueden (con el permiso en el nivel correcto)
-- ---------------------------------------------------------------------------
select is(pg_temp.q(pg_temp.u(401), 'select (org.create_brand(''00000000-0000-4000-8000-000000000001'', ''Demo Sushi'', ''Sushi'', null, ''Marca nueva'') is not null)::text'),
  'true', 'el superadmin crea una marca');
select is(pg_temp.call(pg_temp.u(401), 'org.update_brand(''00000000-0000-4000-8000-000000000103'', ''{"status": "inactive"}'', ''Cierre de la marca'')'),
  'ok', 'el superadmin cierra una marca (estado, nivel grupo)');
select is(pg_temp.q(pg_temp.u(404), 'select (org.create_area(''00000000-0000-4000-8000-000000000201'', ''Pastelería'', ''Área nueva'') is not null)::text'),
  'true', 'el gerente crea un área en su local');
select is(pg_temp.call(pg_temp.u(403), 'org.set_deleted(''areas'', ''00000000-0000-4000-8000-000000000323'', true, ''Error de carga'')')
          || '/' || pg_temp.call(pg_temp.u(403), 'org.set_deleted(''areas'', ''00000000-0000-4000-8000-000000000323'', false, ''Se borró por error'')'),
  'ok/ok', 'el director borra y restaura un área de un local de su marca');
select is(pg_temp.call(pg_temp.u(403), 'org.set_deleted(''areas'', ''00000000-0000-4000-8000-000000000323'', null, ''x'')'),
  'ERROR 22023', 'set_deleted exige decir si se borra o se restaura');
select throws_ok(format($$update org.areas set name = 'Otra', deleted_at = now() where id = %L$$, pg_temp.u(322)),
  '42501', null, 'P13. editar y borrar a la vez se rechaza: son dos pasos');

select * from finish();
rollback;
