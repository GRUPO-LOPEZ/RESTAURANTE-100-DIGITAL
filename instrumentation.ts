// Errores del servidor (ADR-0104). Corre una vez al arrancar cada instancia de Next.
import * as Sentry from "@sentry/nextjs";

import { sentryDsn, sentryOptions } from "@/lib/error-reporting";

export function register() {
  if (sentryDsn) Sentry.init(sentryOptions);
}

export const onRequestError = Sentry.captureRequestError;
