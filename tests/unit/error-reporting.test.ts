import type { ErrorEvent } from "@sentry/nextjs";
import { describe, expect, it } from "vitest";

import { redact, scrubEvent, sentryOptions } from "@/lib/error-reporting";

describe("aviso de errores: sin datos personales (ADR-0104)", () => {
  it("quita correos, tokens, claves, CUIT y lo que cita la base", () => {
    const text = redact(
      "ana@ejemplo.com eyJhbGci.eyJzdWIi.firma_1 sk-ant-abc123456789 20-12345678-9 Key (name)=(Ana Pérez)",
    );
    expect(text).toBe("[correo] [token] [clave] [número] Key (name)=([dato])");
  });

  it("del pedido deja la pantalla y el método; del usuario, solo el id", () => {
    const event = scrubEvent({
      type: undefined,
      request: {
        url: "https://x.test/recetas?q=secreto#a",
        method: "POST",
        cookies: { sb: "x" },
        headers: { authorization: "x" },
        data: { password: "x" },
        query_string: "q=secreto",
      },
      user: { id: "u1", email: "ana@ejemplo.com", ip_address: "1.2.3.4" },
      breadcrumbs: [{ message: "x" }],
      extra: { form: "x" },
      exception: {
        values: [
          {
            value: "de ana@ejemplo.com",
            stacktrace: {
              frames: [{ lineno: 3, vars: { a: 1 }, context_line: "x", pre_context: ["x"] }],
            },
          },
        ],
      },
    } as ErrorEvent);
    expect(event.request).toEqual({ method: "POST", url: "https://x.test/recetas" });
    expect(event.user).toEqual({ id: "u1" });
    expect(event.breadcrumbs).toBeUndefined();
    expect(event.extra).toBeUndefined();
    expect(event.exception?.values?.[0]).toEqual({
      value: "de [correo]",
      stacktrace: { frames: [{ lineno: 3 }] },
    });
  });

  it("no junta cookies, encabezados, cuerpos ni variables, y no guarda rastro", () => {
    expect(sentryOptions.dataCollection).toMatchObject({
      userInfo: false,
      cookies: false,
      httpBodies: [],
      urlQueryParams: false,
      stackFrameVariables: false,
    });
    expect(sentryOptions.beforeBreadcrumb()).toBeNull();
    const names = [{ name: "BrowserTracing" }, { name: "BrowserSession" }, { name: "Dedupe" }];
    expect(sentryOptions.integrations(names)).toEqual([{ name: "Dedupe" }]);
  });
});
