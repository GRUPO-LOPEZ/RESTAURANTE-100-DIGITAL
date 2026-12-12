import Link from "next/link";
import { Suspense } from "react";

import { AppShell, Loading } from "@/components/app-shell";
import { BackLink } from "@/components/back-link";
import { NewItemForm } from "@/components/menu/new-item-form";
import { PickPlace } from "@/components/menu/pick-place";
import { Notice } from "@/components/ui/notice";
import { getMySession, requireMenu } from "@/lib/auth/session";
import { resolveMenuPlace } from "@/lib/costs";
import { first } from "@/lib/data";
import { getNewItemCandidates, getPlaceInfo, proposeScope } from "@/lib/menu-data";

// Alta de un plato sin JavaScript (con JavaScript se abre en el modal de la pestaña Platos, CreateModal).
export default function NuevoPlatoPage({
  searchParams,
}: PageProps<"/precios-y-carta/platos/nuevo">) {
  return (
    <AppShell
      title="Nuevo plato en la carta"
      back={
        <BackLink href="/precios-y-carta/platos" label="Volver a Platos">
          Platos
        </BackLink>
      }
    >
      <Suspense fallback={<Loading kind="form" />}>
        <NewItem searchParams={searchParams} />
      </Suspense>
    </AppShell>
  );
}

async function NewItem({
  searchParams,
}: {
  searchParams: PageProps<"/precios-y-carta/platos/nuevo">["searchParams"];
}) {
  await requireMenu("menuManage");
  const raw = await searchParams;
  const session = await getMySession();
  const { places, place } = await resolveMenuPlace(session.user_id ?? undefined, first(raw.local));
  if (!place)
    return (
      <PickPlace
        places={places}
        path="/precios-y-carta/platos/nuevo"
        question="¿En qué local se va a vender?"
      />
    );
  const [candidates, info] = await Promise.all([
    getNewItemCandidates(place.id),
    getPlaceInfo(place.id),
  ]);
  const canPropose = info ? (await proposeScope(place.id, info.brandId)) !== null : false;
  if (candidates.length === 0)
    return (
      <Notice status="info">
        Todas las recetas de plato de {place.name} ya están en la carta. Creá una receta nueva
        primero:{" "}
        <Link href="/recetas" className="font-medium text-primary underline">
          ir a Recetas
        </Link>
        .
      </Notice>
    );
  return (
    <div className="max-w-xl">
      <NewItemForm restaurantId={place.id} candidates={candidates} canPropose={canPropose} />
    </div>
  );
}
