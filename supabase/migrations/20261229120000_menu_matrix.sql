-- Precios y Carta, Prompt 6 (ADR-0080): matriz de ingeniería de menú, indicadores con ventas, alarmas con ventas e
-- informe mensual.
--
-- Lee las ventas ordenadas de la 5B (sales.pos_ticket_lines con su mapeo a platos, ADR-0079) y el costo del Recetario
-- (nunca lo recalcula). Decisiones de Joaco del 2026-12-05:
--   1. disponible = días en carta (desde el alta hasta la baja); queda afuera debajo del 80 %, y un rubro con menos de
--      30 unidades en el mes queda «Pocos datos» (los dos se cambian en Configuración);
--   2. los descuentos del ticket se reparten entre sus platos, en proporción a lo que cobró cada uno;
--   3. CM_CUBIERTO_BAJO es un aviso aparte (campana y mail semanal a Dirección), solo con los datos del mes cargados.

-- ---------------------------------------------------------------------------
-- 1. La metodología: una fila por grupo
-- ---------------------------------------------------------------------------
create table menu.engineering_settings (
  id                       uuid primary key default gen_random_uuid(),
  group_id                 uuid not null references org.groups (id) on delete restrict,
  popularity_factor        numeric(4,2) not null default 0.70 check (popularity_factor between 0.50 and 1.00),
  min_availability_rate    numeric(4,2) not null default 0.80 check (min_availability_rate between 0.50 and 1.00),
  min_category_units       integer not null default 30 check (min_category_units between 1 and 10000),
  popularity_drop_periods  integer not null default 2 check (popularity_drop_periods between 2 and 6),
  discount_leak_rate       numeric(4,2) not null default 0.95 check (discount_leak_rate between 0.50 and 1.00),
  discount_leak_min_units  integer not null default 10 check (discount_leak_min_units between 1 and 10000),
  created_at               timestamptz not null default now(),
  created_by               uuid references core.actors (id) on delete restrict,
  updated_at               timestamptz not null default now(),
  updated_by               uuid references core.actors (id) on delete restrict,
  deleted_at               timestamptz,
  deleted_by               uuid references core.actors (id) on delete restrict
);
create unique index engineering_settings_group_key on menu.engineering_settings (group_id) where deleted_at is null;
comment on table menu.engineering_settings is
  'La metodología de la matriz de ingeniería de menú del grupo (sección 9 del documento de Soy, ADR-0080): el factor del corte de popularidad, la disponibilidad mínima para entrar, el volumen mínimo del rubro y los umbrales de las alarmas con ventas. Se edita en Configuración, con motivo.';
comment on column menu.engineering_settings.group_id is 'Grupo.';
comment on column menu.engineering_settings.popularity_factor is 'Factor del corte de popularidad: corte = (1 / platos) × factor (Kasavana y Smith: 0,70).';
comment on column menu.engineering_settings.min_availability_rate is 'Parte mínima de los días del período que el plato estuvo en carta para entrar en la matriz (0,80 = 80 %).';
comment on column menu.engineering_settings.min_category_units is 'Unidades mínimas del rubro en el período: debajo, el rubro queda «Pocos datos» y no arma matriz.';
comment on column menu.engineering_settings.popularity_drop_periods is 'Meses cerrados seguidos de caída de la participación para la alarma «Cae la popularidad».';
comment on column menu.engineering_settings.discount_leak_rate is 'Fuga por descuentos: el precio real promedio de los últimos 7 días por debajo de esta parte del de lista (0,95).';
comment on column menu.engineering_settings.discount_leak_min_units is 'Unidades mínimas en esos 7 días para la alarma de fuga por descuentos.';

-- ---------------------------------------------------------------------------
-- 2. La matriz guardada: una corrida por local y mes, con una versión nueva solo si cambió algún número
-- ---------------------------------------------------------------------------
create table menu.menu_engineering_runs (
  id             uuid primary key default gen_random_uuid(),
  group_id       uuid not null references org.groups (id) on delete restrict,
  restaurant_id  uuid not null,
  month          date not null check (extract(day from month) = 1),
  version        integer not null check (version > 0),
  period_from    date not null,
  period_to      date not null,
  is_closed      boolean not null,
  cost_source    text not null check (cost_source in ('month_end', 'current', 'mixed')),
  settings       jsonb not null,
  digest         text not null,
  created_at     timestamptz not null default now(),
  created_by     uuid references core.actors (id) on delete restrict,
  constraint menu_engineering_runs_period_check check (period_to >= period_from and period_from = month),
  constraint menu_engineering_runs_key unique (restaurant_id, month, version),
  constraint menu_engineering_runs_id_group_key unique (id, group_id),
  constraint menu_engineering_runs_restaurant_fkey foreign key (restaurant_id, group_id)
    references org.restaurants (id, group_id) on delete restrict
);
create index menu_engineering_runs_group_idx on menu.menu_engineering_runs (group_id);
comment on table menu.menu_engineering_runs is
  'Cada cálculo de la matriz de un local y un mes (ADR-0080). Solo de inserción: una venta que llega tarde no cambia la matriz anterior, crea una versión nueva (regla 7.11). Vale la de versión más alta.';
comment on column menu.menu_engineering_runs.id is 'Identificador.';
comment on column menu.menu_engineering_runs.group_id is 'Grupo.';
comment on column menu.menu_engineering_runs.restaurant_id is 'Local.';
comment on column menu.menu_engineering_runs.month is 'Mes (su primer día).';
comment on column menu.menu_engineering_runs.version is 'Versión del cálculo de ese local y mes (1, 2, …): vale la más alta.';
comment on column menu.menu_engineering_runs.period_from is 'Primer día con ventas que cuenta (el primero del mes).';
comment on column menu.menu_engineering_runs.period_to is 'Último día que cuenta: el fin de mes o, en el mes en curso, ayer.';
comment on column menu.menu_engineering_runs.is_closed is 'Si el mes ya terminó.';
comment on column menu.menu_engineering_runs.cost_source is 'De dónde salió el costo: month_end (la foto de fin de mes), current (el vigente: mes en curso o sin foto) o mixed.';
comment on column menu.menu_engineering_runs.settings is 'La metodología con que se calculó (copia de menu.engineering_settings).';
comment on column menu.menu_engineering_runs.digest is 'Huella de los números: si una corrida da lo mismo, no se guarda otra versión.';
comment on column menu.menu_engineering_runs.created_at is 'Cuándo se calculó (lo pone la base).';
comment on column menu.menu_engineering_runs.created_by is 'Quién lo calculó (lo pone la base).';

create table menu.menu_engineering_results (
  id                    uuid primary key default gen_random_uuid(),
  group_id              uuid not null references org.groups (id) on delete restrict,
  run_id                uuid not null,
  restaurant_id         uuid not null,
  month                 date not null,
  category_id           uuid references recipes.recipe_categories (id) on delete restrict,
  channel_id            uuid not null,
  menu_item_id          uuid not null,
  status                text not null check (status in ('classified', 'grace', 'low_availability', 'no_cost',
                                                         'no_margin', 'insufficient', 'blocked')),
  category_status       text not null check (category_status in ('ok', 'insufficient', 'blocked')),
  days_listed           integer not null check (days_listed >= 0),
  units                 numeric(14,4) not null,
  share                 numeric(10,6),
  charged_amount        numeric(14,4) not null,
  list_amount           numeric(14,4),
  listed_units          numeric(14,4) not null default 0,
  listed_charged_amount numeric(14,4),
  net_sales             numeric(14,4),
  cost_unit             numeric(14,4),
  cost_total            numeric(14,4),
  variable_total        numeric(14,4),
  cm_unit               numeric(14,4),
  cm_total              numeric(14,4),
  food_cost_rate        numeric(10,6),
  quadrant              text check (quadrant in ('star', 'plowhorse', 'puzzle', 'dog')),
  strategic_dog         boolean not null default false,
  previous_quadrant     text check (previous_quadrant in ('star', 'plowhorse', 'puzzle', 'dog')),
  pavesic               text check (pavesic in ('prime', 'standard', 'sleeper', 'problem')),
  exclusive_ingredient  boolean not null default false,
  opportunity_amount    numeric(14,4),
  popularity_cut        numeric(10,6),
  margin_cut            numeric(14,4),
  category_n            integer,
  category_units        numeric(14,4),
  currency              text not null default 'ARS' check (currency = 'ARS'),
  created_at            timestamptz not null default now(),
  created_by            uuid references core.actors (id) on delete restrict,
  constraint menu_engineering_results_classified_check check ((status = 'classified') = (quadrant is not null)),
  constraint menu_engineering_results_key unique (run_id, channel_id, menu_item_id),
  constraint menu_engineering_results_run_fkey foreign key (run_id, group_id)
    references menu.menu_engineering_runs (id, group_id) on delete restrict,
  constraint menu_engineering_results_restaurant_fkey foreign key (restaurant_id, group_id)
    references org.restaurants (id, group_id) on delete restrict,
  constraint menu_engineering_results_item_fkey foreign key (menu_item_id, group_id)
    references menu.menu_items (id, group_id) on delete restrict,
  constraint menu_engineering_results_channel_fkey foreign key (channel_id)
    references menu.sales_channels (id) on delete restrict
);
create index menu_engineering_results_restaurant_idx on menu.menu_engineering_results (restaurant_id, month);
create index menu_engineering_results_item_idx on menu.menu_engineering_results (menu_item_id, restaurant_id, month);
create index menu_engineering_results_category_idx on menu.menu_engineering_results (category_id);
create index menu_engineering_results_channel_idx on menu.menu_engineering_results (channel_id);
create index menu_engineering_results_group_idx on menu.menu_engineering_results (group_id);
comment on table menu.menu_engineering_results is
  'La matriz de ingeniería de menú (sección 9 del documento de Soy, ADR-0080): una fila por plato y canal en cada corrida, con sus ventas, su contribución real, su cuadrante (Kasavana y Smith), su lectura de Pavesic y por qué quedó afuera si no se clasificó. Solo de inserción.';
comment on column menu.menu_engineering_results.id is 'Identificador.';
comment on column menu.menu_engineering_results.group_id is 'Grupo.';
comment on column menu.menu_engineering_results.run_id is 'La corrida.';
comment on column menu.menu_engineering_results.restaurant_id is 'Local.';
comment on column menu.menu_engineering_results.month is 'Mes (su primer día).';
comment on column menu.menu_engineering_results.category_id is 'Rubro de menú (el de primer nivel de la receta). Vacío: sin rubro.';
comment on column menu.menu_engineering_results.channel_id is 'Canal: salón y delivery nunca se mezclan.';
comment on column menu.menu_engineering_results.menu_item_id is 'Plato.';
comment on column menu.menu_engineering_results.status is 'classified (tiene cuadrante), grace (plato nuevo en su gracia, caso 4), low_availability (estuvo en carta menos días que el mínimo), no_cost (sin costo confiable), no_margin (sin contribución calculable: el canal no tiene condiciones o falta la venta neta), insufficient (el rubro no llega al volumen mínimo) o blocked (el rubro tiene productos de TapTapChef sin mapear, caso 15).';
comment on column menu.menu_engineering_results.category_status is 'Estado del rubro en ese canal: ok, insufficient («Pocos datos») o blocked («Sin mapear»).';
comment on column menu.menu_engineering_results.days_listed is 'Días del período en que el plato estuvo en carta.';
comment on column menu.menu_engineering_results.units is 'Unidades vendidas (cantidad por el factor del mapeo; las anulaciones restan).';
comment on column menu.menu_engineering_results.share is 'Participación en las unidades de los platos que entran en la matriz del rubro.';
comment on column menu.menu_engineering_results.charged_amount is 'Lo cobrado con IVA, con los descuentos del ticket repartidos.';
comment on column menu.menu_engineering_results.list_amount is 'Lo que se hubiera cobrado a precio de carta (con IVA), día por día.';
comment on column menu.menu_engineering_results.listed_units is 'Unidades de los días con precio de carta vigente (con las que se compara contra la lista).';
comment on column menu.menu_engineering_results.listed_charged_amount is 'Lo cobrado esos días, con IVA.';
comment on column menu.menu_engineering_results.net_sales is 'Venta neta (sin IVA en un responsable inscripto).';
comment on column menu.menu_engineering_results.cost_unit is 'Costo por porción usado (foto de fin de mes o vigente).';
comment on column menu.menu_engineering_results.cost_total is 'Costo por unidades.';
comment on column menu.menu_engineering_results.variable_total is 'Costos variables: IIBB, medio de pago, comisión del canal y packaging.';
comment on column menu.menu_engineering_results.cm_unit is 'Contribución neta (MC2) real por unidad; sin ventas, la teórica a precio de carta.';
comment on column menu.menu_engineering_results.cm_total is 'Contribución neta total del plato en el período.';
comment on column menu.menu_engineering_results.food_cost_rate is 'Food cost real: costo sobre venta neta.';
comment on column menu.menu_engineering_results.quadrant is 'Cuadrante: star (Estrella), plowhorse (Caballo de batalla), puzzle (Enigma) o dog (Perro). Solo si se clasificó.';
comment on column menu.menu_engineering_results.strategic_dog is 'Perro con etiqueta de emblema: Perro estratégico, sin sugerencia de baja (caso 5).';
comment on column menu.menu_engineering_results.previous_quadrant is 'El cuadrante del mes anterior, en el mismo canal.';
comment on column menu.menu_engineering_results.pavesic is 'Pavesic: prime (contribución ponderada alta y food cost bajo), standard (alta y alto), sleeper (baja y bajo) o problem (baja y alto).';
comment on column menu.menu_engineering_results.exclusive_ingredient is 'Si usa un insumo que no aparece en ninguna otra receta activa del local (complejidad).';
comment on column menu.menu_engineering_results.opportunity_amount is 'Oportunidad estimada en pesos por mes de la acción sugerida (no es plata recuperada).';
comment on column menu.menu_engineering_results.popularity_cut is 'Corte de popularidad del rubro: (1 / n) × factor.';
comment on column menu.menu_engineering_results.margin_cut is 'Corte de contribución del rubro: contribución total sobre unidades (ponderado, regla 7.9).';
comment on column menu.menu_engineering_results.category_n is 'Platos del rubro con exposición suficiente (n).';
comment on column menu.menu_engineering_results.category_units is 'Unidades de esos platos.';
comment on column menu.menu_engineering_results.currency is 'Moneda de los importes.';
comment on column menu.menu_engineering_results.created_at is 'Cuándo se calculó (lo pone la base).';
comment on column menu.menu_engineering_results.created_by is 'Quién lo calculó (lo pone la base).';

-- El informe mensual que salió a cada persona (C2), uno por persona y mes.
create table menu.monthly_report_deliveries (
  id          uuid primary key default gen_random_uuid(),
  group_id    uuid not null references org.groups (id) on delete restrict,
  user_id     uuid not null references core.user_profiles (id) on delete restrict,
  month       date not null check (extract(day from month) = 1),
  created_at  timestamptz not null default now(),
  created_by  uuid references core.actors (id) on delete restrict,
  constraint monthly_report_deliveries_key unique (user_id, month)
);
create index monthly_report_deliveries_group_idx on menu.monthly_report_deliveries (group_id);
comment on table menu.monthly_report_deliveries is
  'El informe mensual de la matriz que salió a cada persona (C2 del documento de Soy, plantilla fija, sin IA): uno por persona y mes. Solo de inserción.';
comment on column menu.monthly_report_deliveries.id is 'Identificador.';
comment on column menu.monthly_report_deliveries.group_id is 'Grupo.';
comment on column menu.monthly_report_deliveries.user_id is 'A quién.';
comment on column menu.monthly_report_deliveries.month is 'El mes informado (su primer día).';
comment on column menu.monthly_report_deliveries.created_at is 'Cuándo salió (lo pone la base).';
comment on column menu.monthly_report_deliveries.created_by is 'Quién (lo pone la base).';

-- ---------------------------------------------------------------------------
-- 3. Control, auditoría y RLS
-- ---------------------------------------------------------------------------
alter table menu.engineering_settings enable row level security;
revoke all on menu.engineering_settings from public, anon, authenticated, service_role;
grant select on menu.engineering_settings to authenticated;
create trigger set_control_columns before insert or update on menu.engineering_settings
  for each row execute function core.set_control_columns();
create trigger log_change after insert or update or delete on menu.engineering_settings
  for each row execute function audit.log_change();
create trigger reject_truncate before truncate on menu.engineering_settings
  for each statement execute function core.reject_truncate();
comment on column menu.engineering_settings.id is 'Identificador.';
comment on column menu.engineering_settings.created_at is 'Cuándo se creó (lo pone la base).';
comment on column menu.engineering_settings.created_by is 'Quién lo creó (lo pone la base).';
comment on column menu.engineering_settings.updated_at is 'Cuándo se cambió por última vez (lo pone la base).';
comment on column menu.engineering_settings.updated_by is 'Quién lo cambió por última vez (lo pone la base).';
comment on column menu.engineering_settings.deleted_at is 'Cuándo se borró (borrado lógico). Vacío si está vigente.';
comment on column menu.engineering_settings.deleted_by is 'Quién lo borró (lo pone la base).';
create policy engineering_settings_select on menu.engineering_settings for select to authenticated
  using (deleted_at is null and group_id in (select core.visible_group_ids('menu.view_margins')));

-- Lo calculado no se audita fila por fila (como las fotos de costo): es solo de inserción y la corrida dice cuándo.
do $$
declare
  t text;
begin
  foreach t in array array['menu_engineering_runs', 'menu_engineering_results'] loop
    execute format('alter table menu.%I enable row level security', t);
    execute format('revoke all on menu.%I from public, anon, authenticated, service_role', t);
    execute format('grant select on menu.%I to authenticated', t);
    execute format(
      'create trigger insert_only before insert or update or delete on menu.%I
         for each row execute function menu.insert_only()', t);
    execute format(
      'create trigger reject_truncate before truncate on menu.%I
         for each statement execute function core.reject_truncate()', t);
    -- La matriz habla de ventas y de márgenes: la ve quien ve las ventas, los márgenes y los costos del local.
    execute format(
      'create policy %I on menu.%I for select to authenticated
         using (restaurant_id in (select core.permitted_restaurant_ids(%L))
                and restaurant_id in (select core.permitted_restaurant_ids(%L))
                and restaurant_id in (select core.permitted_restaurant_ids(%L)))',
      t || '_select', t, 'sales.view', 'menu.view_margins', 'recipes.view_costs');
  end loop;
end
$$;

alter table menu.monthly_report_deliveries enable row level security;
revoke all on menu.monthly_report_deliveries from public, anon, authenticated, service_role;
create trigger insert_only before insert or update or delete on menu.monthly_report_deliveries
  for each row execute function menu.insert_only();
create trigger log_change after insert on menu.monthly_report_deliveries
  for each row execute function audit.log_change();
create trigger reject_truncate before truncate on menu.monthly_report_deliveries
  for each statement execute function core.reject_truncate();

-- Cada grupo tiene su metodología desde que existe.
create function menu.create_engineering_settings()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into menu.engineering_settings (group_id) values (new.id);
  return new;
end
$$;
comment on function menu.create_engineering_settings() is
  'Interna: un grupo nuevo nace con la metodología de la matriz por defecto (0,70; 80 %; 30 unidades; 2 meses; 0,95 y 10 unidades).';
revoke execute on function menu.create_engineering_settings() from public;
create trigger create_engineering_settings after insert on org.groups
  for each row execute function menu.create_engineering_settings();

do $$
begin
  perform core.set_change_context('Metodología de la matriz por defecto (ADR-0080)', 'maintenance');
  insert into menu.engineering_settings (group_id) select g.id from org.groups g where g.deleted_at is null;
end
$$;

-- ---------------------------------------------------------------------------
-- 4. Las ventas de un plato: una sola función
-- ---------------------------------------------------------------------------
-- Todo lo que usa ventas (la matriz, los indicadores, la fuga por descuentos, la ficha) lee de acá: nadie más recorre
-- los renglones. Una fila por plato y canal.
create function menu.item_sales(p_restaurant_id uuid, p_from date, p_to date, p_menu_item_id uuid default null)
returns table (menu_item_id uuid, channel_id uuid, units numeric, charged_amount numeric, list_amount numeric,
               listed_units numeric, listed_charged_amount numeric, net_amount numeric, days_sold integer)
language sql
stable
security definer
set search_path = ''
as $$
  -- Decisión 2: el descuento del ticket (sus renglones de ajuste) se reparte entre sus platos, en proporción a lo que
  -- cobró cada uno. Las cuentas son del ticket entero: se leen los renglones con un día de margen a cada lado (un ticket
  -- que cruza la medianoche del borde del período) y después quedan solo los del período. Un ajuste de una nota de
  -- crédito (con comprobante) no es un descuento: no se reparte. Un ticket que quedó en cero o en negativo no reparte
  -- nada.
  with wide as materialized (
    select l.store_id, l.ticket_ref, l.pos_product_id, l.type_name, l.quantity, l.charged_amount, l.is_adjustment,
           (l.ordered_at at time zone 'America/Argentina/Buenos_Aires')::date as day,
           coalesce(sum(l.charged_amount) filter (where l.is_adjustment and l.fiscal_doc_id is null)
                      over (partition by l.store_id, l.ticket_ref), 0) as adjustment_amount,
           sum(l.charged_amount) filter (where not l.is_adjustment)
             over (partition by l.store_id, l.ticket_ref) as base_amount
      from sales.pos_ticket_lines l
     where l.restaurant_id = p_restaurant_id
       and l.ordered_at >= ((p_from - 1)::timestamp at time zone 'America/Argentina/Buenos_Aires')
       and l.ordered_at < ((p_to + 2)::timestamp at time zone 'America/Argentina/Buenos_Aires')),
  shared as (
    select w.*,
           case when w.base_amount > 0 and w.adjustment_amount <> 0
                then greatest(1 + w.adjustment_amount / w.base_amount, 0) else 1 end as share_factor
      from wide w
     where not w.is_adjustment and w.day between p_from and p_to),
  mapped as (
    select s.day, m.menu_item_id, s.quantity * m.factor as units, s.charged_amount * s.share_factor as charged,
           coalesce(k.channel_id, cm.channel_id) as channel_id
      from shared s
      join sales.pos_mappings m on m.pos_product_id = s.pos_product_id and m.is_active and m.deleted_at is null
      join sales.pos_stores st on st.id = s.store_id
      left join sales.pos_tickets k on k.store_id = s.store_id and k.external_id = s.ticket_ref
      left join sales.pos_channel_map cm on cm.group_id = st.group_id and cm.source = st.source
                                        and lower(btrim(cm.type_name)) = lower(btrim(s.type_name))
                                        and cm.deleted_at is null
     where p_menu_item_id is null or m.menu_item_id = p_menu_item_id),
  by_day as (
    select d.menu_item_id, d.channel_id, d.day, sum(d.units) as units, sum(d.charged) as charged
      from mapped d group by d.menu_item_id, d.channel_id, d.day),
  ctx as (
    select menu.restaurant_vat(p_restaurant_id) as vat,
           (select menu.base_channel(r.group_id) from org.restaurants r where r.id = p_restaurant_id) as base)
  select b.menu_item_id, b.channel_id, sum(b.units), round(sum(b.charged), 4),
         -- A precio de carta, el del canal y el día. Un día sin precio vigente no tiene precio de lista: no entra en la
         -- comparación (ni lo cobrado ni la lista de ese día).
         case when count(p.list_value) > 0 then round(sum(b.units * p.list_value), 4) end,
         coalesce(sum(b.units) filter (where p.list_value is not null), 0),
         case when count(p.list_value) > 0 then round(sum(b.charged) filter (where p.list_value is not null), 4) end,
         -- La venta neta: el IVA es del plato; un día sin precio vigente usa la alícuota de su primer precio.
         case when ctx.vat is null then null
              when ctx.vat = 'registered'
                then case when bool_and(coalesce(p.vat_rate, f.vat_rate) is not null)
                          then round(sum(b.charged / (1 + coalesce(p.vat_rate, f.vat_rate))), 4) end
              else round(sum(b.charged), 4) end,
         count(distinct b.day) filter (where b.units <> 0)::integer
    from by_day b
   cross join ctx
    left join lateral menu.resolve_sale_price(b.menu_item_id, p_restaurant_id, coalesce(b.channel_id, ctx.base), b.day,
                                              ctx.base) p on true
    left join lateral (select sp.vat_rate from menu.sale_prices sp
                        where sp.menu_item_id = b.menu_item_id
                          and (sp.restaurant_id = p_restaurant_id or sp.restaurant_id is null)
                        order by sp.valid_from, sp.entry_number limit 1) f on p.vat_rate is null
   group by b.menu_item_id, b.channel_id, ctx.vat
$$;
comment on function menu.item_sales(uuid, date, date, uuid) is
  'Interna (ADR-0080): las ventas de los platos de un local entre dos fechas (hora de la Argentina), por plato y canal: unidades (cantidad por el factor del mapeo; las anulaciones restan), lo cobrado con IVA con los descuentos del ticket repartidos en proporción (decisión 2), lo que valía a precio de carta día por día con las unidades y lo cobrado de esos días (un día sin precio vigente no se compara), la venta neta (sin IVA en un responsable inscripto) y los días con venta. El canal sale del ticket o, si no lo tiene, de la equivalencia del tipo de venta; sin canal, vacío. Un producto sin mapear no cuenta.';
revoke execute on function menu.item_sales(uuid, date, date, uuid) from public;

-- El costo de un plato a una fecha: el de la foto más reciente del Recetario hasta ese día (la de fin de mes, en un mes
-- cerrado). Sin foto, el vigente, y lo dice.
create function menu.item_cost_at(p_menu_item_id uuid, p_restaurant_id uuid, p_as_of date)
returns table (cost_value numeric, reliability costing.cost_reliability, from_snapshot boolean)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_item  menu.menu_items;
  v_total numeric := 0;
  v_rel   costing.cost_reliability := 'verified';
  v_s     record;
  c       record;
begin
  select * into v_item from menu.menu_items where id = p_menu_item_id;
  for c in
    select x.recipe_id, x.portion_factor, x.choice_share from menu.menu_item_components x
     where x.menu_item_id = p_menu_item_id and x.deleted_at is null
    union all
    select v_item.recipe_id, 1::numeric, 1::numeric
     where not exists (select 1 from menu.menu_item_components x
                        where x.menu_item_id = p_menu_item_id and x.deleted_at is null)
  loop
    select s.cost_per_portion, s.reliability into v_s
      from costing.recipe_cost_snapshots s
     where s.recipe_id = menu.effective_recipe(c.recipe_id, p_restaurant_id) and s.restaurant_id = p_restaurant_id
       and s.as_of <= p_as_of and s.deleted_at is null
     order by s.as_of desc, s.entry_number desc
     limit 1;
    if not found then
      -- Sin foto hasta esa fecha: el vigente.
      return query select x.cost_value, x.reliability, false from menu.item_cost(p_menu_item_id, p_restaurant_id) x;
      return;
    end if;
    if v_s.cost_per_portion is null or v_s.reliability = 'incomplete' then
      return query select null::numeric, 'incomplete'::costing.cost_reliability, true;
      return;
    end if;
    v_total := v_total + v_s.cost_per_portion * c.portion_factor * c.choice_share;
    v_rel := greatest(v_rel, v_s.reliability);
  end loop;
  return query select round(v_total * v_item.portion_factor, 4), v_rel, true;
end
$$;
comment on function menu.item_cost_at(uuid, uuid, date) is
  'Interna (ADR-0080): el costo por porción de un plato en un local a una fecha, de la foto más reciente del Recetario hasta ese día (la de fin de mes en un mes cerrado), con su confiabilidad. Sin foto, el vigente (from_snapshot falso). Nunca recalcula.';
revoke execute on function menu.item_cost_at(uuid, uuid, date) from public;

-- La última corrida de un local y mes.
create function menu.latest_run(p_restaurant_id uuid, p_month date)
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select r.id from menu.menu_engineering_runs r
   where r.restaurant_id = p_restaurant_id and r.month = date_trunc('month', p_month)::date
   order by r.version desc limit 1
$$;
comment on function menu.latest_run(uuid, date) is 'Interna: la corrida que vale de la matriz de un local y mes (la de versión más alta).';
revoke execute on function menu.latest_run(uuid, date) from public;

-- La acción por cuadrante (sección 9.5 del documento de Soy). Nunca recomienda la baja solo por ser Perro.
create function menu.quadrant_action(p_quadrant text, p_strategic boolean, p_exclusive boolean)
returns text
language sql
immutable
set search_path = ''
as $$
  select case p_quadrant
           when 'star' then 'Mantener: proteger la porción y la calidad; subir el precio solo si la deriva lo exige.'
           when 'plowhorse' then 'Subir el precio de a poco (3 a 8 %) o revisar la receta y la porción, nunca las dos cosas a la vez.'
           when 'puzzle' then 'Darle más exposición: mejor lugar en la carta, que el salón lo sugiera, mejor nombre, descripción o foto.'
           when 'dog' then
             case when p_strategic then 'Perro estratégico (emblema): se mantiene. Revisar su costo, sin sugerir la baja.'
                  when p_exclusive then 'Evaluar la baja, con prioridad: usa un insumo que ningún otro plato usa.'
                  else 'Evaluar la baja o el reemplazo.' end
         end
$$;
comment on function menu.quadrant_action(text, boolean, boolean) is
  'Interna: la acción sugerida para un plato según su cuadrante (sección 9.5 del documento de Soy). Un Perro estratégico no lleva sugerencia de baja; un Perro con insumo exclusivo, prioridad alta.';
revoke execute on function menu.quadrant_action(text, boolean, boolean) from public;

create function menu.quadrant_label(p_quadrant text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case p_quadrant when 'star' then 'Estrella' when 'plowhorse' then 'Caballo de batalla'
                         when 'puzzle' then 'Enigma' when 'dog' then 'Perro' end
$$;
comment on function menu.quadrant_label(text) is 'Interna: el nombre de un cuadrante, como en la pantalla.';
revoke execute on function menu.quadrant_label(text) from public;

-- ---------------------------------------------------------------------------
-- 5. El cálculo: menu.compute_matrix
-- ---------------------------------------------------------------------------
create function menu.compute_matrix(p_restaurant_id uuid, p_month date)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_r       org.restaurants;
  v_set     menu.engineering_settings;
  v_month   date := date_trunc('month', p_month)::date;
  v_end     date;
  v_to      date;
  v_today   date := recipes.today();
  v_closed  boolean;
  v_days    integer;
  v_base    uuid;
  v_vat     org.vat_condition;
  v_prev    uuid;
  v_rows    jsonb;
  v_source  text;
  v_digest  text;
  v_last    menu.menu_engineering_runs;
  v_run     uuid;
begin
  select * into v_r from org.restaurants where id = p_restaurant_id and deleted_at is null;
  if v_r.id is null or p_month is null then
    return null;
  end if;
  v_end := (v_month + interval '1 month')::date - 1;
  v_to := least(v_end, v_today - 1);
  if v_to < v_month then
    return null; -- el mes no empezó o hoy es su primer día: todavía no hay un día cerrado.
  end if;
  v_closed := v_end < v_today;
  v_days := v_to - v_month + 1;
  select * into v_set from menu.engineering_settings where group_id = v_r.group_id and deleted_at is null;
  v_base := menu.base_channel(v_r.group_id);
  v_vat := menu.restaurant_vat(p_restaurant_id);
  v_prev := menu.latest_run(p_restaurant_id, (v_month - interval '1 month')::date);
  -- Un control por local y mes a la vez.
  perform pg_advisory_xact_lock(hashtext('menu.compute_matrix:' || p_restaurant_id::text || ':' || v_month::text));

  with
  -- El universo: los platos de la marca que se venden en el local y estuvieron en carta en el período.
  items as materialized (
    select i.id, i.listed_on, coalesce(c.parent_id, rc.category_id) as category_id,
           greatest(0, least(v_to, case when i.status = 'retired' then (i.updated_at at time zone
                                        'America/Argentina/Buenos_Aires')::date end)
                       - greatest(v_month, i.listed_on) + 1) as days_listed,
           i.listed_on + coalesce((select p.grace_days from menu.resolve_policy(i.id, p_restaurant_id, v_base) p), 35)
             > v_to as in_grace,
           exists (select 1 from menu.menu_item_tags t
                    where t.menu_item_id = i.id and t.tag = 'flagship' and t.deleted_at is null
                      and t.valid_from <= v_to and (t.valid_to is null or t.valid_to >= v_month)) as flagship,
           k.cost_value, k.reliability, k.from_snapshot
      from menu.menu_items i
      join recipes.recipes rc on rc.id = i.recipe_id
      left join recipes.recipe_categories c on c.id = rc.category_id
     cross join lateral (
       select x.cost_value, x.reliability, x.from_snapshot from menu.item_cost_at(i.id, p_restaurant_id, v_end) x
        where v_closed
       union all
       select x.cost_value, x.reliability, false from menu.item_cost(i.id, p_restaurant_id) x
        where not v_closed) k
     where i.brand_id = v_r.brand_id and i.deleted_at is null and i.listed_on <= v_to
       and not (i.status = 'retired' and (i.updated_at at time zone 'America/Argentina/Buenos_Aires')::date < v_month)
       and menu.sold_in(i.recipe_id, p_restaurant_id)),
  sold as materialized (
    select s.* from menu.item_sales(p_restaurant_id, v_month, v_to) s where s.channel_id is not null),
  channels as (
    select distinct s.channel_id from sold s),
  terms as (
    select ch.channel_id, t.iibb_rate, t.payment_fee_rate, t.channel_fee_rate, t.packaging_amount,
           coalesce(t.found, false) as has_terms
      from channels ch
      left join lateral (select x.*, x.id is not null as found
                           from menu.resolve_terms(p_restaurant_id, ch.channel_id, v_to) x) t on true),
  -- Caso 15: un rubro de la carta con un producto vendido y sin plato que comparte el rubro de TapTapChef con un
  -- producto mapeado a ese rubro no arma matriz (la misma regla que sales.coverage).
  unmapped as (
    select distinct l.pos_product_id
      from sales.pos_ticket_lines l
     where l.restaurant_id = p_restaurant_id and not l.is_adjustment and l.pos_product_id is not null
       and l.ordered_at >= (v_month::timestamp at time zone 'America/Argentina/Buenos_Aires')
       and l.ordered_at < ((v_to + 1)::timestamp at time zone 'America/Argentina/Buenos_Aires')
       and not exists (select 1 from sales.pos_mappings m
                        where m.pos_product_id = l.pos_product_id and m.is_active and m.deleted_at is null)
     group by l.pos_product_id
    having sum(l.charged_amount) > 0),
  blocked as (
    select distinct it.category_id
      from unmapped u
      join sales.pos_products up on up.id = u.pos_product_id
      join sales.pos_products mp on mp.store_id = up.store_id
                                and coalesce(mp.pos_category, '') = coalesce(up.pos_category, '')
      join sales.pos_mappings m on m.pos_product_id = mp.id and m.is_active and m.deleted_at is null
      join items it on it.id = m.menu_item_id),
  -- Complejidad: los insumos que aparecen en una sola receta activa del local (la versión que costea el Recetario).
  usage as (
    select rc.ingredient_id, count(distinct cur.recipe_id) as recipes
      from costing.recipe_cost_current cur
      join recipes.recipe_components rc on rc.recipe_version_id = cur.recipe_version_id and rc.deleted_at is null
     where cur.restaurant_id = p_restaurant_id and cur.deleted_at is null and rc.ingredient_id is not null
     group by rc.ingredient_id),
  exclusive as (
    select distinct i.id
      from items i
      join menu.menu_items mi on mi.id = i.id
      join costing.recipe_cost_current cur on cur.recipe_id = menu.effective_recipe(mi.recipe_id, p_restaurant_id)
                                          and cur.restaurant_id = p_restaurant_id and cur.deleted_at is null
      join recipes.recipe_components rc on rc.recipe_version_id = cur.recipe_version_id and rc.deleted_at is null
      join usage u on u.ingredient_id = rc.ingredient_id and u.recipes = 1),
  grid as (
    select i.*, ch.channel_id, coalesce(s.units, 0) as units, coalesce(s.charged_amount, 0) as charged_amount,
           s.list_amount, coalesce(s.listed_units, 0) as listed_units, s.listed_charged_amount,
           coalesce(s.net_amount, case when v_vat is not null and s.menu_item_id is null then 0 end)
             as net_sales,
           t.iibb_rate, t.payment_fee_rate, t.channel_fee_rate, t.packaging_amount, t.has_terms,
           i.category_id in (select b.category_id from blocked b) as is_blocked,
           i.id in (select e.id from exclusive e) as exclusive_ingredient,
           case when i.in_grace then 'grace'
                when i.days_listed::numeric / v_days < v_set.min_availability_rate then 'low_availability'
                when i.cost_value is null or i.reliability = 'incomplete' then 'no_cost'
           end as excluded0
      from items i
     cross join channels ch
      left join sold s on s.menu_item_id = i.id and s.channel_id = ch.channel_id
      join terms t on t.channel_id = ch.channel_id),
  money as (
    select g.*,
           case when g.cost_value is not null and g.reliability <> 'incomplete' then round(g.units * g.cost_value, 4)
           end as cost_total,
           -- Sin condiciones del canal no se inventan costos variables en cero: la contribución queda sin calcular.
           case when g.has_terms then round(g.net_sales * (coalesce(g.iibb_rate, 0) + coalesce(g.payment_fee_rate, 0)
                                + coalesce(g.channel_fee_rate, 0))
                 + g.units * coalesce(g.packaging_amount, 0), 4) end as variable_total,
           -- Sin ventas, la contribución por unidad es la teórica, a precio de carta.
           (select m.net_margin
              from menu.resolve_sale_price(g.id, p_restaurant_id, g.channel_id, v_to, v_base) p,
                   menu.margin_math(p.list_value, p.vat_rate, v_vat, g.cost_value, coalesce(g.iibb_rate, 0),
                                    coalesce(g.payment_fee_rate, 0), coalesce(g.channel_fee_rate, 0),
                                    coalesce(g.packaging_amount, 0)) m
             where g.units = 0 and g.has_terms and g.cost_value is not null and g.reliability <> 'incomplete') as theoretical_cm
      from grid g),
  rowsx0 as (
    select m.*,
           case when m.cost_total is not null and m.net_sales is not null and m.variable_total is not null
                then round(m.net_sales - m.variable_total - m.cost_total, 4) end as cm_total
      from money m),
  -- Un plato sin contribución calculable no entra en n ni en los cortes (no cuenta como cero).
  rowsx as (
    select r.*, coalesce(r.excluded0, case when r.cm_total is null then 'no_margin' end) as excluded
      from rowsx0 r),
  cat as (
    select r.category_id, r.channel_id,
           count(*) filter (where r.excluded is null) as n,
           coalesce(sum(r.units) filter (where r.excluded is null), 0) as units,
           sum(r.cm_total) filter (where r.excluded is null) as cm_total,
           sum(r.cost_total) filter (where r.excluded is null) as cost_total,
           sum(r.net_sales) filter (where r.excluded is null) as net_sales,
           bool_or(r.is_blocked) as is_blocked
      from rowsx r group by r.category_id, r.channel_id),
  catx as (
    select c.*,
           case when c.is_blocked then 'blocked'
                when c.units < v_set.min_category_units or c.n = 0 or c.cm_total is null then 'insufficient'
                else 'ok' end as category_status,
           case when c.n > 0 then round(v_set.popularity_factor / c.n, 6) end as popularity_cut,
           case when c.units > 0 then round(c.cm_total / c.units, 4) end as margin_cut,
           case when c.net_sales > 0 then c.cost_total / c.net_sales end as food_cost,
           case when c.n > 0 then c.cm_total / c.n end as avg_cm_total
      from cat c),
  final as (
    select r.id as menu_item_id, r.category_id, r.channel_id, r.days_listed, r.units, r.charged_amount, r.list_amount,
           r.listed_units, r.listed_charged_amount,
           r.net_sales, case when r.cost_total is not null then r.cost_value end as cost_unit, r.cost_total,
           r.variable_total, r.cm_total, r.flagship, r.exclusive_ingredient, r.from_snapshot,
           coalesce(case when r.units <> 0 and r.cm_total is not null then round(r.cm_total / r.units, 4) end,
                    r.theoretical_cm) as cm_unit,
           case when r.net_sales > 0 and r.cost_total is not null then round(r.cost_total / r.net_sales, 6) end
             as food_cost_rate,
           coalesce(r.excluded, case c.category_status when 'blocked' then 'blocked'
                                                       when 'insufficient' then 'insufficient'
                                                       else 'classified' end) as status,
           c.category_status, c.popularity_cut, c.margin_cut, c.n as category_n, c.units as category_units,
           c.food_cost as category_food_cost, c.avg_cm_total,
           case when r.excluded is null and c.units > 0 then round(r.units / c.units, 6) end as share
      from rowsx r
      join catx c on c.category_id is not distinct from r.category_id and c.channel_id = r.channel_id),
  classified as (
    select f.*,
           case when f.status <> 'classified' then null
                when f.share >= f.popularity_cut and f.cm_unit >= f.margin_cut then 'star'
                when f.share >= f.popularity_cut then 'plowhorse'
                when f.cm_unit >= f.margin_cut then 'puzzle'
                else 'dog' end as quadrant
      from final f)
  select coalesce(jsonb_agg(jsonb_build_object(
           'menu_item_id', x.menu_item_id, 'category_id', x.category_id, 'channel_id', x.channel_id,
           'status', x.status, 'category_status', x.category_status, 'days_listed', x.days_listed,
           'units', x.units, 'share', x.share, 'charged_amount', x.charged_amount, 'list_amount', x.list_amount,
           'listed_units', x.listed_units, 'listed_charged_amount', x.listed_charged_amount,
           'net_sales', x.net_sales, 'cost_unit', x.cost_unit, 'cost_total', x.cost_total,
           'variable_total', x.variable_total, 'cm_unit', x.cm_unit, 'cm_total', x.cm_total,
           'food_cost_rate', x.food_cost_rate, 'quadrant', x.quadrant,
           'strategic_dog', x.quadrant = 'dog' and x.flagship,
           'previous_quadrant', (select p.quadrant from menu.menu_engineering_results p
                                  where p.run_id = v_prev and p.menu_item_id = x.menu_item_id
                                    and p.channel_id = x.channel_id),
           'pavesic', case when x.quadrant is null or x.cm_total is null or x.food_cost_rate is null
                                or x.category_food_cost is null then null
                           when x.cm_total >= x.avg_cm_total and x.food_cost_rate <= x.category_food_cost then 'prime'
                           when x.cm_total >= x.avg_cm_total then 'standard'
                           when x.food_cost_rate <= x.category_food_cost then 'sleeper'
                           else 'problem' end,
           'exclusive_ingredient', x.exclusive_ingredient,
           -- La oportunidad estimada por mes (no es plata recuperada): Caballo, un 5 % más de precio con el mismo
           -- volumen; Enigma, llevarlo al corte de popularidad; Perro (no estratégico), reemplazarlo por uno que deje
           -- la contribución del corte.
           'opportunity_amount', round(case
             when x.quadrant = 'plowhorse' then 0.05 * x.net_sales
             when x.quadrant = 'puzzle' then greatest(x.popularity_cut * x.category_units - x.units, 0) * x.cm_unit
             when x.quadrant = 'dog' and not x.flagship then greatest(x.margin_cut - x.cm_unit, 0) * x.units
             else 0 end * (30.0 / v_days), 4),
           'popularity_cut', x.popularity_cut, 'margin_cut', x.margin_cut, 'category_n', x.category_n,
           'category_units', x.category_units, 'from_snapshot', x.from_snapshot)
           order by x.channel_id, x.menu_item_id), '[]'::jsonb)
    into v_rows
    from classified x;

  v_source := case when not v_closed then 'current'
                   when not exists (select 1 from jsonb_array_elements(v_rows) e
                                     where not (e ->> 'from_snapshot')::boolean) then 'month_end'
                   when not exists (select 1 from jsonb_array_elements(v_rows) e
                                     where (e ->> 'from_snapshot')::boolean) then 'current'
                   else 'mixed' end;
  v_digest := md5(v_rows::text || v_to::text || to_jsonb(v_set)::text);
  select * into v_last from menu.menu_engineering_runs
   where restaurant_id = p_restaurant_id and month = v_month order by version desc limit 1;
  if v_last.id is not null and v_last.digest = v_digest then
    return v_last.id;
  end if;
  insert into menu.menu_engineering_runs (group_id, restaurant_id, month, version, period_from, period_to, is_closed,
                                          cost_source, settings, digest)
  values (v_r.group_id, p_restaurant_id, v_month, coalesce(v_last.version, 0) + 1, v_month, v_to, v_closed, v_source,
          jsonb_build_object('popularity_factor', v_set.popularity_factor,
                             'min_availability_rate', v_set.min_availability_rate,
                             'min_category_units', v_set.min_category_units),
          v_digest)
  returning id into v_run;
  insert into menu.menu_engineering_results (
    group_id, run_id, restaurant_id, month, category_id, channel_id, menu_item_id, status, category_status,
    days_listed, units, share, charged_amount, list_amount, listed_units, listed_charged_amount, net_sales, cost_unit, cost_total, variable_total, cm_unit,
    cm_total, food_cost_rate, quadrant, strategic_dog, previous_quadrant, pavesic, exclusive_ingredient,
    opportunity_amount, popularity_cut, margin_cut, category_n, category_units)
  select v_r.group_id, v_run, p_restaurant_id, v_month, x.category_id, x.channel_id, x.menu_item_id, x.status,
         x.category_status, x.days_listed, x.units, x.share, x.charged_amount, x.list_amount, x.listed_units,
         x.listed_charged_amount, x.net_sales, x.cost_unit,
         x.cost_total, x.variable_total, x.cm_unit, x.cm_total, x.food_cost_rate, x.quadrant,
         coalesce(x.strategic_dog, false), x.previous_quadrant, x.pavesic, coalesce(x.exclusive_ingredient, false),
         x.opportunity_amount, x.popularity_cut, x.margin_cut, x.category_n, x.category_units
    from jsonb_to_recordset(v_rows) as x (
      menu_item_id uuid, category_id uuid, channel_id uuid, status text, category_status text, days_listed integer,
      units numeric, share numeric, charged_amount numeric, list_amount numeric, listed_units numeric,
      listed_charged_amount numeric, net_sales numeric, cost_unit numeric,
      cost_total numeric, variable_total numeric, cm_unit numeric, cm_total numeric, food_cost_rate numeric,
      quadrant text, strategic_dog boolean, previous_quadrant text, pavesic text, exclusive_ingredient boolean,
      opportunity_amount numeric, popularity_cut numeric, margin_cut numeric, category_n integer,
      category_units numeric);
  return v_run;
end
$$;
comment on function menu.compute_matrix(uuid, date) is
  'Interna (ADR-0080): calcula la matriz de ingeniería de menú de un local y un mes (el mes en curso, hasta ayer) y la guarda como una versión nueva solo si cambió algún número. Kasavana y Smith por rubro y canal: n = platos con exposición suficiente (sin los que están en su gracia, los que estuvieron en carta menos días que el mínimo y los que no tienen costo confiable); corte de popularidad = (1 / n) × factor; corte de contribución = contribución total sobre unidades (ponderado). Un rubro con productos sin mapear queda bloqueado (caso 15) y uno con pocas unidades, «Pocos datos». Un emblema en Perro es Perro estratégico (caso 5). En un mes cerrado usa la foto de costo de fin de mes. Devuelve la corrida que vale.';
revoke execute on function menu.compute_matrix(uuid, date) from public;

-- El trabajo de cada mañana: el mes en curso (hasta ayer) y el anterior de cada local con tienda.
create function menu.compute_all_matrices()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  r       record;
  v_month date := date_trunc('month', recipes.today() - 1)::date;
  v_n     integer := 0;
begin
  perform core.set_change_context('Cálculo de la matriz de la carta', 'maintenance');
  for r in
    select distinct s.restaurant_id from sales.pos_stores s
      join org.restaurants x on x.id = s.restaurant_id and x.deleted_at is null
     where s.deleted_at is null
  loop
    begin
      perform menu.compute_matrix(r.restaurant_id, (v_month - interval '1 month')::date);
      perform menu.compute_matrix(r.restaurant_id, v_month);
      v_n := v_n + 1;
    exception when others then
      raise warning 'Matriz de la carta del local %: %', r.restaurant_id, sqlerrm;
    end;
  end loop;
  return v_n;
end
$$;
comment on function menu.compute_all_matrices() is
  'Trabajo de cada mañana (antes del control de alarmas): recalcula la matriz del mes de ayer y la del anterior en cada local con tienda del POS. Una venta que llegó tarde crea una versión nueva; si nada cambió, no guarda nada. Si falla un local, los demás siguen.';
revoke execute on function menu.compute_all_matrices() from public;

-- ---------------------------------------------------------------------------
-- 6. Lo que leen las pantallas
-- ---------------------------------------------------------------------------
-- Si la sesión ve la matriz de un local: las ventas, los márgenes y los costos.
create function menu.can_see_matrix(p_restaurant_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select core.has_permission('sales.view', p_restaurant_id) and menu.can_see_margins(p_restaurant_id)
$$;
comment on function menu.can_see_matrix(uuid) is
  'Si la sesión ve la matriz y los indicadores con ventas de un local: sales.view, menu.view_margins y recipes.view_costs.';
revoke execute on function menu.can_see_matrix(uuid) from public;
grant execute on function menu.can_see_matrix(uuid) to authenticated;

-- La pestaña Matriz: la última versión de un local, mes, canal y rubro, con los cortes, la metodología, el movimiento
-- contra el mes anterior, la acción por plato, Pavesic, Omnes y la complejidad.
create function menu.matrix(p_restaurant_id uuid, p_month date default null, p_channel_id uuid default null,
                            p_category_id uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_r        org.restaurants;
  v_today    date := recipes.today();
  v_current  date := date_trunc('month', v_today - 1)::date;
  v_month    date;
  v_run      menu.menu_engineering_runs;
  v_base     uuid;
  v_channel  uuid;
  v_cat      uuid;
  v_cats     jsonb;
begin
  select * into v_r from org.restaurants where id = p_restaurant_id and deleted_at is null;
  if v_r.id is null or not menu.can_see_matrix(p_restaurant_id) then
    return null;
  end if;
  -- Por defecto, el último mes cerrado.
  v_month := coalesce(date_trunc('month', p_month)::date, (date_trunc('month', v_today) - interval '1 month')::date);
  select * into v_run from menu.menu_engineering_runs where id = menu.latest_run(p_restaurant_id, v_month);
  v_base := menu.base_channel(v_r.group_id);
  -- El canal: el pedido, si vendió; si no, Salón; si no, el que más vendió.
  select x.channel_id into v_channel
    from (select e.channel_id, sum(e.units) as units from menu.menu_engineering_results e
           where e.run_id = v_run.id group by e.channel_id) x
   order by (x.channel_id = p_channel_id) desc, (x.channel_id = v_base) desc, x.units desc
   limit 1;
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', c.category_id, 'name', rc.name, 'items', c.items, 'units', c.units, 'status', c.status)
           order by c.status = 'ok' desc, c.units desc, rc.name), '[]'::jsonb)
    into v_cats
    from (select e.category_id, count(*) as items, sum(e.units) as units, min(e.category_status) as status
            from menu.menu_engineering_results e
           where e.run_id = v_run.id and e.channel_id = v_channel and e.category_id is not null
           group by e.category_id) c
    join recipes.recipe_categories rc on rc.id = c.category_id;
  v_cat := coalesce((select (c ->> 'id')::uuid from jsonb_array_elements(v_cats) c
                      where (c ->> 'id')::uuid = p_category_id),
                    (select (c ->> 'id')::uuid from jsonb_array_elements(v_cats) c limit 1));
  return jsonb_build_object(
    'restaurant', jsonb_build_object('id', v_r.id, 'name', v_r.name),
    'month', v_month,
    'current_month', v_current,
    'months', (select coalesce(jsonb_agg(jsonb_build_object('month', m.month, 'is_closed', m.month < v_current,
                                                           'has_run', menu.latest_run(p_restaurant_id, m.month) is not null)
                                         order by m.month desc), '[]'::jsonb)
                 from (select distinct x.month from menu.menu_engineering_runs x
                        where x.restaurant_id = p_restaurant_id and x.month >= (v_current - interval '5 months')::date
                       union select v_current union select (v_current - interval '1 month')::date) m),
    'run', case when v_run.id is not null then jsonb_build_object(
             'id', v_run.id, 'version', v_run.version, 'computed_at', v_run.created_at,
             'period_from', v_run.period_from, 'period_to', v_run.period_to, 'is_closed', v_run.is_closed,
             'cost_source', v_run.cost_source, 'settings', v_run.settings) end,
    'channels', (select coalesce(jsonb_agg(jsonb_build_object('id', x.channel_id, 'name', ch.name, 'units', x.units)
                                           order by ch.is_base desc, ch.sort_order, ch.name), '[]'::jsonb)
                   from (select e.channel_id, sum(e.units) as units from menu.menu_engineering_results e
                          where e.run_id = v_run.id group by e.channel_id having sum(e.units) > 0) x
                   join menu.sales_channels ch on ch.id = x.channel_id),
    'channel_id', v_channel,
    'categories', v_cats,
    'category_id', v_cat,
    'cuts', (select jsonb_build_object('n', e.category_n, 'popularity_cut', e.popularity_cut,
                                       'margin_cut', e.margin_cut, 'units', e.category_units,
                                       'status', e.category_status)
               from menu.menu_engineering_results e
              where e.run_id = v_run.id and e.channel_id = v_channel and e.category_id = v_cat limit 1),
    'items', (select coalesce(jsonb_agg(jsonb_build_object(
                'menu_item_id', e.menu_item_id, 'code', i.code, 'name', i.display_name, 'status', e.status,
                'days_listed', e.days_listed, 'units', e.units, 'share', e.share, 'net_sales', e.net_sales,
                'cm_unit', e.cm_unit, 'cm_total', e.cm_total, 'food_cost_rate', e.food_cost_rate,
                'real_price', case when e.units > 0 then round(e.charged_amount / e.units, 2) end,
                'list_price', case when e.listed_units > 0 then round(e.list_amount / e.listed_units, 2) end,
                'listed_real_price', case when e.listed_units > 0 then round(e.listed_charged_amount / e.listed_units, 2) end,
                'quadrant', e.quadrant, 'previous_quadrant', e.previous_quadrant, 'strategic_dog', e.strategic_dog,
                'pavesic', e.pavesic, 'exclusive_ingredient', e.exclusive_ingredient,
                'opportunity_amount', e.opportunity_amount,
                'action', menu.quadrant_action(e.quadrant, e.strategic_dog, e.exclusive_ingredient))
                order by e.opportunity_amount desc nulls last, e.units desc, i.display_name), '[]'::jsonb)
                from menu.menu_engineering_results e
                join menu.menu_items i on i.id = e.menu_item_id
               where e.run_id = v_run.id and e.channel_id = v_channel and e.category_id = v_cat),
    -- Omnes (9.3): la amplitud de precios del rubro (alerta si pasa de 3), las 3 bandas y el precio medio ofrecido
    -- contra el vendido.
    'omnes', (select case when count(*) > 0 then jsonb_build_object(
                'max', max(q.v), 'min', min(q.v),
                'amplitude', case when min(q.v) > 0 then round(max(q.v) / min(q.v), 2) end,
                'bands', jsonb_build_array(count(*) filter (where q.b = 1), count(*) filter (where q.b = 2),
                                           count(*) filter (where q.b = 3)),
                'offered_avg', round(avg(q.v), 2),
                'sold_avg', (select round(sum(e.charged_amount) / nullif(sum(e.units), 0), 2)
                               from menu.menu_engineering_results e
                              where e.run_id = v_run.id and e.channel_id = v_channel and e.category_id = v_cat)) end
                from (select w.v, least(width_bucket(w.v, w.lo, w.hi + 0.01, 3), 3) as b
                        from (select p.list_value as v, min(p.list_value) over () as lo,
                                     max(p.list_value) over () as hi
                                from menu.menu_engineering_results e
                               cross join lateral menu.resolve_sale_price(e.menu_item_id, p_restaurant_id, v_channel,
                                                                          v_run.period_to, v_base) p
                               where e.run_id = v_run.id and e.channel_id = v_channel and e.category_id = v_cat
                                 and p.list_value is not null) w) q),
    'complexity', (select jsonb_build_object(
                     'active_items', count(*),
                     'exclusive_items', count(*) filter (where e.exclusive_ingredient))
                     from menu.menu_engineering_results e
                    where e.run_id = v_run.id and e.channel_id = v_channel and e.category_id = v_cat));
end
$$;
comment on function menu.matrix(uuid, date, uuid, uuid) is
  'Para la pestaña Matriz (ADR-0080): la última versión de la matriz de un local y un mes (por defecto, el último cerrado), en un canal (por defecto Salón) y un rubro (por defecto el de más ventas que arma matriz): los rubros con su estado para el panel izquierdo, los cortes, cada plato con su cuadrante, el del mes anterior, Pavesic, la acción sugerida y la oportunidad estimada, Omnes y la complejidad. Pide sales.view y ver márgenes y costos en el local; si no, vacío.';
revoke execute on function menu.matrix(uuid, date, uuid, uuid) from public;
grant execute on function menu.matrix(uuid, date, uuid, uuid) to authenticated;

-- Para la marca o el grupo (C2, punto 4): el mismo plato en cada local, con su cuadrante. No se arma una matriz que
-- mezcle locales.
create function menu.matrix_compare(p_brand_id uuid, p_month date default null, p_channel_id uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_b      org.brands;
  v_month  date := coalesce(date_trunc('month', p_month)::date,
                            (date_trunc('month', recipes.today()) - interval '1 month')::date);
  v_chan   uuid;
begin
  select * into v_b from org.brands where id = p_brand_id and deleted_at is null;
  -- Sin ningún local de la marca a la vista, nada (ni el nombre de la marca).
  if v_b.id is null or not exists (select 1 from org.restaurants r
                                    where r.brand_id = p_brand_id and r.deleted_at is null
                                      and menu.can_see_matrix(r.id)) then
    return null;
  end if;
  v_chan := coalesce((select c.id from menu.sales_channels c
                       where c.id = p_channel_id and c.group_id = v_b.group_id and c.deleted_at is null),
                     menu.base_channel(v_b.group_id));
  return (
    with places as (
      select r.id, r.name, menu.latest_run(r.id, v_month) as run_id
        from org.restaurants r
       where r.brand_id = p_brand_id and r.deleted_at is null and menu.can_see_matrix(r.id)),
    cells as (
      select e.menu_item_id, p.id as restaurant_id, e.quadrant, e.status, e.units
        from places p join menu.menu_engineering_results e on e.run_id = p.run_id and e.channel_id = v_chan)
    select jsonb_build_object(
      'brand', jsonb_build_object('id', v_b.id, 'name', v_b.name),
      'month', v_month, 'channel_id', v_chan,
      'restaurants', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.name,
                                                                    'has_run', p.run_id is not null)
                                                order by p.name), '[]'::jsonb) from places p),
      'items', (select coalesce(jsonb_agg(jsonb_build_object(
                  'menu_item_id', x.menu_item_id, 'name', i.display_name, 'cells', x.cells,
                  'differs', x.quadrants > 1) order by x.quadrants > 1 desc, i.display_name), '[]'::jsonb)
                  from (select c.menu_item_id,
                               jsonb_object_agg(c.restaurant_id, jsonb_build_object('quadrant', c.quadrant,
                                                                                   'status', c.status,
                                                                                   'units', c.units)) as cells,
                               count(distinct c.quadrant) as quadrants
                          from cells c group by c.menu_item_id) x
                  join menu.menu_items i on i.id = x.menu_item_id)));
end
$$;
comment on function menu.matrix_compare(uuid, date, uuid) is
  'Para la Matriz con «Todos mis locales» o una marca (C2, punto 4): el mismo plato en cada local de la marca que la sesión ve con ventas y márgenes, con su cuadrante en el mes y canal, marcando los que caen en cuadrantes distintos. No mezcla locales en una matriz.';
revoke execute on function menu.matrix_compare(uuid, date, uuid) from public;
grant execute on function menu.matrix_compare(uuid, date, uuid) to authenticated;

-- Los números de un mes de un local, de la matriz guardada (interna: sin permisos).
create function menu.sales_summary(p_restaurant_id uuid, p_month date)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with run as (
    select * from menu.menu_engineering_runs where id = menu.latest_run(p_restaurant_id, p_month)),
  agg as (
    select sum(e.net_sales) as net_sales,
           sum(e.cm_total) as cm_total,
           bool_or(e.units <> 0 and e.cm_total is null) as partial,
           sum(e.cost_total) filter (where e.cost_total is not null and e.net_sales is not null)
             / nullif(sum(e.net_sales) filter (where e.cost_total is not null and e.net_sales is not null), 0)
             as food_cost_rate,
           sum(e.listed_charged_amount) filter (where e.list_amount is not null)
             / nullif(sum(e.list_amount) filter (where e.list_amount is not null), 0) as real_vs_list_rate,
           sum(e.units) as units
      from menu.menu_engineering_results e where e.run_id = (select id from run)),
  covers as (
    select sum(k.covers) as covers
      from sales.pos_tickets k, run
     where k.restaurant_id = p_restaurant_id
       and k.ticket_at >= (run.period_from::timestamp at time zone 'America/Argentina/Buenos_Aires')
       and k.ticket_at < ((run.period_to + 1)::timestamp at time zone 'America/Argentina/Buenos_Aires')
       and coalesce(k.total_amount, 0) > 0),
  target as (
    select case when t.expected_covers > 0
                then round((t.fixed_costs_amount + coalesce(t.target_profit_amount, 0)) / t.expected_covers, 2) end
             as per_cover
      from org.restaurant_month_targets t
     where t.restaurant_id = p_restaurant_id and t.month = date_trunc('month', p_month)::date
       and t.deleted_at is null and t.fixed_costs_amount is not null)
  select case when (select id from run) is null then null else jsonb_build_object(
    'month', date_trunc('month', p_month)::date,
    'period_from', (select period_from from run), 'period_to', (select period_to from run),
    'is_closed', (select is_closed from run), 'computed_at', (select created_at from run),
    'units', a.units, 'net_sales', round(a.net_sales, 2), 'cm_total', round(a.cm_total, 2),
    'cm_partial', coalesce(a.partial, false),
    'food_cost_rate', round(a.food_cost_rate, 6), 'real_vs_list_rate', round(a.real_vs_list_rate, 6),
    'covers', c.covers,
    'cm_per_cover', case when c.covers > 0 and a.cm_total is not null then round(a.cm_total / c.covers, 2) end,
    'target_per_cover', (select per_cover from target)) end
    from agg a, covers c
$$;
comment on function menu.sales_summary(uuid, date) is
  'Interna (ADR-0080): los números de un mes de un local, de la última versión de la matriz: venta neta, contribución total (parcial si hay platos vendidos sin costo), food cost ponderado real (caso 6: costo sobre venta, nunca promedio de porcentajes), precio real contra el de lista, cubiertos de los tickets y contribución por cubierto contra el objetivo del mes (costos fijos más utilidad sobre cubiertos esperados). Sin matriz del mes, vacío.';
revoke execute on function menu.sales_summary(uuid, date) from public;

-- Los indicadores con ventas del Inicio: el mes en curso (hasta ayer) contra el anterior.
create function menu.sales_kpis(p_restaurant_id uuid, p_month date default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_month date := coalesce(date_trunc('month', p_month)::date, date_trunc('month', recipes.today() - 1)::date);
begin
  if p_restaurant_id is null or not menu.can_see_matrix(p_restaurant_id) then
    return null;
  end if;
  return jsonb_build_object(
    'month', v_month,
    'current', menu.sales_summary(p_restaurant_id, v_month),
    'previous', menu.sales_summary(p_restaurant_id, (v_month - interval '1 month')::date));
end
$$;
comment on function menu.sales_kpis(uuid, date) is
  'Para el Inicio de Precios y Carta (ADR-0080): los indicadores con ventas de un mes (por defecto el de ayer) y del anterior, de menu.sales_summary. Pide sales.view y ver márgenes y costos en el local.';
revoke execute on function menu.sales_kpis(uuid, date) from public;
grant execute on function menu.sales_kpis(uuid, date) to authenticated;

-- Para la ficha del plato: lo vendido en el mes en curso por canal, el precio real contra el de lista y el cuadrante
-- del último mes cerrado con su movimiento.
create function menu.item_sales_summary(p_menu_item_id uuid, p_restaurant_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_today   date := recipes.today();
  v_current date := date_trunc('month', v_today - 1)::date;
  v_closed  date := (date_trunc('month', v_today) - interval '1 month')::date;
begin
  if p_restaurant_id is null or not menu.can_see_matrix(p_restaurant_id)
     or not exists (select 1 from menu.menu_items i join org.restaurants r on r.brand_id = i.brand_id
                     where i.id = p_menu_item_id and r.id = p_restaurant_id) then
    return null;
  end if;
  return jsonb_build_object(
    'month', v_current, 'from', v_current, 'to', v_today - 1,
    'closed_month', v_closed,
    'channels', (select coalesce(jsonb_agg(jsonb_build_object(
                   'channel_id', s.channel_id, 'channel_name', ch.name, 'units', s.units,
                   'real_price', case when s.units > 0 then round(s.charged_amount / s.units, 2) end,
                   'list_price', case when s.listed_units > 0 then round(s.list_amount / s.listed_units, 2) end,
                   'listed_real_price', case when s.listed_units > 0
                                             then round(s.listed_charged_amount / s.listed_units, 2) end)
                   order by ch.is_base desc, ch.sort_order), '[]'::jsonb)
                   from menu.item_sales(p_restaurant_id, v_current, v_today - 1, p_menu_item_id) s
                   join menu.sales_channels ch on ch.id = s.channel_id),
    'matrix', (select coalesce(jsonb_agg(jsonb_build_object(
                 'channel_id', e.channel_id, 'channel_name', ch.name, 'status', e.status, 'quadrant', e.quadrant,
                 'previous_quadrant', e.previous_quadrant, 'strategic_dog', e.strategic_dog,
                 'units', e.units, 'share', e.share, 'cm_unit', e.cm_unit,
                 'action', menu.quadrant_action(e.quadrant, e.strategic_dog, e.exclusive_ingredient))
                 order by ch.is_base desc, ch.sort_order), '[]'::jsonb)
                 from menu.menu_engineering_results e
                 join menu.sales_channels ch on ch.id = e.channel_id
                where e.run_id = menu.latest_run(p_restaurant_id, v_closed) and e.menu_item_id = p_menu_item_id));
end
$$;
comment on function menu.item_sales_summary(uuid, uuid) is
  'Para la ficha del plato (ADR-0080): sus ventas del mes en curso por canal (unidades, precio real promedio y de lista) y su cuadrante del último mes cerrado, con el del mes anterior y la acción sugerida. Pide sales.view y ver márgenes y costos en el local.';
revoke execute on function menu.item_sales_summary(uuid, uuid) from public;
grant execute on function menu.item_sales_summary(uuid, uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 7. Las alarmas con ventas: entran en las reglas de siempre (menu.alert_findings)
-- ---------------------------------------------------------------------------
create or replace function menu.alert_findings(p_menu_item_id uuid, p_restaurant_id uuid, p_as_of date default null)
returns table (kind menu.alert_kind, channel_id uuid, severity menu.alert_severity, value_unit text,
               observed numeric, threshold numeric, per_unit numeric, reliability costing.cost_reliability,
               summary text, suggested_action text, suggested_list_value numeric)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_today   date := coalesce(p_as_of, recipes.today());
  v_item    menu.menu_items;
  v_r       org.restaurants;
  v_base    uuid;
  e         record;
  c         record;
  ch        record;
  v_pol     record;
  v_grace   boolean;
  v_base_ok boolean;
  v_fails   boolean;
  v_spread  numeric;
  v_set     menu.engineering_settings;
  v_month   date;
  v_shares  numeric[];
  sx        record;
  mx        record;
begin
  select * into v_item from menu.menu_items where id = p_menu_item_id;
  select * into v_r from org.restaurants where id = p_restaurant_id;
  v_base := menu.base_channel(v_item.group_id);
  select * into e from menu.item_economics(p_menu_item_id, p_restaurant_id, v_base, v_today);
  select * into v_pol from menu.resolve_policy(p_menu_item_id, p_restaurant_id, v_base);
  -- Un plato en prueba dentro de su gracia no dispara alarmas de margen (sí las de costo y precio).
  v_grace := v_item.status = 'trial' and v_item.listed_on + coalesce(v_pol.grace_days, 35) > v_today;

  -- POS_NAME_CHANGED (ADR-0079): un producto de TapTapChef mapeado a este plato cambió de nombre desde que se confirmó.
  -- Se resuelve sola cuando el Gerente lo vuelve a confirmar (o lo mapea a otro plato).
  return query
    select 'pos_name_changed'::menu.alert_kind, null::uuid, 'yellow'::menu.alert_severity, null::text,
      null::numeric, null::numeric, null::numeric, e.reliability,
      left(format('En TapTapChef ahora se llama «%s» (antes «%s»).', p.pos_name, m.confirmed_pos_name), 300),
      'Confirmá en Platos → «Sin mapear en TapTapChef» o en la ficha que sigue siendo este plato, o mapealo a otro.',
      null::numeric
      from sales.pos_mappings m
      join sales.pos_products p on p.id = m.pos_product_id
     where m.menu_item_id = p_menu_item_id and m.restaurant_id = p_restaurant_id and m.is_active
       and m.deleted_at is null and p.pos_name is distinct from m.confirmed_pos_name
     order by p.pos_name
     limit 1;

  -- SIN_RECETA: sin costo confiable no hay margen.
  if e.cost_value is null or e.reliability = 'incomplete' then
    return query select 'no_recipe'::menu.alert_kind, null::uuid, 'red'::menu.alert_severity, null::text,
      null::numeric, null::numeric, null::numeric, e.reliability,
      left(coalesce((select m from unnest(e.missing) m where m like 'Sin costo%' or m like 'Costo incompleto%' limit 1),
                    'Sin costo confiable') || ': sin costo no hay margen.', 300),
      'Publicá la receta en el Recetario o completá los precios de sus materias primas.', null::numeric;
  end if;
  -- SIN_PRECIO.
  if e.sale_price_id is null then
    return query select 'no_price'::menu.alert_kind, null::uuid, 'red'::menu.alert_severity, null::text,
      null::numeric, null::numeric, null::numeric, e.reliability,
      'No tiene precio de carta vigente en salón.',
      case when e.suggested_list_value is not null
           then format('Proponé un precio en Platos: sugerido %s.', menu.money_text(e.suggested_list_value))
           else 'Proponé un precio en Platos.' end,
      e.suggested_list_value;
  end if;
  if v_grace or e.cost_value is null or e.reliability = 'incomplete' or e.sale_price_id is null then
    return;
  end if;

  -- DERIVA_COSTO: roja si pasa 1,5 veces la máxima (caso 7.7).
  if e.drift_rate is not null and e.max_drift_rate is not null and e.drift_rate > e.max_drift_rate then
    return query select 'cost_drift'::menu.alert_kind, null::uuid,
      (case when e.drift_rate > 1.5 * e.max_drift_rate then 'red' else 'yellow' end)::menu.alert_severity, 'rate',
      e.drift_rate, e.max_drift_rate, greatest(e.cost_value - e.cost_at_set, 0), e.reliability,
      format('El costo subió %s desde que se fijó el precio (máximo %s): %s menos por plato.',
             menu.rate_text(e.drift_rate), menu.rate_text(e.max_drift_rate),
             menu.money_text(greatest(e.cost_value - e.cost_at_set, 0))),
      case when coalesce(e.suggested_to_recover, e.suggested_list_value) is not null
           then format('Subí el precio a %s para recuperar el margen que tenía.',
                       menu.money_text(coalesce(e.suggested_to_recover, e.suggested_list_value)))
           else 'Revisá el precio o la receta.' end,
      coalesce(e.suggested_to_recover, e.suggested_list_value);
  end if;
  -- FOOD_COST_ALTO: amarilla; roja si pasa el máximo por 5 puntos.
  if e.food_cost_rate is not null and e.max_food_cost_rate is not null and e.food_cost_rate > e.max_food_cost_rate then
    return query select 'food_cost_high'::menu.alert_kind, null::uuid,
      (case when e.food_cost_rate >= e.max_food_cost_rate + 0.05 then 'red' else 'yellow' end)::menu.alert_severity,
      'rate', e.food_cost_rate, e.max_food_cost_rate,
      round(greatest(e.cost_value - e.max_food_cost_rate * e.net_value, 0), 4), e.reliability,
      format('Food cost %s (máximo %s).', menu.rate_text(e.food_cost_rate), menu.rate_text(e.max_food_cost_rate)),
      case when e.suggested_list_value is not null
           then format('Revisá la receta (gramajes, mermas) o subí el precio a %s.',
                       menu.money_text(e.suggested_list_value))
           else 'Revisá la receta (gramajes, mermas) o el precio.' end,
      e.suggested_list_value;
  end if;
  -- CM_BAJO_PISO: la contribución de salón por debajo de la mínima.
  if e.net_margin is not null and e.min_margin_amount is not null and e.net_margin < e.min_margin_amount then
    return query select 'margin_below_floor'::menu.alert_kind, null::uuid, 'red'::menu.alert_severity, 'amount',
      e.net_margin, e.min_margin_amount, round(e.min_margin_amount - e.net_margin, 4), e.reliability,
      format('Deja %s por plato, debajo de la contribución mínima de %s.', menu.money_text(e.net_margin),
             menu.money_text(e.min_margin_amount)),
      case when e.suggested_list_value is not null
           then format('Subí el precio a %s.', menu.money_text(e.suggested_list_value))
           else 'Revisá el precio o la receta.' end,
      e.suggested_list_value;
  end if;

  -- Los otros canales que usa el local.
  v_base_ok := coalesce((e.min_margin_amount is not null or e.max_food_cost_rate is not null)
                        and (e.min_margin_amount is null or e.net_margin >= e.min_margin_amount)
                        and (e.max_food_cost_rate is null or e.food_cost_rate <= e.max_food_cost_rate), false);
  for ch in
    select s.id, s.name from menu.sales_channels s
     where s.group_id = v_item.group_id and s.deleted_at is null and not s.is_base
       and (select t.in_use from menu.resolve_terms(p_restaurant_id, s.id, v_today) t)
     order by s.sort_order, s.name
  loop
    -- Si no cumple en salón y no tiene precio propio en el canal, ninguna de las dos alarmas de canal puede dispararse:
    -- no se calcula (es la mitad del tiempo del control).
    continue when not v_base_ok
              and coalesce((select s.channel_fallback
                              from menu.resolve_sale_price(p_menu_item_id, p_restaurant_id, ch.id, v_today, v_base) s),
                           true);
    select * into c from menu.item_economics(p_menu_item_id, p_restaurant_id, ch.id, v_today);
    -- CANAL_NO_RENTABLE: cumple en salón y no en el canal.
    v_fails := (c.min_margin_amount is not null and c.net_margin is not null and c.net_margin < c.min_margin_amount)
               or (c.max_food_cost_rate is not null and c.food_cost_rate is not null
                   and c.food_cost_rate > c.max_food_cost_rate);
    if v_base_ok and v_fails then
      return query select 'channel_unprofitable'::menu.alert_kind, ch.id, 'yellow'::menu.alert_severity,
        case when c.min_margin_amount is not null and c.net_margin < c.min_margin_amount then 'amount' else 'rate' end,
        case when c.min_margin_amount is not null and c.net_margin < c.min_margin_amount then c.net_margin
             else c.food_cost_rate end,
        case when c.min_margin_amount is not null and c.net_margin < c.min_margin_amount then c.min_margin_amount
             else c.max_food_cost_rate end,
        round(greatest(case when c.min_margin_amount is not null then c.min_margin_amount - c.net_margin
                            else c.cost_value - c.max_food_cost_rate * c.net_value end, 0), 4),
        c.reliability,
        case when c.min_margin_amount is not null and c.net_margin < c.min_margin_amount
             then format('En %s deja %s por plato (mínimo %s); en salón cumple.', ch.name,
                         menu.money_text(c.net_margin), menu.money_text(c.min_margin_amount))
             else format('En %s el food cost es %s (máximo %s); en salón cumple.', ch.name,
                         menu.rate_text(c.food_cost_rate), menu.rate_text(c.max_food_cost_rate)) end,
        case when c.suggested_list_value is not null
             then format('Cargá un precio propio de %s: sugerido %s.', ch.name, menu.money_text(c.suggested_list_value))
             else format('Revisá el precio y las comisiones de %s.', ch.name) end,
        c.suggested_list_value;
    end if;
    -- PRECIO_INCONSISTENTE: el precio propio del canal se aleja del de salón más que la política.
    if not coalesce(c.channel_fallback, true) and c.list_value is not null and e.list_value > 0 then
      select p.max_channel_spread_rate into v_spread from menu.resolve_policy(p_menu_item_id, p_restaurant_id, ch.id) p;
      if v_spread is not null and abs(c.list_value / e.list_value - 1) > v_spread then
        return query select 'price_inconsistent'::menu.alert_kind, ch.id, 'yellow'::menu.alert_severity, 'rate',
          round(abs(c.list_value / e.list_value - 1), 6), v_spread, null::numeric, c.reliability,
          format('En %s cuesta %s, un %s %s que en salón (%s; máximo %s).', ch.name, menu.money_text(c.list_value),
                 menu.rate_text(abs(c.list_value / e.list_value - 1)),
                 case when c.list_value > e.list_value then 'más' else 'menos' end,
                 menu.money_text(e.list_value), menu.rate_text(v_spread)),
          format('Acercá el precio de %s al de salón o cambiá la política.', ch.name), null::numeric;
      end if;
    end if;
  end loop;

  -- Las alarmas con ventas (ADR-0080). El canal base va vacío, como las demás.
  select * into v_set from menu.engineering_settings where group_id = v_item.group_id and deleted_at is null;
  -- FUGA_DESCUENTO: en los últimos 7 días cerrados, el precio real promedio quedó debajo de 0,95 veces el de carta en
  -- un canal, con 10 unidades o más.
  for sx in
    select x.*, sc.name as channel_name
      from menu.item_sales(p_restaurant_id, v_today - 7, v_today - 1, p_menu_item_id) x
      join menu.sales_channels sc on sc.id = x.channel_id
     where x.listed_units >= v_set.discount_leak_min_units and x.list_amount > 0
       and x.listed_charged_amount < v_set.discount_leak_rate * x.list_amount
     order by sc.sort_order
  loop
    return query select 'discount_leak'::menu.alert_kind, nullif(sx.channel_id, v_base), 'yellow'::menu.alert_severity,
      'rate', round(sx.listed_charged_amount / sx.list_amount, 6), v_set.discount_leak_rate,
      round((sx.list_amount - sx.listed_charged_amount) / sx.listed_units, 4), e.reliability,
      left(format('En %s se cobró en promedio %s por plato, un %s menos que la carta (%s), en %s unidades de los últimos 7 días: unos %s por mes.',
                  sx.channel_name, menu.money_text(sx.listed_charged_amount / sx.listed_units),
                  menu.rate_text(1 - sx.listed_charged_amount / sx.list_amount),
                  menu.money_text(sx.list_amount / sx.listed_units), trim(to_char(sx.listed_units, 'FM999G999D##')),
                  menu.money_text((sx.list_amount - sx.listed_charged_amount) * 30 / 7)), 300),
      'Revisá los descuentos, las promociones y las cortesías que lo incluyen.', null::numeric;
  end loop;
  -- Las de la matriz, del último mes cerrado.
  v_month := (date_trunc('month', v_today) - interval '1 month')::date;
  for mx in
    select x.*, sc.name as channel_name, x.channel_id = v_base as is_base
      from menu.menu_engineering_results x
      join menu.sales_channels sc on sc.id = x.channel_id
     where x.run_id = menu.latest_run(p_restaurant_id, v_month) and x.menu_item_id = p_menu_item_id
       and x.status = 'classified'
     order by sc.sort_order
  loop
    -- CAIDA_POPULARIDAD: la participación cayó N meses cerrados seguidos (en el mismo canal, clasificado cada mes).
    select array_agg(x.share order by k.k) into v_shares
      from generate_series(0, v_set.popularity_drop_periods) k(k)
      left join lateral (
        select r.share from menu.menu_engineering_results r
         where r.run_id = menu.latest_run(p_restaurant_id, (v_month - make_interval(months => k.k))::date)
           and r.menu_item_id = p_menu_item_id and r.channel_id = mx.channel_id and r.status = 'classified') x on true;
    if not exists (select 1 from unnest(v_shares) z where z is null)
       and not exists (select 1 from generate_series(1, v_set.popularity_drop_periods) j
                        where v_shares[j] >= v_shares[j + 1]) then
      return query select 'popularity_drop'::menu.alert_kind, case when mx.is_base then null else mx.channel_id end,
        'yellow'::menu.alert_severity, 'rate', v_shares[1], v_shares[v_set.popularity_drop_periods + 1], null::numeric,
        e.reliability,
        left(format('En %s su participación cayó %s meses seguidos: de %s a %s del rubro.', mx.channel_name,
                    v_set.popularity_drop_periods, menu.rate_text(v_shares[v_set.popularity_drop_periods + 1]),
                    menu.rate_text(v_shares[1])), 300),
        'Mirá qué cambió: la receta, el precio, el lugar en la carta o un plato nuevo que lo reemplaza.', null::numeric;
    end if;
    -- ENIGMA_BAJA_EXPOSICION: rinde y se vende poco.
    if mx.quadrant = 'puzzle' then
      return query select 'puzzle_low_exposure'::menu.alert_kind, case when mx.is_base then null else mx.channel_id end,
        'info'::menu.alert_severity, 'rate', mx.share, mx.popularity_cut, null::numeric, e.reliability,
        left(format('En %s deja %s por plato (el corte es %s) y vende %s del rubro (el corte es %s).', mx.channel_name,
                    menu.money_text(mx.cm_unit), menu.money_text(mx.margin_cut), menu.rate_text(mx.share),
                    menu.rate_text(mx.popularity_cut)), 300),
        menu.quadrant_action('puzzle', false, false), null::numeric;
    end if;
    -- CAMBIO_CUADRANTE: cambió contra el mes anterior.
    if mx.previous_quadrant is not null and mx.previous_quadrant <> mx.quadrant then
      return query select 'quadrant_change'::menu.alert_kind, case when mx.is_base then null else mx.channel_id end,
        'info'::menu.alert_severity, null::text, null::numeric, null::numeric, null::numeric, e.reliability,
        left(format('En %s pasó de %s a %s en %s.', mx.channel_name, menu.quadrant_label(mx.previous_quadrant),
                    menu.quadrant_label(mx.quadrant),
                    (array['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre',
                           'octubre', 'noviembre', 'diciembre'])[extract(month from v_month)::int]), 300),
        menu.quadrant_action(mx.quadrant, mx.strategic_dog, mx.exclusive_ingredient), null::numeric;
    end if;
  end loop;
end
$$;
comment on function menu.alert_findings(uuid, uuid, date) is
  'Interna: las alarmas que hoy disparan para un plato en un local, con el motor de siempre (menu.item_economics): sin costo confiable, sin precio, deriva (roja si pasa 1,5 veces la máxima), food cost alto (roja si pasa el máximo por 5 puntos), contribución bajo el mínimo, cambió el nombre en TapTapChef (ADR-0079), canal no rentable (cumple en salón y no en el canal) y precio inconsistente entre canales. Con ventas (ADR-0080): fuga por descuentos (últimos 7 días), cae la popularidad (N meses cerrados seguidos), Enigma (rinde y se vende poco) y cambio de cuadrante, de la matriz del último mes cerrado. Sin política, sin alarma de margen. Un plato en prueba dentro de su gracia no dispara las de margen.';
revoke execute on function menu.alert_findings(uuid, uuid, date) from public;

-- ---------------------------------------------------------------------------
-- 8. CM_CUBIERTO_BAJO: un aviso aparte (decisión 4 de Joaco)
-- ---------------------------------------------------------------------------
-- Los lunes: si la contribución por cubierto del mes en curso (hasta ayer) quedó debajo del objetivo, avisa a Dirección
-- (campana y mail), una vez por semana y por local. Solo los locales con los datos del mes cargados.
create function menu.check_cover_margin()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  r       record;
  u       record;
  v_month date := date_trunc('month', recipes.today() - 1)::date;
  v_k     jsonb;
  v_link  text;
  v_n     integer := 0;
begin
  perform core.set_change_context('Aviso de contribución por cubierto', 'maintenance');
  for r in
    select x.id, x.name, x.group_id
      from org.restaurants x
      join org.restaurant_month_targets t on t.restaurant_id = x.id and t.month = v_month and t.deleted_at is null
                                         and t.expected_covers > 0 and t.fixed_costs_amount is not null
     where x.deleted_at is null and x.status = 'active'
       and exists (select 1 from sales.pos_stores s where s.restaurant_id = x.id and s.deleted_at is null)
  loop
    v_k := menu.sales_summary(r.id, v_month);
    continue when v_k is null or (v_k ->> 'cm_per_cover') is null or (v_k ->> 'target_per_cover') is null
                  or (v_k ->> 'cm_per_cover')::numeric >= (v_k ->> 'target_per_cover')::numeric;
    v_link := format('/precios-y-carta?local=%s', r.id);
    continue when exists (select 1 from core.notifications n
                           where n.kind = 'menu_cover_margin_low' and n.link = v_link
                             and n.created_at > now() - interval '6 days');
    for u in
      select p.id, p.email
        from menu.alert_recipients(r.id, array['general_management', 'brand_director']) x(user_id)
        join core.user_profiles p on p.id = x.user_id and p.status = 'active' and p.deleted_at is null
        join org.restaurants rr on rr.id = r.id
       where core.user_has_permission_for_scope(p.id, 'sales.view', 'restaurant', rr.group_id, rr.brand_id, rr.id)
    loop
      insert into core.notifications (recipient_user_id, group_id, kind, title, body, link)
      values (u.id, r.group_id, 'menu_cover_margin_low',
              left(format('%s: la contribución por cubierto está debajo del objetivo', r.name), 200),
              left(format('Este mes, hasta ayer: %s por cubierto (objetivo %s), con %s cubiertos.',
                          menu.money_text((v_k ->> 'cm_per_cover')::numeric),
                          menu.money_text((v_k ->> 'target_per_cover')::numeric), v_k ->> 'covers'), 500),
              v_link);
      insert into purchasing.outbound_messages (group_id, channel, target, subject, body, source_table, source_id)
      values (r.group_id, 'email', u.email,
              left(format('%s: la contribución por cubierto está debajo del objetivo', r.name), 200),
              format(E'En %s, este mes hasta ayer, cada cubierto dejó %s de contribución. El objetivo del mes es %s (costos fijos más la utilidad buscada, sobre los cubiertos esperados).\n\nCubiertos: %s. Venta neta: %s.\n\nLa matriz de la carta, en Precios y Carta → Matriz.',
                     r.name, menu.money_text((v_k ->> 'cm_per_cover')::numeric),
                     menu.money_text((v_k ->> 'target_per_cover')::numeric), v_k ->> 'covers',
                     menu.money_text((v_k ->> 'net_sales')::numeric)),
              'menu_cover_notices', r.id);
      v_n := v_n + 1;
    end loop;
  end loop;
  return v_n;
end
$$;
comment on function menu.check_cover_margin() is
  'Interna (los lunes, CM_CUBIERTO_BAJO, decisión 4 de Joaco): en cada local con tienda y con los datos del mes cargados (costos fijos y cubiertos esperados), si la contribución por cubierto del mes hasta ayer quedó debajo del objetivo, avisa a Dirección (Dirección General y Director de Marca, campana y mail), una vez por semana y por local. Devuelve cuántos avisos dejó.';
revoke execute on function menu.check_cover_margin() from public;

create index notifications_menu_cover_idx on core.notifications (link, created_at) where kind = 'menu_cover_margin_low';

-- ---------------------------------------------------------------------------
-- 9. El informe mensual (C2): plantilla fija, sin IA
-- ---------------------------------------------------------------------------
create function menu.monthly_report_text(p_user_id uuid, p_month date)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_month  date := date_trunc('month', p_month)::date;
  v_name   text;
  r        record;
  v_run    uuid;
  v_cats   text;
  v_moves  text;
  v_acts   text;
  v_top    text;
  v_cmp    text;
  v_out    text := '';
  v_places uuid[] := '{}';
begin
  v_name := (array['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre',
                   'noviembre', 'diciembre'])[extract(month from v_month)::int] || ' de ' || extract(year from v_month);
  for r in
    select x.id, x.name, x.brand_id, b.name as brand
      from org.restaurants x join org.brands b on b.id = x.brand_id
     where x.deleted_at is null
       and p_user_id in (select menu.alert_recipients(x.id, array['general_management', 'brand_director',
                                                                     'restaurant_manager']))
       and core.user_has_permission_for_scope(p_user_id, 'sales.view', 'restaurant', x.group_id, x.brand_id, x.id)
     order by b.name, x.name
  loop
    v_run := menu.latest_run(r.id, v_month);
    continue when v_run is null;
    v_places := array_append(v_places, r.id);
    -- 1. Por rubro y canal: los cuadrantes, o por qué no hay matriz.
    select string_agg(
             format('• %s — %s: %s', coalesce(c.name, 'Sin rubro'), ch.name,
                    case x.category_status
                      when 'blocked' then 'sin matriz: tiene productos de TapTapChef sin mapear.'
                      when 'insufficient' then format('pocos datos (%s unidades).',
                                                      trim(to_char(x.units, 'FM999G999D##')))
                      else format('%s Estrellas, %s Caballos de batalla, %s Enigmas y %s Perros (corte de popularidad %s, de contribución %s).',
                                  x.stars, x.horses, x.puzzles, x.dogs, menu.rate_text(x.popularity_cut),
                                  menu.money_text(x.margin_cut)) end),
             E'\n' order by c.name, ch.sort_order)
      into v_cats
      from (select e.category_id, e.channel_id, min(e.category_status) as category_status, sum(e.units) as units,
                   count(*) filter (where e.quadrant = 'star') as stars,
                   count(*) filter (where e.quadrant = 'plowhorse') as horses,
                   count(*) filter (where e.quadrant = 'puzzle') as puzzles,
                   count(*) filter (where e.quadrant = 'dog') as dogs,
                   max(e.popularity_cut) as popularity_cut, max(e.margin_cut) as margin_cut
              from menu.menu_engineering_results e where e.run_id = v_run
             group by e.category_id, e.channel_id having sum(e.units) > 0) x
      left join recipes.recipe_categories c on c.id = x.category_id
      join menu.sales_channels ch on ch.id = x.channel_id;
    -- Qué cambió contra el mes anterior.
    select string_agg(format('• %s (%s): %s → %s', i.display_name, ch.name, menu.quadrant_label(e.previous_quadrant),
                             menu.quadrant_label(e.quadrant)), E'\n' order by i.display_name)
      into v_moves
      from menu.menu_engineering_results e
      join menu.menu_items i on i.id = e.menu_item_id
      join menu.sales_channels ch on ch.id = e.channel_id
     where e.run_id = v_run and e.quadrant is not null and e.previous_quadrant is not null
       and e.quadrant <> e.previous_quadrant;
    -- 2. La acción por plato.
    select string_agg(format('• %s (%s, %s): %s', i.display_name, ch.name,
                             case when e.strategic_dog then 'Perro estratégico' else menu.quadrant_label(e.quadrant) end,
                             menu.quadrant_action(e.quadrant, e.strategic_dog, e.exclusive_ingredient)),
                      E'\n' order by ch.sort_order, e.quadrant, i.display_name)
      into v_acts
      from menu.menu_engineering_results e
      join menu.menu_items i on i.id = e.menu_item_id
      join menu.sales_channels ch on ch.id = e.channel_id
     where e.run_id = v_run and e.quadrant is not null;
    -- 3. Las 5 decisiones con más impacto en plata.
    select string_agg(format('%s. %s (%s): %s Oportunidad estimada: %s por mes.', x.n, x.display_name, x.channel,
                             x.action, menu.money_text(x.opportunity_amount)), E'\n' order by x.n)
      into v_top
      from (select row_number() over (order by e.opportunity_amount desc, i.display_name) as n, i.display_name,
                   ch.name as channel, e.opportunity_amount,
                   menu.quadrant_action(e.quadrant, e.strategic_dog, e.exclusive_ingredient) as action
              from menu.menu_engineering_results e
              join menu.menu_items i on i.id = e.menu_item_id
              join menu.sales_channels ch on ch.id = e.channel_id
             where e.run_id = v_run and e.quadrant is not null and e.opportunity_amount > 0
             order by e.opportunity_amount desc, i.display_name limit 5) x;
    v_out := v_out || format(E'%s (%s)\n\nRubros:\n%s\n\nCambios contra el mes anterior:\n%s\n\nQué hacer con cada plato:\n%s\n\nLas 5 decisiones del mes con más impacto:\n%s\n\n',
                             r.name, r.brand, coalesce(v_cats, 'Sin ventas en el mes.'),
                             coalesce(v_moves, 'Ninguno.'), coalesce(v_acts, 'Sin platos clasificados.'),
                             coalesce(v_top, 'Nada para destacar.'));
  end loop;
  if v_out = '' then
    return null;
  end if;
  -- 4. Si ve más de un local de una marca: el mismo plato en distinto cuadrante.
  select string_agg(format('• %s: %s', i.display_name, x.cells), E'\n' order by i.display_name)
    into v_cmp
    from (select e.menu_item_id,
                 string_agg(format('%s %s', rr.name, lower(menu.quadrant_label(e.quadrant))), ', ' order by rr.name)
                   as cells,
                 count(distinct e.quadrant) as quadrants
            from org.restaurants rr
            join menu.menu_engineering_results e on e.run_id = menu.latest_run(rr.id, v_month)
                                                and e.channel_id = menu.base_channel(rr.group_id)
                                                and e.quadrant is not null
           -- Solo los locales que pasaron el filtro de arriba (recibe el informe y ve ventas ahí).
           where rr.id = any (v_places)
           group by e.menu_item_id) x
    join menu.menu_items i on i.id = x.menu_item_id
   where x.quadrants > 1;
  return format(E'Matriz de ingeniería de menú de %s. Datos al %s.\n\n', v_name,
                to_char(now() at time zone 'America/Argentina/Buenos_Aires', 'DD/MM/YYYY HH24:MI'))
         || v_out
         || case when v_cmp is not null
                 then format(E'Mismo plato, distinto cuadrante entre locales (salón):\n%s\n\n', v_cmp) else '' end
         || 'La matriz está en Precios y Carta → Matriz. Las oportunidades son estimadas: no son plata recuperada.';
end
$$;
comment on function menu.monthly_report_text(uuid, date) is
  'Interna: el informe mensual de la matriz de una persona (C2 del documento de Soy, plantilla fija, sin IA): por cada local que ve con márgenes y ventas como Dirección, Director de Marca o Gerente, los cuadrantes por rubro y canal (o por qué no hay matriz), lo que cambió contra el mes anterior, la acción por plato y las 5 decisiones con más impacto; si ve más de un local de una marca, el mismo plato en distinto cuadrante. Sin locales con matriz, vacío.';
revoke execute on function menu.monthly_report_text(uuid, date) from public;

-- El día 2 a las 8:00 (Argentina): el informe del mes cerrado a quien recibe el semanal, una sola vez.
create function menu.send_monthly_reports(p_month date default null)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_month date := coalesce(date_trunc('month', p_month)::date,
                           (date_trunc('month', recipes.today()) - interval '1 month')::date);
  u       record;
  v_body  text;
  v_id    uuid;
  v_count integer := 0;
begin
  perform core.set_change_context('Informe mensual de la matriz', 'maintenance');
  for u in
    select distinct on (x.user_id) x.user_id, r.group_id, p.email
      from org.restaurants r
     cross join lateral menu.alert_recipients(r.id, array['general_management', 'brand_director',
                                                           'restaurant_manager']) x(user_id)
      join core.user_profiles p on p.id = x.user_id and p.status = 'active' and p.deleted_at is null
     where r.deleted_at is null
       and not exists (select 1 from menu.monthly_report_deliveries d where d.user_id = x.user_id and d.month = v_month)
     order by x.user_id, r.group_id
  loop
    begin
      v_body := menu.monthly_report_text(u.user_id, v_month);
      continue when v_body is null;
      insert into menu.monthly_report_deliveries (group_id, user_id, month) values (u.group_id, u.user_id, v_month)
      returning id into v_id;
      insert into purchasing.outbound_messages (group_id, channel, target, subject, body, source_table, source_id)
      values (u.group_id, 'email', u.email,
              format('Matriz de la carta: %s', to_char(v_month, 'MM/YYYY')), left(v_body, 8000),
              'menu_monthly_reports', v_id);
      insert into core.notifications (recipient_user_id, group_id, kind, title, body, link)
      values (u.user_id, u.group_id, 'menu_monthly_report',
              format('Salió la matriz de la carta de %s', to_char(v_month, 'MM/YYYY')),
              'Te llegó por mail. El detalle, en Precios y Carta → Matriz.', '/precios-y-carta/matriz');
      v_count := v_count + 1;
    exception when others then
      raise warning 'Informe mensual de la matriz de %: %', u.user_id, sqlerrm;
    end;
  end loop;
  return v_count;
end
$$;
comment on function menu.send_monthly_reports(date) is
  'Trabajo del día 2 de cada mes a las 8:00 (Argentina): el informe de la matriz del mes cerrado (C2, sin IA) a cada persona de Dirección, Director de Marca o Gerente que ve márgenes y ventas, por mail y con un aviso. Una sola vez por persona y mes.';
revoke execute on function menu.send_monthly_reports(date) from public;

-- ---------------------------------------------------------------------------
-- 10. Configuración: la tarjeta «Metodología de la matriz», en el mismo lote con motivo
-- ---------------------------------------------------------------------------
create or replace function menu.settings(p_group_id uuid, p_restaurant_id uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_local boolean;
begin
  -- Como la RLS de las políticas: márgenes y costos.
  if p_group_id is null or not (p_group_id in (select core.visible_group_ids('menu.view_margins')))
     or not (p_group_id in (select core.visible_group_ids('recipes.view_costs'))) then
    return null;
  end if;
  v_local := p_restaurant_id is not null
             and exists (select 1 from org.restaurants r where r.id = p_restaurant_id and r.group_id = p_group_id)
             and menu.can_see_margins(p_restaurant_id);
  return jsonb_build_object(
    'group_id', p_group_id,
    'can_edit', core.has_permission_in_group('menu.manage_policies', p_group_id),
    'can_edit_local', p_restaurant_id is not null and core.has_permission('menu.manage_policies', p_restaurant_id),
    -- La metodología de la matriz (ADR-0080).
    'engineering', (select jsonb_build_object(
                      'popularity_factor', s.popularity_factor, 'min_availability_rate', s.min_availability_rate,
                      'min_category_units', s.min_category_units, 'popularity_drop_periods', s.popularity_drop_periods,
                      'discount_leak_rate', s.discount_leak_rate, 'discount_leak_min_units', s.discount_leak_min_units)
                      from menu.engineering_settings s where s.group_id = p_group_id and s.deleted_at is null),
    'group_policy', (select jsonb_build_object('rounding', pp.rounding, 'grace_days', pp.grace_days,
                                               'max_drift_rate', pp.max_drift_rate)
                       from menu.pricing_policies pp
                      where pp.group_id = p_group_id and pp.level = 'group' and pp.channel_id is null
                        and pp.deleted_at is null),
    'categories', coalesce((select jsonb_agg(jsonb_build_object(
        'id', c.id, 'code', c.code, 'name', c.name,
        'target_food_cost_rate', pp.target_food_cost_rate, 'max_food_cost_rate', pp.max_food_cost_rate,
        'min_margin_amount', pp.min_margin_amount, 'max_drift_rate', pp.max_drift_rate,
        'max_channel_spread_rate', pp.max_channel_spread_rate) order by c.code)
        from recipes.recipe_categories c
        left join menu.pricing_policies pp on pp.category_id = c.id and pp.level = 'category' and pp.brand_id is null
                                          and pp.channel_id is null and pp.deleted_at is null
       where c.group_id = p_group_id and c.kind = 'menu' and c.parent_id is null and c.deleted_at is null
         and c.is_active), '[]'::jsonb),
    'channels', case when v_local then coalesce((select jsonb_agg(jsonb_build_object(
        'id', ch.id, 'code', ch.code, 'name', ch.name, 'is_base', ch.is_base,
        'in_use', coalesce(t.in_use, ch.is_base), 'has_terms', t.id is not null,
        'iibb_rate', t.iibb_rate, 'payment_fee_rate', t.payment_fee_rate, 'channel_fee_rate', t.channel_fee_rate,
        'packaging_amount', t.packaging_amount, 'valid_from', t.valid_from) order by ch.sort_order, ch.name)
        from menu.sales_channels ch
        left join lateral (select * from menu.resolve_terms(p_restaurant_id, ch.id, recipes.today())) t on true
       where ch.group_id = p_group_id and ch.deleted_at is null), '[]'::jsonb) end,
    'brands', coalesce((select jsonb_agg(jsonb_build_object(
        'id', b.id, 'name', b.name,
        'can_edit', core.has_permission_in_brand('menu.manage_items', b.id),
        'items', coalesce((select jsonb_agg(jsonb_build_object(
            'id', i.id, 'name', i.display_name,
            'flagship', exists (select 1 from menu.menu_item_tags t where t.menu_item_id = i.id and t.tag = 'flagship'
                                  and t.valid_to is null and t.deleted_at is null)) order by i.display_name)
            from menu.menu_items i where i.brand_id = b.id and i.deleted_at is null and i.status <> 'retired'),
          '[]'::jsonb)) order by b.name)
        from org.brands b
       where b.group_id = p_group_id and b.deleted_at is null
         and b.id in (select menu.visible_brand_ids('menu.view_margins'))), '[]'::jsonb));
end
$$;

create or replace function menu.save_settings(p_group_id uuid, p_restaurant_id uuid, p_changes jsonb, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_c       jsonb;
  v_ch      uuid;
  v_old     menu.channel_terms;
  v_iibb    numeric;
  v_pay     numeric;
  v_use     boolean;
  v_fee     numeric;
  v_pack    numeric;
  v_item    menu.menu_items;
  v_count   integer := 0;
begin
  if p_reason is null or length(btrim(p_reason)) < 3 then
    raise exception 'Escribí por qué cambia la regla.' using errcode = '22023';
  end if;
  -- Permisos, antes de cambiar nada.
  if (p_changes ? 'group' or p_changes ? 'categories' or p_changes ? 'engineering')
     and not core.has_permission_in_group('menu.manage_policies', p_group_id) then
    return core.deny('menu.save_settings', 'No tenés permiso para cambiar las políticas.', null, null, p_group_id);
  end if;
  if (p_changes ? 'local' or p_changes ? 'channels')
     and (p_restaurant_id is null
          or not exists (select 1 from org.restaurants r where r.id = p_restaurant_id and r.group_id = p_group_id)
          or not core.has_permission('menu.manage_policies', p_restaurant_id)) then
    return core.deny('menu.save_settings', 'No tenés permiso para cambiar las condiciones de este local.', null, null,
                     p_group_id, null, p_restaurant_id);
  end if;
  for v_c in select * from jsonb_array_elements(coalesce(p_changes #> '{flagships,on}', '[]'::jsonb)
                                                || coalesce(p_changes #> '{flagships,off}', '[]'::jsonb)) loop
    select * into v_item from menu.menu_items where id = (v_c #>> '{}')::uuid and deleted_at is null;
    if v_item.id is null or v_item.group_id <> p_group_id
       or not core.has_permission_in_brand('menu.manage_items', v_item.brand_id) then
      return core.deny('menu.save_settings', 'No tenés permiso para cambiar los platos emblema de esa marca.', null,
                       null, p_group_id);
    end if;
  end loop;
  perform core.set_change_context(p_reason, 'manual');

  if p_changes ? 'group' then
    perform menu.upsert_policy(p_group_id, 'group', null, p_changes -> 'group');
    v_count := v_count + 1;
  end if;
  -- La metodología de la matriz (ADR-0080).
  if p_changes ? 'engineering' then
    if jsonb_typeof(p_changes -> 'engineering') <> 'object' then
      raise exception 'Los cambios no tienen la forma esperada.' using errcode = '22023';
    end if;
    begin
      update menu.engineering_settings
         set popularity_factor = coalesce((p_changes #>> '{engineering,popularity_factor}')::numeric, popularity_factor),
             min_availability_rate = coalesce((p_changes #>> '{engineering,min_availability_rate}')::numeric,
                                              min_availability_rate),
             min_category_units = coalesce((p_changes #>> '{engineering,min_category_units}')::integer,
                                           min_category_units),
             popularity_drop_periods = coalesce((p_changes #>> '{engineering,popularity_drop_periods}')::integer,
                                                popularity_drop_periods),
             discount_leak_rate = coalesce((p_changes #>> '{engineering,discount_leak_rate}')::numeric,
                                           discount_leak_rate),
             discount_leak_min_units = coalesce((p_changes #>> '{engineering,discount_leak_min_units}')::integer,
                                                discount_leak_min_units)
       where group_id = p_group_id and deleted_at is null;
      if not found then
        raise exception 'El grupo no tiene la metodología de la matriz.' using errcode = 'P0002';
      end if;
    exception when check_violation or invalid_text_representation or numeric_value_out_of_range then
      raise exception 'Revisá la metodología: el factor, la disponibilidad y la fuga van entre 50 y 100 %%; las unidades, entre 1 y 10.000; los meses de caída, entre 2 y 6.'
        using errcode = '22023';
    end;
    v_count := v_count + 1;
  end if;
  for v_c in select * from jsonb_array_elements(coalesce(p_changes -> 'categories', '[]'::jsonb)) loop
    if not exists (select 1 from recipes.recipe_categories c where c.id = (v_c ->> 'category_id')::uuid
                     and c.group_id = p_group_id and c.kind = 'menu' and c.deleted_at is null and c.parent_id is null
                     and c.is_active) then
      raise exception 'El rubro no es un rubro de menú del grupo.' using errcode = '23514';
    end if;
    perform menu.upsert_policy(p_group_id, 'category', (v_c ->> 'category_id')::uuid, v_c - 'category_id');
    v_count := v_count + 1;
  end loop;

  -- Condiciones de los canales: el IIBB y el medio de pago del local valen para todos sus canales; la comisión y el
  -- packaging, por canal. Una fila nueva (desde hoy) solo para los canales que cambian.
  if p_changes ? 'local' or p_changes ? 'channels' then
    for v_ch in select ch.id from menu.sales_channels ch where ch.group_id = p_group_id and ch.deleted_at is null loop
      v_old := menu.resolve_terms(p_restaurant_id, v_ch, recipes.today());
      v_c := (select c from jsonb_array_elements(coalesce(p_changes -> 'channels', '[]'::jsonb)) c
               where (c ->> 'channel_id')::uuid = v_ch);
      v_iibb := coalesce((p_changes #>> '{local,iibb_rate}')::numeric, v_old.iibb_rate);
      v_pay := coalesce((p_changes #>> '{local,payment_fee_rate}')::numeric, v_old.payment_fee_rate);
      v_use := coalesce((v_c ->> 'in_use')::boolean, v_old.in_use,
                        (select is_base from menu.sales_channels where id = v_ch));
      if not v_use and (select is_base from menu.sales_channels where id = v_ch) then
        raise exception 'Salón se usa siempre.' using errcode = '22023';
      end if;
      v_fee := coalesce((v_c ->> 'channel_fee_rate')::numeric, v_old.channel_fee_rate, 0);
      v_pack := coalesce((v_c ->> 'packaging_amount')::numeric, v_old.packaging_amount, 0);
      -- Un canal que no se usa ni tenía condiciones no necesita fila.
      continue when v_old.id is null and not v_use;
      if v_iibb is null or v_pay is null then
        raise exception 'Faltan el IIBB y el medio de pago del local.' using errcode = '22023';
      end if;
      if v_old.id is null or v_old.iibb_rate <> v_iibb or v_old.payment_fee_rate <> v_pay or v_old.in_use <> v_use
         or v_old.channel_fee_rate <> v_fee or v_old.packaging_amount <> v_pack then
        insert into menu.channel_terms (group_id, restaurant_id, channel_id, iibb_rate, payment_fee_rate,
                                        channel_fee_rate, packaging_amount, valid_from, in_use)
        values (p_group_id, p_restaurant_id, v_ch, v_iibb, v_pay, v_fee, v_pack, recipes.today(), v_use);
        v_count := v_count + 1;
      end if;
    end loop;
  end if;

  for v_c in select * from jsonb_array_elements(coalesce(p_changes #> '{flagships,on}', '[]'::jsonb)) loop
    insert into menu.menu_item_tags (group_id, menu_item_id, tag, reason, valid_from)
    select p_group_id, (v_c #>> '{}')::uuid, 'flagship', left(btrim(p_reason), 300), recipes.today()
     where not exists (select 1 from menu.menu_item_tags t where t.menu_item_id = (v_c #>> '{}')::uuid
                         and t.tag = 'flagship' and t.valid_to is null and t.deleted_at is null);
    v_count := v_count + 1;
  end loop;
  for v_c in select * from jsonb_array_elements(coalesce(p_changes #> '{flagships,off}', '[]'::jsonb)) loop
    update menu.menu_item_tags set valid_to = greatest(recipes.today(), valid_from)
     where menu_item_id = (v_c #>> '{}')::uuid and tag = 'flagship' and valid_to is null and deleted_at is null;
    v_count := v_count + 1;
  end loop;
  return jsonb_build_object('result', 'applied', 'changes', v_count);
end
$$;

-- ---------------------------------------------------------------------------
-- 11. El Inicio: los indicadores con ventas
-- ---------------------------------------------------------------------------
create or replace function menu.home_panel(p_restaurant_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_r org.restaurants;
begin
  select * into v_r from org.restaurants where id = p_restaurant_id and deleted_at is null;
  if v_r.id is null or not core.has_permission('menu.view', p_restaurant_id) then
    return null;
  end if;
  return jsonb_build_object(
    'can_see_margins', menu.can_see_margins(p_restaurant_id),
    'can_manage_alerts', core.has_permission('menu.manage_alerts', p_restaurant_id),
    'invoice_notice', case when menu.can_see_margins(p_restaurant_id) then
      (select jsonb_build_object('id', n.id, 'title', n.title, 'created_at', n.created_at,
                                 'item_ids', (select coalesce(jsonb_agg(d -> 'menu_item_id'), '[]'::jsonb)
                                                from jsonb_array_elements(n.detail) d
                                               where d ->> 'restaurant_id' = p_restaurant_id::text))
         from menu.invoice_drift_notices n
        where n.restaurant_id = p_restaurant_id and n.created_at > now() - interval '7 days'
        order by n.created_at desc limit 1) end,
    -- La cobertura de TapTapChef (quinta tarjeta, decisión de Joaco del 2026-12-04). Vacía sin sales.view.
    'coverage', sales.coverage(p_restaurant_id, 7),
    -- Los indicadores con ventas del mes contra el anterior (ADR-0080). Vacíos sin ventas ni márgenes.
    'sales', menu.sales_kpis(p_restaurant_id, null),
    'pending', (select coalesce(jsonb_agg(jsonb_build_object('batch_id', x.batch_id, 'count', x.n,
                                                             'created_at', x.created_at, 'reason', x.reason)
                                          order by x.created_at desc), '[]'::jsonb)
                  from (select coalesce(q.proposed_changes ->> 'batch_id', q.id::text) as batch_id, count(*) as n,
                               min(q.created_at) as created_at, min(q.reason) as reason
                          from workflow.approval_requests q
                          join workflow.approval_workflows w on w.id = q.workflow_id
                          join menu.menu_items i on i.id = (q.proposed_changes ->> 'menu_item_id')::uuid
                         where w.code = 'menu.approve_price' and q.status = 'pending' and q.deleted_at is null
                           and i.brand_id = v_r.brand_id
                           and (q.restaurant_id is null or q.restaurant_id = p_restaurant_id)
                         group by 1) x));
end
$$;
comment on function menu.home_panel(uuid) is
  'Para el Inicio de Precios y Carta: si la sesión ve márgenes y gestiona alarmas en el local, el aviso de factura más reciente (últimos 7 días, a quien ve márgenes), los precios del local pendientes de aprobar, por lote, la cobertura de TapTapChef de los últimos 7 días (sales.coverage; vacía sin sales.view) y los indicadores con ventas del mes contra el anterior (menu.sales_kpis, ADR-0080).';
revoke execute on function menu.home_panel(uuid) from public;
grant execute on function menu.home_panel(uuid) to authenticated;
comment on function menu.settings(uuid, uuid) is
  'Para Configuración: la política del grupo (redondeo, gracia, deriva), la de cada rubro de menú, la metodología de la matriz (ADR-0080), los canales del local con sus condiciones vigentes (si se ven márgenes en el local) y los platos de cada marca con su marca de emblema. Pide menu.view_margins en el grupo.';
comment on function menu.save_settings(uuid, uuid, jsonb, text) is
  'Configuración en una sola transacción, con motivo: la política del grupo, la de cada rubro y la metodología de la matriz (menu.manage_policies en el grupo), las condiciones de los canales del local (menu.manage_policies en el local; una fila nueva desde hoy solo donde cambian) y los platos emblema (menu.manage_items en la marca). Se validan todos los permisos antes de cambiar nada.';


-- ---------------------------------------------------------------------------
-- Las alarmas que salen de las ventas, solo para quien ve ventas (revisión de seguridad, ADR-0080)
-- ---------------------------------------------------------------------------
create function menu.alert_needs_sales(p_kind menu.alert_kind)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p_kind in ('discount_leak', 'popularity_drop', 'puzzle_low_exposure', 'quadrant_change')
$$;
comment on function menu.alert_needs_sales(menu.alert_kind) is 'Si el tipo de alarma sale de las ventas (fuga por descuentos, cae la popularidad, Enigma y cambio de cuadrante): solo la ve y la recibe quien tiene sales.view en el local.';
revoke execute on function menu.alert_needs_sales(menu.alert_kind) from public;
grant execute on function menu.alert_needs_sales(menu.alert_kind) to authenticated;

drop policy alerts_select on menu.alerts;
create policy alerts_select on menu.alerts for select to authenticated
  using (deleted_at is null
         and restaurant_id in (select core.permitted_restaurant_ids('menu.view_margins'))
         and restaurant_id in (select core.permitted_restaurant_ids('recipes.view_costs'))
         and (not menu.alert_needs_sales(kind)
              or restaurant_id in (select core.permitted_restaurant_ids('sales.view'))));

create or replace function menu.alerts_list(p_restaurant_id uuid default null, p_include_resolved boolean default false)
returns table (id uuid, restaurant_id uuid, restaurant_name text, menu_item_id uuid, item_name text, channel_id uuid,
               channel_name text, kind menu.alert_kind, kind_label text, severity menu.alert_severity,
               status menu.alert_status, value_unit text, observed_margin_value numeric, threshold_margin_value numeric,
               per_unit_amount numeric, monthly_impact_amount numeric, priority numeric,
               cost_reliability costing.cost_reliability, summary text, suggested_action text,
               suggested_list_value numeric, audience text, assignee_id uuid, assignee_name text,
               snoozed_until timestamptz, status_reason text, opened_at timestamptz, resolved_at timestamptz,
               can_manage boolean)
language sql
stable
security definer
set search_path = ''
as $$
  -- Los permisos se calculan una vez por local, no por fila (como la política de RLS de menu.alerts).
  with seen as (
    select x.id from core.permitted_restaurant_ids('menu.view_margins') x(id)
     where x.id in (select core.permitted_restaurant_ids('recipes.view_costs'))
       and (p_restaurant_id is null or x.id = p_restaurant_id)),
  managed as (select core.permitted_restaurant_ids('menu.manage_alerts') as id),
  sales as (select core.permitted_restaurant_ids('sales.view') as id)
  select a.id, a.restaurant_id, r.name, a.menu_item_id, i.display_name, a.channel_id, ch.name, a.kind,
         menu.alert_kind_label(a.kind), a.severity, a.status, a.value_unit, a.observed_margin_value,
         a.threshold_margin_value, a.per_unit_amount, a.monthly_impact_amount, a.priority, a.cost_reliability,
         a.summary, a.suggested_action, a.suggested_list_value,
         case menu.alert_audience(a.kind)::text
           when '{executive_chef,restaurant_manager}' then 'Chef y Gerente'
           when '{executive_chef}' then 'Chef'
           when '{restaurant_manager}' then 'Gerente'
           else 'Dirección' end,
         a.assignee_id, nullif(btrim(concat_ws(' ', u.first_name, u.last_name)), ''), a.snoozed_until, a.status_reason,
         a.opened_at, a.resolved_at, a.restaurant_id in (select m.id from managed m)
    from menu.alerts a
    join seen s on s.id = a.restaurant_id
    join org.restaurants r on r.id = a.restaurant_id
    join menu.menu_items i on i.id = a.menu_item_id
    left join menu.sales_channels ch on ch.id = a.channel_id
    left join core.user_profiles u on u.id = a.assignee_id
   where a.deleted_at is null
     and (not menu.alert_needs_sales(a.kind) or a.restaurant_id in (select x.id from sales x))
     and (p_include_resolved or a.status <> 'resolved' or a.resolved_at > now() - interval '30 days')
   order by (a.status = 'resolved'), a.priority desc, a.opened_at
   limit 500
$$;

create or replace function menu.deliver_alerts()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  u        record;
  v_digest uuid;
  v_reds   jsonb;
  v_yellow jsonb;
  v_more   integer;
  v_body   text;
  v_count  integer := 0;
begin
  perform core.set_change_context('Mail diario de alarmas de la carta', 'maintenance');
  for u in
    with due as (
      select a.*, x.user_id
        from menu.alerts a
        join org.restaurants r on r.id = a.restaurant_id
       cross join lateral menu.alert_recipients(a.restaurant_id, menu.alert_audience(a.kind)) x(user_id)
       where a.deleted_at is null and a.status in ('open', 'seen', 'assigned')
         -- Las alarmas que salen de las ventas, solo a quien ve ventas en el local (ADR-0080).
         and (not menu.alert_needs_sales(a.kind)
              or core.user_has_permission_for_scope(x.user_id, 'sales.view', 'restaurant', r.group_id, r.brand_id,
                                                     r.id))
         and not exists (select 1 from menu.alert_deliveries d
                          where d.alert_id = a.id and d.user_id = x.user_id
                            and d.created_at > now() - interval '7 days'
                            and not menu.alert_value_moved(a.value_unit, d.observed_margin_value,
                                                           a.observed_margin_value, a.threshold_margin_value)
                            and d.created_at = (select max(d2.created_at) from menu.alert_deliveries d2
                                                 where d2.alert_id = a.id and d2.user_id = x.user_id)))
    select d.user_id, d.group_id, p.email,
           array_agg(d.id order by d.priority desc) filter (where d.severity = 'red') as reds,
           array_agg(d.id order by d.priority desc) filter (where d.severity <> 'red') as others
      from due d
      join core.user_profiles p on p.id = d.user_id and p.status = 'active' and p.deleted_at is null
     group by d.user_id, d.group_id, p.email
  loop
    -- Si falla el mail de una persona, los demás salen igual.
    begin
    v_digest := gen_random_uuid();
    select coalesce(jsonb_agg(x.id), '[]'::jsonb) into v_reds from unnest(u.reds[1:5]) x(id);
    select coalesce(jsonb_agg(x.id), '[]'::jsonb) into v_yellow from unnest(u.others[1:5]) x(id);
    v_more := greatest(coalesce(cardinality(u.reds), 0) - 5, 0) + greatest(coalesce(cardinality(u.others), 0) - 5, 0);
    v_body := (select string_agg(format('• %s — %s (%s). %s %s', menu.alert_kind_label(a.kind), i.display_name,
                                        r.name, a.summary, coalesce(a.suggested_action, '')),
                                 E'\n' order by a.priority desc)
                 from menu.alerts a join menu.menu_items i on i.id = a.menu_item_id
                 join org.restaurants r on r.id = a.restaurant_id
                where a.id in (select (j #>> '{}')::uuid from jsonb_array_elements(v_reds) j));
    v_body := concat_ws(E'\n\n',
      case when v_body is not null then 'Críticas:' || E'\n' || v_body end,
      (select 'Para mirar:' || E'\n'
              || string_agg(format('• %s — %s (%s). %s', menu.alert_kind_label(a.kind), i.display_name, r.name,
                                   a.summary), E'\n' order by a.priority desc)
         from menu.alerts a join menu.menu_items i on i.id = a.menu_item_id
         join org.restaurants r on r.id = a.restaurant_id
        where a.id in (select (j #>> '{}')::uuid from jsonb_array_elements(v_yellow) j)),
      case when v_more > 0 then format('Y %s más en la bandeja de Alarmas.', v_more) end,
      'La plata es por plato vendido o, con ventas, por mes. Todas están en Precios y Carta → Alarmas.');
    insert into purchasing.outbound_messages (group_id, channel, target, subject, body, source_table, source_id)
    values (u.group_id, 'email', u.email,
            left(format('Alarmas de la carta: %s %s', coalesce(cardinality(u.reds), 0),
                        case when coalesce(cardinality(u.reds), 0) = 1 then 'crítica' else 'críticas' end), 200),
            left(v_body, 8000), 'menu_alert_digests', v_digest);
    insert into menu.alert_deliveries (group_id, alert_id, user_id, digest_id, observed_margin_value)
    select a.group_id, a.id, u.user_id, v_digest, a.observed_margin_value
      from menu.alerts a
     where a.id in (select (j #>> '{}')::uuid from jsonb_array_elements(v_reds || v_yellow) j);
    v_count := v_count + 1;
    exception when others then
      raise warning 'Mail de alarmas de la carta de %: %', u.user_id, sqlerrm;
    end;
  end loop;
  return v_count;
end
$$;

-- ---------------------------------------------------------------------------
-- 12. Trabajos programados (UTC)
-- ---------------------------------------------------------------------------
-- 9:30: la matriz, después de la noche de ventas (6:00) y antes del control de alarmas (9:45), que lee la matriz.
select cron.schedule('grupo-lf-carta-matriz', '30 9 * * *', $$select menu.compute_all_matrices()$$);
-- Los lunes a las 8:00 de la Argentina: el aviso de la contribución por cubierto.
select cron.schedule('grupo-lf-carta-cubierto', '0 11 * * 1', $$select menu.check_cover_margin()$$);
-- El día 2 a las 8:00 de la Argentina: el informe mensual.
select cron.schedule('grupo-lf-carta-informe-mensual', '0 11 2 * *', $$select menu.send_monthly_reports()$$);

-- ---------------------------------------------------------------------------
-- 13. El mail del informe mensual y del aviso por cubierto, por el despacho de ADR-0072
-- ---------------------------------------------------------------------------
alter table purchasing.outbound_messages drop constraint outbound_messages_source_table_check;
alter table purchasing.outbound_messages add constraint outbound_messages_source_table_check check (
  source_table in ('purchase_orders', 'payments', 'payment_orders', 'price_lists', 'menu_alert_digests',
                   'menu_weekly_reports', 'menu_invoice_drift_notices', 'sales_notices', 'menu_monthly_reports', 'menu_cover_notices'));
comment on column purchasing.outbound_messages.source_table is
  'Tabla del registro que lo originó: purchase_orders, payments, payment_orders, price_lists (el pedido de la lista nueva), menu_alert_digests (el mail de alarmas de la carta), menu_weekly_reports (el informe semanal), menu_invoice_drift_notices (el aviso de la factura) sales_notices (los avisos de ventas, ADR-0077 y ADR-0079), menu_monthly_reports (el informe mensual de la matriz) o menu_cover_notices (el aviso de la contribución por cubierto, ADR-0080).';
comment on table purchasing.outbound_messages is
  'Mensajes que el sistema manda desde la cuenta de la empresa: el pedido de la lista nueva a los proveedores (ADR-0072), los mails de la carta a las personas del grupo (alarmas, informe semanal y aviso de factura, ADR-0076) los avisos de ventas (ADR-0077) y el informe mensual y el aviso por cubierto de la matriz (ADR-0080). Las órdenes de compra y de pago quedan en cola (decisión de Joaco). Nunca se mandan desde el usuario de quien pidió.';

create or replace function purchasing.dispatchable(p_source_table text, p_channel purchasing.channel)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p_channel = 'email'
         and p_source_table in ('price_lists', 'menu_alert_digests', 'menu_weekly_reports', 'menu_invoice_drift_notices',
                                'sales_notices', 'menu_monthly_reports', 'menu_cover_notices')
$$;
comment on function purchasing.dispatchable(text, purchasing.channel) is
  'Interna: si el despacho manda ese tipo de mensaje (los pedidos de lista, los mails de la carta y los avisos de ventas, por correo).';

drop index purchasing.outbound_messages_ready_idx;
create index outbound_messages_ready_idx on purchasing.outbound_messages (next_attempt_at)
  where status = 'queued' and deleted_at is null and channel = 'email'
    and source_table in ('price_lists', 'menu_alert_digests', 'menu_weekly_reports', 'menu_invoice_drift_notices',
                         'sales_notices', 'menu_monthly_reports', 'menu_cover_notices');

create or replace function purchasing.trigger_dispatch()
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_url    text;
  v_secret text;
begin
  if not exists (select 1 from purchasing.outbound_messages m
                  where m.status = 'queued' and m.deleted_at is null and m.next_attempt_at <= now()
                    -- La lista escrita (la misma que purchasing.dispatchable): así usa outbound_messages_ready_idx.
                    and m.channel = 'email'
                    and m.source_table in ('price_lists', 'menu_alert_digests', 'menu_weekly_reports',
                                           'menu_invoice_drift_notices', 'sales_notices', 'menu_monthly_reports', 'menu_cover_notices')) then
    return false;
  end if;
  select decrypted_secret into v_url from vault.decrypted_secrets where name = 'dispatch_url';
  select decrypted_secret into v_secret from vault.decrypted_secrets where name = 'dispatch_secret';
  if v_url is null or v_secret is null then
    return false;
  end if;
  perform net.http_post(url := v_url, body := '{}'::jsonb,
                        headers := jsonb_build_object('content-type', 'application/json',
                                                      'x-dispatch-secret', v_secret),
                        timeout_milliseconds := 30000);
  return true;
end
$$;
comment on function purchasing.trigger_dispatch() is
  'Trabajo cada 10 minutos: si hay mails para mandar (pedidos de lista, mails de la carta o avisos de ventas) y el ambiente tiene en Vault dispatch_url y dispatch_secret, llama a la función de envío (dispatch-messages). Si no, no hace nada.';

create or replace function purchasing.next_messages_to_send(p_limit integer default 20)
returns table (id uuid, target text, subject text, body text)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id    uuid;
  v_limit integer;
  v_taken integer;
begin
  -- Un cambio con la clave de servidor declara su motivo y su origen (la función de envío).
  perform core.set_change_context('Envío del pedido de lista', 'edge_function');

  -- a) Lo que ya no corresponde se cancela. Pedido de lista: la lista se reemplazó o se anuló, o el proveedor se dio
  --    de baja, se desactivó o ya no tiene correo. Mail de la carta o aviso de ventas: la cuenta ya no está activa.
  update purchasing.outbound_messages m
     set status = 'cancelled'
    from purchasing.price_lists l
    join catalog.suppliers s on s.id = l.supplier_id
   where m.source_table = 'price_lists' and m.channel = 'email' and m.status = 'queued' and m.deleted_at is null
     and l.id = m.source_id
     and (l.status <> 'accepted' or l.deleted_at is not null or s.deleted_at is not null or not s.is_active
          or purchasing.price_list_request_email(s.id) is null);
  perform core.set_change_context('Envío de mails de la carta', 'edge_function');
  update purchasing.outbound_messages m
     set status = 'cancelled'
   where m.source_table in ('menu_alert_digests', 'menu_weekly_reports', 'menu_invoice_drift_notices', 'sales_notices', 'menu_monthly_reports', 'menu_cover_notices')
     and m.channel = 'email' and m.status = 'queued' and m.deleted_at is null
     -- Son resúmenes y avisos del día o de la semana: con más de 48 horas no sirven, y la persona pudo dejar de ver ese
     -- local (por ejemplo, si los mails esperaron en la cola a que se configure el Gmail). Lo de hoy está en la pantalla.
     and (m.created_at < now() - interval '48 hours'
          or not exists (select 1 from core.user_profiles p
                          where lower(p.email) = lower(m.target) and p.status = 'active' and p.deleted_at is null));

  -- b) Si el proveedor cambió el correo, el pedido va al actual.
  perform core.set_change_context('Envío del pedido de lista', 'edge_function');
  update purchasing.outbound_messages m
     set target = purchasing.price_list_request_email(l.supplier_id)
    from purchasing.price_lists l
   where m.source_table = 'price_lists' and m.channel = 'email' and m.status = 'queued' and m.deleted_at is null
     and l.id = m.source_id
     and m.target is distinct from purchasing.price_list_request_email(l.supplier_id);

  -- c) Trabado al quinto intento (la función se cortó antes de marcarlo y venció la reserva): «falló» y, si es un
  --    pedido de lista, aviso a Compras.
  for v_id in
    update purchasing.outbound_messages m
       set status = 'failed', last_error = coalesce(m.last_error, 'El envío se cortó sin respuesta')
     where purchasing.dispatchable(m.source_table, m.channel) and m.status = 'queued' and m.deleted_at is null
       and m.attempts >= 5 and m.next_attempt_at <= now()
    returning m.id
  loop
    if (select o.source_table from purchasing.outbound_messages o where o.id = v_id) = 'price_lists' then
      perform purchasing.notify_request_failed(v_id);
    end if;
  end loop;

  -- d) Toma hasta p_limit y los reserva 10 minutos, sumando el intento: dos corridas no mandan lo mismo. Primero los
  --    pedidos de lista y después los mails de la carta y de ventas, cada uno con su motivo en la auditoría.
  v_limit := least(greatest(coalesce(p_limit, 20), 1), 50);
  perform core.set_change_context('Envío del pedido de lista', 'edge_function');
  return query
  with picked as (
    select m.id from purchasing.outbound_messages m
     where m.status = 'queued' and m.deleted_at is null and m.next_attempt_at <= now()
       and m.source_table = 'price_lists' and m.channel = 'email' and m.attempts < 5
     order by m.next_attempt_at, m.created_at
     limit v_limit
     for update skip locked)
  update purchasing.outbound_messages m
     set attempts = m.attempts + 1, next_attempt_at = now() + interval '10 minutes'
    from picked
   where m.id = picked.id
  returning m.id, m.target, m.subject, m.body;
  get diagnostics v_taken = row_count;
  if v_taken >= v_limit then
    return;
  end if;
  perform core.set_change_context('Envío de mails de la carta', 'edge_function');
  return query
  with picked as (
    select m.id from purchasing.outbound_messages m
     where m.status = 'queued' and m.deleted_at is null and m.next_attempt_at <= now()
       and m.channel = 'email'
       and m.source_table in ('menu_alert_digests', 'menu_weekly_reports', 'menu_invoice_drift_notices', 'sales_notices', 'menu_monthly_reports', 'menu_cover_notices')
       and m.attempts < 5
     order by m.next_attempt_at, m.created_at
     limit v_limit - v_taken
     for update skip locked)
  update purchasing.outbound_messages m
     set attempts = m.attempts + 1, next_attempt_at = now() + interval '10 minutes'
    from picked
   where m.id = picked.id
  returning m.id, m.target, m.subject, m.body;
end
$$;
comment on function purchasing.next_messages_to_send(integer) is
  'Para la función de envío (clave de servicio): cancela lo que ya no corresponde (pedidos de lista de una lista reemplazada o de un proveedor sin correo; mails de la carta y avisos de ventas a una cuenta que ya no está activa o con más de 48 horas), lleva los pedidos al correo actual del proveedor, pasa a «falló» lo trabado al quinto intento y toma hasta p_limit mails listos, sumando el intento y reservándolos 10 minutos. Las órdenes de compra y de pago no salen (decisión de Joaco).';
