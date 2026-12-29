// Errores del navegador (ADR-0104). Sin grabación de sesiones ni medición de rendimiento.
import * as Sentry from "@sentry/nextjs";

import { sentryDsn, sentryOptions } from "@/lib/error-reporting";

if (sentryDsn) Sentry.init(sentryOptions);
