// Aviso de errores con Sentry (ADR-0104). Acá está todo lo que decide qué sale del sistema: lo usan el
// servidor (instrumentation.ts) y el navegador (instrumentation-client.ts).
import type { ErrorEvent, ExhaustiveDataCollection } from "@sentry/nextjs";

// Sentry junta todo por defecto: se apaga cada categoría. `satisfies` hace fallar la compilación si una
// versión nueva suma una, para decidirla antes de que salga.
const dataCollection = {
  userInfo: false,
  cookies: false,
  httpHeaders: { request: false, response: false },
  httpBodies: [],
  urlQueryParams: false,
  graphQL: { document: false, variables: false },
  genAI: { inputs: false, outputs: false },
  mcp: { inputs: false, outputs: false },
  databaseQueryData: false,
  queues: false,
  stackFrameVariables: false,
  frameContextLines: 0,
} satisfies ExhaustiveDataCollection;

const SECRETS: [RegExp, string][] = [
  [/[\w.+-]+@[\w-]+(\.[\w-]+)+/g, "[correo]"],
  [/eyJ[\w-]+\.[\w-]+\.[\w-]+/g, "[token]"],
  [/\b(sk|sb_secret|sb_publishable)[-_][\w-]{8,}/g, "[clave]"],
  // Lo que PostgreSQL cita de una fila: «Key (cuit)=(…)» y «Failing row contains (…)».
  [/=\([^)]*\)/g, "=([dato])"],
  [/(Failing row contains )\(.*\)/g, "$1([dato])"],
  // CUIT, CBU, teléfonos.
  [/\b\d{2}-\d{8}-\d\b|\b\d{8,}\b/g, "[número]"],
];

export function redact(text: string): string {
  return SECRETS.reduce((out, [pattern, label]) => out.replace(pattern, label), text);
}

const withoutQuery = (url: string) => url.split(/[?#]/)[0] ?? "";

export function scrubEvent(event: ErrorEvent): ErrorEvent {
  if (event.request) {
    const { url, method } = event.request;
    event.request = { method, url: url ? withoutQuery(url) : undefined };
  }
  event.user = event.user?.id ? { id: event.user.id } : undefined;
  delete event.breadcrumbs;
  delete event.extra;
  delete event.server_name;
  if (event.message) event.message = redact(event.message);
  if (event.transaction) event.transaction = withoutQuery(event.transaction);
  for (const exception of event.exception?.values ?? []) {
    if (exception.value) exception.value = redact(exception.value);
    for (const frame of exception.stacktrace?.frames ?? []) {
      // Ni variables ni líneas de código: alcanza con el archivo y el número de línea.
      delete frame.vars;
      delete frame.pre_context;
      delete frame.context_line;
      delete frame.post_context;
    }
  }
  return event;
}

// Sin DSN (local y CI) no se inicia nada y no sale nada.
export const sentryDsn = process.env.NEXT_PUBLIC_SENTRY_DSN;

// Vienen prendidas y no van: medición de rendimiento y conteo de sesiones.
const OFF = ["BrowserTracing", "BrowserSession", "ProcessSession"];

export const sentryOptions = {
  integrations: <T extends { name: string }>(defaults: T[]) =>
    defaults.filter((integration) => !OFF.includes(integration.name)),
  dsn: sentryDsn,
  environment: process.env.NEXT_PUBLIC_VERCEL_ENV,
  dataCollection,
  beforeSend: scrubEvent,
  // Sin rastro de clics, pedidos ni mensajes de consola.
  beforeBreadcrumb: () => null,
};
