-- Fase 4, Prompt 5B (ADR-0079): ventas ordenadas, tope diario de consultas y mapeo de productos a platos.
--   Sobre la 5A (ADR-0077): con la estructura real de TapTapChef (docs/fases/fase-4-taptapchef-estructura.md) y los
--   controles del 2026-12-04, ordena desde lo crudo los turnos, los renglones de venta, los comprobantes y los productos;
--   suma el tope de 50 consultas por día de la clave; el mapeo producto → plato (el Gerente confirma), la cobertura y el
--   aviso de productos sin plato (MAPEO_FALTANTE).
--
-- Decisiones de Joaco (2026-12-04):
--   - MAPEO_FALTANTE es un aviso aparte (campana y mail al Gerente, una vez por día), no una alarma de la carta.
--   - Solo de noche: por defecto se pide lo de ayer; la consulta de día queda como opción, dentro del tope.
--   - La cobertura va en una quinta tarjeta del Inicio de Precios y Carta.
-- Lo que mostraron los controles (tienda ragu, 2026-12-01):
--   - bodyid es único por renglón: es la clave del renglón (caso 16);
--   - el total del ticket es la suma de sus renglones y cada renglón es cantidad x unitario;
--   - los renglones con precio negativo son descuentos o ajustes (no se mapean); los de $0 no mueven la cobertura;
--   - la nota de crédito es el tipo «NC…» (NCB) con total negativo, y su ticket puede ser de otro día;
--   - productosweb es solo la carta web (39 % de lo vendido): los productos salen sobre todo de los renglones.
-- Lo importado sigue sin auditoría fila por fila (ADR-0077): la traza es lo crudo. El mapeo es configuración y se audita.

-- ---------------------------------------------------------------------------
-- 1. Permiso
-- ---------------------------------------------------------------------------
do $$
begin
  perform core.set_change_context('Permisos de Ventas: mapeo de productos (Fase 4, ADR-0079)', 'maintenance');
  insert into core.permissions (code, module, action, name, sort_order, description, is_sensitive) values
    ('sales.map_items', 'sales', 'map_items', 'Mapear productos de TapTapChef', 30,
     'Decir a qué plato de la carta corresponde cada producto que se vende en TapTapChef. Sin mapeo, la venta de ese producto no cuenta para los márgenes.', false);
  -- Plan de la Fase 4 (sección 9): el Gerente en su local, Dirección y el Controller. El superadmin, por la regla G2.
  insert into core.role_permissions (role_id, permission_id)
  select r.id, p.id
    from (values ('restaurant_manager'), ('general_management'), ('controller'), ('superadmin')) as v (role_code)
    join core.roles r on r.code = v.role_code and r.deleted_at is null
    join core.permissions p on p.code = 'sales.map_items' and p.deleted_at is null;
end
$$;

comment on table sales.pos_stores is
  'El ID de tienda de cada local en el POS (lo da TapTapChef). Sin tienda, el local no sincroniza y la pestaña Ventas lo dice. Lo carga solo Dirección (sales.manage_stores, ADR-0077): con el ID de un local se traen sus ventas.';

-- ---------------------------------------------------------------------------
-- 2. La cola: solo de noche por defecto, prioridad y tope diario
-- ---------------------------------------------------------------------------
alter table sales.sync_settings alter column day_every_hours set default 0;
comment on column sales.sync_settings.day_every_hours is
  'Cada cuántas horas se piden durante el día los tickets y las ventas de hoy (2, 4 o 6); 0 = solo la corrida de la noche (por defecto, decisión de Joaco del 2026-12-04: TapTapChef sube las ventas al cerrar el turno).';
do $$
begin
  perform core.set_change_context('Ventas solo de noche por defecto (decisión de Joaco, ADR-0079)', 'maintenance');
  update sales.sync_settings set day_every_hours = 0 where deleted_at is null and day_every_hours <> 0;
end
$$;

alter table sales.sync_clocks add column daily_limit integer check (daily_limit is null or daily_limit > 0);
comment on column sales.sync_clocks.daily_limit is
  'Cuántas consultas por día admite la credencial (TapTapChef: 50). Se cuenta en las últimas 24 horas, así cumple con cualquier hora de reinicio y cuenta también las rechazadas. Vacío: sin tope (las tiendas «archivo»).';
update sales.sync_clocks set daily_limit = 50 where source = 'taptapchef';

-- Cada consulta que sale, para contar el tope (las consultas se reintentan y su started_at se pisa).
create table sales.pos_request_log (
  id            uuid primary key default gen_random_uuid(),
  source        sales.pos_source not null,
  request_id    uuid references sales.pos_sync_requests (id) on delete set null,
  requested_at  timestamptz not null default clock_timestamp()
);
create index pos_request_log_source_at_idx on sales.pos_request_log (source, requested_at desc);
create index pos_request_log_request_idx on sales.pos_request_log (request_id);
comment on table sales.pos_request_log is
  'Técnica: cada consulta que salió hacia el POS, aceptada o rechazada, para respetar el tope diario de la credencial (ADR-0079). Se borra lo de más de 2 días. No se lee desde la app ni se audita.';
comment on column sales.pos_request_log.id is 'Identificador.';
comment on column sales.pos_request_log.source is 'POS de la credencial.';
comment on column sales.pos_request_log.request_id is 'La consulta de la cola (vacía si se borró: igual cuenta para el tope).';
comment on column sales.pos_request_log.requested_at is 'Cuándo salió.';
alter table sales.pos_request_log enable row level security;
revoke all on sales.pos_request_log from public, anon, authenticated, service_role;

alter table sales.pos_sync_requests add column priority smallint not null default 3 check (priority in (1, 2, 3));
comment on column sales.pos_sync_requests.priority is
  'Orden en la cola: 1 la noche (lo de ayer), 2 un turno que no cerró y se vuelve a pedir, 3 lo del día. Lo del día solo sale si sobran más de 10 consultas del tope.';
create index pos_sync_requests_priority_idx on sales.pos_sync_requests (priority, next_attempt_at, created_at)
  where status = 'queued';

alter table sales.pos_tickets add column shift_ref text check (shift_ref is null or length(shift_ref) <= 40);
comment on column sales.pos_tickets.shift_ref is 'Turno del POS (turnoid): con esto se controla cada turno contra su informe.';
create index pos_tickets_shift_idx on sales.pos_tickets (store_id, shift_ref) where shift_ref is not null;

-- ---------------------------------------------------------------------------
-- 3. Tablas nuevas
-- ---------------------------------------------------------------------------
-- Los productos del POS de cada tienda (de la carta web y, sobre todo, de los renglones vendidos).
create table sales.pos_products (
  id               uuid primary key default gen_random_uuid(),
  group_id         uuid not null references org.groups (id) on delete restrict,
  restaurant_id    uuid not null,
  store_id         uuid not null,
  external_id      text not null check (length(external_id) between 1 and 64),
  pos_name         text not null check (length(pos_name) between 1 and 120),
  pos_category     text check (pos_category is null or length(pos_category) <= 120),
  list_price       numeric(14,4),
  list_price_2     numeric(14,4),
  currency         text not null default 'ARS' check (currency = 'ARS'),
  is_enabled       boolean,
  open_price       boolean,
  in_catalog       boolean not null default false,
  name_seen_at     timestamptz,
  previous_name    text check (previous_name is null or length(previous_name) <= 120),
  name_changed_at  timestamptz,
  first_seen_at    timestamptz not null default now(),
  last_seen_at     timestamptz not null default now(),
  raw_payload_id   uuid not null references sales.pos_raw_payloads (id) on delete restrict,
  constraint pos_products_id_group_key unique (id, group_id),
  constraint pos_products_store_fkey foreign key (store_id, group_id)
    references sales.pos_stores (id, group_id) on delete restrict,
  constraint pos_products_restaurant_fkey foreign key (restaurant_id, group_id)
    references org.restaurants (id, group_id) on delete restrict
);
create unique index pos_products_external_key on sales.pos_products (store_id, external_id);
create index pos_products_restaurant_idx on sales.pos_products (restaurant_id);
create index pos_products_raw_idx on sales.pos_products (raw_payload_id);
create index pos_products_group_idx on sales.pos_products (group_id);
comment on table sales.pos_products is
  'Los productos del POS de cada tienda, uno por código (caso 16). Salen de la carta web (productosweb, que manda el nombre) y de los renglones vendidos (la mayoría no está en la carta web). Importados: la traza es su crudo (ADR-0077).';
comment on column sales.pos_products.id is 'Identificador.';
comment on column sales.pos_products.group_id is 'Grupo.';
comment on column sales.pos_products.restaurant_id is 'Local.';
comment on column sales.pos_products.store_id is 'Tienda.';
comment on column sales.pos_products.external_id is 'Código del producto en el POS (codigo / productocode).';
comment on column sales.pos_products.pos_name is 'Nombre en el POS. Si está en la carta web, manda ese; si no, el del último renglón.';
comment on column sales.pos_products.pos_category is 'Rubro en el POS.';
comment on column sales.pos_products.list_price is 'Precio en la carta web (price).';
comment on column sales.pos_products.currency is 'Moneda de los precios (por ahora, solo pesos).';
comment on column sales.pos_products.list_price_2 is 'Segundo precio en la carta web (price2). Se guarda; su uso queda para cuando TapTapChef diga qué es.';
comment on column sales.pos_products.is_enabled is 'Si está activo en la carta web.';
comment on column sales.pos_products.open_price is 'Si se vende sin precio fijo (ventasinprecio).';
comment on column sales.pos_products.in_catalog is 'Si apareció en la carta web (productosweb).';
comment on column sales.pos_products.name_seen_at is 'De cuándo es el nombre guardado (una respuesta vieja no lo pisa).';
comment on column sales.pos_products.previous_name is 'El nombre anterior, si cambió.';
comment on column sales.pos_products.name_changed_at is 'Cuándo cambió el nombre por última vez.';
comment on column sales.pos_products.first_seen_at is 'Cuándo apareció por primera vez (lo pone la base).';
comment on column sales.pos_products.last_seen_at is 'Cuándo se vio por última vez.';
comment on column sales.pos_products.raw_payload_id is 'De qué respuesta salió la última versión.';

-- Los renglones de venta: solo de inserción. Una anulación es un renglón nuevo que anula a otro (caso 12).
create table sales.pos_ticket_lines (
  id              uuid primary key default gen_random_uuid(),
  group_id        uuid not null references org.groups (id) on delete restrict,
  restaurant_id   uuid not null,
  store_id        uuid not null,
  external_id     text not null check (length(external_id) between 1 and 80),
  ticket_ref      text not null check (length(ticket_ref) between 1 and 64),
  head_ref        text check (head_ref is null or length(head_ref) <= 64),
  shift_ref       text check (shift_ref is null or length(shift_ref) <= 40),
  ordered_at      timestamptz not null,
  uploaded_at     timestamptz,
  pos_product_id  uuid not null,
  product_name    text check (product_name is null or length(product_name) <= 120),
  type_name       text check (type_name is null or length(type_name) <= 60),
  quantity        numeric(14,4) not null,
  unit_amount     numeric(14,4) not null,
  charged_amount  numeric(14,4) not null,
  currency        text not null default 'ARS' check (currency = 'ARS'),
  -- Un precio negativo es un descuento o un ajuste: no es un plato y no se mapea.
  is_adjustment   boolean generated always as (unit_amount < 0) stored,
  voids_id        uuid references sales.pos_ticket_lines (id) on delete restrict,
  fiscal_doc_id   uuid,
  raw_payload_id  uuid references sales.pos_raw_payloads (id) on delete restrict,
  created_at      timestamptz not null default now(),
  constraint pos_ticket_lines_store_fkey foreign key (store_id, group_id)
    references sales.pos_stores (id, group_id) on delete restrict,
  constraint pos_ticket_lines_restaurant_fkey foreign key (restaurant_id, group_id)
    references org.restaurants (id, group_id) on delete restrict,
  constraint pos_ticket_lines_product_fkey foreign key (pos_product_id, group_id)
    references sales.pos_products (id, group_id) on delete restrict,
  -- Lo que llega del POS trae su crudo; lo que genera una nota de crédito, su comprobante.
  constraint pos_ticket_lines_origin_check check (raw_payload_id is not null or fiscal_doc_id is not null)
);
create unique index pos_ticket_lines_external_key on sales.pos_ticket_lines (store_id, external_id);
create index pos_ticket_lines_restaurant_at_idx on sales.pos_ticket_lines (restaurant_id, ordered_at desc);
create index pos_ticket_lines_ticket_idx on sales.pos_ticket_lines (store_id, ticket_ref);
create index pos_ticket_lines_product_idx on sales.pos_ticket_lines (pos_product_id, ordered_at desc);
-- Un renglón se anula una sola vez (dos notas de crédito del mismo ticket no lo restan dos veces).
create unique index pos_ticket_lines_voids_key on sales.pos_ticket_lines (voids_id) where voids_id is not null;
create index pos_ticket_lines_fiscal_idx on sales.pos_ticket_lines (fiscal_doc_id) where fiscal_doc_id is not null;
create index pos_ticket_lines_raw_idx on sales.pos_ticket_lines (raw_payload_id);
create index pos_ticket_lines_group_idx on sales.pos_ticket_lines (group_id);
comment on table sales.pos_ticket_lines is
  'Los renglones de venta del POS (tabla ventas), uno por bodyid: pedir dos veces la misma fecha no duplica (caso 16). Solo de inserción: una nota de crédito agrega renglones que anulan a los originales (voids_id) sin tocarlos (caso 12, regla 7.12). Los tableros usan ordered_at (la venta).';
comment on column sales.pos_ticket_lines.id is 'Identificador.';
comment on column sales.pos_ticket_lines.group_id is 'Grupo.';
comment on column sales.pos_ticket_lines.restaurant_id is 'Local.';
comment on column sales.pos_ticket_lines.store_id is 'Tienda.';
comment on column sales.pos_ticket_lines.external_id is 'Id del renglón en el POS (bodyid). Los que genera una nota de crédito llevan «NC-…».';
comment on column sales.pos_ticket_lines.ticket_ref is 'Id del ticket en el POS (ticketid).';
comment on column sales.pos_ticket_lines.head_ref is 'Id de la comanda en el POS (headid): agrupa renglones de un mismo pedido dentro del ticket.';
comment on column sales.pos_ticket_lines.shift_ref is 'Turno del POS (turnoid).';
comment on column sales.pos_ticket_lines.ordered_at is 'Cuándo se pidió (orderdate). Una venta que se sube tarde entra con esta fecha.';
comment on column sales.pos_ticket_lines.uploaded_at is 'Cuándo llegó a la nube del POS (uploaddate).';
comment on column sales.pos_ticket_lines.pos_product_id is 'Producto del POS.';
comment on column sales.pos_ticket_lines.product_name is 'Nombre del producto en el renglón, como vino.';
comment on column sales.pos_ticket_lines.type_name is 'Tipo de venta (salon, delivery, web…): el canal sale de la equivalencia.';
comment on column sales.pos_ticket_lines.quantity is 'Cantidad (negativa si es una devolución o una anulación).';
comment on column sales.pos_ticket_lines.unit_amount is 'Precio unitario cobrado (negativo en un descuento).';
comment on column sales.pos_ticket_lines.charged_amount is 'Total del renglón: cantidad x unitario.';
comment on column sales.pos_ticket_lines.is_adjustment is 'Si es un descuento o un ajuste (precio negativo): no se mapea y no cuenta para la cobertura.';
comment on column sales.pos_ticket_lines.voids_id is 'El renglón que anula (lo genera una nota de crédito).';
comment on column sales.pos_ticket_lines.fiscal_doc_id is 'La nota de crédito que lo generó.';
comment on column sales.pos_ticket_lines.raw_payload_id is 'De qué respuesta salió.';
comment on column sales.pos_ticket_lines.created_at is 'Cuándo entró (lo pone la base).';

-- Los comprobantes fiscales: facturas y notas de crédito.
create table sales.pos_fiscal_docs (
  id              uuid primary key default gen_random_uuid(),
  group_id        uuid not null references org.groups (id) on delete restrict,
  restaurant_id   uuid not null,
  store_id        uuid not null,
  doc_type        text not null check (length(doc_type) between 1 and 10),
  invoice_ref     text not null check (length(invoice_ref) between 1 and 60),
  ticket_ref      text check (ticket_ref is null or length(ticket_ref) <= 64),
  shift_ref       text check (shift_ref is null or length(shift_ref) <= 40),
  issued_at       timestamptz not null,
  uploaded_at     timestamptz,
  net_amount      numeric(14,4),
  vat_amount      numeric(14,4),
  total_amount    numeric(14,4) not null,
  currency        text not null default 'ARS' check (currency = 'ARS'),
  cae             text check (cae is null or length(cae) <= 30),
  cae_date        date,
  is_credit_note  boolean generated always as (doc_type ~* '^NC') stored,
  applied_at      timestamptz,
  apply_result    text check (apply_result is null or apply_result in ('voided', 'partial')),
  raw_payload_id  uuid not null references sales.pos_raw_payloads (id) on delete restrict,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  constraint pos_fiscal_docs_id_group_key unique (id, group_id),
  constraint pos_fiscal_docs_store_fkey foreign key (store_id, group_id)
    references sales.pos_stores (id, group_id) on delete restrict,
  constraint pos_fiscal_docs_restaurant_fkey foreign key (restaurant_id, group_id)
    references org.restaurants (id, group_id) on delete restrict
);
create unique index pos_fiscal_docs_external_key on sales.pos_fiscal_docs (store_id, doc_type, invoice_ref);
create index pos_fiscal_docs_ticket_idx on sales.pos_fiscal_docs (store_id, ticket_ref);
create index pos_fiscal_docs_pending_idx on sales.pos_fiscal_docs (store_id) where is_credit_note and applied_at is null;
create index pos_fiscal_docs_restaurant_idx on sales.pos_fiscal_docs (restaurant_id, issued_at desc);
create index pos_fiscal_docs_raw_idx on sales.pos_fiscal_docs (raw_payload_id);
create index pos_fiscal_docs_group_idx on sales.pos_fiscal_docs (group_id);
alter table sales.pos_ticket_lines add constraint pos_ticket_lines_fiscal_fkey foreign key (fiscal_doc_id, group_id)
  references sales.pos_fiscal_docs (id, group_id) on delete restrict;
comment on table sales.pos_fiscal_docs is
  'Los comprobantes del POS (tabla fiscales): facturas y notas de crédito, uno por tienda, tipo y número. El CUIT y la razón social del cliente no se guardan acá: quedan solo en lo crudo, que la app no lee (ADR-0079). Una nota de crédito anula su ticket (caso 12).';
comment on column sales.pos_fiscal_docs.id is 'Identificador.';
comment on column sales.pos_fiscal_docs.group_id is 'Grupo.';
comment on column sales.pos_fiscal_docs.restaurant_id is 'Local.';
comment on column sales.pos_fiscal_docs.store_id is 'Tienda.';
comment on column sales.pos_fiscal_docs.doc_type is 'Tipo de comprobante (codigocte): FCA, FCB, NCB…';
comment on column sales.pos_fiscal_docs.invoice_ref is 'Número del comprobante (factura).';
comment on column sales.pos_fiscal_docs.ticket_ref is 'Ticket del POS al que corresponde (en una nota de crédito, el que anula; puede ser de otro día).';
comment on column sales.pos_fiscal_docs.shift_ref is 'Turno del POS.';
comment on column sales.pos_fiscal_docs.issued_at is 'Cuándo se emitió (fiscaldate).';
comment on column sales.pos_fiscal_docs.uploaded_at is 'Cuándo llegó a la nube del POS.';
comment on column sales.pos_fiscal_docs.net_amount is 'Neto.';
comment on column sales.pos_fiscal_docs.vat_amount is 'IVA.';
comment on column sales.pos_fiscal_docs.total_amount is 'Total (negativo en una nota de crédito).';
comment on column sales.pos_fiscal_docs.cae is 'CAE de ARCA.';
comment on column sales.pos_fiscal_docs.cae_date is 'Vencimiento del CAE.';
comment on column sales.pos_fiscal_docs.is_credit_note is 'Si es una nota de crédito (tipo NC…).';
comment on column sales.pos_fiscal_docs.applied_at is 'Cuándo se aplicó la nota de crédito a su ticket. Vacío: todavía no llegó el ticket.';
comment on column sales.pos_fiscal_docs.apply_result is 'voided: anuló todos los renglones del ticket; partial: quedó como un ajuste negativo del ticket.';
comment on column sales.pos_fiscal_docs.raw_payload_id is 'De qué respuesta salió.';
comment on column sales.pos_fiscal_docs.created_at is 'Cuándo llegó (lo pone la base).';
comment on column sales.pos_fiscal_docs.updated_at is 'Cuándo cambió (lo pone la base).';

-- Los turnos del POS, con su informe de cierre.
create table sales.pos_shifts (
  id                    uuid primary key default gen_random_uuid(),
  group_id              uuid not null references org.groups (id) on delete restrict,
  restaurant_id         uuid not null,
  store_id              uuid not null,
  external_id           text not null check (length(external_id) between 1 and 40),
  opened_at             timestamptz,
  closed_at             timestamptz,
  uploaded_at           timestamptz,
  report_total_amount   numeric(14,4),
  report_covers         integer check (report_covers is null or report_covers >= 0),
  tickets_total_amount  numeric(14,4),
  currency              text not null default 'ARS' check (currency = 'ARS'),
  check_status          text not null default 'pending'
                          check (check_status in ('pending', 'rechecking', 'ok', 'mismatch')),
  checked_at            timestamptz,
  raw_payload_id        uuid not null references sales.pos_raw_payloads (id) on delete restrict,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  constraint pos_shifts_store_fkey foreign key (store_id, group_id)
    references sales.pos_stores (id, group_id) on delete restrict,
  constraint pos_shifts_restaurant_fkey foreign key (restaurant_id, group_id)
    references org.restaurants (id, group_id) on delete restrict
);
create unique index pos_shifts_external_key on sales.pos_shifts (store_id, external_id);
create index pos_shifts_check_idx on sales.pos_shifts (store_id) where check_status in ('pending', 'rechecking');
create index pos_shifts_restaurant_idx on sales.pos_shifts (restaurant_id, closed_at desc);
create index pos_shifts_raw_idx on sales.pos_shifts (raw_payload_id);
create index pos_shifts_group_idx on sales.pos_shifts (group_id);
comment on table sales.pos_shifts is
  'Los turnos del POS (tabla turnos), uno por tienda y turnoid. Cada uno se controla contra sus tickets: si el informe no cierra, se vuelven a pedir los tickets y las ventas de ese turno una sola vez; si sigue sin cerrar, queda «no cierra» en Ventas.';
comment on column sales.pos_shifts.id is 'Identificador.';
comment on column sales.pos_shifts.group_id is 'Grupo.';
comment on column sales.pos_shifts.restaurant_id is 'Local.';
comment on column sales.pos_shifts.store_id is 'Tienda.';
comment on column sales.pos_shifts.external_id is 'Id del turno en el POS (turnoid).';
comment on column sales.pos_shifts.opened_at is 'Desde (desde).';
comment on column sales.pos_shifts.closed_at is 'Hasta (hasta).';
comment on column sales.pos_shifts.uploaded_at is 'Cuándo llegó a la nube del POS.';
comment on column sales.pos_shifts.report_total_amount is 'Total vendido según el informe de cierre (info.sales.totalmonto).';
comment on column sales.pos_shifts.report_covers is 'Cubiertos de salón según el informe (info.sales.salonseats).';
comment on column sales.pos_shifts.tickets_total_amount is 'Suma de los tickets del turno en el último control.';
comment on column sales.pos_shifts.check_status is 'pending: sin controlar; rechecking: no cerró y se volvió a pedir; ok: cierra; mismatch: sigue sin cerrar.';
comment on column sales.pos_shifts.checked_at is 'Cuándo se controló por última vez.';
comment on column sales.pos_shifts.raw_payload_id is 'De qué respuesta salió la última versión.';
comment on column sales.pos_shifts.created_at is 'Cuándo llegó (lo pone la base).';
comment on column sales.pos_shifts.updated_at is 'Cuándo cambió (lo pone la base).';

-- El mapeo producto del POS → plato de la carta (lo confirma el Gerente). Configuración: se audita.
create table sales.pos_mappings (
  id                  uuid primary key default gen_random_uuid(),
  group_id            uuid not null references org.groups (id) on delete restrict,
  restaurant_id       uuid not null,
  pos_product_id      uuid not null,
  menu_item_id        uuid not null,
  factor              numeric(10,4) not null default 1 check (factor > 0),
  is_active           boolean not null default true,
  confirmed_pos_name  text not null check (length(confirmed_pos_name) between 1 and 120),
  confirmed_at        timestamptz not null default now(),
  created_at          timestamptz not null default now(),
  created_by          uuid references core.actors (id) on delete restrict,
  updated_at          timestamptz not null default now(),
  updated_by          uuid references core.actors (id) on delete restrict,
  deleted_at          timestamptz,
  deleted_by          uuid references core.actors (id) on delete restrict,
  constraint pos_mappings_product_fkey foreign key (pos_product_id, group_id)
    references sales.pos_products (id, group_id) on delete restrict,
  constraint pos_mappings_item_fkey foreign key (menu_item_id, group_id)
    references menu.menu_items (id, group_id) on delete restrict,
  constraint pos_mappings_restaurant_fkey foreign key (restaurant_id, group_id)
    references org.restaurants (id, group_id) on delete restrict
);
create unique index pos_mappings_active_key on sales.pos_mappings (pos_product_id)
  where is_active and deleted_at is null;
create index pos_mappings_product_idx on sales.pos_mappings (pos_product_id, group_id);
create index pos_mappings_item_idx on sales.pos_mappings (menu_item_id, group_id);
create index pos_mappings_restaurant_idx on sales.pos_mappings (restaurant_id, group_id);
create index pos_mappings_group_idx on sales.pos_mappings (group_id);
comment on table sales.pos_mappings is
  'A qué plato de la carta corresponde cada producto del POS en un local (lo confirma el Gerente, ADR-0079). Un producto tiene un solo mapeo activo; cambiarlo desactiva el anterior (queda la historia). Sin mapeo, su venta no cuenta para los márgenes y el rubro no genera matriz (caso 15).';
comment on column sales.pos_mappings.group_id is 'Grupo.';
comment on column sales.pos_mappings.restaurant_id is 'Local del producto.';
comment on column sales.pos_mappings.pos_product_id is 'Producto del POS.';
comment on column sales.pos_mappings.menu_item_id is 'Plato de la carta.';
comment on column sales.pos_mappings.factor is 'Cuántos platos es una unidad del producto (1 por defecto).';
comment on column sales.pos_mappings.is_active is 'Si es el mapeo vigente.';
comment on column sales.pos_mappings.confirmed_pos_name is 'El nombre que tenía el producto en el POS cuando se confirmó: si cambia, avisa.';
comment on column sales.pos_mappings.confirmed_at is 'Cuándo se confirmó por última vez.';

-- ---------------------------------------------------------------------------
-- 4. Control, auditoría y RLS
-- ---------------------------------------------------------------------------
do $$
declare
  t text;
begin
  -- El mapeo: control, auditoría y lectura.
  alter table sales.pos_mappings enable row level security;
  revoke all on sales.pos_mappings from public, anon, authenticated, service_role;
  grant select on sales.pos_mappings to authenticated;
  create trigger set_control_columns before insert or update on sales.pos_mappings
    for each row execute function core.set_control_columns();
  create trigger log_change after insert or update or delete on sales.pos_mappings
    for each row execute function audit.log_change();
  create trigger reject_truncate before truncate on sales.pos_mappings
    for each statement execute function core.reject_truncate();
  comment on column sales.pos_mappings.id is 'Identificador.';
  comment on column sales.pos_mappings.created_at is 'Cuándo se creó (lo pone la base).';
  comment on column sales.pos_mappings.created_by is 'Quién lo creó (lo pone la base).';
  comment on column sales.pos_mappings.updated_at is 'Cuándo se cambió por última vez (lo pone la base).';
  comment on column sales.pos_mappings.updated_by is 'Quién lo cambió por última vez (lo pone la base).';
  comment on column sales.pos_mappings.deleted_at is 'Cuándo se borró (borrado lógico). Vacío si está vigente.';
  comment on column sales.pos_mappings.deleted_by is 'Quién lo borró (lo pone la base).';
  -- Lo importado: RLS siempre, se lee con sales.view; no se audita fila por fila (la traza es lo crudo).
  foreach t in array array['pos_products', 'pos_ticket_lines', 'pos_fiscal_docs', 'pos_shifts'] loop
    execute format('alter table sales.%I enable row level security', t);
    execute format('revoke all on sales.%I from public, anon, authenticated, service_role', t);
    execute format('grant select on sales.%I to authenticated', t);
    execute format(
      'create trigger reject_truncate before truncate on sales.%I
         for each statement execute function core.reject_truncate()', t);
    execute format(
      'create policy %I on sales.%I for select to authenticated
         using (restaurant_id in (select core.permitted_restaurant_ids(%L)))', t || '_select', t, 'sales.view');
  end loop;
end
$$;
create policy pos_mappings_select on sales.pos_mappings for select to authenticated
  using (deleted_at is null and restaurant_id in (select core.permitted_restaurant_ids('sales.view')));
-- Los renglones no se cambian ni se borran: una anulación es un renglón nuevo.
create trigger reject_change before update or delete on sales.pos_ticket_lines
  for each row execute function sales.reject_change();
-- El updated_at de lo que sí se actualiza (comprobantes y turnos), conservando cuándo llegó.
create trigger touch_row before update on sales.pos_fiscal_docs for each row execute function sales.touch_ticket();
create trigger touch_row before update on sales.pos_shifts for each row execute function sales.touch_ticket();

-- ---------------------------------------------------------------------------
-- 5. Ordenar desde lo crudo
-- ---------------------------------------------------------------------------
-- La lista de cada respuesta: productosweb llega como «productos» (estructura real); las demás, con su nombre.
create function sales.payload_rows(p_table sales.pos_table, p_payload jsonb)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select case when jsonb_typeof(p_payload -> (case p_table when 'productosweb' then 'productos' else p_table::text end))
                   = 'array'
              then p_payload -> (case p_table when 'productosweb' then 'productos' else p_table::text end)
              else '[]'::jsonb end
$$;
comment on function sales.payload_rows(sales.pos_table, jsonb) is
  'Interna: la lista de registros de una respuesta del POS (productosweb viene como «productos»). Vacía si no es una lista.';
revoke execute on function sales.payload_rows(sales.pos_table, jsonb) from public;

-- Un producto por código (lo crea si es nuevo). El nombre: si está en la carta web, manda ese; si no, el del renglón
-- más nuevo. Si cambió, guarda el anterior.
create function sales.ensure_product(p_store sales.pos_stores, p_code text, p_name text, p_category text,
                                     p_seen_at timestamptz, p_raw_id uuid, p_from_catalog boolean default false)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id   uuid;
  v_code text := left(btrim(p_code), 64);
  v_name text := left(coalesce(nullif(btrim(p_name), ''), btrim(p_code)), 120);
  v_cat  text := left(nullif(btrim(p_category), ''), 120);
begin
  insert into sales.pos_products as p (group_id, restaurant_id, store_id, external_id, pos_name, pos_category,
                                       in_catalog, name_seen_at, raw_payload_id)
  values (p_store.group_id, p_store.restaurant_id, p_store.id, v_code, v_name, v_cat, p_from_catalog, p_seen_at, p_raw_id)
  on conflict (store_id, external_id) do update
     set last_seen_at = now(),
         raw_payload_id = excluded.raw_payload_id,
         pos_category = coalesce(case when p_from_catalog or not p.in_catalog then excluded.pos_category end,
                                 p.pos_category),
         in_catalog = p.in_catalog or p_from_catalog,
         -- El nombre cambia si viene de la carta web, o de un renglón más nuevo de un producto que no está en ella.
         previous_name = case when (p_from_catalog or (not p.in_catalog and (p.name_seen_at is null or p_seen_at is null
                                                                             or p_seen_at >= p.name_seen_at)))
                                   and p.pos_name is distinct from excluded.pos_name
                              then p.pos_name else p.previous_name end,
         name_changed_at = case when (p_from_catalog or (not p.in_catalog and (p.name_seen_at is null or p_seen_at is null
                                                                               or p_seen_at >= p.name_seen_at)))
                                     and p.pos_name is distinct from excluded.pos_name
                                then now() else p.name_changed_at end,
         name_seen_at = case when p_from_catalog or (not p.in_catalog and (p.name_seen_at is null or p_seen_at is null
                                                                           or p_seen_at >= p.name_seen_at))
                             then coalesce(p_seen_at, p.name_seen_at) else p.name_seen_at end,
         pos_name = case when p_from_catalog or (not p.in_catalog and (p.name_seen_at is null or p_seen_at is null
                                                                       or p_seen_at >= p.name_seen_at))
                         then excluded.pos_name else p.pos_name end
  returning id into v_id;
  return v_id;
end
$$;
comment on function sales.ensure_product(sales.pos_stores, text, text, text, timestamptz, uuid, boolean) is
  'Interna: el producto del POS con ese código en la tienda (lo crea si es nuevo). El nombre de la carta web manda; si no está en ella, el del renglón más nuevo. Si el nombre cambia, guarda el anterior y la fecha.';
revoke execute on function sales.ensure_product(sales.pos_stores, text, text, text, timestamptz, uuid, boolean) from public;

-- Cuando cambia el nombre de un producto mapeado, se reevalúan las alarmas de su plato (POS_NAME_CHANGED).
create function sales.recheck_renamed(p_store_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_group uuid;
  v_rest  uuid;
  v_items uuid[];
begin
  select s.group_id, s.restaurant_id into v_group, v_rest from sales.pos_stores s where s.id = p_store_id;
  select array_agg(distinct m.menu_item_id) into v_items
    from sales.pos_mappings m
    join sales.pos_products p on p.id = m.pos_product_id
   where p.store_id = p_store_id and p.name_changed_at = now() and m.is_active and m.deleted_at is null;
  if v_items is not null then
    perform menu.enqueue_alert_check(v_group, 'item', array[v_rest], null, v_items);
  end if;
end
$$;
comment on function sales.recheck_renamed(uuid) is
  'Interna: si en esta transacción cambió el nombre de productos mapeados de la tienda, anota sus platos para reevaluar las alarmas (cambió el nombre en TapTapChef).';
revoke execute on function sales.recheck_renamed(uuid) from public;

-- Tickets: igual que en la 5A, y además el turno (turnoid).
create or replace function sales.normalize_tickets(p_raw_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
set timezone = 'America/Argentina/Buenos_Aires'
as $$
declare
  v_raw      sales.pos_raw_payloads;
  v_store    sales.pos_stores;
  v_skipped  integer := 0;
  v_new      text;
  t          jsonb;
begin
  select * into v_raw from sales.pos_raw_payloads where id = p_raw_id;
  if v_raw.id is null or v_raw.table_name <> 'tickets' then
    return 0;
  end if;
  select * into v_store from sales.pos_stores where id = v_raw.store_id;
  for v_new in
    insert into sales.pos_channel_map (group_id, source, type_name)
    select distinct on (lower(btrim(x ->> 'tiponame'))) v_raw.group_id, v_store.source, left(btrim(x ->> 'tiponame'), 60)
      from jsonb_array_elements(sales.payload_rows('tickets', v_raw.payload)) x
     where nullif(btrim(x ->> 'tiponame'), '') is not null
       and not exists (select 1 from sales.pos_channel_map m
                        where m.group_id = v_raw.group_id and m.source = v_store.source and m.deleted_at is null
                          and lower(btrim(m.type_name)) = lower(btrim(x ->> 'tiponame')))
    on conflict do nothing
    returning type_name
  loop
    perform sales.notify(v_store.restaurant_id, 'sales_unknown_channel',
                         format('Llegó un tipo de venta sin canal: «%s»', v_new),
                         'Asignale el canal de la carta en Precios y Carta → Ventas. Mientras tanto, esas ventas quedan sin canal.',
                         false, v_raw.id);
  end loop;

  for t in select x from jsonb_array_elements(sales.payload_rows('tickets', v_raw.payload)) x loop
    begin
      if nullif(btrim(t ->> 'ticketid'), '') is null or nullif(btrim(t ->> 'ticketdate'), '') is null then
        v_skipped := v_skipped + 1;
        continue;
      end if;
      insert into sales.pos_tickets as k (group_id, restaurant_id, store_id, external_id, ticket_at, uploaded_at, type_name,
                                     channel_id, table_label, covers, total_amount, invoice_ref, shift_ref,
                                     raw_payload_id)
      values (v_raw.group_id, v_store.restaurant_id, v_store.id, left(btrim(t ->> 'ticketid'), 64),
              (t ->> 'ticketdate')::timestamptz, nullif(t ->> 'uploaddate', '')::timestamptz,
              nullif(left(btrim(t ->> 'tiponame'), 60), ''),
              (select m.channel_id from sales.pos_channel_map m
                where m.group_id = v_raw.group_id and m.source = v_store.source and m.deleted_at is null
                  and lower(btrim(m.type_name)) = lower(btrim(t ->> 'tiponame'))),
              nullif(left(btrim(t ->> 'mesaname'), 60), ''), nullif(t ->> 'comensales', '')::integer,
              nullif(t ->> 'total', '')::numeric, nullif(left(btrim(t ->> 'factura'), 60), ''),
              nullif(left(btrim(t ->> 'turnoid'), 40), ''), v_raw.id)
      on conflict (store_id, external_id) do update
         set ticket_at = excluded.ticket_at, uploaded_at = excluded.uploaded_at, type_name = excluded.type_name,
             channel_id = excluded.channel_id, table_label = excluded.table_label, covers = excluded.covers,
             total_amount = excluded.total_amount, invoice_ref = excluded.invoice_ref,
             shift_ref = coalesce(excluded.shift_ref, k.shift_ref), raw_payload_id = excluded.raw_payload_id
       where (excluded.uploaded_at is null or k.uploaded_at is null or excluded.uploaded_at >= k.uploaded_at)
         and (k.ticket_at, k.uploaded_at, k.type_name, k.channel_id, k.table_label, k.covers, k.total_amount,
              k.invoice_ref, k.shift_ref)
             is distinct from (excluded.ticket_at, excluded.uploaded_at, excluded.type_name, excluded.channel_id,
                               excluded.table_label, excluded.covers, excluded.total_amount, excluded.invoice_ref,
                               coalesce(excluded.shift_ref, k.shift_ref));
    exception when invalid_text_representation or invalid_datetime_format or datetime_field_overflow
                   or numeric_value_out_of_range or check_violation or string_data_right_truncation then
      v_skipped := v_skipped + 1;
    end;
  end loop;
  return v_skipped;
end
$$;
comment on function sales.normalize_tickets(uuid) is
  'Interna: pasa un crudo de tickets a sales.pos_tickets, uno por tienda e id externo (la misma fecha dos veces no duplica; si un ticket cambió, se actualiza), con su turno. El canal sale de la equivalencia; un tipo de venta nuevo entra sin canal y avisa una vez. Devuelve cuántos registros no se pudieron leer.';

-- Productos de la carta web.
create function sales.normalize_products(p_raw_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_raw     sales.pos_raw_payloads;
  v_store   sales.pos_stores;
  v_skipped integer := 0;
  t         jsonb;
  v_id      uuid;
begin
  select * into v_raw from sales.pos_raw_payloads where id = p_raw_id;
  if v_raw.id is null or v_raw.table_name <> 'productosweb' then
    return 0;
  end if;
  select * into v_store from sales.pos_stores where id = v_raw.store_id;
  for t in select x from jsonb_array_elements(sales.payload_rows('productosweb', v_raw.payload)) x loop
    begin
      if nullif(btrim(t ->> 'codigo'), '') is null then
        v_skipped := v_skipped + 1;
        continue;
      end if;
      v_id := sales.ensure_product(v_store, t ->> 'codigo', t ->> 'name', t ->> 'rubro', v_raw.received_at, v_raw.id,
                                   true);
      update sales.pos_products
         set list_price = nullif(t ->> 'price', '')::numeric, list_price_2 = nullif(t ->> 'price2', '')::numeric,
             is_enabled = (t ->> 'enabled')::boolean, open_price = (t ->> 'ventasinprecio')::boolean
       where id = v_id;
    exception when invalid_text_representation or numeric_value_out_of_range or check_violation
                   or string_data_right_truncation then
      v_skipped := v_skipped + 1;
    end;
  end loop;
  perform sales.recheck_renamed(v_store.id);
  return v_skipped;
end
$$;
comment on function sales.normalize_products(uuid) is
  'Interna: pasa un crudo de la carta web (productosweb, que llega como «productos») a sales.pos_products, uno por código: nombre, rubro, precios, activo y si se vende sin precio. Si cambia el nombre de un producto mapeado, reevalúa su plato. Devuelve cuántos registros no se pudieron leer.';
revoke execute on function sales.normalize_products(uuid) from public;

-- Una nota de crédito anula su ticket (caso 12): si cubre el ticket entero, un renglón que anula a cada original (con
-- su fecha, así la venta del día queda neta); si es parcial, un ajuste negativo del ticket. Si el ticket todavía no
-- llegó, queda pendiente y se aplica cuando llegue. Nunca toca los renglones originales.
create function sales.apply_credit_notes(p_store_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_store  sales.pos_stores;
  nc       sales.pos_fiscal_docs;
  v_total  numeric;
  v_lines  integer;
  v_prod   uuid;
  v_n      integer := 0;
begin
  -- Una sola aplicación a la vez por tienda: dos ordenamientos simultáneos no anulan el mismo renglón.
  select * into v_store from sales.pos_stores where id = p_store_id for update;
  for nc in
    select * from sales.pos_fiscal_docs f
     where f.store_id = p_store_id and f.is_credit_note and f.applied_at is null and f.ticket_ref is not null
     order by f.issued_at
     for update
  loop
    -- Lo que queda vivo del ticket: sus renglones del POS que ninguna nota anuló todavía.
    select coalesce(sum(l.charged_amount), 0), count(*) into v_total, v_lines
      from sales.pos_ticket_lines l
     where l.store_id = p_store_id and l.ticket_ref = nc.ticket_ref and l.voids_id is null and l.fiscal_doc_id is null
       and not exists (select 1 from sales.pos_ticket_lines v where v.voids_id = l.id);
    continue when v_lines = 0;
    if abs(abs(nc.total_amount) - v_total) <= 1 then
      insert into sales.pos_ticket_lines (group_id, restaurant_id, store_id, external_id, ticket_ref, head_ref, shift_ref,
                                          ordered_at, uploaded_at, pos_product_id, product_name, type_name, quantity,
                                          unit_amount, charged_amount, voids_id, fiscal_doc_id)
      select l.group_id, l.restaurant_id, l.store_id, 'NC-' || left(md5(nc.id::text || l.id::text), 24), l.ticket_ref,
             l.head_ref, l.shift_ref, l.ordered_at, nc.uploaded_at, l.pos_product_id, l.product_name, l.type_name,
             -l.quantity, l.unit_amount, -l.charged_amount, l.id, nc.id
        from sales.pos_ticket_lines l
       where l.store_id = p_store_id and l.ticket_ref = nc.ticket_ref and l.voids_id is null and l.fiscal_doc_id is null
         and not exists (select 1 from sales.pos_ticket_lines v where v.voids_id = l.id);
      update sales.pos_fiscal_docs set applied_at = now(), apply_result = 'voided' where id = nc.id;
    else
      v_prod := sales.ensure_product(v_store, '__NC__', 'Nota de crédito parcial', 'Ajustes', null, nc.raw_payload_id);
      insert into sales.pos_ticket_lines (group_id, restaurant_id, store_id, external_id, ticket_ref, shift_ref, ordered_at,
                                          uploaded_at, pos_product_id, product_name, quantity, unit_amount,
                                          charged_amount, fiscal_doc_id)
      values (nc.group_id, nc.restaurant_id, nc.store_id, 'NC-' || left(md5(nc.id::text), 24), nc.ticket_ref,
              nc.shift_ref, nc.issued_at, nc.uploaded_at, v_prod, 'Nota de crédito parcial', 1,
              -abs(nc.total_amount), -abs(nc.total_amount), nc.id);
      update sales.pos_fiscal_docs set applied_at = now(), apply_result = 'partial' where id = nc.id;
    end if;
    v_n := v_n + 1;
  end loop;
  return v_n;
end
$$;
comment on function sales.apply_credit_notes(uuid) is
  'Interna: aplica las notas de crédito pendientes de la tienda (caso 12). Si cubre el ticket entero, agrega un renglón que anula a cada original, con su misma fecha; si es parcial, un ajuste negativo del ticket. Sin el ticket todavía, queda pendiente. Nunca cambia un renglón original. Devuelve cuántas aplicó.';
revoke execute on function sales.apply_credit_notes(uuid) from public;

-- Renglones de venta.
create function sales.normalize_lines(p_raw_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
set timezone = 'America/Argentina/Buenos_Aires'
as $$
declare
  v_raw     sales.pos_raw_payloads;
  v_store   sales.pos_stores;
  v_skipped integer := 0;
  t         jsonb;
  v_prod    uuid;
  v_up      timestamptz;
begin
  select * into v_raw from sales.pos_raw_payloads where id = p_raw_id;
  if v_raw.id is null or v_raw.table_name <> 'ventas' then
    return 0;
  end if;
  select * into v_store from sales.pos_stores where id = v_raw.store_id;
  for t in select x from jsonb_array_elements(sales.payload_rows('ventas', v_raw.payload)) x loop
    begin
      if nullif(btrim(t ->> 'bodyid'), '') is null or nullif(btrim(t ->> 'ticketid'), '') is null
         or nullif(btrim(t ->> 'orderdate'), '') is null or nullif(btrim(t ->> 'productocode'), '') is null then
        v_skipped := v_skipped + 1;
        continue;
      end if;
      v_up := nullif(t ->> 'uploaddate', '')::timestamptz;
      v_prod := sales.ensure_product(v_store, t ->> 'productocode', t ->> 'productoname', t ->> 'rubroname',
                                     coalesce(v_up, v_raw.received_at), v_raw.id);
      insert into sales.pos_ticket_lines (group_id, restaurant_id, store_id, external_id, ticket_ref, head_ref, shift_ref,
                                          ordered_at, uploaded_at, pos_product_id, product_name, type_name, quantity,
                                          unit_amount, charged_amount, raw_payload_id)
      values (v_raw.group_id, v_store.restaurant_id, v_store.id, left(btrim(t ->> 'bodyid'), 64),
              left(btrim(t ->> 'ticketid'), 64), nullif(left(btrim(t ->> 'headid'), 64), ''),
              nullif(left(btrim(t ->> 'turnoid'), 40), ''), (t ->> 'orderdate')::timestamptz, v_up, v_prod,
              nullif(left(btrim(t ->> 'productoname'), 120), ''), nullif(left(btrim(t ->> 'tiponame'), 60), ''),
              coalesce(nullif(t ->> 'cantidad', '')::numeric, 1), coalesce(nullif(t ->> 'unitario', '')::numeric, 0),
              coalesce(nullif(t ->> 'total', '')::numeric,
                       coalesce(nullif(t ->> 'cantidad', '')::numeric, 1) * coalesce(nullif(t ->> 'unitario', '')::numeric, 0)),
              v_raw.id)
      -- Caso 16: el mismo renglón (bodyid) dos veces entra una sola. Es solo de inserción: no se pisa.
      on conflict (store_id, external_id) do nothing;
    exception when invalid_text_representation or invalid_datetime_format or datetime_field_overflow
                   or numeric_value_out_of_range or check_violation or string_data_right_truncation then
      v_skipped := v_skipped + 1;
    end;
  end loop;
  perform sales.recheck_renamed(v_store.id);
  perform sales.apply_credit_notes(v_store.id);
  return v_skipped;
end
$$;
comment on function sales.normalize_lines(uuid) is
  'Interna: pasa un crudo de ventas a sales.pos_ticket_lines, uno por bodyid (caso 16; solo de inserción), con su producto (lo crea si es nuevo). Una venta que se subió tarde entra con su fecha de pedido. Después aplica las notas de crédito que esperaban estos tickets. Devuelve cuántos registros no se pudieron leer.';
revoke execute on function sales.normalize_lines(uuid) from public;

-- Comprobantes fiscales.
create function sales.normalize_fiscal(p_raw_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
set timezone = 'America/Argentina/Buenos_Aires'
as $$
declare
  v_raw     sales.pos_raw_payloads;
  v_store   sales.pos_stores;
  v_skipped integer := 0;
  t         jsonb;
begin
  select * into v_raw from sales.pos_raw_payloads where id = p_raw_id;
  if v_raw.id is null or v_raw.table_name <> 'fiscales' then
    return 0;
  end if;
  select * into v_store from sales.pos_stores where id = v_raw.store_id;
  for t in select x from jsonb_array_elements(sales.payload_rows('fiscales', v_raw.payload)) x loop
    begin
      if nullif(btrim(t ->> 'factura'), '') is null or nullif(btrim(t ->> 'codigocte'), '') is null
         or nullif(btrim(t ->> 'fiscaldate'), '') is null or nullif(btrim(t ->> 'total'), '') is null then
        v_skipped := v_skipped + 1;
        continue;
      end if;
      -- Sin el CUIT ni la razón social del cliente: quedan solo en lo crudo.
      insert into sales.pos_fiscal_docs as f (group_id, restaurant_id, store_id, doc_type, invoice_ref, ticket_ref,
                                              shift_ref, issued_at, uploaded_at, net_amount, vat_amount, total_amount,
                                              cae, cae_date, raw_payload_id)
      values (v_raw.group_id, v_store.restaurant_id, v_store.id, upper(left(btrim(t ->> 'codigocte'), 10)),
              left(btrim(t ->> 'factura'), 60), nullif(left(btrim(t ->> 'ticketid'), 64), ''),
              nullif(left(btrim(t ->> 'turnoid'), 40), ''), (t ->> 'fiscaldate')::timestamptz,
              nullif(t ->> 'uploaddate', '')::timestamptz, nullif(t ->> 'totalneto', '')::numeric,
              nullif(t ->> 'totaliva', '')::numeric, (t ->> 'total')::numeric, nullif(left(btrim(t ->> 'cae'), 30), ''),
              nullif(t ->> 'caefecha', '')::date, v_raw.id)
      -- Una nota ya aplicada no se cambia (su anulación ya está hecha).
      on conflict (store_id, doc_type, invoice_ref) do update
         set ticket_ref = excluded.ticket_ref, shift_ref = excluded.shift_ref, issued_at = excluded.issued_at,
             uploaded_at = excluded.uploaded_at, net_amount = excluded.net_amount, vat_amount = excluded.vat_amount,
             total_amount = excluded.total_amount, cae = excluded.cae, cae_date = excluded.cae_date,
             raw_payload_id = excluded.raw_payload_id
       where f.applied_at is null
         and (f.ticket_ref, f.shift_ref, f.issued_at, f.uploaded_at, f.net_amount, f.vat_amount, f.total_amount, f.cae,
              f.cae_date)
             is distinct from (excluded.ticket_ref, excluded.shift_ref, excluded.issued_at, excluded.uploaded_at,
                               excluded.net_amount, excluded.vat_amount, excluded.total_amount, excluded.cae,
                               excluded.cae_date);
    exception when invalid_text_representation or invalid_datetime_format or datetime_field_overflow
                   or numeric_value_out_of_range or check_violation or string_data_right_truncation then
      v_skipped := v_skipped + 1;
    end;
  end loop;
  perform sales.apply_credit_notes(v_store.id);
  return v_skipped;
end
$$;
comment on function sales.normalize_fiscal(uuid) is
  'Interna: pasa un crudo de fiscales a sales.pos_fiscal_docs, uno por tienda, tipo y número (caso 16), sin los datos del cliente. Después aplica las notas de crédito (caso 12). Devuelve cuántos registros no se pudieron leer.';
revoke execute on function sales.normalize_fiscal(uuid) from public;

-- Turnos.
create function sales.normalize_shifts(p_raw_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
set timezone = 'America/Argentina/Buenos_Aires'
as $$
declare
  v_raw     sales.pos_raw_payloads;
  v_store   sales.pos_stores;
  v_skipped integer := 0;
  t         jsonb;
begin
  select * into v_raw from sales.pos_raw_payloads where id = p_raw_id;
  if v_raw.id is null or v_raw.table_name <> 'turnos' then
    return 0;
  end if;
  select * into v_store from sales.pos_stores where id = v_raw.store_id;
  for t in select x from jsonb_array_elements(sales.payload_rows('turnos', v_raw.payload)) x loop
    begin
      if nullif(btrim(t ->> 'turnoid'), '') is null then
        v_skipped := v_skipped + 1;
        continue;
      end if;
      insert into sales.pos_shifts as s (group_id, restaurant_id, store_id, external_id, opened_at, closed_at,
                                         uploaded_at, report_total_amount, report_covers, raw_payload_id)
      values (v_raw.group_id, v_store.restaurant_id, v_store.id, left(btrim(t ->> 'turnoid'), 40),
              nullif(t ->> 'desde', '')::timestamptz, nullif(t ->> 'hasta', '')::timestamptz,
              nullif(t ->> 'uploaddate', '')::timestamptz, nullif(t #>> '{info,sales,totalmonto}', '')::numeric,
              nullif(t #>> '{info,sales,salonseats}', '')::integer, v_raw.id)
      on conflict (store_id, external_id) do update
         set opened_at = excluded.opened_at, closed_at = excluded.closed_at, uploaded_at = excluded.uploaded_at,
             report_total_amount = excluded.report_total_amount, report_covers = excluded.report_covers,
             raw_payload_id = excluded.raw_payload_id,
             -- Si cambió el informe, se vuelve a controlar.
             check_status = case when s.report_total_amount is distinct from excluded.report_total_amount
                                 then 'pending' else s.check_status end
       where (s.opened_at, s.closed_at, s.uploaded_at, s.report_total_amount, s.report_covers)
             is distinct from (excluded.opened_at, excluded.closed_at, excluded.uploaded_at,
                               excluded.report_total_amount, excluded.report_covers);
    exception when invalid_text_representation or invalid_datetime_format or datetime_field_overflow
                   or numeric_value_out_of_range or check_violation or string_data_right_truncation then
      v_skipped := v_skipped + 1;
    end;
  end loop;
  return v_skipped;
end
$$;
comment on function sales.normalize_shifts(uuid) is
  'Interna: pasa un crudo de turnos a sales.pos_shifts, uno por tienda y turnoid (caso 16), con el total y los cubiertos del informe de cierre. Un turno nuevo o con el informe cambiado queda para controlar. Devuelve cuántos registros no se pudieron leer.';
revoke execute on function sales.normalize_shifts(uuid) from public;

-- Ordena un crudo, según su tabla. Cobros no se ordena (ADR-0079): queda en lo crudo.
create function sales.normalize(p_raw_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_table sales.pos_table;
begin
  select r.table_name into v_table from sales.pos_raw_payloads r where r.id = p_raw_id;
  return case v_table
    when 'tickets' then sales.normalize_tickets(p_raw_id)
    when 'ventas' then sales.normalize_lines(p_raw_id)
    when 'fiscales' then sales.normalize_fiscal(p_raw_id)
    when 'turnos' then sales.normalize_shifts(p_raw_id)
    when 'productosweb' then sales.normalize_products(p_raw_id)
    else 0 end;
end
$$;
comment on function sales.normalize(uuid) is
  'Interna: ordena una respuesta guardada según su tabla (tickets, ventas, fiscales, turnos y productosweb; cobros queda en lo crudo). Devuelve cuántos registros no se pudieron leer.';
revoke execute on function sales.normalize(uuid) from public;

create or replace function sales.reprocess_raw(p_raw_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform core.set_change_context('Reproceso de ventas desde lo guardado', 'maintenance');
  return sales.normalize(p_raw_id);
end
$$;
comment on function sales.reprocess_raw(uuid) is
  'Mantenimiento (clave de servicio): vuelve a ordenar una respuesta guardada, sin volver a pedirla al POS: tickets, ventas, fiscales, turnos y productosweb. Lo ya ordenado no se duplica.';

-- El control de cada turno contra sus tickets, cuando ya no queda nada pendiente de su tienda. Si el informe no
-- cierra, se vuelven a pedir los tickets y las ventas de ese turno (prioridad 2) una sola vez; si sigue sin cerrar,
-- queda «no cierra».
create function sales.check_shifts()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  s      record;
  v_sum  numeric;
  v_n    integer := 0;
begin
  perform core.set_change_context('Control de turnos de ventas', 'maintenance');
  for s in
    select sh.* from sales.pos_shifts sh
      join sales.pos_stores st on st.id = sh.store_id and st.deleted_at is null and st.is_active
     where sh.check_status in ('pending', 'rechecking')
       and not exists (select 1 from sales.pos_sync_requests q
                        where q.store_id = sh.store_id and q.status in ('queued', 'running'))
     for update of sh
  loop
    select coalesce(sum(k.total_amount), 0) into v_sum
      from sales.pos_tickets k where k.store_id = s.store_id and k.shift_ref = s.external_id;
    if s.report_total_amount is null or abs(v_sum - s.report_total_amount) <= 1 then
      update sales.pos_shifts set check_status = 'ok', tickets_total_amount = v_sum, checked_at = now() where id = s.id;
    elsif s.check_status = 'pending' and s.external_id ~ '^[A-Za-z0-9_-]{1,40}$' then
      insert into sales.pos_sync_requests (group_id, restaurant_id, store_id, table_name, shift_ref, priority)
      select s.group_id, s.restaurant_id, s.store_id, x.t, s.external_id, 2
        from unnest(array['tickets', 'ventas']::sales.pos_table[]) x(t)
      on conflict do nothing;
      update sales.pos_shifts set check_status = 'rechecking', tickets_total_amount = v_sum, checked_at = now()
       where id = s.id;
    else
      update sales.pos_shifts set check_status = 'mismatch', tickets_total_amount = v_sum, checked_at = now()
       where id = s.id;
    end if;
    v_n := v_n + 1;
  end loop;
  return v_n;
end
$$;
comment on function sales.check_shifts() is
  'Interna (cada hora): controla los turnos sin controlar de las tiendas que no tienen consultas pendientes. Si la suma de los tickets coincide con el informe (con $1 de margen), ok; si no, vuelve a pedir tickets y ventas del turno una sola vez (prioridad 2) y, si sigue sin cerrar, queda mismatch. Devuelve cuántos turnos controló.';
revoke execute on function sales.check_shifts() from public;

-- ---------------------------------------------------------------------------
-- 6. La cola, de nuevo: noche de ayer, prioridad y tope diario
-- ---------------------------------------------------------------------------
create or replace function sales.enqueue_sync(p_kind text, p_group_id uuid default null)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_today date := sales.today();
  v_hour  integer := extract(hour from now() at time zone 'America/Argentina/Buenos_Aires')::integer;
  v_n     integer;
begin
  if p_kind not in ('night', 'day') then
    raise exception 'Corrida desconocida: %', p_kind using errcode = '22023';
  end if;
  perform core.set_change_context('Sincronización de ventas', 'maintenance');
  insert into sales.pos_sync_requests (group_id, restaurant_id, store_id, table_name, requested_date, priority)
  select s.group_id, s.restaurant_id, s.id, x.t, x.d, case when p_kind = 'night' then 1 else 3 end
    from sales.pos_stores s
    join org.restaurants r on r.id = s.restaurant_id and r.deleted_at is null and r.status = 'active'
    join sales.sync_settings st on st.group_id = s.group_id and st.deleted_at is null
   cross join lateral (
     -- De noche, solo lo de ayer: lo que se suba después de medianoche entra con la fecha de hoy y se pide mañana.
     select t::sales.pos_table, case when p_kind = 'night' then v_today - 1 else v_today end as d
       from unnest(case when p_kind = 'night' then array['turnos', 'tickets', 'ventas', 'fiscales']
                        else array['tickets', 'ventas'] end) t
     union all
     select 'productosweb'::sales.pos_table, null::date where p_kind = 'night') x
   where s.deleted_at is null and s.is_active
     and (p_group_id is null or s.group_id = p_group_id)
     and (p_kind = 'night'
          or (st.day_every_hours > 0 and v_hour % st.day_every_hours = 0 and v_hour not between 2 and 7))
  on conflict do nothing;
  get diagnostics v_n = row_count;
  return v_n;
end
$$;
comment on function sales.enqueue_sync(text, uuid) is
  'Interna (trabajos programados): encola las consultas que tocan. night (prioridad 1): turnos, tickets, ventas y fiscales de ayer, y productosweb (5 por local). day (prioridad 3): tickets y ventas de hoy, cada day_every_hours horas (0 = nunca, por defecto). No repite lo pendiente.';

-- La reserva de la noche: lo que el día deja libre del tope para la noche (5 consultas por tienda activa) y los
-- turnos que se vuelven a pedir (5 más). Nunca menos de 10.
create function sales.night_reserve(p_source sales.pos_source)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select greatest(10, 5 * count(*)::integer + 5)
    from sales.pos_stores s
   where s.source = p_source and s.is_active and s.deleted_at is null
$$;
comment on function sales.night_reserve(sales.pos_source) is
  'Interna: cuántas consultas del tope diario se reservan para la noche y los turnos que se vuelven a pedir: 5 por tienda activa de la fuente, más 5, y nunca menos de 10. Lo del día solo sale si sobra más que esto.';
revoke execute on function sales.night_reserve(sales.pos_source) from public;

create or replace function sales.next_sync_request()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_source   sales.pos_source;
  v_req      sales.pos_sync_requests;
  v_last     timestamptz;
  v_limit    integer;
  v_used     integer;
  v_oldest   timestamptz;
  v_interval integer;
  v_wait     numeric;
  v_min      numeric;
  v_store    sales.pos_stores;
begin
  perform sales.tidy_queue();
  perform core.set_change_context('Sincronización de ventas', 'edge_function');
  delete from sales.pos_request_log where requested_at < now() - interval '2 days';
  for v_source in
    select distinct s.source from sales.pos_sync_requests q
      join sales.pos_stores s on s.id = q.store_id
     where q.status = 'queued' and q.next_attempt_at <= now()
     order by s.source
  loop
    select c.last_request_at, c.daily_limit into v_last, v_limit from sales.sync_clocks c where c.source = v_source
       for update;
    if not found then
      raise exception 'Falta el reloj de la credencial %.', v_source using errcode = '55000';
    end if;
    select coalesce(max(st.interval_seconds), 60) into v_interval
      from sales.sync_settings st
     where st.deleted_at is null
       and st.group_id in (select q.group_id from sales.pos_sync_requests q
                             join sales.pos_stores s on s.id = q.store_id
                            where q.status = 'queued' and s.source = v_source);
    v_wait := greatest(0, extract(epoch from (v_last + make_interval(secs => v_interval) - clock_timestamp())));
    if v_last is not null and v_wait > 0 then
      v_min := least(coalesce(v_min, v_wait), v_wait);
      continue;
    end if;
    -- El tope diario: las consultas de las últimas 24 horas (cumple con cualquier hora de reinicio del POS).
    v_used := 0;
    if v_limit is not null then
      select count(*), min(l.requested_at) into v_used, v_oldest
        from sales.pos_request_log l
       where l.source = v_source and l.requested_at > clock_timestamp() - interval '24 hours';
      if v_used >= v_limit then
        v_wait := greatest(1, extract(epoch from (v_oldest + interval '24 hours' - clock_timestamp())));
        v_min := least(coalesce(v_min, v_wait), v_wait);
        continue;
      end if;
    end if;
    -- La noche y los turnos primero. Lo del día solo si sobra más que la reserva de la noche (sales.night_reserve).
    select q.* into v_req from sales.pos_sync_requests q
      join sales.pos_stores s on s.id = q.store_id
     where s.source = v_source and q.status = 'queued' and q.next_attempt_at <= now()
       and (v_limit is null or q.priority < 3 or v_limit - v_used > sales.night_reserve(v_source))
     order by q.priority, q.next_attempt_at, q.created_at
     limit 1
     for update of q skip locked;
    if v_req.id is null then
      if v_limit is not null and v_oldest is not null then
        v_wait := greatest(1, extract(epoch from (v_oldest + interval '24 hours' - clock_timestamp())));
        v_min := least(coalesce(v_min, v_wait), v_wait);
      end if;
      continue;
    end if;
    update sales.pos_sync_requests set status = 'running', started_at = clock_timestamp() where id = v_req.id;
    update sales.sync_clocks set last_request_at = clock_timestamp() where source = v_source;
    insert into sales.pos_request_log (source, request_id) values (v_source, v_req.id);
    select * into v_store from sales.pos_stores where id = v_req.store_id;
    return jsonb_build_object('id', v_req.id, 'source', v_store.source, 'store', v_store.store_code,
                              'table', v_req.table_name, 'date', v_req.requested_date, 'shift', v_req.shift_ref);
  end loop;
  if v_min is not null then
    return jsonb_build_object('wait_seconds', ceil(v_min));
  end if;
  return jsonb_build_object('empty', true);
end
$$;
comment on function sales.next_sync_request() is
  'Para la función de sincronización (clave de servicio): la próxima consulta lista, si pasó el intervalo de su credencial y no llegó al tope diario (últimas 24 horas); primero la noche (1), después los turnos a repedir (2) y lo del día (3) solo si sobran más de 10 consultas. La marca «pedida», pone el reloj en ahora y la anota para el tope antes de devolverla. Si hay que esperar, devuelve wait_seconds; si no hay nada, empty.';

create or replace function sales.record_sync_result(p_id uuid, p_result text, p_http_status integer default null,
                                                    p_payload jsonb default null, p_error text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_req      sales.pos_sync_requests;
  v_store    sales.pos_stores;
  v_raw      uuid;
  v_rows     integer;
  v_skipped  integer := 0;
  v_error    text := left(nullif(btrim(regexp_replace(coalesce(p_error, ''), '\s+', ' ', 'g')), ''), 300);
  v_attempts integer;
begin
  select * into v_req from sales.pos_sync_requests where id = p_id for update;
  if v_req.id is null or v_req.status <> 'running' then
    return jsonb_build_object('result', 'ignored');
  end if;
  if p_result not in ('ok', 'rate_limited', 'unauthorized', 'no_credential', 'error') then
    raise exception 'Resultado desconocido: %', p_result using errcode = '22023';
  end if;
  perform core.set_change_context('Sincronización de ventas', 'edge_function');
  select * into v_store from sales.pos_stores where id = v_req.store_id;

  if p_result = 'ok' then
    if p_payload is null or jsonb_typeof(p_payload) <> 'object' then
      raise exception 'La respuesta del POS tiene que ser un objeto JSON.' using errcode = '22023';
    end if;
    v_rows := jsonb_array_length(sales.payload_rows(v_req.table_name, p_payload));
    insert into sales.pos_raw_payloads (group_id, sync_request_id, store_id, table_name, requested_date, shift_ref,
                                        payload, row_count)
    values (v_req.group_id, v_req.id, v_req.store_id, v_req.table_name, v_req.requested_date, v_req.shift_ref,
            p_payload, v_rows)
    returning id into v_raw;
    v_skipped := sales.normalize(v_raw);
    if v_req.table_name = 'tickets'
       and exists (select 1 from sales.pos_tickets k where k.raw_payload_id = v_raw and k.created_at = now()) then
      update sales.pos_stores set stale_notified_at = null where id = v_store.id and stale_notified_at is not null;
    end if;
    update sales.pos_sync_requests
       set status = 'done', finished_at = now(), http_status = coalesce(p_http_status, 200), row_count = v_rows,
           skipped_count = v_skipped, error_message = null
     where id = v_req.id;
    return jsonb_build_object('result', 'applied', 'status', 'done', 'rows', v_rows, 'skipped', v_skipped);
  end if;

  if p_result = 'rate_limited' then
    update sales.pos_sync_requests
       set status = 'queued', http_status = p_http_status, error_message = v_error,
           -- Si el POS corta antes de lo que contamos, no se insiste: 15 minutos de espera (sin contar como falla).
           next_attempt_at = now() + interval '15 minutes'
     where id = v_req.id;
    return jsonb_build_object('result', 'applied', 'status', 'queued');
  end if;

  if p_result in ('unauthorized', 'no_credential') then
    update sales.pos_sync_requests
       set status = 'failed', finished_at = now(), http_status = p_http_status,
           error_message = coalesce(v_error, case p_result when 'no_credential' then 'Sin credencial del POS cargada'
                                                         else 'No autorizado' end)
     where id = v_req.id;
    if not exists (select 1 from core.notifications n
                    where n.kind = 'sales_sync_failed' and n.created_at > now() - interval '20 hours'
                      and n.link = format('/precios-y-carta/ventas?local=%s', v_store.restaurant_id)) then
      perform sales.notify(v_store.restaurant_id, 'sales_sync_failed',
                           format('No se pueden traer las ventas de %s',
                                  (select r.name from org.restaurants r where r.id = v_store.restaurant_id)),
                           case p_result when 'no_credential'
                                then 'Falta cargar la clave de TapTapChef en el servidor. Pedíselo a Joaco.'
                                else format('TapTapChef respondió: %s. Revisá el ID de tienda o pedile a TapTapChef que autorice el local.',
                                            coalesce(v_error, 'No autorizado')) end,
                           true, v_store.id);
    end if;
    return jsonb_build_object('result', 'applied', 'status', 'failed');
  end if;

  v_attempts := v_req.attempts + 1;
  if v_attempts >= 4 then
    update sales.pos_sync_requests
       set status = 'failed', finished_at = now(), attempts = v_attempts, http_status = p_http_status,
           error_message = coalesce(v_error, 'Error del POS')
     where id = v_req.id;
    if not exists (select 1 from core.notifications n
                    where n.kind = 'sales_sync_failed' and n.created_at > now() - interval '20 hours'
                      and n.link = format('/precios-y-carta/ventas?local=%s', v_store.restaurant_id)) then
      perform sales.notify(v_store.restaurant_id, 'sales_sync_failed',
                           format('No se pueden traer las ventas de %s',
                                  (select r.name from org.restaurants r where r.id = v_store.restaurant_id)),
                           format('Después de 4 intentos, la consulta de %s sigue fallando: %s', v_req.table_name,
                                  coalesce(v_error, 'Error del POS')),
                           true, v_store.id);
    end if;
    return jsonb_build_object('result', 'applied', 'status', 'failed');
  end if;
  update sales.pos_sync_requests
     set status = 'queued', attempts = v_attempts, http_status = p_http_status, error_message = coalesce(v_error, 'Error del POS'),
         next_attempt_at = now() + case v_attempts when 1 then interval '5 minutes' when 2 then interval '30 minutes'
                                                   else interval '2 hours' end
   where id = v_req.id;
  return jsonb_build_object('result', 'applied', 'status', 'queued');
end
$$;
comment on function sales.record_sync_result(uuid, text, integer, jsonb, text) is
  'Para la función de sincronización (clave de servicio): cómo terminó una consulta. ok: guarda lo crudo y lo ordena según la tabla (tickets, ventas, fiscales, turnos y productosweb). rate_limited: vuelve a la cola sin contar como falla. unauthorized o no_credential: falla sin reintento y avisa a Dirección y al Controller. Otro error: reintenta a los 5 min, 30 min y 2 h, y al cuarto falla y avisa. El error se guarda corto y sin la clave.';

-- ---------------------------------------------------------------------------
-- 7. Mapeo, cobertura y aviso de productos sin plato
-- ---------------------------------------------------------------------------
-- Los productos vendidos en los últimos 30 días sin mapeo activo (solo los que movieron plata), con hasta 3
-- sugerencias: primero el plato al que está mapeado el mismo código en otro local de la marca; después, por nombre.
create function sales.unmapped_products(p_restaurant_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_r     org.restaurants;
  v_from  date := sales.today() - 30;
begin
  select * into v_r from org.restaurants where id = p_restaurant_id and deleted_at is null;
  if v_r.id is null or not core.has_permission('sales.view', p_restaurant_id) then
    return null;
  end if;
  return jsonb_build_object(
    'can_map', core.has_permission('sales.map_items', p_restaurant_id),
    'can_create', core.has_permission('sales.map_items', p_restaurant_id)
                  and core.has_permission_in_brand('menu.manage_items', v_r.brand_id),
    'items', coalesce((
      select jsonb_agg(jsonb_build_object('id', i.id, 'code', i.code, 'name', i.display_name) order by i.display_name)
        from menu.menu_items i
       where i.brand_id = v_r.brand_id and i.deleted_at is null and i.status <> 'retired'
         and menu.sold_in(i.recipe_id, p_restaurant_id)), '[]'::jsonb),
    -- Cuántos son en total: la lista trae los 200 que más vendieron.
    'total', (
      select count(*) from (
        select 1
          from sales.pos_products p
          join sales.pos_ticket_lines l on l.pos_product_id = p.id and not l.is_adjustment
                                       and l.ordered_at >= (v_from::timestamp at time zone 'America/Argentina/Buenos_Aires')
         where p.restaurant_id = p_restaurant_id
           and not exists (select 1 from sales.pos_mappings m
                            where m.pos_product_id = p.id and m.is_active and m.deleted_at is null)
         group by p.id
        having sum(l.charged_amount) > 0) t),
    'products', coalesce((
      with sold as materialized (
        select p.id, p.external_id, p.pos_name, p.pos_category, sum(l.quantity) as units,
               sum(l.charged_amount) as amount, max(l.ordered_at) as last_sold_at
          from sales.pos_products p
          join sales.pos_ticket_lines l on l.pos_product_id = p.id and not l.is_adjustment
                                       and l.ordered_at >= (v_from::timestamp at time zone 'America/Argentina/Buenos_Aires')
         where p.restaurant_id = p_restaurant_id
           and not exists (select 1 from sales.pos_mappings m
                            where m.pos_product_id = p.id and m.is_active and m.deleted_at is null)
         group by p.id
        having sum(l.charged_amount) > 0
         order by sum(l.charged_amount) desc
         limit 200),
      candidates as materialized (
        select i.id, i.code, i.display_name, catalog.list_key(i.display_name) as key
          from menu.menu_items i
         where i.brand_id = v_r.brand_id and i.deleted_at is null and i.status <> 'retired'
           and menu.sold_in(i.recipe_id, p_restaurant_id))
      select jsonb_agg(jsonb_build_object(
               'id', s.id, 'code', s.external_id, 'name', s.pos_name, 'category', s.pos_category,
               'units', s.units, 'amount', s.amount, 'last_sold_at', s.last_sold_at,
               'suggestions', coalesce((
                 select jsonb_agg(jsonb_build_object('menu_item_id', g.id, 'code', g.code, 'name', g.display_name,
                                                     'reason', g.reason) order by g.rank, g.score desc)
                   from (
                     -- Un plato aparece una sola vez: con su mejor razón (otro local antes que el nombre).
                     select * from (select distinct on (z0.id) * from (
                       -- El mismo código ya mapeado en otro local de la marca.
                       select distinct on (c.id) c.id, c.code, c.display_name, 'other_place'::text as reason,
                              0 as rank, 1::real as score
                         from sales.pos_mappings m
                         join sales.pos_products p2 on p2.id = m.pos_product_id
                         join org.restaurants r2 on r2.id = p2.restaurant_id and r2.brand_id = v_r.brand_id
                         join candidates c on c.id = m.menu_item_id
                        where p2.external_id = s.external_id and p2.restaurant_id <> p_restaurant_id
                          and m.is_active and m.deleted_at is null
                       union all
                       select c.id, c.code, c.display_name, 'name', 1,
                              extensions.similarity(c.key, catalog.list_key(s.pos_name))
                         from candidates c
                        where c.key = catalog.list_key(s.pos_name)
                           or extensions.similarity(c.key, catalog.list_key(s.pos_name)) > 0.45) z0
                       order by z0.id, z0.rank, z0.score desc) z
                     order by z.rank, z.score desc
                     limit 3) g), '[]'::jsonb))
             order by s.amount desc)
        from sold s), '[]'::jsonb));
end
$$;
comment on function sales.unmapped_products(uuid) is
  'Para la pestaña Platos (panel «Sin mapear en TapTapChef»): los productos vendidos en el local en los últimos 30 días que no tienen plato (sin descuentos ni productos que solo van en $0), cuántos son en total (total) y los 200 que más vendieron, con unidades, monto y hasta 3 sugerencias (el mapeo del mismo código en otro local de la marca y, después, por nombre); los platos que se pueden elegir y si la sesión mapea o crea platos. Pide sales.view en el local.';
revoke execute on function sales.unmapped_products(uuid) from public;
grant execute on function sales.unmapped_products(uuid) to authenticated;

-- Confirmar o quitar mapeos en un lote, con motivo. p_changes: [{pos_product_id, menu_item_id (vacío = quitar)}].
create function sales.save_mappings(p_restaurant_id uuid, p_changes jsonb, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_r      org.restaurants;
  x        jsonb;
  v_prod   sales.pos_products;
  v_item   menu.menu_items;
  v_cur    sales.pos_mappings;
  v_items  uuid[] := '{}';
  v_n      integer := 0;
begin
  if p_reason is null or length(btrim(p_reason)) < 3 or length(p_reason) > 500 then
    raise exception 'Escribí el motivo del cambio (de 3 a 500 caracteres).' using errcode = '22023';
  end if;
  if p_changes is null or jsonb_typeof(p_changes) <> 'array' or jsonb_array_length(p_changes) = 0
     or jsonb_array_length(p_changes) > 200 then
    raise exception 'Los cambios no tienen la forma esperada.' using errcode = '22023';
  end if;
  select * into v_r from org.restaurants where id = p_restaurant_id and deleted_at is null;
  if v_r.id is null or not core.has_permission('sales.map_items', p_restaurant_id) then
    return core.deny('sales.save_mappings', 'No tenés permiso para mapear los productos de TapTapChef de este local.',
                     null, jsonb_build_object('restaurant_id', p_restaurant_id), v_r.group_id, v_r.brand_id,
                     p_restaurant_id);
  end if;
  perform core.set_change_context(btrim(p_reason), 'manual');

  for x in select * from jsonb_array_elements(p_changes) loop
    select * into v_prod from sales.pos_products
     where id = (case when x ->> 'pos_product_id' ~* '^[0-9a-f-]{36}$' then (x ->> 'pos_product_id')::uuid end)
       and restaurant_id = p_restaurant_id
       for update;
    if v_prod.id is null then
      raise exception 'Ese producto de TapTapChef no es de este local.' using errcode = '22023';
    end if;
    select * into v_cur from sales.pos_mappings
     where pos_product_id = v_prod.id and is_active and deleted_at is null;
    if nullif(x ->> 'menu_item_id', '') is null then
      if v_cur.id is not null then
        update sales.pos_mappings set is_active = false where id = v_cur.id;
        v_items := v_items || v_cur.menu_item_id;
      end if;
    else
      select * into v_item from menu.menu_items
       where id = (case when x ->> 'menu_item_id' ~* '^[0-9a-f-]{36}$' then (x ->> 'menu_item_id')::uuid end)
         and brand_id = v_r.brand_id and deleted_at is null;
      if v_item.id is null or v_item.status = 'retired' then
        raise exception 'Ese plato no es de la carta de la marca (o se dio de baja).' using errcode = '22023';
      end if;
      if not menu.sold_in(v_item.recipe_id, p_restaurant_id) then
        raise exception '«%» no se vende en %.', v_item.display_name, v_r.name using errcode = '23514';
      end if;
      if v_cur.id is not null and v_cur.menu_item_id = v_item.id then
        -- El mismo plato: se reconfirma con el nombre de hoy (resuelve el aviso de nombre cambiado).
        update sales.pos_mappings set confirmed_pos_name = v_prod.pos_name, confirmed_at = now()
         where id = v_cur.id and confirmed_pos_name is distinct from v_prod.pos_name;
      else
        if v_cur.id is not null then
          update sales.pos_mappings set is_active = false where id = v_cur.id;
          v_items := v_items || v_cur.menu_item_id;
        end if;
        begin
          insert into sales.pos_mappings (group_id, restaurant_id, pos_product_id, menu_item_id, confirmed_pos_name)
          values (v_r.group_id, p_restaurant_id, v_prod.id, v_item.id, v_prod.pos_name);
        exception when unique_violation then
          raise exception 'Alguien mapeó «%» recién. Volvé a cargar la pantalla.', v_prod.pos_name using errcode = '23505';
        end;
      end if;
      v_items := v_items || v_item.id;
    end if;
    v_n := v_n + 1;
  end loop;
  if array_length(v_items, 1) > 0 then
    perform menu.enqueue_alert_check(v_r.group_id, 'item', array[p_restaurant_id], null, v_items);
  end if;
  return jsonb_build_object('result', 'applied', 'changes', v_n);
end
$$;
comment on function sales.save_mappings(uuid, jsonb, text) is
  'Confirma o quita en una transacción, con motivo, a qué plato corresponde cada producto de TapTapChef del local (sales.map_items en el local). El plato tiene que ser de la marca y venderse en el local. Cambiar de plato desactiva el mapeo anterior (queda la historia); confirmar el mismo plato guarda el nombre de hoy. Un dato inválido rechaza el lote entero.';
revoke execute on function sales.save_mappings(uuid, jsonb, text) from public;
grant execute on function sales.save_mappings(uuid, jsonb, text) to authenticated;

-- Crear un plato desde un producto de TapTapChef y mapearlo, en la misma transacción. El nombre propuesto es el de
-- TapTapChef; quien lo crea lo puede cambiar.
create function sales.create_item_from_product(p_pos_product_id uuid, p_recipe_id uuid, p_display_name text,
                                               p_list_value numeric, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_prod    sales.pos_products;
  v_r       org.restaurants;
  v_created jsonb;
  v_mapped  jsonb;
  v_reason  text := coalesce(nullif(btrim(p_reason), ''), 'Plato nuevo desde TapTapChef');
begin
  select * into v_prod from sales.pos_products where id = p_pos_product_id;
  select * into v_r from org.restaurants where id = v_prod.restaurant_id and deleted_at is null;
  if v_prod.id is null or v_r.id is null or not core.has_permission('sales.map_items', v_r.id) then
    return core.deny('sales.create_item_from_product',
                     'No tenés permiso para mapear los productos de TapTapChef de este local.', null,
                     jsonb_build_object('pos_product_id', p_pos_product_id), v_r.group_id, v_r.brand_id, v_r.id);
  end if;
  v_created := menu.create_menu_item_with_price(v_r.id, p_recipe_id,
                                                coalesce(nullif(btrim(p_display_name), ''), v_prod.pos_name),
                                                p_list_value, v_reason);
  if v_created ->> 'result' <> 'applied' then
    return v_created;
  end if;
  v_mapped := sales.save_mappings(v_r.id, jsonb_build_array(jsonb_build_object('pos_product_id', v_prod.id,
                                                                              'menu_item_id', v_created ->> 'id')),
                                  v_reason);
  -- Si el mapeo no se aplicó, se deshace también el plato: nunca queda un plato «mapeado» que no lo está.
  if v_mapped ->> 'result' is distinct from 'applied' then
    raise exception 'No se pudo mapear el plato nuevo: %', coalesce(v_mapped ->> 'message', 'sin detalle')
      using errcode = '42501';
  end if;
  return v_created || jsonb_build_object('mapped', true);
end
$$;
comment on function sales.create_item_from_product(uuid, uuid, text, numeric, text) is
  'Crea un plato de carta desde un producto de TapTapChef (nombre propuesto: el de TapTapChef) y lo mapea, en una transacción. Pide sales.map_items en el local y lo que pide el alta (menu.manage_items, y menu.propose_prices si trae precio).';
revoke execute on function sales.create_item_from_product(uuid, uuid, text, numeric, text) from public;
grant execute on function sales.create_item_from_product(uuid, uuid, text, numeric, text) to authenticated;

-- La cobertura de un local en los últimos p_days días cerrados (hasta ayer): qué parte de la venta está mapeada, los
-- productos sin plato y, por rubro del POS, si queda bloqueado (caso 15: un producto sin mapear deja su rubro sin
-- matriz). Sin descuentos ni ajustes; las anulaciones restan.
create function sales.coverage(p_restaurant_id uuid, p_days integer default 7)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_to    date := sales.today() - 1;
  v_from  date;
  v_store sales.pos_stores;
  v_out   jsonb;
begin
  if p_restaurant_id is null or not core.has_permission('sales.view', p_restaurant_id) then
    return null;
  end if;
  v_from := v_to - greatest(1, least(coalesce(p_days, 7), 92)) + 1;
  select * into v_store from sales.pos_stores where restaurant_id = p_restaurant_id and deleted_at is null;
  with lines as materialized (
    select l.pos_product_id, l.charged_amount, coalesce(p.pos_category, 'Sin rubro') as category,
           exists (select 1 from sales.pos_mappings m
                    where m.pos_product_id = l.pos_product_id and m.is_active and m.deleted_at is null) as mapped
      from sales.pos_ticket_lines l
      join sales.pos_products p on p.id = l.pos_product_id
     where l.restaurant_id = p_restaurant_id and not l.is_adjustment
       and l.ordered_at >= (v_from::timestamp at time zone 'America/Argentina/Buenos_Aires')
       and l.ordered_at < ((v_to + 1)::timestamp at time zone 'America/Argentina/Buenos_Aires')),
  products as (
    select pos_product_id, category, bool_or(mapped) as mapped, sum(charged_amount) as amount
      from lines group by pos_product_id, category),
  categories as (
    select category, sum(amount) as amount, sum(amount) filter (where not mapped and amount > 0) as unmapped_amount,
           count(*) filter (where not mapped and amount > 0) as unmapped
      from products group by category)
  select jsonb_build_object(
           'from', v_from, 'to', v_to,
           'has_store', v_store.id is not null,
           'total_amount', (select coalesce(sum(amount), 0) from products),
           'mapped_amount', (select coalesce(sum(amount) filter (where mapped), 0) from products),
           'rate', (select case when sum(amount) > 0
                                then round(coalesce(sum(amount) filter (where mapped), 0) / sum(amount), 4) end
                      from products),
           'unmapped_count', (select count(*) from products where not mapped and amount > 0),
           'last_sync_at', (select max(q.finished_at) from sales.pos_sync_requests q
                             where q.store_id = v_store.id and q.status = 'done'),
           'categories', coalesce((
             select jsonb_agg(jsonb_build_object('name', c.category, 'amount', c.amount,
                                                 'unmapped_amount', coalesce(c.unmapped_amount, 0),
                                                 'unmapped', c.unmapped, 'blocked', c.unmapped > 0)
                              order by c.amount desc)
               from categories c), '[]'::jsonb))
    into v_out;
  return v_out;
end
$$;
comment on function sales.coverage(uuid, integer) is
  'La cobertura de un local en los últimos p_days días cerrados (hasta ayer, hora de la Argentina): venta total y mapeada (sin descuentos; las anulaciones restan), porcentaje (vacío si no hubo venta: nunca 100 %), productos sin plato, última sincronización y, por rubro del POS, si queda bloqueado (caso 15). Pide sales.view en el local.';
revoke execute on function sales.coverage(uuid, integer) from public;
grant execute on function sales.coverage(uuid, integer) to authenticated;

-- Quiénes reciben el aviso de productos sin plato: el Gerente del local (con sales.map_items ahí y cuenta activa).
create function sales.mapping_recipients(p_restaurant_id uuid)
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select distinct a.user_id
    from org.restaurants r
    join core.user_role_assignments a on a.group_id = r.group_id and a.deleted_at is null
                                     and a.valid_from <= now() and (a.valid_until is null or a.valid_until > now())
                                     and (a.scope_type = 'group'
                                          or (a.scope_type = 'brand' and a.brand_id = r.brand_id)
                                          or (a.scope_type = 'restaurant' and a.restaurant_id = r.id))
    join core.roles ro on ro.id = a.role_id and ro.deleted_at is null and ro.code = 'restaurant_manager'
    join core.user_profiles p on p.id = a.user_id and p.status = 'active' and p.deleted_at is null
   where r.id = p_restaurant_id
     and core.user_has_permission_for_scope(a.user_id, 'sales.map_items', 'restaurant', r.group_id, r.brand_id, r.id)
$$;
comment on function sales.mapping_recipients(uuid) is
  'Interna: quiénes reciben el aviso de productos de TapTapChef sin plato de un local: el Gerente, con sales.map_items ahí y cuenta activa.';
revoke execute on function sales.mapping_recipients(uuid) from public;

-- MAPEO_FALTANTE (decisión de Joaco, 2026-12-04): cada mañana, si un local vendió ayer algo sin plato, un aviso al
-- Gerente (campana y mail), una vez por día y por local. No es una alarma de la carta.
create function sales.check_unmapped()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  s       record;
  u       record;
  v_day   date := sales.today() - 1;
  v_link  text;
  v_n     integer := 0;
begin
  perform core.set_change_context('Aviso de productos sin plato', 'maintenance');
  for s in
    select st.restaurant_id, st.id as store_id, r.name, r.group_id,
           count(*) as products, sum(x.amount) as amount
      from sales.pos_stores st
      join org.restaurants r on r.id = st.restaurant_id and r.deleted_at is null and r.status = 'active'
      join lateral (
        select l.pos_product_id, sum(l.charged_amount) as amount
          from sales.pos_ticket_lines l
         where l.restaurant_id = st.restaurant_id and l.store_id = st.id and not l.is_adjustment
           and l.ordered_at >= (v_day::timestamp at time zone 'America/Argentina/Buenos_Aires')
           and l.ordered_at < ((v_day + 1)::timestamp at time zone 'America/Argentina/Buenos_Aires')
           and not exists (select 1 from sales.pos_mappings m
                            where m.pos_product_id = l.pos_product_id and m.is_active and m.deleted_at is null)
         group by l.pos_product_id
        having sum(l.charged_amount) > 0) x on true
     where st.deleted_at is null and st.is_active
     group by st.restaurant_id, st.id, r.name, r.group_id
  loop
    v_link := format('/precios-y-carta/platos?local=%s&estado=sin-mapear', s.restaurant_id);
    continue when exists (select 1 from core.notifications n
                           where n.kind = 'sales_mapping_missing' and n.link = v_link
                             and n.created_at > now() - interval '20 hours');
    for u in
      select p.id, p.email from sales.mapping_recipients(s.restaurant_id) x(user_id)
        join core.user_profiles p on p.id = x.user_id
    loop
      insert into core.notifications (recipient_user_id, group_id, kind, title, body, link)
      values (u.id, s.group_id, 'sales_mapping_missing',
              left(format('%s vendió %s %s de TapTapChef sin plato', s.name, s.products,
                          case when s.products = 1 then 'producto' else 'productos' end), 200),
              left(format('Ayer: %s sin mapear. Sin plato, esa venta no cuenta para los márgenes ni para la matriz de su rubro. Mapealos en Precios y Carta → Platos → «Sin mapear en TapTapChef».',
                          menu.money_text(s.amount)), 500),
              v_link);
      insert into purchasing.outbound_messages (group_id, channel, target, subject, body, source_table, source_id)
      values (s.group_id, 'email', u.email,
              left(format('%s vendió %s %s de TapTapChef sin plato', s.name, s.products,
                          case when s.products = 1 then 'producto' else 'productos' end), 200),
              format(E'Ayer %s vendió %s de productos de TapTapChef que no tienen plato en la carta.\n\nSin plato, esa venta no cuenta para los márgenes ni para la matriz de su rubro.\n\nMapealos en Precios y Carta → Platos → «Sin mapear en TapTapChef».',
                     s.name, menu.money_text(s.amount)),
              'sales_notices', s.store_id);
      v_n := v_n + 1;
    end loop;
  end loop;
  return v_n;
end
$$;
comment on function sales.check_unmapped() is
  'Interna (cada mañana, después de la noche): si un local vendió ayer productos de TapTapChef sin plato (que movieron plata), avisa al Gerente (campana y mail), una vez por día y por local (MAPEO_FALTANTE, ADR-0079). Devuelve cuántos avisos dejó.';
revoke execute on function sales.check_unmapped() from public;

create index notifications_sales_mapping_idx on core.notifications (link, created_at) where kind = 'sales_mapping_missing';

select cron.schedule('grupo-lf-ventas-dia', '5 * * * *',
                     $$select sales.enqueue_sync('day'); select sales.check_stale(); select sales.check_shifts()$$);
select cron.schedule('grupo-lf-ventas-mapeo', '0 10 * * *', $$select sales.check_unmapped()$$);

-- ---------------------------------------------------------------------------
-- 8. El mapeo en la ficha del plato
-- ---------------------------------------------------------------------------
-- Los productos de TapTapChef mapeados a un plato en un local (para la ficha): nombre, código, si cambió el nombre.
create function sales.item_pos_products(p_menu_item_id uuid, p_restaurant_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case when core.has_permission('sales.view', p_restaurant_id) then jsonb_build_object(
    'can_map', core.has_permission('sales.map_items', p_restaurant_id),
    'products', coalesce((select jsonb_agg(jsonb_build_object('pos_product_id', p.id, 'code', p.external_id,
                                                              'name', p.pos_name,
                                                              'confirmed_name', m.confirmed_pos_name,
                                                              'renamed', p.pos_name is distinct from m.confirmed_pos_name)
                                           order by p.pos_name)
                            from sales.pos_mappings m
                            join sales.pos_products p on p.id = m.pos_product_id
                           where m.menu_item_id = p_menu_item_id and m.restaurant_id = p_restaurant_id
                             and m.is_active and m.deleted_at is null), '[]'::jsonb)) end
$$;
comment on function sales.item_pos_products(uuid, uuid) is
  'Para la ficha del plato: los productos de TapTapChef mapeados a ese plato en el local, con su nombre de hoy y el que tenía al confirmarse (renamed si cambió), y si la sesión mapea ahí (para «Sigue siendo este plato»). Vacío sin sales.view.';
revoke execute on function sales.item_pos_products(uuid, uuid) from public;
grant execute on function sales.item_pos_products(uuid, uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 9. La alarma de nombre cambiado en TapTapChef (POS_NAME_CHANGED), en el motor de alarmas de la carta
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
end
$$;
comment on function menu.alert_findings(uuid, uuid, date) is
  'Interna: las alarmas que hoy disparan para un plato en un local, con el motor de siempre (menu.item_economics): sin costo confiable, sin precio, deriva (roja si pasa 1,5 veces la máxima), food cost alto (roja si pasa el máximo por 5 puntos), contribución bajo el mínimo, cambió el nombre en TapTapChef (ADR-0079), canal no rentable (cumple en salón y no en el canal) y precio inconsistente entre canales. Sin política, sin alarma de margen. Un plato en prueba dentro de su gracia no dispara las de margen.';
revoke execute on function menu.alert_findings(uuid, uuid, date) from public;

-- ---------------------------------------------------------------------------
-- 10. El Inicio de Precios y Carta: la cobertura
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
  'Para el Inicio de Precios y Carta: si la sesión ve márgenes y gestiona alarmas en el local, el aviso de factura más reciente (últimos 7 días, a quien ve márgenes), los precios del local pendientes de aprobar, por lote, y la cobertura de TapTapChef de los últimos 7 días (sales.coverage; vacía sin sales.view).';
revoke execute on function menu.home_panel(uuid) from public;
grant execute on function menu.home_panel(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 11. La pestaña Ventas: el tope diario y los turnos que no cierran
-- ---------------------------------------------------------------------------
create or replace function sales.sync_overview(p_group_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_set    sales.sync_settings;
  v_stores boolean;
  v_out    jsonb;
begin
  if p_group_id is null or p_group_id not in (select core.visible_group_ids('sales.view')) then
    return null;
  end if;
  select * into v_set from sales.sync_settings where group_id = p_group_id and deleted_at is null;
  v_stores := core.has_permission_in_group('sales.manage_stores', p_group_id);
  select jsonb_build_object(
    'group_id', p_group_id,
    'settings', jsonb_build_object('interval_seconds', v_set.interval_seconds,
                                   'day_every_hours', v_set.day_every_hours,
                                   'stale_after_hours', v_set.stale_after_hours),
    'can_edit_settings', core.has_permission_in_group('menu.manage_policies', p_group_id),
    'can_edit_stores', v_stores,
    'last_request_at', (select max(c.last_request_at) from sales.sync_clocks c),
    -- El tope diario de la clave de TapTapChef: cuántas consultas salieron en las últimas 24 horas.
    'daily_limit', (select c.daily_limit from sales.sync_clocks c where c.source = 'taptapchef'),
    'daily_reserve', sales.night_reserve('taptapchef'),
    'daily_used', (select count(*) from sales.pos_request_log l
                    where l.source = 'taptapchef' and l.requested_at > now() - interval '24 hours'),
    'stores', coalesce((
      select jsonb_agg(x order by x ->> 'name' collate "C")
        from (
          select jsonb_build_object(
                   'restaurant_id', r.id, 'name', r.name, 'code', r.code,
                   'store_id', s.id, 'source', s.source, 'store_code', s.store_code,
                   'is_active', coalesce(s.is_active, false),
                   'can_edit', v_stores,
                   'last_sync_at', ls.last_ok,
                   'last_ticket_at', (select max(k.ticket_at) from sales.pos_tickets k where k.restaurant_id = r.id),
                   'last_arrival_at', la.last_arrival,
                   'queued', (select count(*) from sales.pos_sync_requests q
                               where q.store_id = s.id and q.status in ('queued', 'running')),
                   'shifts_mismatch', (select count(*) from sales.pos_shifts sh
                                        where sh.store_id = s.id and sh.check_status = 'mismatch'
                                          and coalesce(sh.closed_at, sh.created_at) > now() - interval '7 days'),
                   'failed', (select count(*) from sales.pos_sync_requests q
                               where q.store_id = s.id and q.status = 'failed'
                                 and q.finished_at > now() - interval '7 days'),
                   'last_error', (select q.error_message from sales.pos_sync_requests q
                                   where q.store_id = s.id and q.status = 'failed'
                                     and q.finished_at > now() - interval '7 days'
                                   order by q.finished_at desc limit 1),
                   'status', case when s.id is null then 'no_store'
                                  when not s.is_active then 'inactive'
                                  when s.stale_notified_at is not null then 'stale'
                                  when exists (select 1 from sales.pos_sync_requests q
                                                where q.store_id = s.id and q.status = 'failed'
                                                  and q.finished_at > coalesce(ls.last_ok, '-infinity')) then 'failing'
                                  when la.last_arrival is null then 'never'
                                  when la.last_arrival < now() - make_interval(hours => v_set.stale_after_hours)
                                    then 'stale'
                                  else 'ok' end) as x
            from org.restaurants r
            left join sales.pos_stores s on s.restaurant_id = r.id and s.deleted_at is null
            left join lateral (select max(q.finished_at) as last_ok from sales.pos_sync_requests q
                                where q.store_id = s.id and q.table_name = 'tickets' and q.status = 'done') ls on true
            left join lateral (select max(k.created_at) as last_arrival from sales.pos_tickets k
                                where k.store_id = s.id) la on true
           where r.group_id = p_group_id and r.deleted_at is null and r.status = 'active'
             and r.id in (select core.permitted_restaurant_ids('sales.view'))) y), '[]'::jsonb),
    'queued_total', (select count(*) from sales.pos_sync_requests q
                      where q.group_id = p_group_id and q.status in ('queued', 'running')
                        and q.restaurant_id in (select core.permitted_restaurant_ids('sales.view'))),
    'channel_map', coalesce((
      select jsonb_agg(jsonb_build_object('id', m.id, 'source', m.source, 'type_name', m.type_name,
                                          'channel_id', m.channel_id) order by m.channel_id is not null, m.type_name)
        from sales.pos_channel_map m where m.group_id = p_group_id and m.deleted_at is null), '[]'::jsonb),
    'channels', coalesce((
      select jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name) order by c.sort_order, c.name)
        from menu.sales_channels c where c.group_id = p_group_id and c.deleted_at is null), '[]'::jsonb))
    into v_out;
  return v_out;
end
$$;
comment on function sales.sync_overview(uuid) is
  'Para la pestaña Ventas: la configuración de la sincronización, cada local que la persona ve con su tienda y su estado (no_store sin ID de tienda, inactive pausada, stale vencido, failing con errores después del último éxito, never sin tickets todavía, ok), la última sincronización, el último ticket (venta) y el último ticket nuevo (llegada), lo pendiente, el último error y los turnos que no cierran de 7 días, y las consultas usadas del tope diario (últimas 24 horas); las equivalencias de canal, los canales y qué puede cambiar. Pide sales.view.';
revoke execute on function sales.sync_overview(uuid) from public;
grant execute on function sales.sync_overview(uuid) to authenticated;

-- La moneda de lo importado (moneda junto a cada importe, como pos_tickets).
comment on column sales.pos_ticket_lines.currency is 'Moneda de los importes del renglón (por ahora, solo pesos).';
comment on column sales.pos_fiscal_docs.currency is 'Moneda del comprobante (por ahora, solo pesos).';
comment on column sales.pos_shifts.currency is 'Moneda de los totales del turno (por ahora, solo pesos).';
