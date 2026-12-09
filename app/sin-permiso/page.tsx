import type { Metadata } from "next";
import Link from "next/link";
import { Suspense } from "react";
import { ShieldOff } from "lucide-react";

import { AppShell, Loading } from "@/components/app-shell";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { menuAccess } from "@/lib/auth/menu-access";
import { requireOperable } from "@/lib/auth/session";
import { createClient } from "@/lib/supabase/server";

export const metadata: Metadata = { title: "Sin permiso · Grupo LF" };

// Pantalla sin permiso (ADR-0084, pedido de Soy): dice qué pantalla es, qué permiso hace falta y a quién
// pedírselo. Sin botones de pedir ni enlaces: se pide de palabra. El menú sigue mostrando solo lo propio.
export default function SinPermisoPage({ searchParams }: PageProps<"/sin-permiso">) {
  return (
    <AppShell title="Sin permiso">
      <Suspense fallback={<Loading />}>
        <Message searchParams={searchParams} />
      </Suspense>
    </AppShell>
  );
}

async function Message({
  searchParams,
}: {
  searchParams: PageProps<"/sin-permiso">["searchParams"];
}) {
  await requireOperable();
  const { pantalla } = await searchParams;
  const access = menuAccess(typeof pantalla === "string" ? pantalla : undefined);
  let names: string[] = [];
  if (access) {
    const supabase = await createClient();
    const { data } = await supabase
      .schema("core")
      .from("permissions")
      .select("code, name")
      .in("code", access.permissions);
    const byCode = new Map((data ?? []).map((p) => [p.code, p.name]));
    names = access.permissions.map((code) => byCode.get(code) ?? code);
  }
  return (
    <Card className="flex max-w-xl flex-col gap-4">
      <div className="flex items-center gap-2">
        <ShieldOff aria-hidden="true" className="size-6 text-bad-ink" />
        <h2 className="text-xl font-semibold text-ink">
          {access ? (
            <>
              No tenés acceso a <strong>{access.screen}</strong>
            </>
          ) : (
            "No tenés acceso a esta pantalla"
          )}
        </h2>
      </div>
      {access ? (
        <p className="text-base text-ink">
          {names.length === 1 ? (
            <>
              Necesitás el permiso <strong>{names[0]}</strong>.
            </>
          ) : (
            <>
              Necesitás {access.all ? "estos permisos" : "alguno de estos permisos"}:{" "}
              {names.map((n, i) => (
                <span key={n}>
                  {i > 0 ? (i === names.length - 1 ? (access.all ? " y " : " o ") : ", ") : null}
                  <strong>{n}</strong>
                </span>
              ))}
              .
            </>
          )}{" "}
          Pedíselo a tu jefe.
        </p>
      ) : (
        <p className="text-base text-ink">Te falta un permiso. Pedíselo a tu jefe.</p>
      )}
      <div>
        <Button asChild variant="outline">
          <Link href="/">← Volver al Inicio</Link>
        </Button>
      </div>
    </Card>
  );
}
