import Link from "next/link";
import { Suspense } from "react";

import { AppShell, Loading } from "@/components/app-shell";
import { BackLink } from "@/components/back-link";
import { NewMenuForm } from "@/components/menu/new-menu-form";
import { Notice } from "@/components/ui/notice";
import { requireMenu } from "@/lib/auth/session";
import { first } from "@/lib/data";
import { menuPlaceOf } from "@/lib/menu-place";
import { getMenusOverview } from "@/lib/menus-data";

// Alta de una carta sin JavaScript (con JavaScript se abre en el modal de la pestaña Cartas, CreateModal).
export default function NuevaCartaPage({
  searchParams,
}: PageProps<"/precios-y-carta/cartas/nueva">) {
  return (
    <AppShell
      title="Nueva carta"
      back={
        <BackLink href="/precios-y-carta/cartas" label="Volver a Cartas">
          Cartas
        </BackLink>
      }
    >
      <Suspense fallback={<Loading kind="sheet" />}>
        <NewMenu searchParams={searchParams} />
      </Suspense>
    </AppShell>
  );
}

async function NewMenu({
  searchParams,
}: {
  searchParams: PageProps<"/precios-y-carta/cartas/nueva">["searchParams"];
}) {
  await requireMenu("menuManage");
  const raw = await searchParams;
  const { place } = await menuPlaceOf(first(raw.local));
  const overview = await getMenusOverview(place?.id);
  if (!overview || overview.brands.length === 0)
    return <Notice status="info">No armás cartas en ninguna marca.</Notice>;
  if (overview.periods.length === 0 || overview.channels.length === 0)
    return (
      <Notice status="info">
        {`Para armar una carta falta ${overview.periods.length === 0 ? "un horario de carta activo" : "un canal de venta"}: `}
        <Link
          href="/precios-y-carta/configuracion"
          className="font-medium text-info-ink underline underline-offset-4"
        >
          agregalo en Configuración
        </Link>
        .
      </Notice>
    );
  return (
    <div className="max-w-xl">
      <NewMenuForm
        brands={overview.brands}
        channels={overview.channels}
        periods={overview.periods}
        restaurantId={place?.id}
      />
    </div>
  );
}
