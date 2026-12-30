import { z } from "zod";

import { parseMoney, parseAmount } from "@/lib/money";
import { LINE_UNIT_CODES } from "@/lib/recipe-format";
import { validCuit } from "@/lib/suppliers";
import { formatArPhone } from "@/lib/phone";
import { newInvoiceSchema, noteSchema } from "@/lib/invoices";
import { isMeaningfulText, MEANINGFUL_MESSAGE } from "@/lib/meaningful-text";
import { FOOD_CATEGORY_CODES } from "@/lib/kitchen";

// Esquemas de los formularios (ADR-0016): los mismos en el navegador (React Hook Form, antes de
// enviar) y en las acciones de servidor (que validan igual, porque nunca se confía en la pantalla).
// Validan lo que escribe la persona; los ids ocultos los valida cada acción.

// Un porcentaje de más de 0 a 100, con hasta dos decimales y coma o punto.
const percentField = (example: string) =>
  z
    .string({ message: "Escribí el porcentaje." })
    .trim()
    .regex(/^[0-9]{1,3}([.,][0-9]{1,2})?$/, `Escribí un porcentaje, por ejemplo ${example}.`)
    .refine((v) => {
      const n = Number(v.replace(",", "."));
      return n > 0 && n <= 100;
    }, "De más de 0 a 100.");

// Una merma en %: de 0 a menos de 100, con hasta dos decimales. Vacía = no se carga.
const lossField = z
  .string()
  .trim()
  .regex(/^$|^[0-9]{1,2}([.,][0-9]{1,2})?$/, "Escribí la merma en %, por ejemplo 12,5.")
  .optional();

// Sí o no de un formulario: React Hook Form entrega true o false; enviado, una casilla llega como "on" y un toggle, como
// "true" o "false".
const flagField = z
  .union([z.boolean(), z.literal("on"), z.literal("true"), z.literal("false"), z.literal("")])
  .optional();

export const reasonField = z
  .string()
  .trim()
  .min(1, "Escribí el motivo.")
  .max(500, "El motivo tiene hasta 500 caracteres.")
  // Que se entienda (S6 de Soy, ADR-0085): la misma regla que la base.
  .refine(isMeaningfulText, MEANINGFUL_MESSAGE);

const email = z
  .string()
  .trim()
  .toLowerCase()
  .min(1, "Escribí el correo.")
  .email("Revisá el correo.")
  .max(320, "El correo es demasiado largo.");

// Contraseña: mínimo 12 caracteres, con letras y números (P8; mismo criterio que Auth).
export const passwordRules = z
  .string()
  .min(12, "La contraseña tiene que tener al menos 12 caracteres.")
  .max(200, "La contraseña es demasiado larga.")
  .regex(/[A-Za-z]/, "La contraseña tiene que tener letras.")
  .regex(/[0-9]/, "La contraseña tiene que tener números.");

const code = z
  .string()
  .trim()
  .regex(/^[0-9]{6}$/, "El código tiene 6 números.");

// Catálogo (Fase 2): los mismos formatos que exige la base.
const catalogCode = z
  .string({ message: "Escribí el código." })
  .trim()
  .toUpperCase()
  .regex(
    /^[A-Z0-9][A-Z0-9-]{1,29}$/,
    "Mayúsculas, números y guiones, de 2 a 30 caracteres (por ejemplo, ING-0001).",
  );
// El código de la vista previa del alta (ADR-0041): no lo escribe nadie, puede faltar.
const expectedCode = z
  .string()
  .trim()
  .regex(/^$|^[A-Z0-9][A-Z0-9-]{1,29}$/)
  .optional();
const catalogName = z
  .string({ message: "Escribí el nombre." })
  .trim()
  .min(1, "Escribí el nombre.")
  .max(120, "Hasta 120 caracteres.");
const settingName = catalogName.max(80, "Hasta 80 caracteres.");
const notesField = z.string().trim().max(1000, "Hasta 1.000 caracteres.").optional();

// CUIT: vacío, o 11 números con su dígito verificador (con o sin guiones). La misma regla que core.valid_cuit.
const cuitField = z
  .string()
  .trim()
  .refine((v) => v === "" || validCuit(v), "El CUIT no es válido: revisá los números.");
// Número positivo, con coma o punto decimal (como se escribe en la Argentina).
export const positiveNumber = z
  .string({ message: "Escribí un número, por ejemplo 0,92." })
  .trim()
  .regex(/^[0-9]{1,12}([.,][0-9]{1,6})?$/, "Escribí un número, por ejemplo 0,92.")
  .refine((v) => Number(v.replace(",", ".")) > 0, "Tiene que ser mayor que cero.");
// Un importe como se escribe acá (parseMoney): hasta 10 cifras y 4 decimales, lo que guarda la base.
const isMoney = (n: number | null): n is number =>
  n !== null && n < 1e10 && Math.abs(n * 1e4 - Math.round(n * 1e4)) < 1e-3;
const priceField = z
  .string({ message: "Escribí el precio, por ejemplo 26.000." })
  .trim()
  .refine((v) => isMoney(parseMoney(v)), "Escribí el precio, por ejemplo 26.000.")
  .refine((v) => parseMoney(v) !== 0, "Tiene que ser mayor que cero.");
// Una casilla marcada: true en el navegador, "on" en el formulario enviado.
export function isChecked(value: boolean | string | undefined): boolean {
  return value === true || value === "on" || value === "true";
}
// Hoy en la Argentina (AAAA-MM-DD), igual en el navegador y en el servidor.
export function todayInArgentina(): string {
  return new Intl.DateTimeFormat("en-CA", { timeZone: "America/Argentina/Buenos_Aires" }).format(
    new Date(),
  );
}
// Peso opcional en gramos: vacío o un número positivo.
const optionalGrams = z
  .string()
  .trim()
  .regex(/^$|^[0-9]{1,9}([.,][0-9]{1,3})?$/, "Escribí el peso en gramos, por ejemplo 7700.")
  .refine((v) => v === "" || Number(v.replace(",", ".")) > 0, "Tiene que ser mayor que cero.")
  .optional();
const choice = (message: string) => z.string({ message }).min(1, message).max(60, message);

// Estructura del grupo (panel de control, ADR-0031): los mismos formatos que exige la base.
const orgName = z
  .string({ message: "Escribí el nombre." })
  .trim()
  .min(1, "Escribí el nombre.")
  .max(120, "Hasta 120 caracteres.");
const orgCode = z
  .string({ message: "Escribí el código." })
  .trim()
  .toUpperCase()
  .regex(
    /^[A-Z0-9][A-Z0-9-]{1,19}$/,
    "Mayúsculas, números y guiones, de 2 a 20 caracteres (por ejemplo, PASTAS).",
  );
const optionalText = (max: number) =>
  z.string().trim().max(max, `Hasta ${max} caracteres.`).optional();
// El CUIT se puede escribir con o sin guiones; la base lo guarda con 11 números.
export const taxId = z
  .string({ message: "Escribí el CUIT." })
  .trim()
  .transform((v) => v.replace(/[\s-]/g, ""))
  .pipe(
    z
      .string()
      .regex(/^[0-9]{11}$/, "El CUIT tiene 11 números (con o sin guiones).")
      // Con su dígito verificador, como core.valid_cuit en la base (P4 de Soy).
      .refine(validCuit, "El CUIT no es válido: revisá los números."),
  );
const restaurantFields = {
  name: orgName,
  code: z
    .string()
    .trim()
    .toUpperCase()
    .regex(
      /^$|^[A-Z0-9][A-Z0-9-]{1,19}$/,
      "Mayúsculas, números y guiones, de 2 a 20 caracteres (por ejemplo, PAS-CENTRO).",
    )
    .optional(),
  address: optionalText(200),
  locality: optionalText(120),
  phone: z
    .string()
    .trim()
    .regex(/^$|^[0-9 +()-]{6,30}$/, "Solo números, espacios, +, guiones y paréntesis.")
    // Con el +54 al guardar (P3 de Soy).
    .transform(formatArPhone)
    .optional(),
  opened_on: z
    .string()
    .trim()
    .regex(/^$|^\d{4}-\d{2}-\d{2}$/, "Elegí la fecha.")
    .refine((v) => {
      if (v === "") return true;
      const d = new Date(`${v}T12:00:00Z`);
      return !Number.isNaN(d.getTime()) && d.toISOString().slice(0, 10) === v;
    }, "Esa fecha no existe.")
    .optional(),
  site_type: z
    .enum(["restaurant", "central_kitchen", "production_unit"], { message: "Elegí el tipo." })
    .optional(),
  legal_entity_id: z.string().max(60).optional(),
};

// Una fecha obligatoria que existe (2026-02-31 no).
const validDate = z
  .string({ message: "Elegí la fecha." })
  .trim()
  .regex(/^\d{4}-\d{2}-\d{2}$/, "Elegí la fecha.")
  .refine((v) => {
    const d = new Date(`${v}T12:00:00Z`);
    return !Number.isNaN(d.getTime()) && d.toISOString().slice(0, 10) === v;
  }, "Esa fecha no existe.");
const days = z
  .string({ message: "Escribí los días." })
  .trim()
  .regex(/^[0-9]{1,3}$/, "Escribí los días, por ejemplo 30.")
  .refine((v) => Number(v) >= 1 && Number(v) <= 365, "De 1 a 365 días.");

// Un número como se escribe en la pantalla ("1.500", "2,5"), dentro de un rango. El límite de arriba incluye su valor.
const amountBetween = (max: number, message: string) =>
  z
    .string({ message })
    .trim()
    .refine((v) => {
      const n = parseAmount(v);
      return n !== null && n > 0 && n <= max;
    }, message);
const scenarioPick = (message: string) => z.string({ message }).min(1, message).max(60, message);

const repeatMatches = (v: { password: string; repeat: string }) => v.password === v.repeat;
const repeatError = { message: "Las dos contraseñas no coinciden.", path: ["repeat"] };

// Los puertos que acepta la base (org.mail_accounts): 465 con TLS (Gmail), 587 con STARTTLS, y los de prueba.
export const MAIL_PORTS = ["465", "587", "25", "2525", "1025"] as const;

function mailAccountSchema(creating: boolean) {
  const password = z.string().transform((v) => v.replace(/\s+/g, ""));
  return z.object({
    name: z.string().trim().min(1, "Escribí el nombre.").max(80, "Hasta 80 caracteres."),
    from_address: z
      .string()
      .trim()
      .email("Escribí un correo, como compras@empresa.com.ar.")
      .max(254),
    smtp_host: z
      .string()
      .trim()
      .min(1, "Escribí el servidor.")
      .max(253)
      .regex(/^[A-Za-z0-9.-]+$/, "Solo letras, números, puntos y guiones."),
    smtp_port: z.enum(MAIL_PORTS, { message: "Elegí el puerto." }),
    username: z.string().trim().min(1, "Escribí el usuario.").max(254),
    password: creating
      ? password.refine((v) => v.length > 0, "Escribí la contraseña de aplicación.")
      : password,
    is_primary: z.enum(["true", "false"]).default("false"),
    reason: reasonField,
  });
}

export const schemas = {
  // Escenarios de costo (ADR-0032).
  scenario: z.object({
    name: z.string().trim().min(1, "Escribí el nombre.").max(120, "Hasta 120 caracteres."),
    reason: reasonField,
  }),
  scenarioPrice: z.object({
    ingredient: scenarioPick("Elegí una materia prima."),
    amount: amountBetween(999_999_999, "Escribí un precio mayor que cero, por ejemplo 12.500."),
    supplier: z.string().max(60).optional(),
    reason: reasonField,
  }),
  scenarioYield: z.object({
    ingredient: scenarioPick("Elegí una materia prima."),
    cleaning: amountBetween(100, "Escribí un porcentaje de hasta 100, por ejemplo 80."),
    cooking: amountBetween(10, "Escribí un factor mayor que cero y de hasta 10."),
    reason: reasonField,
  }),
  scenarioQuantity: z.object({
    line: scenarioPick("Elegí una línea."),
    quantity: amountBetween(999_999_999, "Escribí una cantidad mayor que cero."),
    reason: reasonField,
  }),
  // Acciones con motivo: suspender, desactivar, liberar, quitar un rol, pedir revisión, publicar…
  reason: z.object({ reason: reasonField }),
  assignRole: z.object({
    role: z.string().min(1, "Elegí el rol.").max(60, "Elegí un rol de la lista."),
    place: z.string().min(1, "Elegí el lugar."),
    reason: reasonField,
  }),
  invite: z.object({
    email,
    first_name: z.string().trim().min(1, "Escribí el nombre.").max(80, "Hasta 80 caracteres."),
    last_name: z.string().trim().min(1, "Escribí el apellido.").max(80, "Hasta 80 caracteres."),
    role_code: z.string().min(1, "Elegí el rol.").max(60, "Elegí un rol de la lista."),
    place: z.string().min(1, "Elegí el lugar."),
    reason: reasonField,
  }),
  // La decisión sale del botón que se apretó: "para rechazar, el motivo" se revisa aparte.
  decision: z.object({
    comment: z.string().trim().max(500, "El comentario tiene hasta 500 caracteres.").optional(),
  }),
  login: z.object({
    email,
    password: z
      .string()
      .min(1, "Escribí tu contraseña.")
      .max(200, "La contraseña es demasiado larga."),
  }),
  // Desbloquear después de 8 horas sin uso (ADR-0084): solo la contraseña de la cuenta que ya ingresó.
  unlock: z.object({
    password: z
      .string()
      .min(1, "Escribí tu contraseña.")
      .max(200, "La contraseña es demasiado larga."),
    volver: z.string().max(300).optional(),
  }),
  code: z.object({ code }),
  recover: z.object({ email }),
  newPassword: z
    .object({ password: passwordRules, repeat: z.string() })
    .refine(repeatMatches, repeatError),
  profile: z.object({
    first_name: z.string().trim().min(1, "Escribí tu nombre.").max(80, "Hasta 80 caracteres."),
    last_name: z.string().trim().min(1, "Escribí tu apellido.").max(80, "Hasta 80 caracteres."),
  }),
  changePassword: z
    .object({
      current: z
        .string()
        .min(1, "Escribí tu contraseña actual.")
        .max(200, "La contraseña es demasiado larga."),
      password: passwordRules,
      repeat: z.string(),
    })
    .refine(repeatMatches, repeatError)
    .refine((v) => v.password !== v.current, {
      message: "La contraseña nueva tiene que ser otra.",
      path: ["password"],
    }),
  // PIN de cocina (ADR-0101): 4 números, dos veces.
  kitchenPin: z
    .object({
      password: z.string().min(1, "Escribí tu contraseña."),
      pin: z.string().regex(/^[0-9]{4}$/, "El PIN son 4 números."),
      repeat: z.string(),
    })
    .refine((v) => v.pin === v.repeat, { message: "Los dos PIN no coinciden.", path: ["repeat"] }),
  // El código lo arma la base (ADR-0041): viaja solo el de la vista previa, para avisar si salió otro.
  ingredient: z.object({
    category_id: choice("Elegí el rubro."),
    expected_code: expectedCode,
    name: catalogName,
    recipe_unit: z
      .string()
      .trim()
      .regex(/^[a-z_]{1,20}$/, "Elegí en qué se usa en las recetas."),
    reason: reasonField,
  }),
  // El código no cambia nunca: no se edita.
  ingredientEdit: z.object({
    name: catalogName,
    category_id: choice("Elegí la categoría."),
    notes: notesField,
    reason: reasonField,
  }),
  aliases: z.object({
    aliases: z.string().trim().max(1000, "Hasta 1.000 caracteres.").optional(),
    reason: reasonField,
  }),
  conversion: z.object({
    kind: z.enum(["density", "unit_weight"], { message: "Elegí qué conversión es." }),
    factor: positiveNumber,
    source: choice("Elegí de dónde sale el dato."),
    measured_on: z
      .string({ message: "Elegí la fecha de la medición." })
      .regex(/^\d{4}-\d{2}-\d{2}$/, "Elegí la fecha de la medición."),
    measured_by: z.string().trim().max(120, "Hasta 120 caracteres.").optional(),
    reason: reasonField,
  }),
  allergen: z.object({
    allergen_id: choice("Elegí el alérgeno."),
    status: z.enum(["", "contains", "may_contain", "free_verified"], {
      message: "Elegí el estado.",
    }),
    source: z.string().max(60).optional(),
    reason: reasonField,
  }),
  // El código lo arma la base (ADR-0067).
  product: z.object({
    description: z
      .string({ message: "Escribí la descripción." })
      .trim()
      .min(1, "Escribí la descripción.")
      .max(200, "Hasta 200 caracteres."),
    brand_name: z.string().trim().max(80, "Hasta 80 caracteres.").optional(),
    supplier_id: z.string().max(60).optional(),
    supplier_sku: z.string().trim().max(40, "Hasta 40 caracteres.").optional(),
    package_unit: choice("Elegí cómo viene."),
    units_per_package: z
      .string({ message: "Escribí cuántas unidades trae, por ejemplo 12." })
      .trim()
      .regex(/^[0-9]{1,5}$/, "Escribí cuántas unidades trae, por ejemplo 12.")
      .refine((v) => Number(v) >= 1 && Number(v) <= 10000, "De 1 a 10.000."),
    content_per_unit: positiveNumber,
    content_unit: choice("Elegí la unidad del contenido."),
    reason: reasonField,
  }),
  // Editar un producto de compra (ADR-0044): el código y la materia prima no cambian. Con precios, el envase y el
  // contenido llegan deshabilitados (no viajan): por eso son opcionales; si llegan, se validan como en el alta.
  productEdit: z.object({
    description: z
      .string({ message: "Escribí la descripción." })
      .trim()
      .min(1, "Escribí la descripción.")
      .max(200, "Hasta 200 caracteres."),
    brand_name: z.string().trim().max(80, "Hasta 80 caracteres.").optional(),
    supplier_id: z.string().max(60).optional(),
    supplier_sku: z.string().trim().max(40, "Hasta 40 caracteres.").optional(),
    notes: notesField,
    is_active: z.enum(["true", "false"]).optional(),
    package_unit: z.string().max(30).optional(),
    units_per_package: z
      .string()
      .trim()
      .regex(/^[0-9]{1,5}$/, "Escribí cuántas unidades trae, por ejemplo 12.")
      .refine((v) => Number(v) >= 1 && Number(v) <= 10000, "De 1 a 10.000.")
      .optional(),
    content_per_unit: positiveNumber.optional(),
    content_unit: z.string().max(30).optional(),
    reason: reasonField,
  }),
  // Alta corta de proveedor (ADR-0050): razón social, CUIT opcional y motivo. El código lo pone la base (PROV-0001).
  supplier: z.object({
    name: catalogName,
    tax_id: cuitField.optional(),
    reason: reasonField,
  }),
  // Configuración del catálogo (ADR-0022): categorías y procesos, con nombres de hasta 80, como la base.
  category: z.object({
    name: settingName,
    parent_id: z.string().max(60).optional(),
    reason: reasonField,
  }),
  rename: z.object({ name: settingName, reason: reasonField }),
  // Rubros (ADR-0038): alta con motivo; el nombre se cambia en la tarjeta (motivo fijo); la baja
  // pide destino solo si el rubro tiene usos (lo controla la base).
  rubro: z.object({ name: settingName, reason: reasonField }),
  rubroName: z.object({ name: settingName }),
  // Se controla antes de subir un archivo, que después no se borra (la base pide 3 letras).
  photoReason: z.object({
    reason: reasonField.min(3, "Escribí el motivo, con al menos 3 letras."),
  }),
  // Subcategoría (configuración del catálogo): el primer nivel son los rubros, que se crean en Rubros.
  subcategory: z.object({
    name: settingName,
    parent_id: choice("Elegí el rubro."),
    reason: reasonField,
  }),
  rubroDeactivate: z.object({
    target_id: z.string().max(60).optional(),
    reason: reasonField,
  }),
  // Matriz de permisos (ADR-0039): el lote de cambios y su motivo. La base vuelve a controlar todo.
  permissionMatrix: z.object({
    group_id: z.string().uuid(),
    changes: z
      .array(
        z.object({
          role_id: z.string().uuid(),
          permission_code: z.string().regex(/^[a-z_]+\.[a-z_]+$/),
          granted: z.boolean(),
        }),
      )
      .min(1, "No hay cambios para guardar.")
      .max(1000, "Son demasiados cambios juntos: guardá de a partes."),
    reason: reasonField,
  }),
  yieldProcess: z.object({ code: catalogCode, name: settingName, reason: reasonField }),
  // Ensayo de rendimiento: pesos en gramos, al menos un par completo (bruto y limpio, o antes y
  // después de cocinar), y el limpio no pesa más que el bruto. Lo mismo exige la base.
  yieldTest: z
    .object({
      process_id: choice("Elegí el proceso."),
      restaurant_id: choice("Elegí el local donde se midió."),
      cut: z.string().trim().max(80, "Hasta 80 caracteres.").optional(),
      tested_on: z
        .string({ message: "Elegí la fecha del ensayo." })
        .regex(/^\d{4}-\d{2}-\d{2}$/, "Elegí la fecha del ensayo.")
        .refine((v) => v <= todayInArgentina(), "La fecha del ensayo no puede ser futura."),
      samples: z
        .string({ message: "Escribí cuántas muestras." })
        .trim()
        .regex(/^[0-9]{1,4}$/, "Escribí cuántas muestras, por ejemplo 3.")
        .refine((v) => Number(v) >= 1, "Al menos 1."),
      gross_weight: optionalGrams,
      clean_weight: optionalGrams,
      before_cooking_weight: optionalGrams,
      after_cooking_weight: optionalGrams,
      responsible: z.string().trim().max(120, "Hasta 120 caracteres.").optional(),
      reason: reasonField,
    })
    .refine((v) => Boolean(v.gross_weight) === Boolean(v.clean_weight), {
      message: "Para la limpieza hacen falta los dos pesos: bruto y limpio.",
      path: ["clean_weight"],
    })
    .refine((v) => Boolean(v.before_cooking_weight) === Boolean(v.after_cooking_weight), {
      message: "Para la cocción hacen falta los dos pesos: antes y después.",
      path: ["after_cooking_weight"],
    })
    .refine((v) => Boolean(v.gross_weight) || Boolean(v.before_cooking_weight), {
      message: "Cargá al menos un par de pesos.",
      path: ["gross_weight"],
    })
    .refine(
      (v) =>
        !v.gross_weight ||
        !v.clean_weight ||
        Number(v.clean_weight.replace(",", ".")) <= Number(v.gross_weight.replace(",", ".")),
      { message: "El peso limpio no puede ser mayor que el bruto.", path: ["clean_weight"] },
    ),
  // Propuesta de estándar: la limpieza se escribe en % (78,5) y la cocción como factor (2,5).
  // 100 % de limpieza con factor 1 solo si se marca "sin merma": lo exige la base (sección 9).
  yieldProposal: z
    .object({
      process_id: choice("Elegí el proceso."),
      cut: z.string().trim().max(80, "Hasta 80 caracteres.").optional(),
      cleaning_percent: positiveNumber.refine(
        (v) => Number(v.replace(",", ".")) <= 100,
        "La limpieza va de 0 a 100 %.",
      ),
      cooking_factor: positiveNumber.refine(
        (v) => Number(v.replace(",", ".")) <= 10,
        "El factor de cocción va hasta 10.",
      ),
      method: z.string().trim().max(500, "Hasta 500 caracteres.").optional(),
      declared_no_loss: flagField,
      reason: reasonField,
    })
    .refine(
      (v) =>
        isChecked(v.declared_no_loss) ||
        !(
          Number(v.cleaning_percent.replace(",", ".")) === 100 &&
          Number(v.cooking_factor.replace(",", ".")) === 1
        ),
      {
        message: "Con 100 % de limpieza y factor 1, marcá que no tiene merma.",
        path: ["declared_no_loss"],
      },
    ),
  // Mermas en % (ADR-0040): limpieza y descongelado, al menos una. 0 % solo declarando «No tiene merma».
  waste: z
    .object({
      cleaning_loss: lossField,
      thawing_loss: lossField,
      declared_no_loss: flagField,
      method: z.string().trim().max(500, "Hasta 500 caracteres.").optional(),
      reason: reasonField,
    })
    .refine((v) => (v.cleaning_loss ?? "") !== "" || (v.thawing_loss ?? "") !== "", {
      message: "Cargá al menos una merma.",
      path: ["cleaning_loss"],
    })
    .refine(
      (v) =>
        isChecked(v.declared_no_loss) ||
        ![v.cleaning_loss, v.thawing_loss].some(
          (x) => (x ?? "") !== "" && Number((x ?? "").replace(",", ".")) === 0,
        ),
      { message: "Con 0 % de merma, marcá que no tiene merma.", path: ["declared_no_loss"] },
    ),
  // Una unidad nueva (ADR-0040). Un envase va sin equivalencia; las demás, con cuánto vale en la base.
  unit: z
    .object({
      code: z
        .string()
        .trim()
        .regex(/^[a-z_]{1,20}$/, "Solo minúsculas sin acentos y guion bajo, por ejemplo cucharon."),
      long_name: z.string().trim().min(1, "Escribí el nombre.").max(40, "Hasta 40 caracteres."),
      abbreviation: z
        .string()
        .trim()
        .min(1, "Escribí la abreviatura.")
        .max(12, "Hasta 12 caracteres."),
      dimension: z.enum(["mass", "volume", "count", "package"], { message: "Elegí el tipo." }),
      factor: z
        .string()
        .trim()
        .regex(/^$|^[0-9]{1,9}([.,][0-9]{1,6})?$/, "Escribí un número, por ejemplo 240.")
        .optional(),
      reason: reasonField,
    })
    .refine((v) => v.dimension === "package" || Number((v.factor ?? "").replace(",", ".")) > 0, {
      message: "Escribí cuánto vale en la unidad base.",
      path: ["factor"],
    })
    .refine((v) => v.dimension !== "package" || (v.factor ?? "") === "", {
      message: "Un envase no tiene equivalencia fija: dejalo vacío.",
      path: ["factor"],
    }),
  // Se compra congelada (ADR-0040): sí o no, con motivo (cambia el costo).
  thawing: z.object({
    requires_thawing: z.enum(["true", "false"], { message: "Elegí sí o no." }),
    reason: reasonField,
  }),
  // Recetas (etapa 2.2 A, ADR-0023). El alcance viaja como "group:<id>", "brand:<id>" o "restaurant:<id>".
  recipe: z.object({
    scope: choice("Elegí dónde se usa la receta.").regex(
      /^(group|brand|restaurant):[0-9a-f-]{36}$/,
      "Elegí dónde se usa la receta.",
    ),
    // Solo platos y preparaciones, siempre con rubro: el código lo arma la base (ADR-0041).
    type: z.enum(["dish", "preparation"], { message: "Elegí el tipo: plato o preparación." }),
    category_id: choice("Elegí el rubro."),
    expected_code: expectedCode,
    name: catalogName,
    reason: reasonField,
  }),
  // El código y el alcance no cambian: no se editan.
  recipeEdit: z.object({
    name: catalogName,
    short_name: z.string().trim().max(40, "Hasta 40 caracteres.").optional(),
    category_id: z.string().max(60).optional(),
    sector: z.string().trim().max(60, "Hasta 60 caracteres.").optional(),
    station: z.string().trim().max(60, "Hasta 60 caracteres.").optional(),
    reason: reasonField,
  }),
  recipeDraft: z.object({
    yield_quantity: positiveNumber,
    yield_unit: z.enum(LINE_UNIT_CODES, { message: "Elegí la unidad." }),
    portions: z
      .string()
      .trim()
      .regex(/^$|^[0-9]{1,5}$/, "Escribí cuántas porciones, por ejemplo 4.")
      .optional(),
    portion_grams: z
      .string()
      .trim()
      .regex(/^$|^[0-9]{1,6}([.,][0-9]{1,2})?$/, "Escribí el peso en gramos, por ejemplo 350.")
      .optional(),
    description: z.string().trim().max(2000, "Hasta 2.000 caracteres.").optional(),
    storage_notes: z.string().trim().max(2000, "Hasta 2.000 caracteres.").optional(),
    presentation_notes: z.string().trim().max(2000, "Hasta 2.000 caracteres.").optional(),
    change_summary: z.string().trim().max(1000, "Hasta 1.000 caracteres.").optional(),
    reason: reasonField,
  }),
  assignment: z.object({
    restaurant_id: choice("Elegí el local."),
    reason: reasonField,
  }),
  // Variante local de una maestra (ADR-0025): el local y su nombre. El código es el de la maestra y -V01 (ADR-0041).
  variant: z.object({
    restaurant_id: choice("Elegí el local."),
    name: catalogName,
    reason: reasonField,
  }),
  // El archivo lo controla la acción (tipo y tamaño) y otra vez el bucket.
  recipePhoto: z.object({
    kind: z.enum(
      [
        "final_product",
        "plating",
        "raw_material",
        "step",
        "critical_point",
        "correct_example",
        "incorrect_example",
      ],
      { message: "Elegí qué muestra la foto." },
    ),
    description: z.string().trim().max(300, "Hasta 300 caracteres.").optional(),
    reason: reasonField,
  }),
  // Importar el recetario (ADR-0027): el archivo lo controla el navegador (tipo y tamaño), otra vez
  // el bucket y el lector del servidor.
  importBook: z.object({
    brand_id: choice("Elegí la marca."),
    code_prefix: z
      .string({ message: "Escribí el prefijo." })
      .trim()
      .toUpperCase()
      .regex(/^[A-Z0-9]{2,6}$/, "De 2 a 6 letras o números, por ejemplo NON."),
    reason: reasonField,
  }),
  // Panel de control de la estructura (ADR-0031): los mismos formatos que exige la base.
  brand: z.object({ name: orgName, code: orgCode, reason: reasonField }),
  // Quien administra solo su marca edita el nombre; el código y el estado, quien administra el grupo
  // (los campos que no se muestran no se mandan).
  brandEdit: z.object({
    name: orgName,
    code: orgCode.optional(),
    status: z.enum(["active", "inactive"], { message: "Elegí el estado." }).optional(),
    reason: reasonField,
  }),
  restaurant: z.object({ ...restaurantFields, reason: reasonField }),
  restaurantEdit: z.object({
    ...restaurantFields,
    status: z.enum(["active", "inactive"], { message: "Elegí el estado." }).optional(),
    reason: reasonField,
  }),
  legalEntity: z.object({
    name: z
      .string({ message: "Escribí el nombre." })
      .trim()
      .min(1, "Escribí el nombre.")
      .max(200, "Hasta 200 caracteres."),
    tax_id: taxId,
    vat_condition: z.enum(["registered", "monotax", "exempt"], {
      message: "Elegí la condición frente al IVA.",
    }),
    reason: reasonField,
  }),
  restaurantLegalEntity: z.object({
    legal_entity_id: choice("Elegí la razón social."),
    reason: reasonField,
  }),
  area: z.object({ name: orgName, reason: reasonField }),
  // Panel de control en una pantalla (ADR-0061): la marca nueva lleva nombre, nombre corto y, si se quiere corregir,
  // la palabra del código (el número lo pone la base).
  brandNew: z.object({
    name: orgName,
    short_name: z
      .string({ message: "Escribí el nombre corto." })
      .trim()
      .min(1, "Escribí el nombre corto.")
      .max(40, "Hasta 40 caracteres."),
    code_word: z
      .string()
      .trim()
      .regex(/^$|^[A-Za-zÁÉÍÓÚÜÑáéíóúüñ0-9 ]{2,16}$/, "De 2 a 16 letras o números.")
      .optional(),
    reason: reasonField,
  }),
  brandUpdate: z.object({
    name: orgName,
    short_name: z
      .string({ message: "Escribí el nombre corto." })
      .trim()
      .min(1, "Escribí el nombre corto.")
      .max(40, "Hasta 40 caracteres."),
    status: z.enum(["active", "inactive"], { message: "Elegí el estado." }).optional(),
    reason: reasonField,
  }),
  // Alta corta de un local: marca, zona y tipo. El nombre y el código los arma la base.
  placeNew: z.object({
    brand_id: choice("Elegí la marca."),
    zone: z
      .string({ message: "Escribí la zona o ubicación." })
      .trim()
      .min(1, "Escribí la zona o ubicación.")
      .max(80, "Hasta 80 caracteres."),
    site_type: z.enum(["restaurant", "central_kitchen", "production_unit"], {
      message: "Elegí el tipo.",
    }),
    reason: reasonField,
  }),
  // Precios (ADR-0029): los mismos controles que hace costing.propose_price.
  priceProposal: z
    .object({
      product_id: choice("Elegí el producto."),
      place: choice("Elegí para quién vale."),
      valid_from: validDate,
      package_price: priceField,
      discount_amount: z
        .string()
        .trim()
        .refine(
          (v) => v === "" || isMoney(parseMoney(v)),
          "Escribí el descuento, por ejemplo 1.500.",
        )
        .optional(),
      document_type: z.enum(["invoice", "no_invoice"], { message: "Elegí el comprobante." }),
      vat_rate: z.string().trim().optional(),
      price_includes_vat: z.union([z.boolean(), z.string()]).optional(),
      supplier_id: z.string().max(60).optional(),
      source: z.enum(["manual", "test_value"], { message: "Elegí el origen." }),
      notes: z.string().trim().max(1000, "Hasta 1.000 caracteres.").optional(),
      reason: reasonField,
    })
    .superRefine((v, ctx) => {
      if (
        v.document_type === "invoice" &&
        !["0", "2.5", "5", "10.5", "21", "27"].includes(v.vat_rate ?? "")
      )
        ctx.addIssue({ code: "custom", path: ["vat_rate"], message: "Elegí la alícuota de IVA." });
      const price = parseMoney(v.package_price) ?? 0;
      const discount = parseMoney(v.discount_amount || "0") ?? 0;
      // Con un precio inválido ya hay un error en el precio: no se suma otro en el descuento.
      if (price > 0 && discount >= price)
        ctx.addIssue({
          code: "custom",
          path: ["discount_amount"],
          message: "El descuento tiene que ser menor que el precio.",
        });
    }),
  priceSettings: z.object({
    approval_variation_pct: percentField("15"),
    stale_days: days,
    lookback_days: days,
    reason: reasonField,
  }),
  // Aviso de rendimiento (ADR-0035): el desvío de un ensayo contra el estándar que dispara el aviso.
  yieldAlert: z.object({
    yield_alert_pct: percentField("10"),
    reason: reasonField,
  }),
  categoryStaleDays: z.object({
    stale_price_days: z
      .string()
      .trim()
      .regex(/^$|^[0-9]{1,3}$/, "Escribí los días, por ejemplo 30.")
      .refine((v) => v === "" || (Number(v) >= 1 && Number(v) <= 365), "De 1 a 365 días.")
      .optional(),
    reason: reasonField,
  }),
  // Facturas (ADR-0058): el alta y las notas, con el mismo esquema que valida la acción.
  invoiceNew: newInvoiceSchema,
  invoiceNote: noteSchema,
  invoiceReason: z.object({ reason: reasonField }),
  // Correos de salida (ADR-0086): el alta pide la contraseña de aplicación; al editar, vacía deja la anterior.
  mailAccountNew: mailAccountSchema(true),
  mailAccountEdit: mailAccountSchema(false),
  mailAccountArchive: z.object({ reason: reasonField }),
  restaurantMailAccount: z.object({ reason: reasonField }),
} as const;

export type FormSchemaName = keyof typeof schemas;

// Las listas del editor de recetas (líneas y pasos): no son un formulario plano, así que se validan
// con estos esquemas en el navegador y otra vez en la acción de servidor (ADR-0016).
export const recipeLinesSchema = z
  .array(
    z
      .object({
        // Una materia prima o una preparación (subreceta), nunca las dos (ADR-0025).
        ingredient_id: z.string().uuid("Elegí la materia prima.").nullable(),
        sub_recipe_id: z.string().uuid("Elegí la preparación.").nullable(),
        ingredient: z.string().max(200),
        quantity: positiveNumber,
        unit: z.enum(LINE_UNIT_CODES, { message: "Elegí la unidad." }),
        basis: z.enum(["purchase", "clean", "cooked", "finished"]),
        // El perfil de merma de una línea limpia o cocida: la ficha lo conserva al guardar (ADR-0042).
        yield_profile_id: z.string().uuid().nullable().optional(),
        no_scale: z.boolean(),
        notes: z.string().trim().max(500, "Hasta 500 caracteres."),
        // Medida práctica (ADR-0064): vacía, sin medida. measure_count vacío = la calcula la base.
        measure_id: z.string().uuid("Elegí la medida práctica.").nullable().optional(),
        measure_count: z
          .string()
          .trim()
          .refine(
            (v) => v === "" || ((parseAmount(v) ?? 0) > 0 && (parseAmount(v) ?? 0) < 1_000_000),
            {
              message: "Escribí cuántas medidas van: un número mayor que cero.",
            },
          )
          .optional(),
      })
      .refine((l) => (l.ingredient_id === null) !== (l.sub_recipe_id === null), {
        message: "Elegí una materia prima o una preparación.",
        path: ["ingredient_id"],
      })
      .refine((l) => (l.sub_recipe_id !== null) === (l.basis === "finished"), {
        message: "Una preparación va en cantidad terminada; una materia prima, no.",
        path: ["basis"],
      }),
  )
  .max(200, "Hasta 200 componentes.");

export const recipeStepsSchema = z
  .array(
    z
      .object({
        kind: z.enum([
          "preparation",
          "cooking",
          "resting",
          "fermentation",
          "cooling",
          "regeneration",
          "plating",
          "other",
        ]),
        instructions: z
          .string()
          .trim()
          .min(1, "Escribí qué se hace en el paso.")
          .max(2000, "Hasta 2.000 caracteres."),
        active_minutes: z
          .string()
          .trim()
          .regex(/^[0-9]{1,5}$/, "Minutos: un número entero, por ejemplo 15."),
        passive_minutes: z
          .string()
          .trim()
          .regex(/^[0-9]{1,5}$/, "Minutos: un número entero, por ejemplo 15."),
        equipment: z.string().trim().max(120, "Hasta 120 caracteres."),
        // El equipo de la lista; vacío si el texto no está en la lista.
        equipment_id: z
          .union([z.literal(""), z.string().uuid("Elegí el equipo de la lista.")])
          .optional(),
        equipment_capacity: z
          .string()
          .trim()
          .refine((v) => v === "" || (parseAmount(v) ?? 0) >= 0.000001, {
            message: "Escribí un número mayor que cero, como 5 o 2,5.",
          }),
        equipment_capacity_unit: z.string().max(20),
        // Punto crítico del paso (ADR-0065). Siempre viaja: guardar los pasos los reemplaza enteros.
        control_point: z.string().trim().max(500, "Punto crítico: hasta 500 caracteres."),
        depends_on: z.array(z.number().int().min(1).max(100)).max(99),
      })
      .refine((s) => s.equipment_capacity === "" || s.equipment !== "", {
        message: "Para cargar la capacidad, elegí el equipo.",
        path: ["equipment"],
      }),
  )
  .max(100, "Hasta 100 pasos.");

// Ficha única de receta (ADR-0042): los datos de la receta y de la versión que se editan en la ficha. Cada bloque
// es opcional: solo viaja lo que cambió. En un plato se carga el peso de la porción (las porciones las calcula la
// base); en una preparación, el peso neto con su unidad.
const sheetText = (max: number, message: string) => z.string().trim().max(max, message).optional();
export const recipeSheetDataSchema = z.object({
  name: catalogName,
  short_name: sheetText(40, "Hasta 40 caracteres."),
  category_id: z.string().max(60).optional(),
  // De las listas del grupo (ADR-0064). Sin la clave, queda lo que tenía (también un texto fuera de la lista).
  sector_id: z.union([z.literal(""), z.string().uuid("Elegí el sector de la lista.")]).optional(),
  station_id: z.union([z.literal(""), z.string().uuid("Elegí la partida de la lista.")]).optional(),
});
export const recipeSheetDraftSchema = z.object({
  yield_quantity: z
    .string()
    .trim()
    .refine((v) => v === "" || (parseAmount(v) ?? 0) > 0, {
      message: "Escribí un número mayor que cero, como 5 o 2,5.",
    })
    .optional(),
  yield_unit: z.union([z.enum(LINE_UNIT_CODES), z.literal("")]).optional(),
  portion_grams: z
    .string()
    .trim()
    .regex(/^$|^[0-9]{1,6}([.,][0-9]{1,2})?$/, "Escribí el peso en gramos, por ejemplo 350.")
    .refine(
      (v) => v === "" || (parseAmount(v) ?? 0) > 0,
      "El peso de la porción tiene que ser mayor que cero.",
    )
    .optional(),
  description: sheetText(2000, "Hasta 2.000 caracteres."),
  storage_notes: sheetText(2000, "Hasta 2.000 caracteres."),
  presentation_notes: sheetText(2000, "Hasta 2.000 caracteres."),
  change_summary: sheetText(1000, "Hasta 1.000 caracteres."),
  // Seguridad en cocina (mejora M10): sin vida útil no se imprime la etiqueta del lote.
  shelf_life_hours: z
    .string()
    .trim()
    .refine(
      (v) => v === "" || (/^[0-9]{1,4}$/.test(v) && Number(v) >= 1 && Number(v) <= 8760),
      "La vida útil va en horas enteras, de 1 a 8760 (un año).",
    )
    .optional(),
  food_safety_category: z.union([z.enum(FOOD_CATEGORY_CODES), z.literal("")]).optional(),
});

// Ficha única de materia prima (ADR-0043): lo que se guarda en lote. Cada bloque es opcional (solo viaja lo que
// cambió); la base vuelve a controlar todo y decide los permisos.
const SHEET_SOURCES = [
  "manual",
  "excel_import",
  "measured",
  "supplier",
  "calculated",
  "estimated",
  "verified",
] as const;
export const ingredientSheetSchema = z.object({
  ingredientId: z.string().uuid(),
  expectedStamp: z.string().min(1, "Recargá la página."),
  reason: reasonField,
  data: z
    .object({
      name: catalogName,
      category_id: z.string().uuid("Elegí el rubro."),
      recipe_unit: z
        .string()
        .trim()
        .regex(/^[a-z_]{1,20}$/, "Elegí en qué se usa en las recetas."),
      // Vacía: sin unidad de compra.
      purchase_unit: z.union([
        z
          .string()
          .trim()
          .regex(/^[a-z_]{1,20}$/),
        z.literal(""),
      ]),
      notes: z.string().trim().max(1000, "Las observaciones tienen hasta 1.000 caracteres."),
    })
    .partial()
    .nullable(),
  aliases: z
    .array(z.string().trim().min(1).max(80, "Cada nombre tiene hasta 80 caracteres."))
    .max(30, "Hasta 30 nombres.")
    .nullable(),
  requiresThawing: z.boolean().nullable(),
  conversions: z
    .array(
      z.discriminatedUnion("removed", [
        z.object({ removed: z.literal(true), kind: z.enum(["density", "unit_weight"]) }),
        z.object({
          removed: z.literal(false),
          kind: z.enum(["density", "unit_weight"]),
          factor: positiveNumber,
          source: z.enum(SHEET_SOURCES, { message: "Elegí de dónde sale la conversión." }),
          measured_on: z
            .string({ message: "Elegí la fecha de la medición." })
            .regex(/^\d{4}-\d{2}-\d{2}$/, "Elegí la fecha de la medición."),
          measured_by: z.string().trim().max(120, "Quién lo midió tiene hasta 120 caracteres."),
        }),
      ]),
    )
    .max(2)
    .nullable(),
  allergens: z
    .array(
      z
        .object({
          allergen_id: z.string().uuid(),
          status: z.enum(["contains", "may_contain", "free_verified"]).nullable(),
          source: z.enum(SHEET_SOURCES).nullable(),
        })
        // Un estado sin su fuente no se acepta: nunca se supone (la base también lo controla).
        .refine((a) => a.status === null || a.source !== null, {
          message: "Elegí de dónde sale el dato del alérgeno.",
        }),
    )
    .max(100)
    .nullable(),
});

// Ficha de proveedor (ADR-0050): lo que se guarda en lote. Cada bloque es opcional (solo viaja lo que cambió); la base
// vuelve a controlar todo y decide los permisos (purchasing.save_supplier_sheet).
const shortText = (max: number) => z.string().trim().max(max, `Hasta ${max} caracteres.`);
const phoneField = z
  .string()
  .trim()
  .regex(
    /^$|^[0-9 +()-]{6,30}$/,
    "El teléfono va con números, espacios, +, guiones o paréntesis (de 6 a 30).",
  )
  // Con el +54 al guardar (P3 de Soy).
  .transform(formatArPhone);
const emailField = z
  .string()
  .trim()
  .max(320, "El correo es demasiado largo.")
  .refine((v) => v === "" || z.string().email().safeParse(v).success, "Revisá el correo.");
const dayList = z
  .array(
    z
      .number()
      .int()
      .min(1, "Los días van de lunes a domingo.")
      .max(7, "Los días van de lunes a domingo."),
  )
  .max(7)
  .refine((d) => new Set(d).size === d.length, "Los días van sin repetir.");
const timeField = z
  .string()
  .regex(/^$|^([01][0-9]|2[0-3]):[0-5][0-9]$/, "Escribí la hora, por ejemplo 08:30.");
const CHANNELS = ["whatsapp", "email", "supplier_portal"] as const;
const BILLING_MODES = [
  "a",
  "b",
  "c",
  "invoice_remito",
  "remito_then_invoice",
  "non_fiscal",
  "handwritten_note",
] as const;
const PAYMENT_METHODS = ["cash", "transfer", "check", "echeq", "card", "electronic_code"] as const;

// El dato que corresponde a cada canal (la misma regla que purchasing.valid_channel_target).
export function validChannelTarget(channel: string, target: string): boolean {
  const t = target.trim();
  if (channel === "whatsapp") return /^\+?[0-9 ()-]{6,30}$/.test(t);
  if (channel === "email") return t.length <= 320 && z.string().email().safeParse(t).success;
  if (channel === "supplier_portal") return /^https:\/\/\S{3,250}$/.test(t);
  return false;
}

export const supplierSheetSchema = z.object({
  supplierId: z.string().uuid(),
  expectedStamp: z.string().min(1, "Recargá la página."),
  reason: reasonField,
  changes: z
    .object({
      supplier: z
        .object({
          name: catalogName,
          trade_name: shortText(120),
          tax_id: cuitField,
          vat_condition: z.enum(["registered", "monotax", "exempt", ""]),
          address: shortText(200),
          city: shortText(120),
          phone: phoneField,
          whatsapp: phoneField,
          email: emailField,
          sales_contact: shortText(120),
          admin_contact: shortText(120),
          notes: shortText(1000),
        })
        .partial()
        .optional(),
      terms: z
        .object({
          order_days: dayList,
          delivery_days: dayList,
          receiving_from: timeField,
          receiving_to: timeField,
          po_channel: z.enum([...CHANNELS, ""]),
          po_channel_target: shortText(320),
          billing_modes: z.array(z.enum(BILLING_MODES)).max(7),
          price_list_frequency: z.enum(["weekly", "biweekly", "monthly", ""]),
          requires_po_approval: z.boolean(),
        })
        .partial()
        .refine(
          (t) =>
            t.receiving_from === undefined && t.receiving_to === undefined
              ? true
              : (t.receiving_from ?? "") === "" && (t.receiving_to ?? "") === ""
                ? true
                : !!t.receiving_from && !!t.receiving_to && t.receiving_from < t.receiving_to,
          {
            message:
              "El horario de recepción va con «desde» y «hasta», y «desde» es antes que «hasta».",
            path: ["receiving_from"],
          },
        )
        .refine(
          (t) =>
            t.po_channel === undefined || t.po_channel === ""
              ? true
              : validChannelTarget(t.po_channel, t.po_channel_target ?? ""),
          {
            message:
              "El dato no corresponde al canal: un teléfono para WhatsApp, un correo para mail o una dirección https:// para el portal.",
            path: ["po_channel_target"],
          },
        )
        .optional(),
      payment_terms: z
        .object({
          payment_terms: z.enum(["cash", "cash_on_delivery", "same_day_transfer", "account"], {
            message: "Elegí la condición de pago.",
          }),
          payment_days: z
            .string()
            .trim()
            .regex(/^[0-9]{1,3}$/, "Escribí los días, por ejemplo 30."),
          minimum_order_amount: z
            .string()
            .trim()
            .regex(
              /^$|^[0-9]{1,12}([.][0-9]{1,2})?$/,
              "Escribí el pedido mínimo en pesos, por ejemplo 150000.",
            ),
        })
        .refine(
          (p) =>
            p.payment_terms === "account"
              ? Number(p.payment_days) >= 1 && Number(p.payment_days) <= 180
              : Number(p.payment_days) === 0,
          { message: "En cuenta corriente, los días van de 1 a 180.", path: ["payment_days"] },
        )
        .optional(),
      accounts: z
        .array(
          z.union([
            z.object({ id: z.string().uuid(), remove: z.literal(true) }),
            z
              .object({
                id: z.string().uuid().optional(),
                method: z.enum(PAYMENT_METHODS, { message: "Elegí el medio de pago." }),
                cbu: z
                  .string()
                  .trim()
                  .regex(/^$|^[0-9]{22}$/, "El CBU tiene 22 números."),
                alias: z
                  .string()
                  .trim()
                  .regex(
                    /^$|^[A-Za-z0-9.-]{6,20}$/,
                    "El alias va de 6 a 20 caracteres: letras, números, puntos o guiones.",
                  ),
                bank: shortText(80),
                holder_name: shortText(120),
                holder_tax_id: cuitField,
                electronic_code: z
                  .string()
                  .trim()
                  .regex(
                    /^$|^[0-9A-Za-z-]{4,40}$/,
                    "El código va de 4 a 40 letras, números o guiones.",
                  ),
                is_active: z.boolean(),
              })
              .refine((a) => a.method !== "transfer" || a.cbu !== "" || a.alias !== "", {
                message: "La transferencia necesita CBU o alias.",
                path: ["cbu"],
              })
              .refine((a) => a.method !== "electronic_code" || a.electronic_code !== "", {
                message: "El pago electrónico necesita su código.",
                path: ["electronic_code"],
              }),
          ]),
        )
        .max(20)
        .optional(),
      categories: z.array(z.string().uuid()).max(60).optional(),
      customer_numbers: z
        .array(
          z.object({
            restaurant_id: z.string().uuid(),
            customer_number: z
              .string()
              .trim()
              .min(1)
              .max(30, "El número de cliente va hasta 30 caracteres."),
          }),
        )
        .max(200)
        .optional(),
    })
    .refine((c) => Object.keys(c).length > 0, { message: "No hay cambios para guardar." }),
});
export type SupplierSheetInput = z.infer<typeof supplierSheetSchema>;

// Ficha del local en una pantalla (ADR-0061): lo que cambió, con los mismos formatos que exige la base.
const isoDateOrEmpty = z
  .string()
  .trim()
  .regex(/^$|^\d{4}-\d{2}-\d{2}$/, "Elegí la fecha.")
  .refine((v) => {
    if (v === "") return true;
    const d = new Date(`${v}T12:00:00Z`);
    return !Number.isNaN(d.getTime()) && d.toISOString().slice(0, 10) === v;
  }, "Esa fecha no existe.");
const postalCode = z
  .string()
  .trim()
  .toUpperCase()
  .regex(/^$|^[A-Z]?[0-9]{4}([A-Z]{3})?$/, "El código postal tiene 4 cifras o el CPA (B1713ABC).");
const provinceCode = z.string().regex(/^$|^[0-9]{2}$/, "Elegí la provincia.");
const coordinate = z
  .string()
  .regex(/^$|^-?[0-9]{1,3}(\.[0-9]{1,6})?$/, "La ubicación no es válida.");

export const placeSheetSchema = z.object({
  placeId: z.string().uuid(),
  expectedStamp: z.string().min(1, "Recargá la página."),
  reason: reasonField,
  changes: z
    .object({
      restaurant: z
        .object({
          zone: z
            .string()
            .trim()
            .min(1, "La zona no puede quedar vacía.")
            .max(80, "Hasta 80 caracteres."),
          opened_on: isoDateOrEmpty,
          address: shortText(200),
          locality: shortText(120),
          province: provinceCode,
          postal_code: postalCode,
          phone: phoneField,
          latitude: coordinate,
          longitude: coordinate,
          geo_status: z.enum(["found", "not_found", ""]),
          geo_label: shortText(300),
          site_type: z.enum(["restaurant", "central_kitchen", "production_unit"]),
          state: z.enum(["opening", "open"]),
        })
        .partial()
        .optional(),
      legal_entity: z
        .object({
          legal_entity_id: z.string().uuid("Elegí la razón social."),
          valid_from: isoDateOrEmpty.optional(),
        })
        .optional(),
      areas: z
        .array(
          z.union([
            z.object({
              id: z.string().uuid(),
              name: z.string().trim().min(1, "El área necesita un nombre.").max(120).optional(),
              remove: z.boolean().optional(),
            }),
            z.object({ name: z.string().trim().min(1, "El área necesita un nombre.").max(120) }),
          ]),
        )
        .max(30, "Hasta 30 áreas.")
        .optional(),
    })
    .refine((c) => Object.keys(c).length > 0, "No hay cambios para guardar."),
});

// Ficha de la persona en una pantalla (ADR-0062): datos, roles que se dan (rol y lugar) y roles que se quitan.
export const userSheetSchema = z.object({
  userId: z.string().uuid(),
  expectedStamp: z.string().min(1, "Recargá la página."),
  reason: reasonField,
  changes: z
    .object({
      profile: z
        .object({
          first_name: z
            .string()
            .trim()
            .min(1, "Escribí el nombre.")
            .max(80, "Hasta 80 caracteres."),
          last_name: z
            .string()
            .trim()
            .min(1, "Escribí el apellido.")
            .max(80, "Hasta 80 caracteres."),
          job_title: shortText(80),
          area_id: z.union([z.literal(""), z.string().uuid("Elegí un área de la lista.")]),
        })
        .partial()
        .optional(),
      roles_add: z
        .array(
          z.object({
            role_code: z.string().regex(/^[a-z_]{1,60}$/, "Elegí un rol de la lista."),
            place: z.string().min(1, "Elegí el lugar."),
            // Hasta una fecha (ADR-0084); vacío, para siempre. Los topes (hoy a 2 años) los controla la base.
            valid_until: z
              .union([
                z.literal(""),
                z.string().regex(/^\d{4}-\d{2}-\d{2}$/, "La fecha va como dd/mm/aaaa."),
              ])
              .default(""),
          }),
        )
        .max(20, "Hasta 20 roles.")
        .optional(),
      roles_remove: z.array(z.string().uuid()).max(20, "Hasta 20 roles.").optional(),
    })
    .refine((c) => Object.keys(c).length > 0, "No hay cambios para guardar."),
});

// Ficha de la razón social (ADR-0061): los datos de la constancia de ARCA y sus actividades.
export const legalEntitySheetSchema = z.object({
  legalEntityId: z.string().uuid(),
  expectedStamp: z.string().min(1, "Recargá la página."),
  reason: reasonField,
  changes: z
    .object({
      entity: z
        .object({
          name: z.string().trim().min(1, "La razón social no puede quedar vacía.").max(200),
          tax_id: cuitField.refine((v) => v !== "", "El CUIT no puede quedar vacío."),
          vat_condition: z.enum(["registered", "monotax", "exempt"]),
          legal_form: z.enum(["srl", "sa", "sas", "person", ""]),
          activity_start: isoDateOrEmpty,
          trade_name: shortText(200),
          fiscal_street: shortText(200),
          fiscal_locality: shortText(120),
          fiscal_postal_code: postalCode,
          fiscal_province: provinceCode,
          electronic_domicile: emailField,
          income_tax: z.enum(["registered", "exempt", "not_subject", ""]),
          gross_income_regime: z.enum(["multilateral", "local", "exempt", ""]),
          gross_income_number: z
            .string()
            .trim()
            .regex(/^$|^[0-9][0-9./-]{3,19}$/, "Números, puntos, barras o guiones."),
          gross_income_province: provinceCode,
          is_employer: z.boolean(),
          is_withholding_agent: z.boolean(),
          is_perception_agent: z.boolean(),
        })
        .partial()
        .optional(),
      activities: z
        .array(
          z.object({
            id: z.string().uuid().optional(),
            code: z
              .string()
              .trim()
              .regex(/^[0-9]{6}$/, "El código de la actividad tiene 6 cifras.")
              .optional(),
            description: z
              .string()
              .trim()
              .min(1, "Escribí la descripción de la actividad.")
              .max(200)
              .optional(),
            is_primary: z.boolean().optional(),
            remove: z.boolean().optional(),
          }),
        )
        .max(30, "Hasta 30 actividades.")
        .optional(),
    })
    .refine((c) => Object.keys(c).length > 0, "No hay cambios para guardar."),
});

// Los errores de un esquema, uno por campo (el primero), para mostrarlos debajo de cada campo.
export function fieldErrors(error: z.ZodError): Record<string, string> {
  const out: Record<string, string> = {};
  for (const issue of error.issues) {
    const key = issue.path.join(".");
    if (key && !(key in out)) out[key] = issue.message;
  }
  return out;
}

// Los campos de un formulario como objeto (sin archivos), para validarlos con un esquema.
export function formValues(formData: FormData): Record<string, string> {
  const out: Record<string, string> = {};
  formData.forEach((value, key) => {
    if (typeof value === "string") out[key] = value;
  });
  return out;
}
