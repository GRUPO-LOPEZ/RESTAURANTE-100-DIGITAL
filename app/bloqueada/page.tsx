import type { Metadata } from "next";
import { cookies } from "next/headers";
import { redirect } from "next/navigation";
import { Suspense } from "react";
import { Lock } from "lucide-react";

import { UnlockForm } from "@/app/bloqueada/unlock-form";
import { signOut } from "@/app/ingresar/actions";
import { Loading } from "@/components/app-shell";
import { Button } from "@/components/ui/button";
import { Card, CardDescription, CardTitle } from "@/components/ui/card";
import { LOCK_COOKIE, safeReturn } from "@/lib/auth/idle";
import { displayName, getMySession } from "@/lib/auth/session";

export const metadata: Metadata = { title: "Sesión bloqueada · Grupo LF" };

// Pantalla bloqueada (ADR-0084): a las 8 horas sin uso. La sesión sigue; se desbloquea con la contraseña, sin el
// código. «Salir» la cierra del todo y la próxima vez pide los dos.
export default function BloqueadaPage({ searchParams }: PageProps<"/bloqueada">) {
  return (
    <main className="mx-auto flex w-full max-w-md flex-1 flex-col justify-center gap-6 px-4 py-10">
      <div className="flex flex-col gap-1">
        <p className="text-base font-semibold text-ink">Grupo LF</p>
        <h1 className="flex items-center gap-2 text-2xl font-semibold text-ink">
          <Lock aria-hidden="true" className="size-6" />
          Sesión bloqueada
        </h1>
      </div>
      <Suspense fallback={<Loading />}>
        <Locked searchParams={searchParams} />
      </Suspense>
    </main>
  );
}

async function Locked({ searchParams }: { searchParams: PageProps<"/bloqueada">["searchParams"] }) {
  const [session, store, params] = await Promise.all([getMySession(), cookies(), searchParams]);
  if (!session.signed_in || session.session_active === false) redirect("/ingresar");
  const back = safeReturn(params.volver);
  // Sin bloqueo puesto, no hay nada que desbloquear.
  if (store.get(LOCK_COOKIE)?.value !== "1") redirect(back);
  return (
    <Card className="flex flex-col gap-4">
      <div className="flex flex-col gap-1">
        <CardTitle>{displayName(session)}</CardTitle>
        <CardDescription>{session.email}</CardDescription>
      </div>
      <p className="text-base text-ink">
        Tu sesión se bloqueó después de 8 horas sin uso. Poné tu contraseña para seguir.
      </p>
      <UnlockForm back={back} />
      <form action={signOut}>
        <Button type="submit" variant="outline" size="wide">
          Salir
        </Button>
      </form>
    </Card>
  );
}
