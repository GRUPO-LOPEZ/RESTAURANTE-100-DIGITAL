-- Datos de prueba para desarrollo local. SOLO DATOS FICTICIOS: nunca datos reales.
-- Se cargan con `npm run db:reset`, después de las migraciones.
-- Los ids son fijos para que las pruebas puedan referirse a ellos.
--
-- Hecho: un grupo ficticio, 3 marcas, 4 restaurantes y sus áreas (M3);
--        una persona por rol, un gerente de dos locales y una cuenta técnica (M4).
--        50 materias primas con alias, proveedores, productos de compra y alérgenos de prueba (2.1 A).
-- Fases siguientes: precios, rendimientos y 20 recetas.

-- NUNCA se carga en staging ni en producción: no usar `db push --include-seed` ni
-- Supabase Branching con seed contra proyectos remotos (ADR-0005).

begin;

-- Guardas: solo sobre una base local recién creada. Supabase alojado siempre usa SSL; la local no.
-- Un proyecto remoto nuevo también está vacío, por eso no alcanza con mirar si hay datos.
do $$
begin
  if current_setting('ssl') = 'on' then
    raise exception 'El seed solo corre en la base local (npm run db:reset). Esta base tiene SSL: no es local.';
  end if;
  if exists (select 1 from org.groups) or exists (select 1 from auth.users) then
    raise exception 'El seed solo corre sobre una base vacía (npm run db:reset). Esta base ya tiene datos.';
  end if;
end
$$;

select core.set_change_context('Datos de prueba locales', 'seed');

-- Razón social y CUIT ficticios (el CUIT no es válido a propósito).
insert into org.groups (id, name, legal_name, tax_id) values
  ('00000000-0000-4000-8000-000000000001', 'Grupo Demo', 'Grupo Demo S.A. (ficticia)', '00000000000');

insert into org.brands (id, group_id, name, code) values
  ('00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000000001', 'Demo Pastas', 'PASTAS'),
  ('00000000-0000-4000-8000-000000000102', '00000000-0000-4000-8000-000000000001', 'Demo Parrilla', 'PARRILLA'),
  ('00000000-0000-4000-8000-000000000103', '00000000-0000-4000-8000-000000000001', 'Demo Café', 'CAFE');

insert into org.restaurants (id, group_id, brand_id, name) values
  ('00000000-0000-4000-8000-000000000201', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000101', 'Demo Pastas Centro'),
  ('00000000-0000-4000-8000-000000000202', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000101', 'Demo Pastas Norte'),
  ('00000000-0000-4000-8000-000000000203', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000102', 'Demo Parrilla Centro'),
  ('00000000-0000-4000-8000-000000000204', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000103', 'Demo Café Centro');

-- Áreas con ids fijos: ...03RA, donde R es el restaurante (1 a 4) y A el área (1 a 3).
insert into org.areas (id, group_id, restaurant_id, name)
select
  format('00000000-0000-4000-8000-0000000003%s%s', right(r.id::text, 1), a.n)::uuid,
  r.group_id, r.id, a.name
from org.restaurants r
cross join (values (1, 'Cocina'), (2, 'Salón'), (3, 'Depósito')) as a (n, name);

-- ---------------------------------------------------------------------------
-- Personas de prueba: una por rol, más un gerente de dos locales (M4).
-- Ids ...04NN. Correo <rol>@ejemplo.test. Contraseña de prueba SOLO LOCAL: Demo-Local-2026!
-- Se cargan en auth.users y auth.identities para poder probar el ingreso; el trigger de
-- M1/M4 crea el actor y el perfil.
-- ---------------------------------------------------------------------------
create temporary table seed_people (id uuid, email text, first_name text, last_name text, role_code text,
  scope core.scope_type, brand_id uuid, restaurant_id uuid) on commit drop;

insert into seed_people values
  ('00000000-0000-4000-8000-000000000401', 'superadmin@ejemplo.test',  'Sofía',   'Admin',     'superadmin',         'group', null, null),
  ('00000000-0000-4000-8000-000000000402', 'direccion@ejemplo.test',   'Diego',   'Dirección', 'general_management', 'group', null, null),
  -- Segunda persona de Dirección General: para probar que nadie aprueba lo propio (decisión de Joaco, 2026-10-20).
  ('00000000-0000-4000-8000-000000000412', 'direccion2@ejemplo.test',  'Delia',   'Dirección', 'general_management', 'group', null, null),
  ('00000000-0000-4000-8000-000000000403', 'director@ejemplo.test',    'Marta',   'Marca',     'brand_director',     'brand',
    '00000000-0000-4000-8000-000000000101', null),
  ('00000000-0000-4000-8000-000000000404', 'gerente@ejemplo.test',     'Gonzalo', 'Gerente',   'restaurant_manager', 'restaurant',
    '00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000000201'),
  ('00000000-0000-4000-8000-000000000405', 'chef@ejemplo.test',        'Carla',   'Chef',      'executive_chef',     'brand',
    '00000000-0000-4000-8000-000000000101', null),
  -- Chef de todo el grupo: aprueba los rendimientos estándar, que valen para todas las marcas
  -- (decisión de Joaco, 2026-10-29, ADR-0021).
  ('00000000-0000-4000-8000-000000000413', 'chefgrupo@ejemplo.test',   'Gabriel', 'Chef Grupo', 'executive_chef',    'group', null, null),
  ('00000000-0000-4000-8000-000000000406', 'jefecocina@ejemplo.test',  'Julián',  'Cocina',    'head_chef',          'restaurant',
    '00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000000201'),
  ('00000000-0000-4000-8000-000000000407', 'controller@ejemplo.test',  'Camila',  'Costos',    'controller',         'group', null, null),
  ('00000000-0000-4000-8000-000000000408', 'compras@ejemplo.test',     'Pablo',   'Compras',   'purchasing',         'group', null, null),
  ('00000000-0000-4000-8000-000000000409', 'cocinero@ejemplo.test',    'Lucía',   'Operadora', 'cook',               'restaurant',
    '00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000000201'),
  ('00000000-0000-4000-8000-000000000410', 'auditor@ejemplo.test',     'Andrés',  'Auditor',   'auditor',            'group', null, null),
  -- Gerente de dos locales: dos asignaciones (Centro y Norte de Demo Pastas).
  ('00000000-0000-4000-8000-000000000411', 'gerente2@ejemplo.test',    'Nora',    'Dos Locales', 'restaurant_manager', 'restaurant',
    '00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000000201'),
  ('00000000-0000-4000-8000-000000000411', 'gerente2@ejemplo.test',    'Nora',    'Dos Locales', 'restaurant_manager', 'restaurant',
    '00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000000202'),
  -- Cocina (ADR-0100): quien solo carga y quien audita los procesos.
  ('00000000-0000-4000-8000-000000000414', 'usuariocarga@ejemplo.test',     'Diego', 'Carga',     'data_entry',      'restaurant',
    '00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000000201'),
  ('00000000-0000-4000-8000-000000000415', 'auditorprocesos@ejemplo.test', 'Paula', 'Procesos',  'process_auditor', 'group', null, null),
  -- Cuentas de prueba para Playwright (ids ...05NN): una por proyecto (celular y computadora)
  -- para las pruebas que bloquean o desactivan cuentas, así no se pisan entre sí.
  ('00000000-0000-4000-8000-000000000501', 'e2e-bloqueo-celular@ejemplo.test',     'Prueba', 'Bloqueo Celular',     'cook', 'restaurant',
    '00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000000201'),
  ('00000000-0000-4000-8000-000000000502', 'e2e-bloqueo-computadora@ejemplo.test', 'Prueba', 'Bloqueo Computadora', 'cook', 'restaurant',
    '00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000000201'),
  ('00000000-0000-4000-8000-000000000503', 'e2e-baja-celular@ejemplo.test',        'Prueba', 'Baja Celular',        'cook', 'restaurant',
    '00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000000201'),
  ('00000000-0000-4000-8000-000000000504', 'e2e-baja-computadora@ejemplo.test',    'Prueba', 'Baja Computadora',    'cook', 'restaurant',
    '00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000000201'),
  -- Suspender y levantar la suspensión (pantalla de la ficha).
  ('00000000-0000-4000-8000-000000000505', 'e2e-pausa-celular@ejemplo.test',       'Prueba', 'Pausa Celular',       'cook', 'restaurant',
    '00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000000201'),
  ('00000000-0000-4000-8000-000000000506', 'e2e-pausa-computadora@ejemplo.test',   'Prueba', 'Pausa Computadora',   'cook', 'restaurant',
    '00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000000201'),
  -- Recuperar y cambiar la contraseña (cambian la contraseña: nadie más las usa).
  ('00000000-0000-4000-8000-000000000507', 'e2e-clave-celular@ejemplo.test',       'Prueba', 'Clave Celular',       'cook', 'restaurant',
    '00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000000201'),
  ('00000000-0000-4000-8000-000000000508', 'e2e-clave-computadora@ejemplo.test',   'Prueba', 'Clave Computadora',   'cook', 'restaurant',
    '00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000000201');

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
  confirmation_token, recovery_token, email_change_token_new, email_change
)
select distinct on (p.id)
  '00000000-0000-0000-0000-000000000000', p.id, 'authenticated', 'authenticated', p.email,
  extensions.crypt('Demo-Local-2026!', extensions.gen_salt('bf')), now(),
  '{"provider": "email", "providers": ["email"]}',
  jsonb_build_object('first_name', p.first_name, 'last_name', p.last_name),
  now(), now(), '', '', '', ''
from seed_people p;

insert into auth.identities (id, user_id, provider_id, provider, identity_data, last_sign_in_at, created_at, updated_at)
select distinct on (p.id)
  gen_random_uuid(), p.id, p.id::text, 'email',
  jsonb_build_object('sub', p.id::text, 'email', p.email, 'email_verified', true),
  now(), now(), now()
from seed_people p;

insert into core.user_memberships (user_id, group_id)
select distinct p.id, '00000000-0000-4000-8000-000000000001'::uuid from seed_people p;

insert into core.user_role_assignments (user_id, role_id, scope_type, group_id, brand_id, restaurant_id)
select p.id, r.id, p.scope, '00000000-0000-4000-8000-000000000001', p.brand_id, p.restaurant_id
from seed_people p
join core.roles r on r.code = p.role_code;

-- Doble verificación ya registrada para las personas con roles que la exigen (niveles 1 a 4 y
-- Controller). Secreto TOTP FICTICIO, solo local y público a propósito: JBSWY3DPEHPK3PXP.
-- Las pruebas de Playwright calculan el código con ese secreto.
insert into auth.mfa_factors (id, user_id, friendly_name, factor_type, status, secret, created_at, updated_at)
select gen_random_uuid(), p.id, 'App de prueba', 'totp', 'verified', 'JBSWY3DPEHPK3PXP', now(), now()
  from (select distinct p.id from seed_people p
          join core.roles r on r.code = p.role_code and r.requires_mfa) as p;

-- Cuenta técnica de prueba (sin roles ni permisos: los agentes llegan en la Fase 5).
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
  confirmation_token, recovery_token, email_change_token_new, email_change
) values (
  '00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-000000000499', 'authenticated', 'authenticated',
  'agente.prueba@ejemplo.test', null, now(),
  '{"provider": "email", "providers": ["email"], "actor_type": "service_account"}', '{}',
  now(), now(), '', '', '', ''
);

insert into core.service_accounts (id, code, name, description, owner_user_id) values (
  '00000000-0000-4000-8000-000000000499', 'agente-prueba', 'Agente de prueba',
  'Cuenta técnica ficticia para probar la estructura. Sin permisos.', '00000000-0000-4000-8000-000000000401'
);

-- ---------------------------------------------------------------------------
-- Datos de la Fase 1 según el documento de Soy: dónde trabaja cada persona, puestos y áreas
-- e ingresos de los últimos 30 días (todo ficticio).
-- ---------------------------------------------------------------------------
-- Quienes tienen un rol de local trabajan en ese local.
insert into core.user_memberships (user_id, group_id, brand_id, restaurant_id)
select distinct p.id, '00000000-0000-4000-8000-000000000001'::uuid, p.brand_id, p.restaurant_id
  from seed_people p where p.scope = 'restaurant';

update core.user_profiles set job_title = v.job_title, area_id = v.area_id::uuid
  from (values
    ('00000000-0000-4000-8000-000000000404', 'Gerente del local', null),
    ('00000000-0000-4000-8000-000000000406', 'Jefe de cocina', '00000000-0000-4000-8000-000000000311'),
    ('00000000-0000-4000-8000-000000000409', 'Cocinera de línea', '00000000-0000-4000-8000-000000000311'),
    ('00000000-0000-4000-8000-000000000405', 'Chef de la marca', null),
    ('00000000-0000-4000-8000-000000000407', 'Analista de costos', null),
    ('00000000-0000-4000-8000-000000000408', 'Responsable de compras', null)
  ) as v (id, job_title, area_id)
 where core.user_profiles.id = v.id::uuid;

-- ---------------------------------------------------------------------------
-- Catálogo de materias primas (Fase 2, etapa 2.1 A). Todo ficticio, con código DEMO-.
-- Ids fijos: categorías ...0007CC, ingredientes ...0008NN, proveedores ...0009PP.
-- Sin precios ni rendimientos: llegan en 2.1 B y 2.1 C.
-- ---------------------------------------------------------------------------
-- Rubros (ADR-0038): las categorías del seed conservan su nombre viejo y llevan a mano el código del rubro
-- de Soy que les corresponde (el mismo que les daría recipes.map_legacy_categories por la primera palabra).
-- «Almacén» no coincide con ninguno y su código lo arma el trigger (MP-ALM). Los rubros de Soy que faltan los
-- carga recipes.install_default_categories. El mapeo de datos ya cargados se prueba en 250_rubros.
insert into catalog.ingredient_categories (id, group_id, name, code) values
  ('00000000-0000-4000-8000-000000000701', '00000000-0000-4000-8000-000000000001', 'Verduras y frutas', 'MP-VER'),
  ('00000000-0000-4000-8000-000000000702', '00000000-0000-4000-8000-000000000001', 'Carnes', 'MP-CAR'),
  ('00000000-0000-4000-8000-000000000703', '00000000-0000-4000-8000-000000000001', 'Lácteos', 'MP-LAC'),
  ('00000000-0000-4000-8000-000000000704', '00000000-0000-4000-8000-000000000001', 'Huevos', 'MP-HUE'),
  ('00000000-0000-4000-8000-000000000705', '00000000-0000-4000-8000-000000000001', 'Harinas y pastas secas', 'MP-HAR'),
  ('00000000-0000-4000-8000-000000000706', '00000000-0000-4000-8000-000000000001', 'Aceites y grasas', 'MP-ACE'),
  ('00000000-0000-4000-8000-000000000707', '00000000-0000-4000-8000-000000000001', 'Almacén', null),
  ('00000000-0000-4000-8000-000000000708', '00000000-0000-4000-8000-000000000001', 'Especias y condimentos', 'MP-ESP');
-- El IVA de cada rubro, revisado (M4): verduras y frutas y harinas y pastas secas (el tomate y el arroz) al 10,5 %; el
-- resto, al 21 %. Los precios de abajo siguen al 21 % a propósito: los precios ya cargados conservan su alícuota.
update catalog.ingredient_categories
   set vat_rate = case when id in ('00000000-0000-4000-8000-000000000701', '00000000-0000-4000-8000-000000000705')
                       then 10.5 else 21 end,
       vat_confirmed_at = now()
 where group_id = '00000000-0000-4000-8000-000000000001' and parent_id is null;
-- Descripción de ejemplo de 3 rubros (ADR-0066).
update catalog.ingredient_categories c set description = v.description
  from (values
    ('MP-VER', 'Verduras, hortalizas, frutas y hierbas frescas. Se compran por kg o por atado y se controlan al recibir: frescura, temperatura y estado.'),
    ('MP-CAR', 'Carnes rojas y aves. Se reciben refrigeradas y se controla la temperatura al llegar.'),
    ('MP-HUE', 'Huevos frescos y pasteurizados.')) as v (code, description)
 where c.code = v.code and c.group_id = '00000000-0000-4000-8000-000000000001';

create temporary table seed_ingredients (n int, name text, category int, unit text, aliases text[]) on commit drop;
insert into seed_ingredients values
  (1, 'Tomate perita', 1, 'g', '{tomate}'), (2, 'Cebolla', 1, 'g', '{cebolla blanca}'), (3, 'Ajo', 1, 'g', '{}'),
  (4, 'Zanahoria', 1, 'g', '{}'), (5, 'Papa', 1, 'g', '{papa blanca}'), (6, 'Morrón rojo', 1, 'g', '{pimiento rojo}'),
  (7, 'Albahaca', 1, 'g', '{}'), (8, 'Perejil', 1, 'g', '{}'), (9, 'Limón', 1, 'unit', '{}'),
  (10, 'Zapallo', 1, 'g', '{calabaza}'), (11, 'Carne picada especial', 2, 'g', '{picada}'),
  (12, 'Bola de lomo', 2, 'g', '{}'), (13, 'Nalga', 2, 'g', '{}'), (14, 'Pechuga de pollo', 2, 'g', '{suprema}'),
  (15, 'Bondiola de cerdo', 2, 'g', '{bondiola}'), (16, 'Panceta', 2, 'g', '{}'), (17, 'Vacío', 2, 'g', '{}'),
  (18, 'Chorizo parrillero', 2, 'unit', '{chorizo}'), (19, 'Mozzarella', 3, 'g', '{muzza,mozza}'),
  (20, 'Queso rallado', 3, 'g', '{rallado}'), (21, 'Ricota', 3, 'g', '{ricotta}'), (22, 'Crema de leche', 3, 'ml', '{crema}'),
  (23, 'Leche entera', 3, 'ml', '{leche}'), (24, 'Manteca', 3, 'g', '{}'), (25, 'Queso provolone', 3, 'g', '{provoleta}'),
  (26, 'Huevo', 4, 'unit', '{huevos}'), (27, 'Harina 000', 5, 'g', '{harina}'), (28, 'Harina 0000', 5, 'g', '{}'),
  (29, 'Sémola', 5, 'g', '{}'), (30, 'Spaghetti secos', 5, 'g', '{fideos}'), (31, 'Arroz carnaroli', 5, 'g', '{arroz}'),
  (32, 'Pan rallado', 5, 'g', '{}'), (33, 'Aceite de oliva', 6, 'ml', '{oliva}'), (34, 'Aceite de girasol', 6, 'ml', '{girasol}'),
  (35, 'Tomate triturado', 7, 'g', '{pulpa de tomate}'), (36, 'Azúcar', 7, 'g', '{}'), (37, 'Sal fina', 7, 'g', '{sal}'),
  (38, 'Vinagre de alcohol', 7, 'ml', '{vinagre}'), (39, 'Vino tinto para cocinar', 7, 'ml', '{vino}'),
  (40, 'Levadura fresca', 7, 'g', '{levadura}'), (41, 'Pimienta negra', 8, 'g', '{pimienta}'), (42, 'Orégano', 8, 'g', '{}'),
  (43, 'Ají molido', 8, 'g', '{}'), (44, 'Nuez moscada', 8, 'g', '{}'), (45, 'Pimentón dulce', 8, 'g', '{pimentón}'),
  (46, 'Laurel', 8, 'g', '{}'), (47, 'Comino', 8, 'g', '{}'), (48, 'Aceitunas verdes', 7, 'g', '{aceitunas}'),
  (49, 'Atún al natural', 7, 'g', '{atún}'), (50, 'Champiñones', 1, 'g', '{hongos}');

insert into catalog.ingredients (id, group_id, code, name, category_id, recipe_unit_id)
select format('00000000-0000-4000-8000-%s', lpad((800 + s.n)::text, 12, '0'))::uuid,
       '00000000-0000-4000-8000-000000000001', format('DEMO-ING-%s', lpad(s.n::text, 3, '0')), s.name,
       format('00000000-0000-4000-8000-%s', lpad((700 + s.category)::text, 12, '0'))::uuid, u.id
  from seed_ingredients s join catalog.units u on u.code = s.unit;

insert into catalog.ingredient_aliases (group_id, ingredient_id, alias)
select '00000000-0000-4000-8000-000000000001', format('00000000-0000-4000-8000-%s', lpad((800 + s.n)::text, 12, '0'))::uuid, a
  from seed_ingredients s cross join unnest(s.aliases) as a;

-- Conversiones de prueba. La del aceite es la densidad del caso 16 del documento de Soy.
insert into catalog.ingredient_unit_conversions (group_id, ingredient_id, kind, factor, source, measured_on, measured_by)
values
  ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000833', 'density', 0.92, 'measured', '2026-10-01', 'Dato de prueba (caso 16)'),
  ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000809', 'unit_weight', 120, 'estimated', '2026-10-01', 'Dato de prueba'),
  ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000818', 'unit_weight', 110, 'estimated', '2026-10-01', 'Dato de prueba');

insert into catalog.suppliers (id, group_id, code, name, is_internal) values
  ('00000000-0000-4000-8000-000000000901', '00000000-0000-4000-8000-000000000001', 'DEMO-PROV-01', 'Verdulería Demo', false),
  ('00000000-0000-4000-8000-000000000902', '00000000-0000-4000-8000-000000000001', 'DEMO-PROV-02', 'Frigorífico Demo', false),
  ('00000000-0000-4000-8000-000000000903', '00000000-0000-4000-8000-000000000001', 'DEMO-PROV-03', 'Lácteos Demo', false),
  ('00000000-0000-4000-8000-000000000904', '00000000-0000-4000-8000-000000000001', 'DEMO-PROV-04', 'Almacén Mayorista Demo', false),
  ('00000000-0000-4000-8000-000000000905', '00000000-0000-4000-8000-000000000001', 'DEMO-PROV-05', 'Molino Demo', false),
  ('00000000-0000-4000-8000-000000000906', '00000000-0000-4000-8000-000000000001', 'DEMO-PROV-06', 'Pastas Demo (interna)', true);

-- Ficha completa de proveedor (Fase 3, ADR-0050). Todo inventado: CUIT ficticios con dígito verificador válido
-- (30-50000001-1 …), teléfonos y correos @ejemplo.test. Nunca un proveedor, un CUIT ni una cuenta reales.
update catalog.suppliers s
   set name = v.legal, trade_name = v.trade, tax_id = v.cuit, vat_condition = v.vat::org.vat_condition,
       address = v.address, city = 'Ciudad Demo', phone = v.phone, whatsapp = v.phone,
       email = v.email, sales_contact = v.sales, admin_contact = 'Administración Demo'
  from (values
    ('00000000-0000-4000-8000-000000000901'::uuid, 'Verdulería Demo S.R.L.', 'Verdulería Demo', '30500000011',
     'registered', 'Calle Ficticia 101', '11 5000-0001', 'ventas.verduleria@ejemplo.test', 'Ana (ventas)'),
    ('00000000-0000-4000-8000-000000000902', 'Frigorífico Demo S.A.', 'Frigorífico Demo', '30500000029',
     'registered', 'Calle Ficticia 202', '11 5000-0002', 'ventas.frigorifico@ejemplo.test', 'Bruno (ventas)'),
    ('00000000-0000-4000-8000-000000000903', 'Lácteos Demo S.A.', 'Lácteos Demo', '30500000038',
     'registered', 'Calle Ficticia 303', '11 5000-0003', 'ventas.lacteos@ejemplo.test', 'Carla (ventas)'),
    ('00000000-0000-4000-8000-000000000904', 'Almacén Mayorista Demo S.A.', 'Almacén Mayorista Demo', '30500000046',
     'registered', 'Calle Ficticia 404', '11 5000-0004', 'ventas.almacen@ejemplo.test', 'Diego (ventas)'),
    ('00000000-0000-4000-8000-000000000905', 'Molino Demo S.A.', 'Molino Demo', '30500000054',
     'registered', 'Calle Ficticia 505', '11 5000-0005', 'ventas.molino@ejemplo.test', 'Elena (ventas)'),
    ('00000000-0000-4000-8000-000000000906', 'Pastas Demo (interna)', 'Pastas Demo', '30500000070',
     'monotax', 'Calle Ficticia 606', '11 5000-0006', 'pastas@ejemplo.test', 'Fede (producción)')
  ) as v (id, legal, trade, cuit, vat, address, phone, email, sales)
 where s.id = v.id;
-- El Molino no se usa más (inactivo, con su ficha y su historia).
update catalog.suppliers set is_active = false where id = '00000000-0000-4000-8000-000000000905';

insert into purchasing.supplier_terms (group_id, supplier_id, order_days, delivery_days, receiving_from, receiving_to,
                                       po_channel, po_channel_target, billing_modes, price_list_frequency,
                                       requires_po_approval)
select '00000000-0000-4000-8000-000000000001', v.id, v.order_days, v.delivery_days, v.r_from, v.r_to,
       v.channel::purchasing.channel, v.target, v.billing::purchasing.billing_mode[],
       v.freq::purchasing.list_frequency, v.approval
  from (values
    ('00000000-0000-4000-8000-000000000901'::uuid, '{1,2,3,4,5,6}'::smallint[], '{2,3,4,5,6,7}'::smallint[],
     '07:00'::time, '11:00'::time, 'whatsapp', '+54 11 5000-0001', '{handwritten_note,a}', 'weekly', false),
    ('00000000-0000-4000-8000-000000000902', '{1,3,5}', '{2,4,6}', '08:00', '12:00',
     'email', 'pedidos.frigorifico@ejemplo.test', '{invoice_remito}', 'biweekly', true),
    ('00000000-0000-4000-8000-000000000903', '{1,4}', '{2,5}', '08:00', '15:00',
     'whatsapp', '+54 11 5000-0003', '{a,invoice_remito}', 'monthly', false),
    ('00000000-0000-4000-8000-000000000904', '{2}', '{4}', '09:00', '17:00',
     'supplier_portal', 'https://pedidos.ejemplo.test/almacen', '{a}', 'monthly', true),
    ('00000000-0000-4000-8000-000000000905', '{3}', '{5}', '08:00', '12:00',
     'email', 'pedidos.molino@ejemplo.test', '{remito_then_invoice}', 'monthly', false),
    ('00000000-0000-4000-8000-000000000906', '{1,2,3,4,5}', '{1,2,3,4,5}', '06:00', '10:00',
     'whatsapp', '+54 11 5000-0006', '{non_fiscal}', null, false)
  ) as v (id, order_days, delivery_days, r_from, r_to, channel, target, billing, freq, approval);

insert into purchasing.supplier_payment_terms (group_id, supplier_id, payment_terms, payment_days, minimum_order_amount)
select '00000000-0000-4000-8000-000000000001', v.id, v.terms::purchasing.payment_terms, v.days, v.minimum
  from (values
    ('00000000-0000-4000-8000-000000000901'::uuid, 'cash_on_delivery', 0, null::numeric),
    ('00000000-0000-4000-8000-000000000902', 'account', 30, 150000),
    ('00000000-0000-4000-8000-000000000903', 'same_day_transfer', 0, 50000),
    ('00000000-0000-4000-8000-000000000904', 'account', 15, 200000),
    ('00000000-0000-4000-8000-000000000905', 'account', 7, null),
    ('00000000-0000-4000-8000-000000000906', 'cash', 0, null)
  ) as v (id, terms, days, minimum);

insert into purchasing.supplier_payment_accounts (group_id, supplier_id, method, cbu, alias, bank, holder_name,
                                                  holder_tax_id, electronic_code)
select '00000000-0000-4000-8000-000000000001', v.id, v.method::purchasing.payment_method, v.cbu, v.alias, v.bank,
       v.holder, v.holder_cuit, v.code
  from (values
    ('00000000-0000-4000-8000-000000000901'::uuid, 'cash', null, null, null, null, null, null),
    ('00000000-0000-4000-8000-000000000902', 'transfer', '0000000000000000000001', 'frigorifico.demo', 'Banco Demo',
     'Frigorífico Demo S.A.', '30500000029', null),
    ('00000000-0000-4000-8000-000000000902', 'echeq', null, null, 'Banco Demo', 'Frigorífico Demo S.A.',
     '30500000029', null),
    ('00000000-0000-4000-8000-000000000903', 'transfer', null, 'lacteos.demo', 'Billetera Demo', 'Lácteos Demo S.A.',
     '30500000038', null),
    ('00000000-0000-4000-8000-000000000904', 'transfer', '0000000000000000000004', null, 'Banco Demo',
     'Almacén Mayorista Demo S.A.', '30500000046', null),
    ('00000000-0000-4000-8000-000000000904', 'electronic_code', null, null, null, null, null, '0000-1234-5678'),
    ('00000000-0000-4000-8000-000000000906', 'cash', null, null, null, null, null, null)
  ) as v (id, method, cbu, alias, bank, holder, holder_cuit, code);

insert into purchasing.supplier_categories (group_id, supplier_id, category_id)
select '00000000-0000-4000-8000-000000000001', v.supplier::uuid, v.category::uuid
  from (values
    ('00000000-0000-4000-8000-000000000901', '00000000-0000-4000-8000-000000000701'),
    ('00000000-0000-4000-8000-000000000901', '00000000-0000-4000-8000-000000000704'),
    ('00000000-0000-4000-8000-000000000902', '00000000-0000-4000-8000-000000000702'),
    ('00000000-0000-4000-8000-000000000903', '00000000-0000-4000-8000-000000000703'),
    ('00000000-0000-4000-8000-000000000904', '00000000-0000-4000-8000-000000000706'),
    ('00000000-0000-4000-8000-000000000904', '00000000-0000-4000-8000-000000000707'),
    ('00000000-0000-4000-8000-000000000904', '00000000-0000-4000-8000-000000000708'),
    ('00000000-0000-4000-8000-000000000905', '00000000-0000-4000-8000-000000000705'),
    ('00000000-0000-4000-8000-000000000906', '00000000-0000-4000-8000-000000000705')
  ) as v (supplier, category);

-- Cada proveedor nos tiene con su número de cliente, distinto en cada local.
insert into purchasing.supplier_customer_numbers (group_id, supplier_id, restaurant_id, customer_number)
values
  ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000902',
   '00000000-0000-4000-8000-000000000201', 'CLI-0101'),
  ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000902',
   '00000000-0000-4000-8000-000000000203', 'CLI-0102'),
  ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000903',
   '00000000-0000-4000-8000-000000000201', '4410');

-- Un producto por ingrediente, según cómo se compra cada categoría, y un segundo producto para
-- algunos (la mozzarella de dos marcas es la pregunta N6).
insert into catalog.purchase_products (group_id, code, ingredient_id, supplier_id, description, package_unit_id,
                                       units_per_package, content_per_unit, content_unit_id)
select '00000000-0000-4000-8000-000000000001', format('DEMO-PROD-%s', lpad(s.n::text, 3, '0')),
       format('00000000-0000-4000-8000-%s', lpad((800 + s.n)::text, 12, '0'))::uuid,
       format('00000000-0000-4000-8000-%s', lpad((900 + p.supplier)::text, 12, '0'))::uuid,
       s.name || ', ' || p.label, pu.id, p.units, p.content, cu.id
  from seed_ingredients s
  join (values
    (1, 1, 'cajón de 10 kg', 'box', 1, 10000, 'g'),   (2, 2, 'por kg', 'kg', 1, 1000, 'g'),
    (3, 3, 'horma de 4 kg', 'wheel', 1, 4000, 'g'),   (4, 4, 'bolsa de 5 kg', 'bag', 1, 5000, 'g'),
    (5, 5, 'bolsa de 25 kg', 'bag', 1, 25000, 'g'),   (6, 4, 'caja de 12 × 500 ml', 'box', 12, 500, 'ml'),
    (7, 4, 'lata de 1 kg', 'can', 1, 1000, 'g'),      (8, 4, 'paquete de 100 g', 'pack', 1, 100, 'g'),
    (9, 3, 'caja de 12 × 1 l', 'box', 12, 1000, 'ml'), (10, 1, 'maple de 30', 'box', 30, 1, 'unit'),
    (11, 1, 'por kg', 'kg', 1, 1000, 'g'),            (12, 4, 'bidón de 5 l', 'jug', 1, 5000, 'ml')
  ) as p (k, supplier, label, package, units, content, content_unit)
    on p.k = case
      when s.n in (9, 18) then 11                                   -- se usan por unidad, se compran por kg
      when s.n = 26 then 10
      when s.n = 7 or s.n = 8 then 2
      when s.category = 1 then 1
      when s.category = 2 then 2
      when s.n in (19, 25) then 3
      when s.n in (22, 23) then 9
      when s.category = 3 then 4
      when s.category = 5 and s.n <> 27 then 4
      when s.n = 27 then 5
      when s.n = 33 then 6
      when s.n in (34, 38, 39) then 12
      when s.n in (35, 48, 49) then 7
      when s.category = 8 then 8
      else 4 end
  join catalog.units pu on pu.code = p.package
  join catalog.units cu on cu.code = p.content_unit;

insert into catalog.purchase_products (group_id, code, ingredient_id, supplier_id, description, brand_name, package_unit_id,
                                       units_per_package, content_per_unit, content_unit_id)
select '00000000-0000-4000-8000-000000000001', format('DEMO-PROD-%s', lpad((100 + x.n)::text, 3, '0')),
       format('00000000-0000-4000-8000-%s', lpad((800 + x.n)::text, 12, '0'))::uuid,
       format('00000000-0000-4000-8000-%s', lpad((900 + x.supplier)::text, 12, '0'))::uuid,
       x.description, x.brand, pu.id, x.units, x.content, cu.id
  from (values
    (19, 3, 'Mozzarella Marca Demo B, barra de 3 kg', 'Marca Demo B', 'pack', 1, 3000, 'g'),
    (11, 2, 'Carne picada especial, caja de 10 kg', null, 'box', 1, 10000, 'g'),
    (27, 5, 'Harina 000, bolsa de 1 kg', null, 'bag', 1, 1000, 'g'),
    (33, 4, 'Aceite de oliva, bidón de 5 l', null, 'jug', 1, 5000, 'ml'),
    (26, 1, 'Huevo, cajón de 180', null, 'box', 180, 1, 'unit'),
    (1, 4, 'Tomate perita, por kg', null, 'kg', 1, 1000, 'g'),
    (21, 6, 'Ricota de la planta interna, balde de 5 kg', null, 'pack', 1, 5000, 'g'),
    (30, 6, 'Spaghetti de la planta interna, bolsa de 5 kg', null, 'bag', 1, 5000, 'g'),
    (24, 3, 'Manteca, pan de 5 kg', null, 'pack', 1, 5000, 'g'),
    (23, 3, 'Leche entera, sachet de 1 l', null, 'bag', 1, 1000, 'ml')
  ) as x (n, supplier, description, brand, package, units, content, content_unit)
  join catalog.units pu on pu.code = x.package
  join catalog.units cu on cu.code = x.content_unit;

-- Alérgenos de prueba, SIN VALIDAR: la lista real la valida un responsable (pregunta N5).
insert into catalog.allergens (id, group_id, code, name) values
  ('00000000-0000-4000-8000-000000000951', '00000000-0000-4000-8000-000000000001', 'DEMO-GLUTEN', 'Cereales con gluten'),
  ('00000000-0000-4000-8000-000000000952', '00000000-0000-4000-8000-000000000001', 'DEMO-LECHE', 'Leche'),
  ('00000000-0000-4000-8000-000000000953', '00000000-0000-4000-8000-000000000001', 'DEMO-HUEVO', 'Huevo'),
  ('00000000-0000-4000-8000-000000000954', '00000000-0000-4000-8000-000000000001', 'DEMO-PESCADO', 'Pescado'),
  ('00000000-0000-4000-8000-000000000955', '00000000-0000-4000-8000-000000000001', 'DEMO-SOJA', 'Soja'),
  ('00000000-0000-4000-8000-000000000956', '00000000-0000-4000-8000-000000000001', 'DEMO-MANI', 'Maní'),
  ('00000000-0000-4000-8000-000000000957', '00000000-0000-4000-8000-000000000001', 'DEMO-FRUTOS-SECOS', 'Frutos secos'),
  ('00000000-0000-4000-8000-000000000958', '00000000-0000-4000-8000-000000000001', 'DEMO-CRUSTACEOS', 'Crustáceos');
-- El gluten (TACC): «Sin TACC» en la carta sale de este alérgeno verificado como libre (ADR-0075).
update catalog.allergens set is_gluten = true where id = '00000000-0000-4000-8000-000000000951';

-- Algunos estados de prueba. El resto queda "sin dato", a propósito.
insert into catalog.ingredient_allergens (group_id, ingredient_id, allergen_id, status, source)
select '00000000-0000-4000-8000-000000000001', format('00000000-0000-4000-8000-%s', lpad((800 + x.n)::text, 12, '0'))::uuid,
       format('00000000-0000-4000-8000-%s', lpad((950 + x.allergen)::text, 12, '0'))::uuid,
       x.status::catalog.allergen_status, 'manual'
  from (values (19, 2, 'contains'), (20, 2, 'contains'), (21, 2, 'contains'), (22, 2, 'contains'), (23, 2, 'contains'),
               (24, 2, 'contains'), (25, 2, 'contains'), (26, 3, 'contains'), (27, 1, 'contains'), (28, 1, 'contains'),
               (29, 1, 'contains'), (30, 1, 'contains'), (32, 1, 'contains'), (49, 4, 'contains'),
               (30, 3, 'may_contain'), (1, 1, 'free_verified')) as x (n, allergen, status);

-- Rendimientos (etapa 2.1 B). Ids fijos de procesos: ...00096P. Los estándares usan los valores
-- de prueba del documento de Soy (caso 2: tomate pelado 80 %; caso 18: pasta que se expande ×2,5)
-- y los aprueba el Chef del grupo. Un ensayo del tomate da 77 %: la ficha muestra la diferencia.
insert into catalog.yield_processes (id, group_id, code, name) values
  ('00000000-0000-4000-8000-000000000961', '00000000-0000-4000-8000-000000000001', 'PELADO', 'Pelado'),
  ('00000000-0000-4000-8000-000000000962', '00000000-0000-4000-8000-000000000001', 'LIMPIEZA', 'Limpieza'),
  ('00000000-0000-4000-8000-000000000963', '00000000-0000-4000-8000-000000000001', 'DESGRASADO', 'Desgrasado'),
  ('00000000-0000-4000-8000-000000000964', '00000000-0000-4000-8000-000000000001', 'DESHUESADO', 'Deshuesado'),
  ('00000000-0000-4000-8000-000000000965', '00000000-0000-4000-8000-000000000001', 'HERVIDO', 'Hervido'),
  -- Descongelado (ADR-0040): ninguna materia prima del seed se compra congelada, así el costo de prueba no cambia.
  ('00000000-0000-4000-8000-000000000966', '00000000-0000-4000-8000-000000000001', 'DESCONGELADO', 'Descongelado');

insert into catalog.ingredient_yield_profiles (group_id, ingredient_id, process_id, cleaning_yield, cooking_factor, method,
                                               status, approved_by, approved_at)
values
  ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000801', '00000000-0000-4000-8000-000000000961',
   0.80, 1, 'Dato de prueba (caso 2)', 'approved', '00000000-0000-4000-8000-000000000413', now()),
  ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000830', '00000000-0000-4000-8000-000000000965',
   1, 2.5, 'Dato de prueba (caso 18)', 'approved', '00000000-0000-4000-8000-000000000413', now());

insert into catalog.ingredient_yield_tests (group_id, ingredient_id, process_id, restaurant_id, tested_on, samples,
                                            gross_weight, clean_weight, before_cooking_weight, after_cooking_weight,
                                            responsible, created_by)
values
  ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000801', '00000000-0000-4000-8000-000000000961',
   '00000000-0000-4000-8000-000000000201', current_date - 2, 3, 10000, 7700, null, null, 'Julián (prueba)',
   '00000000-0000-4000-8000-000000000406'),
  ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000830', '00000000-0000-4000-8000-000000000965',
   '00000000-0000-4000-8000-000000000201', current_date - 1, 1, null, null, 1000, 2450, 'Julián (prueba)',
   '00000000-0000-4000-8000-000000000406');

-- ---------------------------------------------------------------------------
-- Recetas (Fase 2, etapa 2.2 A). Todo ficticio, con código DEMO-.
-- Ids fijos: categorías ...00106C, recetas ...0011NN, versiones ...0012NN.
-- Maestras del grupo (1 a 5), de Demo Pastas (6 a 11), de Demo Parrilla (12 a 17), de Demo Café (18 y 19)
-- y una de local (20, Demo Pastas Centro). Todas publicadas salvo el risotto (11), en borrador.
-- La bolognesa (2) tiene los pasos del caso 22: 20 + máx(60, 30) + 10 = 90 minutos.
-- ---------------------------------------------------------------------------
-- Rubros (ADR-0038): un plato va en un rubro de menú (PL) y una preparación en uno de sub-recetas (SR).
-- Las categorías viejas llevan el código de Soy que les corresponde; 6 a 8 son rubros de Soy con id fijo
-- para las recetas que no entraban en la categoría vieja (masa, bondiola braseada y ensalada).
insert into recipes.recipe_categories (id, group_id, name, kind, code) values
  ('00000000-0000-4000-8000-000000001061', '00000000-0000-4000-8000-000000000001', 'Salsas', 'subrecipe', 'SR-SAL'),
  ('00000000-0000-4000-8000-000000001062', '00000000-0000-4000-8000-000000000001', 'Pastas', 'menu', 'PL-PAS'),
  ('00000000-0000-4000-8000-000000001063', '00000000-0000-4000-8000-000000000001', 'Carnes', 'menu', 'PL-CAR'),
  ('00000000-0000-4000-8000-000000001064', '00000000-0000-4000-8000-000000000001', 'Guarniciones pre-elaboradas',
   'subrecipe', 'SR-GUA'),
  ('00000000-0000-4000-8000-000000001065', '00000000-0000-4000-8000-000000000001', 'Pastelería y café', 'subrecipe',
   'SR-PST'),
  ('00000000-0000-4000-8000-000000001066', '00000000-0000-4000-8000-000000000001', 'Masas', 'subrecipe', 'SR-MAS'),
  ('00000000-0000-4000-8000-000000001067', '00000000-0000-4000-8000-000000000001', 'Cocciones base', 'subrecipe',
   'SR-COC'),
  ('00000000-0000-4000-8000-000000001068', '00000000-0000-4000-8000-000000000001', 'Ensaladas', 'menu', 'PL-ENS');
select recipes.install_default_categories('00000000-0000-4000-8000-000000000001');
select catalog.install_default_lists('00000000-0000-4000-8000-000000000001');

create temporary table seed_recipes (n int, code text, name text, kind text, brand int, restaurant int, category int,
                                     yield_qty numeric, yield_unit text, portions int, portion_grams numeric,
                                     cook_text text, active int, passive int, published boolean) on commit drop;
insert into seed_recipes values
  (1, 'DEMO-SAL-01', 'Salsa fileto', 'preparation', null, null, 1, 2, 'l', null, null,
   'Rehogar cebolla y ajo en el aceite, sumar el tomate y cocinar a fuego bajo.', 15, 40, true),
  (2, 'DEMO-SAL-02', 'Salsa bolognesa', 'preparation', null, null, 1, 3, 'kg', null, null, null, 0, 0, true),
  (3, 'DEMO-SAL-03', 'Salsa blanca', 'preparation', null, null, 1, 1, 'l', null, null,
   'Hacer un roux con la manteca y la harina, sumar la leche caliente y batir hasta espesar.', 15, 5, true),
  (4, 'DEMO-GUA-01', 'Puré de papas', 'preparation', null, null, 4, 2, 'kg', null, null,
   'Hervir las papas, pisarlas y sumar la manteca y la leche caliente.', 15, 25, true),
  (5, 'DEMO-GUA-02', 'Papas rústicas', 'preparation', null, null, 4, 1.5, 'kg', null, null,
   'Cortar en gajos, condimentar y hornear hasta dorar.', 10, 40, true),
  (6, 'DEMO-PAS-01', 'Masa de pasta fresca', 'preparation', 1, null, 6, 1.2, 'kg', null, null,
   'Formar la masa, amasar y dejar reposar tapada.', 15, 30, true),
  (7, 'DEMO-PAS-02', 'Spaghetti al fileto', 'dish', 1, null, 2, 1, 'unit', 1, 350,
   'Hervir la pasta al dente y saltear con la salsa.', 5, 9, true),
  (8, 'DEMO-PAS-03', 'Ravioles de ricota', 'dish', 1, null, 2, 1, 'unit', 1, 300,
   'Estirar la masa, rellenar, cortar y hervir.', 20, 5, true),
  (9, 'DEMO-PAS-04', 'Ñoquis de papa', 'dish', 1, null, 2, 1.2, 'kg', 4, 300,
   'Hacer la masa con la papa pisada, cortar los ñoquis y hervir hasta que suban.', 30, 5, true),
  (10, 'DEMO-PAS-05', 'Lasaña bolognesa', 'dish', 1, null, 2, 3, 'kg', 8, 375,
   'Armar capas de pasta, salsa y queso, y hornear.', 25, 45, true),
  (11, 'DEMO-PAS-06', 'Risotto de hongos', 'dish', 1, null, 2, 1.2, 'kg', 4, 300,
   'Nacarar el arroz, sumar caldo de a poco y terminar con manteca y queso.', 25, 0, false),
  (12, 'DEMO-PAR-01', 'Chimichurri', 'preparation', 2, null, 1, 0.5, 'l', null, null,
   'Picar, mezclar con el vinagre y el aceite, y dejar macerar.', 15, 60, true),
  (13, 'DEMO-PAR-02', 'Vacío a la parrilla', 'dish', 2, null, 3, 1, 'unit', 1, 350,
   'Asar a fuego medio, dar vuelta una vez y dejar reposar antes de cortar.', 10, 80, true),
  (14, 'DEMO-PAR-03', 'Provoleta', 'dish', 2, null, 3, 1, 'unit', 1, 200,
   'Grillar en provoletera hasta dorar los dos lados.', 5, 8, true),
  (15, 'DEMO-PAR-04', 'Bondiola braseada', 'preparation', 2, null, 7, 2, 'kg', null, null,
   'Sellar, sumar la cebolla y el vino, tapar y cocinar a fuego bajo.', 20, 150, true),
  (16, 'DEMO-PAR-05', 'Chorizo a la parrilla', 'dish', 2, null, 3, 1, 'unit', 1, 120,
   'Asar a fuego medio dando vuelta seguido.', 5, 20, true),
  (17, 'DEMO-PAR-06', 'Pollo grillado al limón', 'dish', 2, null, 3, 1, 'unit', 1, 250,
   'Marinar con limón y aceite, y grillar hasta cocinar bien.', 10, 15, true),
  (18, 'DEMO-CAF-01', 'Budín de limón', 'preparation', 3, null, 5, 1, 'unit', 10, 80,
   'Batir, sumar los secos y la ralladura, y hornear en molde.', 20, 45, true),
  (19, 'DEMO-CAF-02', 'Ensalada de atún', 'dish', 3, null, 8, 1, 'unit', 1, 330,
   'Hervir la papa y el huevo, enfriar y armar con el atún y las aceitunas.', 10, 20, true),
  (20, 'DEMO-LOC-01', 'Sorrentinos de zapallo', 'dish', 1, 201, 2, 1, 'unit', 1, 320,
   'Asar el zapallo, hacer el relleno, armar los sorrentinos y hervir.', 30, 40, true);

create temporary table seed_recipe_lines (ord int generated always as identity, n int, ingredient int, qty numeric, unit text)
  on commit drop;
insert into seed_recipe_lines (n, ingredient, qty, unit) values
  (1, 35, 2000, 'g'), (1, 2, 300, 'g'), (1, 3, 20, 'g'), (1, 33, 60, 'ml'), (1, 7, 10, 'g'), (1, 37, 15, 'g'), (1, 36, 10, 'g'),
  (2, 11, 1500, 'g'), (2, 35, 1500, 'g'), (2, 2, 400, 'g'), (2, 4, 200, 'g'), (2, 39, 200, 'ml'), (2, 34, 50, 'ml'),
  (2, 37, 20, 'g'), (2, 46, 2, 'g'),
  (3, 23, 1000, 'ml'), (3, 24, 60, 'g'), (3, 28, 60, 'g'), (3, 44, 1, 'g'), (3, 37, 8, 'g'),
  (4, 5, 2, 'kg'), (4, 24, 100, 'g'), (4, 23, 300, 'ml'), (4, 37, 15, 'g'), (4, 44, 1, 'g'),
  (5, 5, 2000, 'g'), (5, 34, 100, 'ml'), (5, 37, 15, 'g'), (5, 45, 5, 'g'), (5, 42, 3, 'g'),
  (6, 27, 1000, 'g'), (6, 26, 8, 'unit'), (6, 37, 10, 'g'), (6, 33, 20, 'ml'),
  (7, 30, 120, 'g'), (7, 35, 150, 'g'), (7, 33, 10, 'ml'), (7, 20, 15, 'g'), (7, 7, 2, 'g'),
  (8, 27, 100, 'g'), (8, 26, 1, 'unit'), (8, 21, 120, 'g'), (8, 20, 20, 'g'), (8, 44, 0.5, 'g'),
  (9, 5, 1000, 'g'), (9, 27, 250, 'g'), (9, 26, 1, 'unit'), (9, 37, 8, 'g'),
  (10, 19, 500, 'g'), (10, 27, 500, 'g'), (10, 26, 4, 'unit'),
  (11, 31, 320, 'g'), (11, 50, 300, 'g'), (11, 2, 100, 'g'), (11, 24, 60, 'g'), (11, 20, 60, 'g'), (11, 33, 20, 'ml'),
  (12, 8, 50, 'g'), (12, 3, 20, 'g'), (12, 42, 10, 'g'), (12, 43, 5, 'g'), (12, 38, 100, 'ml'), (12, 34, 300, 'ml'),
  (12, 37, 8, 'g'),
  (13, 17, 400, 'g'), (13, 37, 6, 'g'),
  (14, 25, 200, 'g'), (14, 42, 1, 'g'), (14, 43, 0.5, 'g'), (14, 33, 5, 'ml'),
  (15, 15, 2500, 'g'), (15, 2, 400, 'g'), (15, 39, 300, 'ml'), (15, 46, 2, 'g'), (15, 37, 20, 'g'), (15, 41, 3, 'g'),
  (16, 18, 1, 'unit'),
  (17, 14, 250, 'g'), (17, 9, 1, 'unit'), (17, 33, 10, 'ml'), (17, 37, 3, 'g'), (17, 41, 1, 'g'),
  (18, 28, 250, 'g'), (18, 36, 200, 'g'), (18, 26, 3, 'unit'), (18, 24, 150, 'g'), (18, 9, 1, 'unit'), (18, 23, 100, 'ml'),
  (19, 49, 120, 'g'), (19, 5, 150, 'g'), (19, 26, 1, 'unit'), (19, 48, 20, 'g'), (19, 33, 10, 'ml'), (19, 37, 2, 'g'),
  (20, 27, 120, 'g'), (20, 26, 1, 'unit'), (20, 10, 200, 'g'), (20, 20, 20, 'g'), (20, 24, 20, 'g'), (20, 44, 0.5, 'g');

insert into recipes.recipes (id, group_id, brand_id, restaurant_id, scope_type, code, name, recipe_type, category_id)
select format('00000000-0000-4000-8000-%s', lpad((1100 + r.n)::text, 12, '0'))::uuid, '00000000-0000-4000-8000-000000000001',
       case when r.brand is not null then format('00000000-0000-4000-8000-%s', lpad((100 + r.brand)::text, 12, '0'))::uuid end,
       case when r.restaurant is not null then format('00000000-0000-4000-8000-%s', lpad(r.restaurant::text, 12, '0'))::uuid end,
       case when r.restaurant is not null then 'restaurant' when r.brand is not null then 'brand' else 'group' end::recipes.recipe_scope,
       r.code, r.name, r.kind::recipes.recipe_type,
       format('00000000-0000-4000-8000-%s', lpad((1060 + r.category)::text, 12, '0'))::uuid
  from seed_recipes r;

insert into recipes.recipe_versions (id, group_id, recipe_id, version_number, yield_quantity, yield_unit_id, portions,
                                     portion_grams, description)
select format('00000000-0000-4000-8000-%s', lpad((1200 + r.n)::text, 12, '0'))::uuid, '00000000-0000-4000-8000-000000000001',
       format('00000000-0000-4000-8000-%s', lpad((1100 + r.n)::text, 12, '0'))::uuid, 1, r.yield_qty, u.id, r.portions,
       r.portion_grams, 'Receta de prueba (DEMO).'
  from seed_recipes r join catalog.units u on u.code = r.yield_unit;

-- Tres con medida práctica (ADR-0064): el pollo (aceite en cucharaditas), el budín (leche en tazas) y la ensalada (aceite).
insert into recipes.recipe_components (group_id, recipe_version_id, line_order, ingredient_id, quantity, unit_id,
                                       practical_measure_id, measure_count, measure_name, measure_content, measure_unit_id)
select '00000000-0000-4000-8000-000000000001', format('00000000-0000-4000-8000-%s', lpad((1200 + l.n)::text, 12, '0'))::uuid,
       row_number() over (partition by l.n order by l.ord), format('00000000-0000-4000-8000-%s', lpad((800 + l.ingredient)::text, 12, '0'))::uuid,
       l.qty, u.id, m.id,
       recipes.measure_count_for(format('00000000-0000-4000-8000-%s', lpad((800 + l.ingredient)::text, 12, '0'))::uuid, l.qty, u.id,
                                 m.content, m.content_unit_id), m.name, m.content, m.content_unit_id
  from seed_recipe_lines l join catalog.units u on u.code = l.unit
  left join (values (17, 33, 'Cucharadita'), (18, 23, 'Taza'), (19, 33, 'Cucharadita')) as x (n, ingredient, measure)
    on x.n = l.n and x.ingredient = l.ingredient
  left join catalog.practical_measures m
    on m.name = x.measure and m.group_id = '00000000-0000-4000-8000-000000000001';

-- Subrecetas (etapa 2.2 B): la Lasaña usa la Salsa bolognesa y la Salsa blanca; los Ravioles, la bolognesa.
insert into recipes.recipe_components (group_id, recipe_version_id, line_order, sub_recipe_id, quantity, unit_id, quantity_basis)
select '00000000-0000-4000-8000-000000000001', format('00000000-0000-4000-8000-%s', lpad((1200 + x.n)::text, 12, '0'))::uuid,
       x.line, format('00000000-0000-4000-8000-%s', lpad((1100 + x.sub)::text, 12, '0'))::uuid, x.qty, u.id, 'finished'
  from (values (10, 4, 2, 1.6, 'kg'), (10, 5, 3, 1, 'l'), (8, 6, 2, 150, 'g')) as x (n, line, sub, qty, unit)
  join catalog.units u on u.code = x.unit;

-- Pasos: preparar, el paso propio de cada receta y terminar (uno espera al otro). La bolognesa, en paralelo.
insert into recipes.recipe_steps (group_id, recipe_version_id, step_number, kind, instructions, active_minutes, passive_minutes)
select '00000000-0000-4000-8000-000000000001', format('00000000-0000-4000-8000-%s', lpad((1200 + r.n)::text, 12, '0'))::uuid,
       s.step, s.kind::recipes.step_kind, s.instructions, s.active, s.passive
  from seed_recipes r
 cross join lateral (values
   (1, 'preparation', 'Pesar y preparar los ingredientes.', 10, 0),
   (2, 'cooking', r.cook_text, r.active, r.passive),
   (3, case when r.kind = 'dish' then 'plating' else 'cooling' end,
    case when r.kind = 'dish' then 'Emplatar y servir.' else 'Enfriar, rotular y guardar según el procedimiento validado.' end, 5, 0)
 ) as s (step, kind, instructions, active, passive)
 where r.n <> 2;
insert into recipes.recipe_steps (group_id, recipe_version_id, step_number, kind, instructions, active_minutes, passive_minutes)
values
  ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000001202', 1, 'preparation',
   'Picar la cebolla y la zanahoria.', 20, 0),
  ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000001202', 2, 'cooking',
   'Dorar la carne, sumar el vino y el tomate, y cocinar a fuego bajo.', 15, 45),
  ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000001202', 3, 'cooking',
   'Rehogar la cebolla y la zanahoria en otra olla.', 30, 0),
  ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000001202', 4, 'cooking',
   'Unir todo, ajustar la sal y enfriar.', 10, 0);
-- Puntos críticos (ADR-0065): uno en la bolognesa y uno en los ñoquis.
update recipes.recipe_steps set control_point = 'La carne tiene que llegar a 74 °C en el centro.'
 where recipe_version_id = '00000000-0000-4000-8000-000000001202' and step_number = 2;
update recipes.recipe_steps set control_point = 'Sacar los ñoquis apenas suben: si siguen en el agua, se deshacen.'
 where recipe_version_id = '00000000-0000-4000-8000-000000001209' and step_number = 2;
insert into recipes.recipe_step_dependencies (group_id, step_id, depends_on_step_id)
select '00000000-0000-4000-8000-000000000001', s.id, d.id
  from (values (2, 1), (3, 2)) as x (step, dep)
  join recipes.recipe_steps s on s.step_number = x.step
  join recipes.recipe_steps d on d.recipe_version_id = s.recipe_version_id and d.step_number = x.dep
 where s.recipe_version_id <> '00000000-0000-4000-8000-000000001202';
insert into recipes.recipe_step_dependencies (group_id, step_id, depends_on_step_id)
select '00000000-0000-4000-8000-000000000001', s.id, d.id
  from (values (2, 1), (3, 1), (4, 2), (4, 3)) as x (step, dep)
  join recipes.recipe_steps s on s.recipe_version_id = '00000000-0000-4000-8000-000000001202' and s.step_number = x.step
  join recipes.recipe_steps d on d.recipe_version_id = s.recipe_version_id and d.step_number = x.dep;

-- Publicadas: recorren los estados de siempre. Las aprueba la Chef de Demo Pastas o el Chef del grupo.
update recipes.recipe_versions v set status = 'in_review'
  from seed_recipes r where v.id = format('00000000-0000-4000-8000-%s', lpad((1200 + r.n)::text, 12, '0'))::uuid and r.published;
update recipes.recipe_versions v
   set status = 'approved',
       approved_by = case when r.brand = 1 then '00000000-0000-4000-8000-000000000405'
                          else '00000000-0000-4000-8000-000000000413' end::uuid
  from seed_recipes r where v.id = format('00000000-0000-4000-8000-%s', lpad((1200 + r.n)::text, 12, '0'))::uuid and r.published;
update recipes.recipe_versions v set status = 'published', published_at = now()
  from seed_recipes r where v.id = format('00000000-0000-4000-8000-%s', lpad((1200 + r.n)::text, 12, '0'))::uuid and r.published;

-- Asignaciones: las maestras a los locales de Pastas y Parrilla; las de marca, a sus locales.
insert into recipes.recipe_assignments (group_id, recipe_id, restaurant_id, valid_from)
select '00000000-0000-4000-8000-000000000001', format('00000000-0000-4000-8000-%s', lpad((1100 + r.n)::text, 12, '0'))::uuid,
       rest.id, current_date - 30
  from seed_recipes r
  join org.restaurants rest
    on case when r.restaurant is not null
              then rest.id = ('00000000-0000-4000-8000-' || lpad(r.restaurant::text, 12, '0'))::uuid
            when r.brand is not null
              then rest.brand_id = ('00000000-0000-4000-8000-' || lpad((100 + r.brand)::text, 12, '0'))::uuid
            else rest.brand_id in ('00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000000102') end;

-- Una variante local (etapa 2.2 B): los Ñoquis de Demo Pastas Norte llevan menos harina y queso arriba.
-- Publicada, así que ese local dejó de usar la maestra.
insert into recipes.recipes (id, group_id, brand_id, restaurant_id, scope_type, code, name, recipe_type, category_id,
                             variant_of_recipe_id)
values ('00000000-0000-4000-8000-000000001121', '00000000-0000-4000-8000-000000000001',
        '00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000000202', 'restaurant', 'DEMO-LOC-02',
        'Ñoquis de papa (Norte)', 'dish', '00000000-0000-4000-8000-000000001062', '00000000-0000-4000-8000-000000001109');
insert into recipes.recipe_versions (id, group_id, recipe_id, version_number, yield_quantity, yield_unit_id, portions,
                                     portion_grams, description, change_summary)
select '00000000-0000-4000-8000-000000001221', group_id, '00000000-0000-4000-8000-000000001121', 1, yield_quantity,
       yield_unit_id, portions, portion_grams, description, 'Variante de «Ñoquis de papa» (v1) para Demo Pastas Norte.'
  from recipes.recipe_versions where id = '00000000-0000-4000-8000-000000001209';
insert into recipes.recipe_components (group_id, recipe_version_id, line_order, ingredient_id, quantity, unit_id)
select group_id, '00000000-0000-4000-8000-000000001221', line_order, ingredient_id,
       case when ingredient_id = '00000000-0000-4000-8000-000000000827' then 200 else quantity end, unit_id
  from recipes.recipe_components where recipe_version_id = '00000000-0000-4000-8000-000000001209';
insert into recipes.recipe_components (group_id, recipe_version_id, line_order, ingredient_id, quantity, unit_id)
select '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000001221', 5,
       '00000000-0000-4000-8000-000000000820', 80, id
  from catalog.units where code = 'g';
insert into recipes.recipe_steps (group_id, recipe_version_id, step_number, kind, instructions, active_minutes, passive_minutes)
select group_id, '00000000-0000-4000-8000-000000001221', step_number, kind, instructions, active_minutes, passive_minutes
  from recipes.recipe_steps where recipe_version_id = '00000000-0000-4000-8000-000000001209';
insert into recipes.recipe_step_dependencies (group_id, step_id, depends_on_step_id)
select '00000000-0000-4000-8000-000000000001', s.id, d.id
  from (values (2, 1), (3, 2)) as x (step, dep)
  join recipes.recipe_steps s on s.recipe_version_id = '00000000-0000-4000-8000-000000001221' and s.step_number = x.step
  join recipes.recipe_steps d on d.recipe_version_id = s.recipe_version_id and d.step_number = x.dep;
update recipes.recipe_versions set status = 'in_review' where id = '00000000-0000-4000-8000-000000001221';
update recipes.recipe_versions set status = 'approved', approved_by = '00000000-0000-4000-8000-000000000405'
 where id = '00000000-0000-4000-8000-000000001221';
update recipes.recipe_versions set status = 'published', published_at = now() where id = '00000000-0000-4000-8000-000000001221';
insert into recipes.recipe_assignments (group_id, recipe_id, restaurant_id, valid_from)
values ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000001121',
        '00000000-0000-4000-8000-000000000202', current_date - 7);
update recipes.recipe_assignments set valid_to = current_date - 7
 where recipe_id = '00000000-0000-4000-8000-000000001109' and restaurant_id = '00000000-0000-4000-8000-000000000202';

-- Un aviso de cambio de receta sin leer para el Chef del grupo (etapa 2.2 B, ADR-0026).
insert into core.notifications (recipient_user_id, group_id, kind, title, body, link)
values ('00000000-0000-4000-8000-000000000413', '00000000-0000-4000-8000-000000000001', 'recipe_changed',
        'Cambió «Salsa bolognesa» (v1)',
        'Las recetas que la usan ya usan la versión nueva. Revisá si hace falta ajustar algo.',
        '/recetas/00000000-0000-4000-8000-000000001102');

-- ---------------------------------------------------------------------------
-- Precios (Fase 2, etapa 2.1 C; ADR-0029). Todo ficticio: razones sociales con CUIT inventado y
-- valores simbólicos (source test_value), como pidió Soy mientras no lleguen las facturas.
-- Ids fijos: razones sociales ...0015NN.
-- ---------------------------------------------------------------------------
insert into org.legal_entities (id, group_id, name, tax_id, vat_condition) values
  ('00000000-0000-4000-8000-000000001501', '00000000-0000-4000-8000-000000000001', 'Demo Gastronomía S.R.L. (ficticia)', '30000000007', 'registered'),
  ('00000000-0000-4000-8000-000000001502', '00000000-0000-4000-8000-000000000001', 'Demo Café de Lucía (ficticia)', '20000000001', 'monotax');
update org.restaurants set legal_entity_id = '00000000-0000-4000-8000-000000001501'
 where id in ('00000000-0000-4000-8000-000000000201', '00000000-0000-4000-8000-000000000202', '00000000-0000-4000-8000-000000000203');
update org.restaurants set legal_entity_id = '00000000-0000-4000-8000-000000001502'
 where id = '00000000-0000-4000-8000-000000000204';

-- Ubicación y contacto de los locales (Tanda 1, ADR-0061). Todo inventado: direcciones, teléfonos y coordenadas.
-- Con la zona, el nombre lo arma la base (nombre corto de la marca + zona) y queda igual que antes. Demo Café Centro
-- queda sin teléfono, para probar «Datos que faltan».
update org.restaurants r
   set zone = v.zone, address = v.address, locality = v.locality, province = v.province, postal_code = v.cp,
       phone = v.phone, opened_on = v.opened::date, latitude = v.lat, longitude = v.lng,
       geo_status = case when v.lat is null then null else 'found'::org.geo_status end,
       geo_label = case when v.lat is null then null else v.address || ', ' || v.locality end
  from (values
    ('00000000-0000-4000-8000-000000000201'::uuid, 'Centro', 'Calle Ficticia 100', 'San Nicolás', '02', 'C1000',
     '011 4000-0001', '2019-03-15', -34.603700::numeric, -58.381600::numeric),
    ('00000000-0000-4000-8000-000000000202', 'Norte', 'Avenida Inventada 2000', 'Núñez', '02', 'C1429',
     '011 4000-0002', '2021-06-01', -34.545000, -58.460000),
    ('00000000-0000-4000-8000-000000000203', 'Centro', 'Pasaje Ejemplo 300', 'Monserrat', '02', 'C1084',
     '011 4000-0003', '2020-09-10', -34.611000, -58.378000),
    ('00000000-0000-4000-8000-000000000204', 'Centro', 'Calle de Prueba 45', 'Balvanera', '02', 'C1030',
     null, '2022-02-01', null, null)
  ) as v (id, zone, address, locality, province, cp, phone, opened, lat, lng)
 where r.id = v.id;

-- Datos de la constancia de ARCA de las razones sociales ficticias. La segunda queda incompleta a propósito.
update org.legal_entities
   set legal_form = 'srl', activity_start = '2018-05-02', trade_name = 'Demo Pastas',
       fiscal_street = 'Calle Ficticia 100', fiscal_locality = 'San Nicolás', fiscal_postal_code = 'C1000',
       fiscal_province = '02', electronic_domicile = 'fiscal@ejemplo.test', income_tax = 'registered',
       gross_income_regime = 'multilateral', gross_income_number = '901-000001-7', gross_income_province = '02',
       is_employer = true
 where id = '00000000-0000-4000-8000-000000001501';
update org.legal_entities
   set legal_form = 'person', activity_start = '2021-11-01', income_tax = 'not_subject', gross_income_regime = 'local'
 where id = '00000000-0000-4000-8000-000000001502';
insert into org.legal_entity_activities (group_id, legal_entity_id, code, description, is_primary) values
  ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000001501', '561011',
   'Servicios de restaurantes y cantinas sin espectáculo', true),
  ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000001501', '561020',
   'Servicios de preparación de comidas para llevar', false);

-- Cajas y cuentas de las razones sociales (ADR-0070): de dónde sale la plata de una orden de pago. Todo ficticio
-- (CBU inventado). Ids fijos ...0016NN.
insert into org.legal_entity_accounts (id, group_id, legal_entity_id, kind, name, bank, account_number, cbu, alias,
                                       card_last4) values
  ('00000000-0000-4000-8000-000000001601', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000001501',
   'cash', 'Caja Parrilla Centro', null, null, null, null, null),
  ('00000000-0000-4000-8000-000000001602', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000001501',
   'bank', 'Banco Demo CC 1234', 'Banco Demo (ficticio)', '1234-5678/9', '0000003100012345678901', 'DEMO.GASTRO.CC', null),
  ('00000000-0000-4000-8000-000000001603', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000001501',
   'card', 'Tarjeta Demo corporativa', null, null, null, null, '4321'),
  ('00000000-0000-4000-8000-000000001604', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000001502',
   'cash', 'Caja del café', null, null, null, null, null);

-- Precios de grupo, con factura y 21 % de IVA incluido, de los productos de las materias primas 1 a 50. Las 25, 28 y
-- 29 no tienen precio: sus recetas salen incompletas, y las pruebas proponen ahí un primer precio o cambian su unidad.
insert into costing.price_records (group_id, purchase_product_id, supplier_id, scope_type, valid_from, package_price,
                                   document_type, vat_rate, price_includes_vat, source, notes)
select p.group_id, p.id, p.supplier_id, 'group', current_date - 10, 1000 * s.n + 500, 'invoice', 21, true, 'test_value',
       'Valor simbólico de prueba'
  from seed_ingredients s
  join catalog.purchase_products p on p.code = format('DEMO-PROD-%s', lpad(s.n::text, 3, '0'))
 where s.n between 1 and 50 and s.n not in (7, 20, 25, 28, 29);
-- La albahaca, "precio ingresado" (sin factura): el precio es el final.
insert into costing.price_records (group_id, purchase_product_id, scope_type, valid_from, package_price, document_type,
                                   source, notes)
select group_id, id, 'group', current_date - 10, 2500, 'no_invoice', 'test_value', 'Valor simbólico de prueba, sin factura'
  from catalog.purchase_products where code = 'DEMO-PROD-007';
-- El queso rallado, con un precio viejo: desactualizado.
insert into costing.price_records (group_id, purchase_product_id, scope_type, valid_from, package_price, document_type,
                                   vat_rate, source, notes)
select group_id, id, 'group', current_date - 60, 9000, 'invoice', 21, 'test_value', 'Valor simbólico de prueba, viejo'
  from catalog.purchase_products where code = 'DEMO-PROD-020';
-- La mozzarella: Demo Pastas tiene su propio precio (los locales de Pastas no heredan el del grupo).
insert into costing.price_records (group_id, purchase_product_id, scope_type, brand_id, valid_from, package_price,
                                   document_type, vat_rate, source, notes)
select group_id, id, 'brand', '00000000-0000-4000-8000-000000000101', current_date - 5, 36000, 'invoice', 21, 'test_value',
       'Valor simbólico de prueba, de la marca'
  from catalog.purchase_products where code = 'DEMO-PROD-019';

-- Un aviso de cambio de costo sin leer para el Controller (ADR-0032).
insert into core.notifications (recipient_user_id, group_id, kind, title, body, link)
values ('00000000-0000-4000-8000-000000000407', '00000000-0000-4000-8000-000000000001', 'recipe_cost_changed',
        'Cambió el costo de «Salsa bolognesa»', '2 recetas en 1 de tus locales.',
        '/costos/00000000-0000-4000-8000-000000001108?local=00000000-0000-4000-8000-000000000201');

-- Artículos de proveedor y listas de precios (Fase 3, Prompt 2, ADR-0052). Todo inventado: ni artículos, ni códigos, ni
-- precios reales.
-- Dos materias primas que no van a recetas (sus rubros nacen así).
insert into catalog.ingredients (id, group_id, code, name, category_id, recipe_unit_id)
select v.id, '00000000-0000-4000-8000-000000000001', v.code, v.name, c.id, u.id
  from (values
    ('00000000-0000-4000-8000-000000000851'::uuid, 'DEMO-ING-051', 'Detergente concentrado', 'MP-LIM', 'ml'),
    ('00000000-0000-4000-8000-000000000852'::uuid, 'DEMO-ING-052', 'Bandeja descartable', 'MP-DES', 'unit')
  ) as v (id, code, name, category, unit)
  join catalog.ingredient_categories c
    on c.group_id = '00000000-0000-4000-8000-000000000001' and c.code = v.category and c.parent_id is null
  join catalog.units u on u.code = v.unit;

-- El código del proveedor en los productos del Frigorífico y de Lácteos.
update catalog.purchase_products
   set supplier_sku = case supplier_id when '00000000-0000-4000-8000-000000000902' then 'FR' else 'LA' end
                      || right(code, 3)
 where supplier_id in ('00000000-0000-4000-8000-000000000902', '00000000-0000-4000-8000-000000000903')
   and deleted_at is null;

-- Cinco listas: la del Frigorífico (quincenal) reemplazada y la vigente; la de Lácteos (mensual) vigente; la de la
-- Verdulería (semanal) aceptada hace 20 días, así que venció; y una del Almacén recibida, sin aceptar.
insert into purchasing.price_lists (id, group_id, supplier_id, received_on, valid_from, status, accepted_at, accepted_by)
select v.id, '00000000-0000-4000-8000-000000000001', v.supplier, recipes.today() - v.received, recipes.today() - v.valid,
       v.status::purchasing.price_list_status, case when v.status <> 'received' then now() - make_interval(days => v.valid) end,
       case when v.status <> 'received' then '00000000-0000-4000-8000-000000000408'::uuid end
  from (values
    ('00000000-0000-4000-8000-000000001301'::uuid, '00000000-0000-4000-8000-000000000902'::uuid, 21, 20, 'replaced'),
    ('00000000-0000-4000-8000-000000001302', '00000000-0000-4000-8000-000000000902', 6, 5, 'accepted'),
    ('00000000-0000-4000-8000-000000001303', '00000000-0000-4000-8000-000000000903', 4, 3, 'accepted'),
    ('00000000-0000-4000-8000-000000001304', '00000000-0000-4000-8000-000000000901', 21, 20, 'accepted'),
    ('00000000-0000-4000-8000-000000001305', '00000000-0000-4000-8000-000000000904', 1, 0, 'received')
  ) as v (id, supplier, received, valid, status);

-- Tres artículos que el sistema no reconoce: dos del Almacén y uno de Lácteos.
insert into purchasing.unmapped_articles (id, group_id, supplier_id, raw_name, supplier_sku, package_hint, found_in,
                                          source_id)
values
  ('00000000-0000-4000-8000-000000001311', '00000000-0000-4000-8000-000000000001',
   '00000000-0000-4000-8000-000000000904', 'Garbanzos secos x 5 kg', 'ALM-881', 'bolsa x 5 kg', 'price_list',
   '00000000-0000-4000-8000-000000001305'),
  ('00000000-0000-4000-8000-000000001312', '00000000-0000-4000-8000-000000000001',
   '00000000-0000-4000-8000-000000000904', 'Rollo de film 30 cm', null, 'rollo', 'price_list',
   '00000000-0000-4000-8000-000000001305'),
  ('00000000-0000-4000-8000-000000001313', '00000000-0000-4000-8000-000000000001',
   '00000000-0000-4000-8000-000000000903', 'Ricota entera pote 500 g', 'LA900', 'pote 500 g', 'price_list',
   '00000000-0000-4000-8000-000000001303');

-- Los renglones: los productos de cada proveedor con un precio inventado. La lista vigente del Frigorífico sube un 8 %
-- contra la reemplazada. Lácteos y el Almacén suman sus artículos sin mapear.
insert into purchasing.price_list_items (group_id, price_list_id, line_order, purchase_product_id, raw_name, supplier_sku,
                                         list_price, bonus1_pct, bonus2_pct, bonus_per_unit_amount, vat_rate)
select '00000000-0000-4000-8000-000000000001', l.id,
       row_number() over (partition by l.id order by p.code), p.id, p.description, p.supplier_sku,
       round((800 + (right(p.code, 3)::int * 137) % 4000) * case when l.id = '00000000-0000-4000-8000-000000001302'
                                                                 then 1.08 else 1 end, 2),
       case when right(p.code, 3)::int % 3 = 0 then 10 else 0 end,
       case when right(p.code, 3)::int % 6 = 0 then 5 else 0 end,
       case when right(p.code, 3)::int % 4 = 0 then 50 else 0 end,
       case when right(p.code, 3)::int % 2 = 0 then 21 else 10.5 end
  from purchasing.price_lists l
  join catalog.purchase_products p on p.supplier_id = l.supplier_id and p.deleted_at is null
 where l.id in ('00000000-0000-4000-8000-000000001301', '00000000-0000-4000-8000-000000001302',
                '00000000-0000-4000-8000-000000001303', '00000000-0000-4000-8000-000000001304',
                '00000000-0000-4000-8000-000000001305');
insert into purchasing.price_list_items (group_id, price_list_id, line_order, unmapped_article_id, raw_name, supplier_sku,
                                         list_price, vat_rate)
select '00000000-0000-4000-8000-000000000001', a.source_id,
       (select count(*) from purchasing.price_list_items i where i.price_list_id = a.source_id)
         + row_number() over (partition by a.source_id order by a.raw_name),
       a.id, a.raw_name, a.supplier_sku, v.price, 21
  from purchasing.unmapped_articles a
  join (values ('00000000-0000-4000-8000-000000001311'::uuid, 9800.00), ('00000000-0000-4000-8000-000000001312', 4200.00),
               ('00000000-0000-4000-8000-000000001313', 2650.00)) as v (id, price) on v.id = a.id;

-- Órdenes de compra (Fase 3, Prompt 3, ADR-0053). Códigos de local inventados; Demo Café Centro queda sin código para
-- probar que un local sin código no puede pedir (P3).
update org.restaurants set code = v.code
  from (values ('00000000-0000-4000-8000-000000000201'::uuid, 'PCE'), ('00000000-0000-4000-8000-000000000202', 'PNO'),
               ('00000000-0000-4000-8000-000000000203', 'PAR')) as v (id, code)
 where org.restaurants.id = v.id;

-- Cuatro OC de Demo Pastas Centro, armadas con las mismas funciones que usa la app y con la sesión de cada persona:
-- un borrador (Verdulería), una pendiente de aprobación (Frigorífico, que la requiere), una enviada y una con novedad
-- (Lácteos). Todo inventado.
create function pg_temp.as_user(p_user uuid) returns void language sql as $$
  select set_config('request.jwt.claims',
                    json_build_object('sub', p_user, 'role', 'authenticated', 'aal', 'aal2')::text, true)
$$;
create function pg_temp.lines(p_supplier uuid, p_n int) returns jsonb language sql as $$
  select jsonb_agg(jsonb_build_object('purchase_product_id', p.id, 'quantity', 1 + p.rn % 4))
    from (select id, row_number() over (order by code) as rn from catalog.purchase_products
           where supplier_id = p_supplier and deleted_at is null and is_active order by code limit p_n) p
$$;
do $$
declare
  v_pce   uuid := '00000000-0000-4000-8000-000000000201';
  v_order uuid;
begin
  -- La cocinera: un borrador, una a aprobar y una enviada.
  perform pg_temp.as_user('00000000-0000-4000-8000-000000000409');
  perform purchasing.save_order_draft(null, v_pce, '00000000-0000-4000-8000-000000000901',
                                      pg_temp.lines('00000000-0000-4000-8000-000000000901', 3),
                                      null, null, 'Pedido de verdura de la semana');
  v_order := (purchasing.save_order_draft(null, v_pce, '00000000-0000-4000-8000-000000000902',
                                          pg_temp.lines('00000000-0000-4000-8000-000000000902', 4),
                                          'Cortar la nalga en bifes', null, 'Carne para el fin de semana')
              ->> 'purchase_order_id')::uuid;
  perform purchasing.submit_order(v_order, 'Carne para el fin de semana');
  v_order := (purchasing.save_order_draft(null, v_pce, '00000000-0000-4000-8000-000000000903',
                                          pg_temp.lines('00000000-0000-4000-8000-000000000903', 3),
                                          null, null, 'Lácteos de la semana') ->> 'purchase_order_id')::uuid;
  perform purchasing.submit_order(v_order, 'Lácteos de la semana');
  -- El gerente: una enviada a la que Compras le registra una novedad.
  perform pg_temp.as_user('00000000-0000-4000-8000-000000000404');
  v_order := (purchasing.save_order_draft(null, v_pce, '00000000-0000-4000-8000-000000000903',
                                          pg_temp.lines('00000000-0000-4000-8000-000000000903', 2),
                                          null, null, 'Reposición de quesos') ->> 'purchase_order_id')::uuid;
  perform purchasing.submit_order(v_order, 'Reposición de quesos');
  perform pg_temp.as_user('00000000-0000-4000-8000-000000000408');
  perform purchasing.record_order_news(v_order, 'shortage', 'El proveedor avisó que no tiene ricota: llega el jueves.');
  perform set_config('request.jwt.claims', '', true);
end
$$;

-- Recepciones (Fase 3, Prompt 4, ADR-0056): Compras pide y recibe dos OC en Demo Parrilla Centro, con las mismas
-- funciones que la app. Una llega completa; la otra, con un faltante, un renglón con lote, algo que no estaba y un pago
-- en efectivo. Las fotos son filas de archivo inventadas, sin imagen: las fotos reales las suben las pruebas de
-- Playwright. Todo inventado.
create function pg_temp.receipt_photo(p_receipt uuid, p_kind purchasing.doc_kind) returns void language plpgsql as $$
declare
  v_path text := format('00000000-0000-4000-8000-000000000001/receipts/%s/%s.jpg', p_receipt, gen_random_uuid());
begin
  insert into storage.objects (bucket_id, name, owner_id, metadata)
  values ('purchasing-documents', v_path, '00000000-0000-4000-8000-000000000408',
          '{"mimetype": "image/jpeg", "size": 0}');
  perform purchasing.add_receipt_attachment(p_receipt, v_path, p_kind, 1::smallint);
end
$$;
do $$
declare
  v_par     uuid := '00000000-0000-4000-8000-000000000203';
  v_order   uuid;
  v_receipt uuid;
  v_lines   jsonb;
begin
  perform pg_temp.as_user('00000000-0000-4000-8000-000000000408');
  -- Verdulería: llega todo bien.
  v_order := (purchasing.save_order_draft(null, v_par, '00000000-0000-4000-8000-000000000901',
                                          pg_temp.lines('00000000-0000-4000-8000-000000000901', 2),
                                          null, null, 'Verdura para la parrilla') ->> 'purchase_order_id')::uuid;
  perform purchasing.submit_order(v_order, 'Verdura para la parrilla');
  v_receipt := (purchasing.start_receipt(v_order) ->> 'receipt_id')::uuid;
  perform pg_temp.receipt_photo(v_receipt, 'receipt_original');
  perform pg_temp.receipt_photo(v_receipt, 'receipt_signed');
  select jsonb_agg(jsonb_build_object('purchase_order_line_id', l.id, 'ok', true) order by l.line_order) into v_lines
    from purchasing.purchase_order_lines l where l.purchase_order_id = v_order and l.deleted_at is null;
  perform purchasing.close_receipt(v_receipt, 'remito', 'R 0001-00001234', v_lines, null, null);
  -- Lácteos: falta parte de un renglón, otro trae lote y llega algo que no estaba (un artículo que el sistema ya conoce:
  -- lo que no reconoce va a la cola de mapeo, y eso se prueba en la pgTAP 370). Se pagó en efectivo.
  v_order := (purchasing.save_order_draft(null, v_par, '00000000-0000-4000-8000-000000000903',
                                          pg_temp.lines('00000000-0000-4000-8000-000000000903', 3),
                                          null, null, 'Lácteos para la parrilla') ->> 'purchase_order_id')::uuid;
  perform purchasing.submit_order(v_order, 'Lácteos para la parrilla');
  v_receipt := (purchasing.start_receipt(v_order) ->> 'receipt_id')::uuid;
  perform pg_temp.receipt_photo(v_receipt, 'receipt_original');
  perform pg_temp.receipt_photo(v_receipt, 'receipt_signed');
  select jsonb_agg(case l.line_order
                     when 2 then jsonb_build_object('purchase_order_line_id', l.id, 'ok', false, 'issue', 'missing',
                                                    'received_quantity', 1, 'note', 'Mandaron uno solo')
                     when 3 then jsonb_build_object('purchase_order_line_id', l.id, 'ok', true, 'lot_code', 'L-2611-A')
                     else jsonb_build_object('purchase_order_line_id', l.id, 'ok', true) end
                   order by l.line_order)
         || jsonb_build_array(jsonb_build_object('name', 'Manteca, pan de 5 kg', 'received_quantity', 1))
    into v_lines
    from purchasing.purchase_order_lines l where l.purchase_order_id = v_order and l.deleted_at is null;
  perform purchasing.close_receipt(v_receipt, 'invoice_remito', 'A 0003-00004567', v_lines, 15000,
                                   'Faltó parte del pedido y llegó manteca que no estaba en la OC');
  perform set_config('request.jwt.claims', '', true);
end
$$;

-- Facturas (Fase 3, Prompt 5, ADR-0058): Compras las carga con las mismas funciones que la app. Todo inventado:
-- números, CAE e importes de prueba, con los CUIT ficticios de los proveedores del seed. Nunca una factura real.
-- - Las cuatro de Soy: una A conforme (la factura-remito de Lácteos en Demo Parrilla Centro) y una B conforme (la de la
--   Verdulería, que llegó con remito R y la factura después), una observada por precio y una observada por un artículo
--   que el sistema no reconoce; y una nota de crédito que cierra una diferencia.
-- - La forma de cada papel real: factura-remito por peso con dos bonificaciones, A con 10,5 % y 21 %, impuestos internos
--   y percepciones (sin OC: la da por conforme otra persona), comprobante X y nota a mano.
create function pg_temp.invoice_photo(p_invoice uuid) returns void language plpgsql as $$
declare
  v_path text := format('00000000-0000-4000-8000-000000000001/invoices/%s/%s.jpg', p_invoice, gen_random_uuid());
begin
  insert into storage.objects (bucket_id, name, owner_id, metadata)
  values ('purchasing-documents', v_path, '00000000-0000-4000-8000-000000000408',
          '{"mimetype": "image/jpeg", "size": 0}');
  perform purchasing.add_invoice_attachment('invoices', p_invoice, v_path, 1::smallint);
end
$$;
create function pg_temp.note_photo(p_note uuid) returns void language plpgsql as $f$
declare
  v_path text := format('00000000-0000-4000-8000-000000000001/credit_debit_notes/%s/%s.jpg', p_note, gen_random_uuid());
begin
  insert into storage.objects (bucket_id, name, owner_id, metadata)
  values ('purchasing-documents', v_path, '00000000-0000-4000-8000-000000000408',
          '{"mimetype": "image/jpeg", "size": 0}');
  perform purchasing.add_invoice_attachment('credit_debit_notes', p_note, v_path, 1::smallint);
end
$f$;
create function pg_temp.receive_all(p_order uuid) returns void language plpgsql as $$
declare
  v_receipt uuid := (purchasing.start_receipt(p_order) ->> 'receipt_id')::uuid;
  v_lines   jsonb;
begin
  perform pg_temp.receipt_photo(v_receipt, 'receipt_original');
  perform pg_temp.receipt_photo(v_receipt, 'receipt_signed');
  select jsonb_agg(jsonb_build_object('purchase_order_line_id', l.id, 'ok', true) order by l.line_order) into v_lines
    from purchasing.purchase_order_lines l where l.purchase_order_id = p_order and l.deleted_at is null;
  perform purchasing.close_receipt(v_receipt, 'remito', null, v_lines, null, null);
end
$$;
-- Las líneas de una factura, tal como están, para cambiarlas y volver a guardarlas.
create function pg_temp.invoice_lines(p_invoice uuid) returns jsonb language sql as $$
  select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
           'line_class', l.line_class, 'purchase_product_id', l.purchase_product_id,
           'purchase_order_line_id', l.purchase_order_line_id, 'raw_name', l.raw_name, 'supplier_sku', l.supplier_sku,
           'units', l.units, 'billed_quantity', l.billed_quantity, 'list_price', l.list_price,
           'bonus1_pct', l.bonus1_pct, 'bonus2_pct', l.bonus2_pct, 'bonus_per_unit_amount', l.bonus_per_unit_amount,
           'unit_price', l.unit_price, 'vat_rate', l.vat_rate, 'is_exempt', l.is_exempt,
           'internal_tax_amount', l.internal_tax_amount, 'line_amount', l.line_amount)) order by l.line_order), '[]')
    from purchasing.invoice_lines l where l.invoice_id = p_invoice and l.deleted_at is null
$$;
-- El pie que cierra con las líneas y las percepciones: en A, neto + IVA por línea; en las demás, el importe final.
create function pg_temp.invoice_footer(p_invoice uuid) returns jsonb language sql as $$
  select jsonb_build_object(
           'net_amount', x.net, 'exempt_amount', x.exempt, 'vat_amount', x.vat, 'internal_tax_amount', x.internal,
           'perception_amount', x.perception, 'total_amount', x.net + x.exempt + x.vat + x.internal + x.perception)
    from (select coalesce(sum(l.line_amount) filter (where not l.is_exempt), 0) as net,
                 coalesce(sum(l.line_amount) filter (where l.is_exempt), 0) as exempt,
                 case when purchasing.invoice_is_a(i.invoice_class)
                      then coalesce(sum(round(l.line_amount * coalesce(l.vat_rate, 0) / 100, 2)), 0) else 0 end as vat,
                 coalesce(sum(l.internal_tax_amount), 0) as internal,
                 coalesce((select sum(t.tax_amount) from purchasing.invoice_taxes t
                            where t.invoice_id = i.id and t.deleted_at is null), 0) as perception
            from purchasing.invoices i
            left join purchasing.invoice_lines l on l.invoice_id = i.id and l.deleted_at is null
           where i.id = p_invoice
           group by i.id, i.invoice_class) x
$$;
create function pg_temp.product(p_supplier uuid, p_n int) returns uuid language sql as $$
  select id from catalog.purchase_products
   where supplier_id = p_supplier and deleted_at is null order by code offset p_n - 1 limit 1
$$;
do $$
declare
  v_par       uuid := '00000000-0000-4000-8000-000000000203';
  v_pno       uuid := '00000000-0000-4000-8000-000000000202';
  v_verduras  uuid := '00000000-0000-4000-8000-000000000901';
  v_frigo     uuid := '00000000-0000-4000-8000-000000000902';
  v_lacteos   uuid := '00000000-0000-4000-8000-000000000903';
  v_almacen   uuid := '00000000-0000-4000-8000-000000000904';
  v_interna   uuid := '00000000-0000-4000-8000-000000000906';
  v_receiver  text := '30000000007';
  v_order     uuid;
  v_invoice   uuid;
  v_lines     jsonb;
  v_diff      numeric;
  v_note      uuid;
begin
  perform pg_temp.as_user('00000000-0000-4000-8000-000000000408');

  -- 1. A conforme: la factura-remito de Lácteos que llegó con la recepción de Demo Parrilla Centro (lo recibido).
  select id into v_order from purchasing.purchase_orders where restaurant_id = v_par and supplier_id = v_lacteos;
  v_invoice := (purchasing.create_invoice(v_lacteos, v_par, array[v_order], jsonb_build_object(
                  'invoice_class', 'invoice_remito_a', 'point_of_sale', 3, 'number', 4567, 'authorization_kind', 'cae',
                  'authorization_code', '75000000000001', 'issuer_tax_id', '30-50000003-8',
                  'receiver_tax_id', v_receiver, 'issued_on', recipes.today() - 1), 'Factura-remito de Lácteos')
                ->> 'invoice_id')::uuid;
  perform pg_temp.invoice_photo(v_invoice);
  perform purchasing.save_invoice(v_invoice, pg_temp.invoice_footer(v_invoice), null, null, 'El pie como en el papel');
  perform purchasing.run_invoice_checks(v_invoice);
  -- Compras aceptó la lista de ese proveedor: no queda conforme sola (doble firma). La da el Controller.
  perform pg_temp.as_user('00000000-0000-4000-8000-000000000407');
  perform purchasing.approve_invoice(v_invoice, 'Revisada contra la recepción y la lista');
  perform pg_temp.as_user('00000000-0000-4000-8000-000000000408');

  -- 2. B conforme: la de la Verdulería, que llegó con remito R y la factura después.
  select id into v_order from purchasing.purchase_orders where restaurant_id = v_par and supplier_id = v_verduras;
  v_invoice := (purchasing.create_invoice(v_verduras, v_par, array[v_order], jsonb_build_object(
                  'invoice_class', 'invoice_b', 'point_of_sale', 2, 'number', 1234, 'authorization_kind', 'cae',
                  'authorization_code', '75000000000002', 'issuer_tax_id', '30500000011',
                  'receiver_tax_id', v_receiver, 'issued_on', recipes.today() - 1, 'remito_refs', 'R 0001-00001234'),
                  'Factura B de la Verdulería, después del remito') ->> 'invoice_id')::uuid;
  perform pg_temp.invoice_photo(v_invoice);
  perform purchasing.save_invoice(v_invoice, pg_temp.invoice_footer(v_invoice), null, null, 'El pie como en el papel');
  perform purchasing.run_invoice_checks(v_invoice);
  -- Compras aceptó la lista de ese proveedor: no queda conforme sola (doble firma). La da el Controller.
  perform pg_temp.as_user('00000000-0000-4000-8000-000000000407');
  perform purchasing.approve_invoice(v_invoice, 'Revisada contra la recepción y la lista');
  perform pg_temp.as_user('00000000-0000-4000-8000-000000000408');

  -- 3. Una nota de crédito que cierra una diferencia: Lácteos cobra $ 100 de más por envase en una línea (Demo Parrilla
  --    Centro); la nota por la diferencia la deja conforme, y el costo queda con el precio de la lista.
  v_order := (purchasing.save_order_draft(null, v_par, v_lacteos, pg_temp.lines(v_lacteos, 2), null, null,
                                          'Lácteos para la parrilla') ->> 'purchase_order_id')::uuid;
  perform purchasing.submit_order(v_order, 'Lácteos para la parrilla');
  perform pg_temp.receive_all(v_order);
  v_invoice := (purchasing.create_invoice(v_lacteos, v_par, array[v_order], jsonb_build_object(
                  'invoice_class', 'invoice_a', 'point_of_sale', 3, 'number', 4600, 'authorization_kind', 'cae',
                  'authorization_code', '75000000000003', 'issuer_tax_id', '30500000038',
                  'receiver_tax_id', v_receiver, 'issued_on', recipes.today() - 1), 'Factura A de Lácteos')
                ->> 'invoice_id')::uuid;
  perform pg_temp.invoice_photo(v_invoice);
  v_lines := pg_temp.invoice_lines(v_invoice);
  v_diff := 100 * (v_lines -> 0 ->> 'billed_quantity')::numeric;
  v_lines := jsonb_set(jsonb_set(v_lines, '{0,unit_price}', to_jsonb((v_lines -> 0 ->> 'unit_price')::numeric + 100)),
                       '{0,line_amount}', to_jsonb((v_lines -> 0 ->> 'line_amount')::numeric + v_diff));
  perform purchasing.save_invoice(v_invoice, '{}', v_lines, '[]', 'Las líneas como en el papel');
  perform purchasing.save_invoice(v_invoice, pg_temp.invoice_footer(v_invoice), null, null, 'El pie como en el papel');
  perform purchasing.run_invoice_checks(v_invoice);
  v_note := purchasing.add_credit_debit_note(v_invoice, jsonb_build_object(
            'note_kind', 'credit', 'number', 'NC A 0003-00000077', 'issued_on', recipes.today(),
            'net_amount', v_diff, 'total_amount', round(v_diff * 1.21, 2)),
          'El proveedor reconoce el precio de la lista') ->> 'note_id';
  -- La nota cuenta con su foto: al registrarla, se vuelve a controlar y la diferencia queda cubierta.
  perform pg_temp.note_photo(v_note);
  -- Compras aceptó la lista de ese proveedor: no queda conforme sola (doble firma). La da el Controller.
  perform pg_temp.as_user('00000000-0000-4000-8000-000000000407');
  perform purchasing.approve_invoice(v_invoice, 'Revisada contra la recepción y la lista');
  perform pg_temp.as_user('00000000-0000-4000-8000-000000000408');

  -- 4. Observada por precio: la Verdulería cobra $ 1 más por envase en una línea (Demo Parrilla Centro).
  v_order := (purchasing.save_order_draft(null, v_par, v_verduras, pg_temp.lines(v_verduras, 2), null, null,
                                          'Verdura para la parrilla') ->> 'purchase_order_id')::uuid;
  perform purchasing.submit_order(v_order, 'Verdura para la parrilla');
  perform pg_temp.receive_all(v_order);
  v_invoice := (purchasing.create_invoice(v_verduras, v_par, array[v_order], jsonb_build_object(
                  'invoice_class', 'invoice_a', 'point_of_sale', 1, 'number', 2001, 'authorization_kind', 'cae',
                  'authorization_code', '75000000000004', 'issuer_tax_id', '30500000011',
                  'receiver_tax_id', v_receiver, 'issued_on', recipes.today() - 1), 'Factura A de la Verdulería')
                ->> 'invoice_id')::uuid;
  perform pg_temp.invoice_photo(v_invoice);
  v_lines := pg_temp.invoice_lines(v_invoice);
  v_lines := jsonb_set(jsonb_set(v_lines, '{0,unit_price}', to_jsonb((v_lines -> 0 ->> 'unit_price')::numeric + 1)),
                       '{0,line_amount}', to_jsonb((v_lines -> 0 ->> 'line_amount')::numeric
                                                   + (v_lines -> 0 ->> 'billed_quantity')::numeric));
  perform purchasing.save_invoice(v_invoice, '{}', v_lines, '[]', 'Las líneas como en el papel');
  perform purchasing.save_invoice(v_invoice, pg_temp.invoice_footer(v_invoice), null, null, 'El pie como en el papel');
  perform purchasing.run_invoice_checks(v_invoice);

  -- 5. Observada por un artículo que el sistema no reconoce: la Verdulería suma un zapallo que no estaba en la OC.
  v_order := (purchasing.save_order_draft(null, v_par, v_verduras, pg_temp.lines(v_verduras, 1), null, null,
                                          'Más verdura para la parrilla') ->> 'purchase_order_id')::uuid;
  perform purchasing.submit_order(v_order, 'Más verdura para la parrilla');
  perform pg_temp.receive_all(v_order);
  v_invoice := (purchasing.create_invoice(v_verduras, v_par, array[v_order], jsonb_build_object(
                  'invoice_class', 'invoice_a', 'point_of_sale', 1, 'number', 2002, 'authorization_kind', 'cae',
                  'authorization_code', '75000000000005', 'issuer_tax_id', '30500000011',
                  'receiver_tax_id', v_receiver, 'issued_on', recipes.today()), 'Factura A de la Verdulería')
                ->> 'invoice_id')::uuid;
  perform pg_temp.invoice_photo(v_invoice);
  v_lines := pg_temp.invoice_lines(v_invoice)
             || jsonb_build_array(jsonb_build_object('raw_name', 'Zapallo anco x 20 kg', 'supplier_sku', 'VD-ZAP-20',
                                                     'billed_quantity', 1, 'unit_price', 6400, 'vat_rate', 10.5));
  perform purchasing.save_invoice(v_invoice, '{}', v_lines, '[]', 'Las líneas como en el papel');
  perform purchasing.save_invoice(v_invoice, pg_temp.invoice_footer(v_invoice), null, null, 'El pie como en el papel');
  perform purchasing.run_invoice_checks(v_invoice);

  -- 6. A con 10,5 % y 21 %, impuestos internos, flete y percepción de IIBB, sin OC (P4: la da por conforme otra persona).
  v_invoice := (purchasing.create_invoice(v_almacen, v_pno, null, jsonb_build_object(
                  'invoice_class', 'invoice_a', 'point_of_sale', 5, 'number', 12001, 'authorization_kind', 'cae',
                  'authorization_code', '75000000000006', 'issuer_tax_id', '30500000046',
                  'receiver_tax_id', v_receiver, 'issued_on', recipes.today() - 2, 'due_on', recipes.today() + 13),
                  'Factura A del Almacén, sin OC') ->> 'invoice_id')::uuid;
  perform pg_temp.invoice_photo(v_invoice);
  v_lines := jsonb_build_array(
    jsonb_build_object('purchase_product_id', pg_temp.product(v_almacen, 1), 'raw_name', 'Artículo de almacén 1',
                       'billed_quantity', 4, 'list_price', 2500, 'bonus1_pct', 10, 'unit_price', 2250,
                       'vat_rate', 10.5, 'line_amount', 9000),
    jsonb_build_object('purchase_product_id', pg_temp.product(v_almacen, 2), 'raw_name', 'Artículo de almacén 2',
                       'billed_quantity', 2, 'unit_price', 5000, 'vat_rate', 21, 'internal_tax_amount', 1200,
                       'line_amount', 10000),
    jsonb_build_object('line_class', 'freight', 'raw_name', 'Flete', 'billed_quantity', 1, 'unit_price', 3000,
                       'vat_rate', 21, 'line_amount', 3000));
  perform purchasing.save_invoice(v_invoice, '{}', v_lines,
                                  jsonb_build_array(jsonb_build_object('tax_kind', 'iibb', 'jurisdiction', 'CABA',
                                                                       'rate_pct', 3, 'tax_amount', 660)),
                                  'Las líneas como en el papel');
  perform purchasing.save_invoice(v_invoice, pg_temp.invoice_footer(v_invoice), null, null, 'El pie como en el papel');
  perform purchasing.run_invoice_checks(v_invoice);

  -- 7. Factura-remito por peso con dos bonificaciones (Frigorífico): 8 piezas, 32,80 kg. Cargada, sin controlar.
  v_invoice := (purchasing.create_invoice(v_frigo, v_par, null, jsonb_build_object(
                  'invoice_class', 'invoice_remito_a', 'point_of_sale', 2, 'number', 7001, 'authorization_kind', 'cae',
                  'authorization_code', '75000000000007', 'issuer_tax_id', '30500000029',
                  'receiver_tax_id', v_receiver, 'issued_on', recipes.today()), 'Factura-remito del Frigorífico')
                ->> 'invoice_id')::uuid;
  perform pg_temp.invoice_photo(v_invoice);
  perform purchasing.save_invoice(v_invoice, '{}', jsonb_build_array(
            jsonb_build_object('purchase_product_id', pg_temp.product(v_frigo, 1), 'raw_name', 'Corte por kg (8 piezas)',
                               'units', 8, 'billed_quantity', 32.8, 'list_price', 10000, 'bonus1_pct', 15,
                               'bonus2_pct', 10, 'unit_price', 7650, 'vat_rate', 10.5, 'line_amount', 250920)),
          '[]', 'Las líneas como en el papel');
  perform purchasing.save_invoice(v_invoice, pg_temp.invoice_footer(v_invoice), null, null, 'El pie como en el papel');

  -- 8. Comprobante X de la planta interna. Cargado, sin controlar.
  v_invoice := (purchasing.create_invoice(v_interna, v_pno, null, jsonb_build_object(
                  'invoice_class', 'non_fiscal', 'number', 15, 'issued_on', recipes.today(),
                  'supplier_balance_amount', 48000), 'Comprobante X de la planta interna') ->> 'invoice_id')::uuid;
  perform pg_temp.invoice_photo(v_invoice);
  perform purchasing.save_invoice(v_invoice, '{}', jsonb_build_array(
            jsonb_build_object('purchase_product_id', pg_temp.product(v_interna, 1), 'raw_name', 'Ricota balde 5 kg',
                               'billed_quantity', 2, 'unit_price', 12000, 'line_amount', 24000)),
          '[]', 'Las líneas como en el papel');
  perform purchasing.save_invoice(v_invoice, pg_temp.invoice_footer(v_invoice), null, null, 'El pie como en el papel');

  -- 9. Nota de pedido escrita a mano (la Verdulería, en el mercado). Cargada, sin controlar.
  v_invoice := (purchasing.create_invoice(v_verduras, v_par, null, jsonb_build_object(
                  'invoice_class', 'handwritten_note', 'number', 12, 'issued_on', recipes.today()),
                  'Nota a mano de la Verdulería') ->> 'invoice_id')::uuid;
  perform pg_temp.invoice_photo(v_invoice);
  perform purchasing.save_invoice(v_invoice, '{}', jsonb_build_array(
            jsonb_build_object('purchase_product_id', pg_temp.product(v_verduras, 1), 'raw_name', 'Verdura del mercado',
                               'billed_quantity', 1, 'unit_price', 8500, 'line_amount', 8500)),
          '[]', 'Las líneas como en el papel');
  perform purchasing.save_invoice(v_invoice, pg_temp.invoice_footer(v_invoice), null, null, 'El pie como en el papel');

  perform set_config('request.jwt.claims', '', true);
end
$$;
-- Los avisos que dejan las facturas del seed (variación de precio a Dirección, factura observada a Compras y artículo
-- para mapear a los chefs) quedan leídos: cada uno arranca con su bandeja como antes. La pgTAP 380 prueba los avisos.
update core.notifications set read_at = now()
 where kind in ('price_variation', 'invoice_observed')
    or (kind = 'unmapped_article' and body like 'Llegaron en la %');

-- Pagos (Fase 3, Prompt 6, ADR-0060): Compras los registra con las mismas funciones que la app. Todo inventado.
-- - Un pago parcial con comprobante (la B de la Verdulería, que queda vencida con saldo).
-- - Un pago que cancela dos facturas: la A de Lácteos entera y parte de su factura-remito.
-- - El efectivo que se pagó al recibir la factura-remito de Lácteos queda «para confirmar» (lo creó la recepción).
-- - La factura-remito de Lácteos vence en 3 días (para la agenda: una vencida y una por vencer).
do $$
declare
  v_par      uuid := '00000000-0000-4000-8000-000000000203';
  v_verduras uuid := '00000000-0000-4000-8000-000000000901';
  v_lacteos  uuid := '00000000-0000-4000-8000-000000000903';
  v_b        uuid := (select id from purchasing.invoices where number = 1234 and supplier_id = v_verduras);
  v_remito   uuid := (select id from purchasing.invoices where number = 4567 and supplier_id = v_lacteos);
  v_a        uuid := (select id from purchasing.invoices where number = 4600 and supplier_id = v_lacteos);
  v_account  uuid := (select id from purchasing.supplier_payment_accounts
                       where supplier_id = v_lacteos and method = 'transfer');
  v_payment  uuid;
  v_path     text;
begin
  -- La factura-remito vence en 3 días (en el seed, su condición de pago es en el día). Solo para tener una por vencer.
  alter table purchasing.invoices disable trigger guard_invoice;
  update purchasing.invoices set due_on = recipes.today() + 3, due_on_source = 'printed' where id = v_remito;
  alter table purchasing.invoices enable trigger guard_invoice;

  perform pg_temp.as_user('00000000-0000-4000-8000-000000000408');
  v_payment := (purchasing.register_payment(v_par, v_verduras, recipes.today() - 1, 'cash', null, 2000, null,
                  jsonb_build_array(jsonb_build_object('invoice_id', v_b, 'amount', 2000)),
                  'Pago parcial en efectivo') ->> 'payment_id')::uuid;
  v_path := format('00000000-0000-4000-8000-000000000001/payments/%s/%s.jpg', v_payment, gen_random_uuid());
  insert into storage.objects (bucket_id, name, owner_id, metadata)
  values ('purchasing-documents', v_path, '00000000-0000-4000-8000-000000000408', '{"mimetype": "image/jpeg", "size": 0}');
  perform purchasing.add_payment_attachment(v_payment, v_path, 1::smallint);

  perform purchasing.register_payment(v_par, v_lacteos, recipes.today(), 'transfer', v_account,
            purchasing.invoice_balance(v_a) + 5000, 'TRF-000123',
            jsonb_build_array(jsonb_build_object('invoice_id', v_a, 'amount', purchasing.invoice_balance(v_a)),
                              jsonb_build_object('invoice_id', v_remito, 'amount', 5000)),
            'Transferencia de la semana');
  perform set_config('request.jwt.claims', '', true);
end
$$;

-- Los costos de las recetas: en la base los calcula la cola cada minuto.
select costing.process_recalc_queue(10000);

-- Precios y Carta (Fase 4, ADR-0074): platos de carta, canales, condiciones, políticas y precios ya aprobados, con
-- números inventados. A propósito: un plato sin precio (Sorrentinos), dos con el costo incompleto en el Recetario
-- (Lasaña y Provoleta), un precio con fecha futura (Ñoquis), una excepción de local (Ravioles en Norte), un precio
-- propio de PedidosYa (Spaghetti) y un plato que perdió margen desde que se fijó su precio (Spaghetti en Centro).
do $$
declare
  v_group uuid := '00000000-0000-4000-8000-000000000001';
  v_salon uuid;
  v_p     record;
  v_r     record;
  v_cost  record;
begin
  perform core.set_change_context('Datos de prueba locales', 'seed');
  v_salon := menu.base_channel(v_group);
  insert into menu.sales_channels (id, group_id, code, name, sort_order)
  values ('00000000-0000-4000-8000-000000002101', v_group, 'PEDIDOSYA', 'PedidosYa', 40);

  insert into menu.menu_items (id, group_id, brand_id, recipe_id, code, display_name, menu_description, status, listed_on)
  values
    ('00000000-0000-4000-8000-000000002001', v_group, '00000000-0000-4000-8000-000000000101',
     '00000000-0000-4000-8000-000000001107', 'CAR-PAS-001', 'Spaghetti al fileto',
     'Spaghetti con salsa de tomates perita y albahaca fresca.', 'active', recipes.today() - 120),
    ('00000000-0000-4000-8000-000000002002', v_group, '00000000-0000-4000-8000-000000000101',
     '00000000-0000-4000-8000-000000001108', 'CAR-PAS-002', 'Ravioles de ricota y nuez',
     'Ravioles caseros con salsa a elección.', 'active', recipes.today() - 120),
    ('00000000-0000-4000-8000-000000002003', v_group, '00000000-0000-4000-8000-000000000101',
     '00000000-0000-4000-8000-000000001109', 'CAR-PAS-003', 'Ñoquis de papa', null, 'active', recipes.today() - 120),
    ('00000000-0000-4000-8000-000000002004', v_group, '00000000-0000-4000-8000-000000000101',
     '00000000-0000-4000-8000-000000001110', 'CAR-PAS-004', 'Lasaña bolognesa', null, 'active', recipes.today() - 120),
    ('00000000-0000-4000-8000-000000002005', v_group, '00000000-0000-4000-8000-000000000101',
     -- Dado de alta antes del último mes cerrado (si no, la matriz no lo cuenta del 11 a fin de mes) y dentro de los
     -- 35 días de gracia: el más reciente entre hace 10 días y el último día del mes anterior.
     '00000000-0000-4000-8000-000000001120', 'CAR-PAS-005', 'Sorrentinos de zapallo', null, 'trial',
     least(recipes.today() - 10, date_trunc('month', recipes.today())::date - 1)),
    ('00000000-0000-4000-8000-000000002006', v_group, '00000000-0000-4000-8000-000000000102',
     '00000000-0000-4000-8000-000000001113', 'CAR-CAR-001', 'Vacío a la parrilla', null, 'active', recipes.today() - 120),
    ('00000000-0000-4000-8000-000000002007', v_group, '00000000-0000-4000-8000-000000000102',
     '00000000-0000-4000-8000-000000001114', 'CAR-CAR-002', 'Provoleta', null, 'active', recipes.today() - 120),
    ('00000000-0000-4000-8000-000000002008', v_group, '00000000-0000-4000-8000-000000000102',
     '00000000-0000-4000-8000-000000001116', 'CAR-CAR-003', 'Chorizo a la parrilla', null, 'active', recipes.today() - 120),
    ('00000000-0000-4000-8000-000000002009', v_group, '00000000-0000-4000-8000-000000000102',
     '00000000-0000-4000-8000-000000001117', 'CAR-CAR-004', 'Pollo grillado al limón', null, 'active', recipes.today() - 120),
    ('00000000-0000-4000-8000-000000002010', v_group, '00000000-0000-4000-8000-000000000103',
     '00000000-0000-4000-8000-000000001119', 'CAR-ENS-001', 'Ensalada de atún', null, 'active', recipes.today() - 120);
  -- 10 platos más de Pastas sobre las mismas recetas (P11: porciones y nombres distintos), para probar la pantalla
  -- de Platos con 15 platos en un rubro.
  insert into menu.menu_items (id, group_id, brand_id, recipe_id, code, display_name, status, listed_on, portion_factor)
  select format('00000000-0000-4000-8000-%s', lpad((2010 + g)::text, 12, '0'))::uuid, v_group,
         '00000000-0000-4000-8000-000000000101',
         (array['00000000-0000-4000-8000-000000001107', '00000000-0000-4000-8000-000000001108',
                '00000000-0000-4000-8000-000000001110']::uuid[])[1 + g % 3],
         'CAR-PAS-' || lpad((5 + g)::text, 3, '0'),
         (array['Spaghetti para compartir', 'Ravioles de espinaca', 'Lasaña individual', 'Spaghetti al pesto',
                'Ravioles con crema', 'Lasaña de verduras', 'Spaghetti a la puttanesca', 'Ravioles al fileto',
                'Lasaña para dos', 'Spaghetti con albóndigas'])[g],
         'active', recipes.today() - 120, (array[1.5, 1, 0.7, 1, 1, 1, 1, 1, 2, 1.2])[g]
    from generate_series(1, 10) g;
  -- La serie de códigos sigue después de los del seed.
  insert into catalog.code_series (group_id, prefix, last_number)
  values (v_group, 'CAR-PAS-', 15), (v_group, 'CAR-CAR-', 4), (v_group, 'CAR-ENS-', 1)
  on conflict do nothing;
  insert into menu.menu_item_tags (group_id, menu_item_id, tag, reason, valid_from)
  values (v_group, '00000000-0000-4000-8000-000000002003', 'flagship', 'El plato de la casa desde la apertura.',
          recipes.today() - 120);

  -- Condiciones de Pastas Centro: salón y PedidosYa.
  insert into menu.channel_terms (group_id, restaurant_id, channel_id, iibb_rate, payment_fee_rate, channel_fee_rate,
                                  packaging_amount, valid_from)
  values (v_group, '00000000-0000-4000-8000-000000000201', v_salon, 0.03, 0.02, 0, 0, recipes.today() - 120),
         (v_group, '00000000-0000-4000-8000-000000000201', '00000000-0000-4000-8000-000000002101', 0.03, 0, 0.28, 400,
          recipes.today() - 120);

  -- Políticas: del grupo (redondeo, gracia, deriva) y del rubro Pastas (food cost y contribución).
  insert into menu.pricing_policies (group_id, level, max_drift_rate, grace_days, rounding)
  values (v_group, 'group', 0.10, 35, '00');
  insert into menu.pricing_policies (group_id, level, category_id, target_food_cost_rate, max_food_cost_rate,
                                     min_margin_amount, max_channel_spread_rate)
  values (v_group, 'category', '00000000-0000-4000-8000-000000001062', 0.28, 0.32, 7000, 0.15);

  -- Precios de carta ya aprobados (sin solicitud: son datos de prueba).
  insert into menu.sale_prices (group_id, menu_item_id, brand_id, restaurant_id, channel_id, list_value, vat_rate,
                                valid_from)
  values
    (v_group, '00000000-0000-4000-8000-000000002001', '00000000-0000-4000-8000-000000000101', null, v_salon, 12100, 0.21, recipes.today() - 20),
    (v_group, '00000000-0000-4000-8000-000000002001', '00000000-0000-4000-8000-000000000101', null,
     '00000000-0000-4000-8000-000000002101', 14200, 0.21, recipes.today() - 20),
    (v_group, '00000000-0000-4000-8000-000000002002', '00000000-0000-4000-8000-000000000101', null, v_salon, 13900, 0.21, recipes.today() - 20),
    (v_group, '00000000-0000-4000-8000-000000002002', '00000000-0000-4000-8000-000000000101',
     '00000000-0000-4000-8000-000000000202', v_salon, 14500, 0.21, recipes.today() - 20),
    (v_group, '00000000-0000-4000-8000-000000002003', '00000000-0000-4000-8000-000000000101', null, v_salon, 11500, 0.21, recipes.today() - 20),
    (v_group, '00000000-0000-4000-8000-000000002003', '00000000-0000-4000-8000-000000000101', null, v_salon, 12400, 0.21, recipes.today() + 10),
    (v_group, '00000000-0000-4000-8000-000000002004', '00000000-0000-4000-8000-000000000101', null, v_salon, 14800, 0.21, recipes.today() - 20),
    (v_group, '00000000-0000-4000-8000-000000002006', '00000000-0000-4000-8000-000000000102', null, v_salon, 21500, 0.21, recipes.today() - 20),
    (v_group, '00000000-0000-4000-8000-000000002007', '00000000-0000-4000-8000-000000000102', null, v_salon, 9800, 0.21, recipes.today() - 20),
    (v_group, '00000000-0000-4000-8000-000000002008', '00000000-0000-4000-8000-000000000102', null, v_salon, 8900, 0.21, recipes.today() - 20),
    (v_group, '00000000-0000-4000-8000-000000002009', '00000000-0000-4000-8000-000000000102', null, v_salon, 15400, 0.21, recipes.today() - 20),
    (v_group, '00000000-0000-4000-8000-000000002010', '00000000-0000-4000-8000-000000000103', null, v_salon, 9600, 0.21, recipes.today() - 20);
  insert into menu.sale_prices (group_id, menu_item_id, brand_id, restaurant_id, channel_id, list_value, vat_rate,
                                valid_from)
  select v_group, format('00000000-0000-4000-8000-%s', lpad((2010 + g)::text, 12, '0'))::uuid,
         '00000000-0000-4000-8000-000000000101', null, v_salon, 11000 + g * 500, 0.21, recipes.today() - 20
    from generate_series(1, 10) g;
  -- El costo al fijar cada precio, en cada local donde vale (como lo hace menu.apply_price).
  for v_p in select p.id, p.menu_item_id, p.restaurant_id, i.brand_id, i.recipe_id
               from menu.sale_prices p join menu.menu_items i on i.id = p.menu_item_id loop
    for v_r in select r.id from org.restaurants r
                where r.brand_id = v_p.brand_id and (v_p.restaurant_id is null or r.id = v_p.restaurant_id)
                  and menu.sold_in(v_p.recipe_id, r.id) loop
      select * into v_cost from menu.item_cost(v_p.menu_item_id, v_r.id);
      insert into menu.sale_price_costs (group_id, sale_price_id, restaurant_id, cost_snapshot_id, cost_at_set_amount,
                                         reliability)
      values (v_group, v_p.id, v_r.id, v_cost.snapshot_id,
              -- El Spaghetti en Centro se fijó cuando costaba un 15 % menos: perdió margen (deriva).
              case when v_p.menu_item_id = '00000000-0000-4000-8000-000000002001'
                        and v_r.id = '00000000-0000-4000-8000-000000000201'
                   then round(v_cost.cost_value / 1.15, 4) else v_cost.cost_value end,
              v_cost.reliability);
    end loop;
  end loop;

  -- Datos de Pastas Centro para este mes (contribución objetivo por cubierto).
  insert into org.restaurant_month_targets (group_id, restaurant_id, month, fixed_costs_amount, expected_covers,
                                            target_profit_amount)
  values (v_group, '00000000-0000-4000-8000-000000000201', date_trunc('month', recipes.today())::date, 18000000, 6000,
          4500000);

  -- Alarmas (Prompt 3, ADR-0076): un aviso de factura de prueba en Pastas Centro y el primer control, como el de la
  -- noche. La factura-remito A 0003-00004568 de Lácteos Demo es una copia, en Pastas Centro y sin renglones, de la 4567
  -- de Parrilla Centro: hace de la que subió el Spaghetti, que perdió margen (el aviso va antes del control, como en la
  -- cola). Es un dato de prueba para ver el aviso en el Inicio; el flujo real lo prueba la pgTAP 435.
  insert into purchasing.invoices
  select (jsonb_populate_record(null::purchasing.invoices, to_jsonb(i) || jsonb_build_object(
            'id', '00000000-0000-4000-8000-000000004568', 'number', 4568,
            'restaurant_id', '00000000-0000-4000-8000-000000000201',
            'brand_id', '00000000-0000-4000-8000-000000000101'))).*
    from purchasing.invoices i
   where i.supplier_id = '00000000-0000-4000-8000-000000000903' and i.invoice_class = 'invoice_remito_a'
     and i.number = 4567;
  perform menu.notify_invoice_drift('00000000-0000-4000-8000-000000004568',
    array['00000000-0000-4000-8000-000000001107'::uuid], array['00000000-0000-4000-8000-000000000201'::uuid]);
  perform menu.evaluate_alerts(v_group);
  -- El seed no manda mails ni deja la campana llena: los avisos quedan leídos (se ven en la campana y en el Inicio),
  -- los mails cancelados y la cola vacía, porque el control de arriba ya miró todos los platos.
  update core.notifications set read_at = now()
   where kind in ('menu_alert', 'menu_invoice_drift') and read_at is null;
  update purchasing.outbound_messages set status = 'cancelled'
   where source_table in ('menu_alert_digests', 'menu_weekly_reports', 'menu_invoice_drift_notices')
     and status = 'queued';
  delete from menu.alert_queue;
end
$$;

-- Ventas (ADR-0077): Pastas Centro sincroniza desde archivos inventados (fuente «file»: nunca la API real) y ya trajo
-- los tickets de ayer; Pastas Norte no tiene ID de tienda. «Salon» va al salón; «Delivery» llegó sin canal.
do $$
declare
  v_store uuid;
  v_req   uuid;
  v_raw   uuid;
  v_day   date := sales.today() - 1;
begin
  perform core.set_change_context('Datos de prueba locales', 'seed');
  insert into sales.pos_stores (group_id, restaurant_id, source, store_code)
  values ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000201', 'file', 'demo-pce')
  returning id into v_store;
  insert into sales.pos_channel_map (group_id, source, type_name, channel_id)
  select '00000000-0000-4000-8000-000000000001', 'file', 'Salon', c.id
    from menu.sales_channels c
   where c.group_id = '00000000-0000-4000-8000-000000000001' and c.is_base and c.deleted_at is null;
  insert into sales.pos_sync_requests (group_id, restaurant_id, store_id, table_name, requested_date, status, attempts,
                                       started_at, finished_at, http_status, row_count, skipped_count)
  values ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000201', v_store, 'tickets', v_day,
          'done', 0, now() - interval '3 hours', now() - interval '3 hours', 200, 4, 0)
  returning id into v_req;
  insert into sales.pos_raw_payloads (group_id, sync_request_id, store_id, table_name, requested_date, payload, row_count,
                                      received_at)
  values ('00000000-0000-4000-8000-000000000001', v_req, v_store, 'tickets', v_day,
          jsonb_build_object('tickets', jsonb_build_array(
            jsonb_build_object('groupid', 'demo-pce', 'ticketid', 'T-1001', 'turnoid', 'S1', 'tiponame', 'Salon', 'mesaname', 'Mesa 4',
                               'comensales', 3, 'total', 45800, 'factura', '',
                               'ticketdate', to_char(v_day, 'YYYY-MM-DD') || 'T21:15:00-03:00',
                               'uploaddate', to_char(v_day + 1, 'YYYY-MM-DD') || 'T01:05:00-03:00'),
            jsonb_build_object('groupid', 'demo-pce', 'ticketid', 'T-1002', 'turnoid', 'S1', 'tiponame', 'Salon', 'mesaname', 'Mesa 7',
                               'comensales', 2, 'total', 31200, 'factura', 'B 0003-00001234',
                               'ticketdate', to_char(v_day, 'YYYY-MM-DD') || 'T21:40:00-03:00',
                               'uploaddate', to_char(v_day + 1, 'YYYY-MM-DD') || 'T01:05:00-03:00'),
            jsonb_build_object('groupid', 'demo-pce', 'ticketid', 'T-1003', 'turnoid', 'S1', 'tiponame', 'Delivery', 'mesaname', '',
                               'comensales', 1, 'total', 18900, 'factura', '',
                               'ticketdate', to_char(v_day, 'YYYY-MM-DD') || 'T22:05:00-03:00',
                               'uploaddate', to_char(v_day + 1, 'YYYY-MM-DD') || 'T01:05:00-03:00'),
            jsonb_build_object('groupid', 'demo-pce', 'ticketid', 'T-1004', 'turnoid', 'S1', 'tiponame', 'Salon', 'mesaname', 'Mesa 2',
                               'comensales', 4, 'total', 62400, 'factura', '',
                               'ticketdate', to_char(v_day, 'YYYY-MM-DD') || 'T22:30:00-03:00',
                               'uploaddate', to_char(v_day + 1, 'YYYY-MM-DD') || 'T01:05:00-03:00'))),
          4, now() - interval '3 hours')
  returning id into v_raw;
  perform sales.normalize_tickets(v_raw);
  -- Como en el resto del seed: los avisos quedan leídos y sin mails.
  update core.notifications set read_at = now() where kind = 'sales_unknown_channel' and read_at is null;
end
$$;

-- Ventas ordenadas y mapeo (Prompt 5B, ADR-0079): los renglones de esos 4 tickets (suman su total), el turno S1 (cierra),
-- una factura y una nota de crédito que anula el delivery T-1003 (caso 12), la carta web y 4 productos mapeados a
-- platos de Pastas. Quedan sin plato «Tiramisú de la casa» y «Pasta del día» (el panel «Sin mapear» y la cobertura).
do $$
declare
  v_store sales.pos_stores;
  v_day   date := sales.today() - 1;
  v_at    text;
  v_up    text;
  v_req   uuid;
  v_raw   uuid;
  t       record;
begin
  perform core.set_change_context('Datos de prueba locales', 'seed');
  select * into v_store from sales.pos_stores where store_code = 'demo-pce' and deleted_at is null;
  v_at := to_char(v_day, 'YYYY-MM-DD');
  v_up := to_char(v_day + 1, 'YYYY-MM-DD') || 'T01:05:00-03:00';
  for t in
    select * from (values
      ('productosweb', jsonb_build_object('productos', jsonb_build_array(
         jsonb_build_object('rubro', 'Pastas', 'codigo', '1001', 'name', 'Spaghetti al fileto', 'price', 12100, 'price2', 0, 'comments', '', 'enabled', true, 'ventasinprecio', false),
         jsonb_build_object('rubro', 'Pastas', 'codigo', '1002', 'name', 'Ñoquis de papa', 'price', 11500, 'price2', 0, 'comments', '', 'enabled', true, 'ventasinprecio', false),
         jsonb_build_object('rubro', 'Pastas', 'codigo', '1003', 'name', 'Ravioles de ricota y nuez', 'price', 13900, 'price2', 0, 'comments', '', 'enabled', true, 'ventasinprecio', false),
         jsonb_build_object('rubro', 'Pastas', 'codigo', '1004', 'name', 'Lasaña bolognesa', 'price', 14800, 'price2', 0, 'comments', '', 'enabled', true, 'ventasinprecio', false),
         jsonb_build_object('rubro', 'Postres', 'codigo', '1005', 'name', 'Tiramisú de la casa', 'price', 7700, 'price2', 0, 'comments', '', 'enabled', true, 'ventasinprecio', false),
         jsonb_build_object('rubro', 'Bebidas', 'codigo', '1006', 'name', 'Agua mineral', 'price', 2500, 'price2', 0, 'comments', '', 'enabled', true, 'ventasinprecio', false))), 6),
      ('ventas', jsonb_build_object('ventas', (
         select jsonb_agg(jsonb_build_object('groupid', 'demo-pce', 'uploaddate', v_up,
                                             'orderdate', v_at || 'T' || x.hhmm || ':00-03:00', 'turnoid', 'S1',
                                             'mesaname', '', 'tiponame', x.tipo, 'productocode', x.code,
                                             'productoname', x.name, 'cantidad', x.qty, 'unitario', x.unit,
                                             'total', x.qty * x.unit, 'ticketid', x.ticket, 'rubroname', x.rubro,
                                             'headid', x.ticket || '-H1', 'bodyid', x.ticket || '-' || x.n,
                                             'tienda', 'demo-pce') order by x.ticket, x.n)
           from (values
             ('T-1001', 1, '21:15', 'Salon', '1001', 'SPAGHETTI AL FILETO', 'Pastas', 2, 12100),
             ('T-1001', 2, '21:15', 'Salon', '1003', 'RAVIOLES RICOTA NUEZ', 'Pastas', 1, 13900),
             ('T-1001', 3, '21:15', 'Salon', '1005', 'TIRAMISU', 'Postres', 1, 7700),
             ('T-1002', 1, '21:40', 'Salon', '1002', 'ÑOQUIS DE PAPA', 'Pastas', 2, 11500),
             ('T-1002', 2, '21:40', 'Salon', '1099', 'Pasta del día', 'Pastas', 1, 8200),
             ('T-1003', 1, '22:05', 'Delivery', '1004', 'LASAÑA BOLOGNESA', 'Pastas', 1, 14800),
             ('T-1003', 2, '22:05', 'Delivery', '1006', 'AGUA MINERAL', 'Bebidas', 2, 2500),
             ('T-1003', 3, '22:05', 'Delivery', '9001', 'Descuento delivery', 'Descuentos', 1, -900),
             ('T-1004', 1, '22:30', 'Salon', '1001', 'SPAGHETTI AL FILETO', 'Pastas', 2, 12100),
             ('T-1004', 2, '22:30', 'Salon', '1004', 'LASAÑA BOLOGNESA', 'Pastas', 2, 14800),
             ('T-1004', 3, '22:30', 'Salon', '1099', 'Pasta del día', 'Pastas', 1, 8600))
             as x (ticket, n, hhmm, tipo, code, name, rubro, qty, unit))), 11),
      ('turnos', jsonb_build_object('turnos', jsonb_build_array(jsonb_build_object(
         'turnoid', 'S1', 'desde', v_at || 'T19:00:00-03:00', 'hasta', v_at || 'T23:59:00-03:00',
         'uploaddate', v_up, 'createdate', v_up,
         'info', jsonb_build_object('sales', jsonb_build_object('totalmonto', 158300, 'salonseats', 9))))), 1),
      ('fiscales', jsonb_build_object('fiscales', jsonb_build_array(
         jsonb_build_object('groupid', 'demo-pce', 'uploaddate', v_up, 'fiscaldate', v_at || 'T21:45:00-03:00',
                            'turnoid', 'S1', 'micuit', '30000000007', 'codigocte', 'FCB',
                            'factura', '0003-00001234', 'cuit', '0', 'razonsocial', 'Consumidor final',
                            'totalneto', 25785.12, 'totaliva', 5414.88, 'total', 31200, 'ticketid', 'T-1002',
                            'cae', '70000000001234', 'caefecha', to_char(v_day + 10, 'YYYY-MM-DD')),
         jsonb_build_object('groupid', 'demo-pce', 'uploaddate', v_up, 'fiscaldate', v_at || 'T23:10:00-03:00',
                            'turnoid', 'S1', 'micuit', '30000000007', 'codigocte', 'NCB',
                            'factura', '0003-00000045', 'cuit', '0', 'razonsocial', 'Consumidor final',
                            'totalneto', -15619.83, 'totaliva', -3280.17, 'total', -18900, 'ticketid', 'T-1003',
                            'cae', '70000000001235', 'caefecha', to_char(v_day + 10, 'YYYY-MM-DD')))), 2))
      as y (tbl, payload, n)
  loop
    insert into sales.pos_sync_requests (group_id, restaurant_id, store_id, table_name, requested_date, status, attempts,
                                         started_at, finished_at, http_status, row_count, skipped_count, priority)
    values (v_store.group_id, v_store.restaurant_id, v_store.id, t.tbl::sales.pos_table,
            case when t.tbl = 'productosweb' then null else v_day end, 'done', 0, now() - interval '3 hours',
            now() - interval '3 hours', 200, t.n, 0, 1)
    returning id into v_req;
    insert into sales.pos_raw_payloads (group_id, sync_request_id, store_id, table_name, requested_date, payload,
                                        row_count, received_at)
    values (v_store.group_id, v_req, v_store.id, t.tbl::sales.pos_table,
            case when t.tbl = 'productosweb' then null else v_day end, t.payload, t.n, now() - interval '3 hours')
    returning id into v_raw;
    perform sales.normalize(v_raw);
  end loop;
  perform sales.check_shifts();
  -- check_shifts deja su propio motivo: los mapeos llevan el del seed.
  perform core.set_change_context('Datos de prueba locales', 'seed');
  insert into sales.pos_mappings (group_id, restaurant_id, pos_product_id, menu_item_id, confirmed_pos_name)
  select v_store.group_id, v_store.restaurant_id, p.id, m.item::uuid, p.pos_name
    from (values ('1001', '00000000-0000-4000-8000-000000002001'), ('1002', '00000000-0000-4000-8000-000000002003'),
                 ('1003', '00000000-0000-4000-8000-000000002002'), ('1004', '00000000-0000-4000-8000-000000002004'))
         as m (code, item)
    join sales.pos_products p on p.store_id = v_store.id and p.external_id = m.code;
end
$$;

-- Matriz de ingeniería de menú (Prompt 6, ADR-0080): dos meses cerrados y lo que va del actual de ventas de Pastas
-- Centro, por archivos inventados (fuente «file»), hasta anteayer (ayer son los 4 tickets de arriba). Pensadas para
-- que el último mes cerrado tenga Estrellas, Caballos de batalla, Enigmas y Perros; un Perro estratégico (la Lasaña para
-- dos es emblema); un plato en su gracia (los Sorrentinos); delivery con «Pocos datos» (PedidosYa, menos de 30
-- unidades); platos que cambiaron de cuadrante (la Puttanesca y el Pesto vendían más el mes anterior) y una fuga por
-- descuentos (el Spaghetti al fileto con 15 % de descuento la última semana). El mes en curso queda bloqueado por la
-- «Pasta del día» sin mapear (caso 15). Las alarmas con ventas no se abren en el seed: las prueba la pgTAP 461.
do $$
declare
  v_store sales.pos_stores;
  v_salon uuid;
  v_pya   uuid;
  v_today date := sales.today();
  v_m1    date := (date_trunc('month', sales.today()) - interval '1 month')::date;
  v_from  date := (date_trunc('month', sales.today()) - interval '2 months')::date;
  d       date;
  v_up    text;
  v_req   uuid;
  v_raw   uuid;
  v_b     record;
begin
  perform core.set_change_context('Datos de prueba locales', 'seed');
  select * into v_store from sales.pos_stores where store_code = 'demo-pce' and deleted_at is null;
  select id into v_salon from menu.sales_channels where group_id = v_store.group_id and is_base and deleted_at is null;
  select id into v_pya from menu.sales_channels
   where group_id = v_store.group_id and code = 'PEDIDOSYA' and deleted_at is null;
  insert into sales.pos_channel_map (group_id, source, type_name, channel_id)
  values (v_store.group_id, 'file', 'PedidosYa', v_pya);
  -- La Lasaña para dos es emblema: queda Perro estratégico (caso 5).
  insert into menu.menu_item_tags (group_id, menu_item_id, tag, reason, valid_from)
  values (v_store.group_id, '00000000-0000-4000-8000-000000002019', 'flagship', 'Plato de la casa para compartir',
          v_from);

  -- El plan: unidades por mes (el anterior al cerrado y el cerrado; el actual sigue el ritmo del cerrado).
  create temp table seed_sales_plan (code text, item uuid, name text, tipo text, m2 integer, m1 integer,
                                     own_ticket boolean) on commit drop;
  insert into seed_sales_plan values
    ('1001', '00000000-0000-4000-8000-000000002001', 'SPAGHETTI AL FILETO', 'Salon', 140, 150, true),
    ('1002', '00000000-0000-4000-8000-000000002003', 'ÑOQUIS DE PAPA', 'Salon', 100, 110, false),
    ('1003', '00000000-0000-4000-8000-000000002002', 'RAVIOLES RICOTA NUEZ', 'Salon', 80, 70, false),
    ('1004', '00000000-0000-4000-8000-000000002004', 'LASAÑA BOLOGNESA', 'Salon', 40, 40, false),
    ('1007', '00000000-0000-4000-8000-000000002011', 'SPAGHETTI COMPARTIR', 'Salon', 60, 60, false),
    ('1008', '00000000-0000-4000-8000-000000002012', 'RAVIOLES ESPINACA', 'Salon', 20, 20, false),
    ('1009', '00000000-0000-4000-8000-000000002013', 'LASAÑA INDIVIDUAL', 'Salon', 35, 30, false),
    ('1010', '00000000-0000-4000-8000-000000002014', 'SPAGHETTI PESTO', 'Salon', 50, 15, false),
    ('1011', '00000000-0000-4000-8000-000000002015', 'RAVIOLES CREMA', 'Salon', 15, 15, false),
    ('1012', '00000000-0000-4000-8000-000000002016', 'LASAÑA VERDURAS', 'Salon', 20, 20, false),
    ('1013', '00000000-0000-4000-8000-000000002017', 'SPAGHETTI PUTTANESCA', 'Salon', 80, 25, false),
    ('1014', '00000000-0000-4000-8000-000000002018', 'RAVIOLES AL FILETO', 'Salon', 10, 10, false),
    ('1015', '00000000-0000-4000-8000-000000002019', 'LASAÑA PARA DOS', 'Salon', 12, 12, false),
    ('1016', '00000000-0000-4000-8000-000000002020', 'SPAGHETTI ALBONDIGAS', 'Salon', 110, 120, false),
    ('1017', '00000000-0000-4000-8000-000000002005', 'SORRENTINOS ZAPALLO', 'Salon', 0, 8, false),
    ('1001', '00000000-0000-4000-8000-000000002001', 'SPAGHETTI AL FILETO', 'PedidosYa', 8, 8, false),
    ('1002', '00000000-0000-4000-8000-000000002003', 'ÑOQUIS DE PAPA', 'PedidosYa', 6, 6, false),
    ('1016', '00000000-0000-4000-8000-000000002020', 'SPAGHETTI ALBONDIGAS', 'PedidosYa', 6, 6, false);

  for d in select g::date from generate_series(v_from, v_today - 2, interval '1 day') g loop
    v_up := to_char(d + 1, 'YYYY-MM-DD') || 'T01:05:00-03:00';
    with q as (
      -- Las unidades del día: el total del mes repartido parejo entre sus días.
      select p.*, (floor(p.u * (p.k + 1)::numeric / p.l) - floor(p.u * p.k::numeric / p.l))::integer as qty
        from (select s.*, case when d < v_m1 then s.m2 else s.m1 end as u, extract(day from d)::integer - 1 as k,
                     extract(day from date_trunc('month', d) + interval '1 month - 1 day')::integer as l
                from seed_sales_plan s
                join menu.menu_items i on i.id = s.item
               where i.listed_on <= d) p),
    priced as (
      select q.*, coalesce((select x.list_value
                              from menu.resolve_sale_price(q.item, v_store.restaurant_id,
                                                           case q.tipo when 'Salon' then v_salon else v_pya end, d) x),
                           -- Antes de su primer precio, el de hoy.
                           (select x.list_value
                              from menu.resolve_sale_price(q.item, v_store.restaurant_id,
                                                           case q.tipo when 'Salon' then v_salon else v_pya end,
                                                           v_today) x),
                           9000) as unit
        from q where q.qty > 0),
    ticketed as (
      select x.*, case when x.own_ticket then format('S%s-%s', to_char(d, 'YYYYMMDD'), x.code)
                       else format('%s%s-%s', left(x.tipo, 1), to_char(d, 'YYYYMMDD'), (x.rn - 1) / 3) end as ticket
        from (select priced.*, row_number() over (partition by priced.tipo, priced.own_ticket order by priced.code) as rn
                from priced) x),
    lines as (
      select t.ticket, t.tipo, t.code, t.name, 'Pastas' as rubro, t.qty, t.unit::numeric as unit,
             row_number() over (partition by t.ticket order by t.code) as n
        from ticketed t
      union all
      -- La última semana, el Spaghetti al fileto de salón con 15 % de descuento: fuga por descuentos.
      select t.ticket, t.tipo, '9002', 'Descuento 15 %', 'Descuentos', 1, -round(0.15 * t.qty * t.unit), 99
        from ticketed t where t.own_ticket and d >= v_today - 7)
    select jsonb_build_object('ventas', jsonb_agg(jsonb_build_object(
             'groupid', 'demo-pce', 'uploaddate', v_up, 'orderdate', to_char(d, 'YYYY-MM-DD') || 'T20:30:00-03:00',
             'turnoid', '', 'mesaname', '', 'tiponame', l.tipo, 'productocode', l.code, 'productoname', l.name,
             'cantidad', l.qty, 'unitario', l.unit, 'total', l.qty * l.unit, 'ticketid', l.ticket,
             'rubroname', l.rubro, 'headid', l.ticket || '-H1', 'bodyid', l.ticket || '-' || l.n,
             'tienda', 'demo-pce') order by l.ticket, l.n)) as ventas,
           jsonb_build_object('tickets', (
             select jsonb_agg(jsonb_build_object(
                      'groupid', 'demo-pce', 'ticketid', k.ticket, 'turnoid', '', 'tiponame', k.tipo, 'mesaname', '',
                      'comensales', k.covers, 'total', k.total, 'factura', '',
                      'ticketdate', to_char(d, 'YYYY-MM-DD') || 'T20:30:00-03:00', 'uploaddate', v_up)
                      order by k.ticket)
               from (select l2.ticket, min(l2.tipo) as tipo, sum(l2.qty * l2.unit) as total,
                            greatest(1, sum(l2.qty) filter (where l2.unit > 0)) as covers
                       from lines l2 group by l2.ticket) k)) as tickets,
           count(*) as n, count(distinct l.ticket) as tn
      into v_b
      from lines l;
    continue when v_b.n = 0;
    -- Primero los tickets (el canal sale de ahí), después sus renglones.
    insert into sales.pos_sync_requests (group_id, restaurant_id, store_id, table_name, requested_date, status, attempts,
                                         started_at, finished_at, http_status, row_count, skipped_count, priority)
    values (v_store.group_id, v_store.restaurant_id, v_store.id, 'tickets', d, 'done', 0, d + time '23:00',
            d + time '23:00', 200, v_b.tn, 0, 1)
    returning id into v_req;
    insert into sales.pos_raw_payloads (group_id, sync_request_id, store_id, table_name, requested_date, payload,
                                        row_count, received_at)
    values (v_store.group_id, v_req, v_store.id, 'tickets', d, v_b.tickets, v_b.tn, d + time '23:00')
    returning id into v_raw;
    perform sales.normalize(v_raw);
    insert into sales.pos_sync_requests (group_id, restaurant_id, store_id, table_name, requested_date, status, attempts,
                                         started_at, finished_at, http_status, row_count, skipped_count, priority)
    values (v_store.group_id, v_store.restaurant_id, v_store.id, 'ventas', d, 'done', 0, d + time '23:00',
            d + time '23:00', 200, v_b.n, 0, 1)
    returning id into v_req;
    insert into sales.pos_raw_payloads (group_id, sync_request_id, store_id, table_name, requested_date, payload,
                                        row_count, received_at)
    values (v_store.group_id, v_req, v_store.id, 'ventas', d, v_b.ventas, v_b.n, d + time '23:00')
    returning id into v_raw;
    perform sales.normalize(v_raw);
  end loop;

  -- Los productos nuevos, mapeados a su plato (los de la 5B ya lo estaban).
  perform core.set_change_context('Datos de prueba locales', 'seed');
  insert into sales.pos_mappings (group_id, restaurant_id, pos_product_id, menu_item_id, confirmed_pos_name)
  select distinct on (p.id) v_store.group_id, v_store.restaurant_id, p.id, s.item, p.pos_name
    from seed_sales_plan s
    join sales.pos_products p on p.store_id = v_store.id and p.external_id = s.code
   where not exists (select 1 from sales.pos_mappings m where m.pos_product_id = p.id and m.is_active
                       and m.deleted_at is null);

  -- La matriz de los tres meses, en orden (cada una compara con la anterior).
  perform menu.compute_matrix(v_store.restaurant_id, v_from);
  perform menu.compute_matrix(v_store.restaurant_id, v_m1);
  perform menu.compute_matrix(v_store.restaurant_id, date_trunc('month', v_today - 1)::date);
end
$$;

-- Cartas (Prompt 7, ADR-0078), por el circuito real: Controller (407) arma la «Carta de salón» de Pastas
-- (Salón, Todo el día), saca los Sorrentinos (en prueba y sin precio) y la manda; Dirección General (402) la
-- aprueba y queda publicada (el Director de Marca no hace nada en el seed: las pruebas del Historial cuentan lo
-- suyo).
-- Además, una excepción de Pastas Centro para el mediodía, en borrador.
do $$
declare
  v_salon uuid;
  v_res   jsonb;
  v_req   uuid;
begin
  select id into v_salon from menu.sales_channels
   where group_id = '00000000-0000-4000-8000-000000000001' and is_base and deleted_at is null;
  perform set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-4000-8000-000000000407',
                     'role', 'authenticated', 'aal', 'aal2')::text, true);
  v_res := menu.create_menu('00000000-0000-4000-8000-000000000101', null, v_salon,
                            (select id from menu.service_periods
                              where group_id = '00000000-0000-4000-8000-000000000001' and name = 'Todo el día'),
                            'Carta de salón', 'Primera carta de la marca');
  perform menu.save_menu_draft((v_res ->> 'version_id')::uuid,
                               jsonb_build_object('remove', jsonb_build_array('00000000-0000-4000-8000-000000002005')),
                               'Los Sorrentinos siguen en prueba');
  v_req := (menu.submit_menu_version((v_res ->> 'version_id')::uuid, 'Primera carta de la marca') ->> 'request_id')::uuid;
  perform set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-4000-8000-000000000402',
                     'role', 'authenticated', 'aal', 'aal2')::text, true);
  v_res := workflow.decide_approval(v_req, 'approved', 'Carta revisada');
  if v_res ->> 'result' is distinct from 'approved' then
    raise exception 'La carta del seed no se publicó: %', v_res;
  end if;
  perform set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-4000-8000-000000000407',
                     'role', 'authenticated', 'aal', 'aal2')::text, true);
  perform menu.create_menu('00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000000201', v_salon,
                           (select id from menu.service_periods
                             where group_id = '00000000-0000-4000-8000-000000000001' and name = 'Mediodía'),
                           'Carta de mediodía', 'Excepción del local para el mediodía');
  perform set_config('request.jwt.claims', '', true);
  update core.notifications set read_at = now()
   where (kind = 'menu_published' or request_id = v_req) and read_at is null;
end
$$;

-- Ingresos ficticios de los últimos 30 días, para el gráfico del tablero.
set role audit_owner;
insert into audit.authentication_security_events (event_type, occurred_at, operation, reason, user_id, email, scope_group_id)
select case when (d * 7 + n) % 9 = 0 then 'login_failed'::audit.security_event_type else 'login_succeeded' end,
       now() - make_interval(days => d, hours => n % 10),
       'auth.login', 'Dato de prueba del seed', p.id, p.email, '00000000-0000-4000-8000-000000000001'
  from generate_series(1, 29) as d
 cross join generate_series(1, 6) as n
 -- Ids y correos fijos del seed (audit_owner no lee los perfiles).
 join (values (0, '00000000-0000-4000-8000-000000000409'::uuid, 'cocinero@ejemplo.test'),
              (1, '00000000-0000-4000-8000-000000000404'::uuid, 'gerente@ejemplo.test'),
              (2, '00000000-0000-4000-8000-000000000406'::uuid, 'jefecocina@ejemplo.test')) as p (k, id, email)
   on p.k = n % 3;
reset role;

-- Cocina (ADR-0100): en Demo Pastas Centro, tres partidas habilitadas y los turnos de mediodía y noche (la noche cruza
-- la medianoche). Las temperaturas quedan en las de referencia.
select catalog.install_kitchen_stations('00000000-0000-4000-8000-000000000001');
insert into production.restaurant_stations (group_id, restaurant_id, station_id)
select '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000201', s.id
  from catalog.kitchen_stations s
 where s.group_id = '00000000-0000-4000-8000-000000000001' and s.deleted_at is null
   and s.name in ('Fría', 'Caliente', 'Pastas');
insert into production.restaurant_shifts (group_id, restaurant_id, name, starts_at, ends_at) values
  ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000201', 'Mediodía', '12:00', '16:00'),
  ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000201', 'Noche', '19:00', '02:00');

-- Las materias primas parecidas se calculan de noche: acá, para que se vean sin esperar.
refresh materialized view reporting.mv_ingredient_twins;

-- Salud del sistema (Prompt 5.2, ADR-0093): dos tareas de prueba, una atrasada a propósito y una que nunca corrió,
-- para que la pantalla (y su prueba) no quede toda verde. No apuntan a ningún trabajo de pg_cron, así que la revisión
-- de cada 5 minutos no las toca y el aviso de «crítico» no sale por ellas.
insert into ops.scheduled_tasks (code, name, cron_jobname, every_seconds, grace_seconds, source, sort_order) values
  ('demo-atrasada', 'Tarea de prueba atrasada', 'demo-tarea-atrasada', 3600, 1800, 'cron', 900),
  ('demo-nunca', 'Tarea de prueba que nunca corrió', 'demo-tarea-nunca', 3600, 1800, 'cron', 910);
insert into ops.task_health (task_id, last_ok_at, last_message)
select id, now() - interval '5 hours', null from ops.scheduled_tasks where code = 'demo-atrasada';

commit;
