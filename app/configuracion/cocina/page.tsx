import Link from "next/link";
import { Suspense } from "react";

import { AppShell, Loading } from "@/components/app-shell";
import { ThresholdsEditor } from "@/components/kitchen/thresholds-editor";
import { PanelTabs } from "@/components/panel-tabs";
import { PlacePrompt } from "@/components/place-prompt";
import { EmptyState } from "@/components/ui/states";
import { requireMenu } from "@/lib/auth/session";
import { first, getActiveRestaurantId, uuidOrUndefined } from "@/lib/data";
import { getKitchenPlaces, getThresholds } from "@/lib/kitchen-data";

// Panel de control → Cocina: temperaturas (ADR-0100): ¿con qué temperaturas se controla este local? Cambia quien tiene
// production.manage_settings (el Chef y el Director de Marca); lee quien ve la cocina.
export default function CocinaConfiguracionPage({
  searchParams,
}: PageProps<"/configuracion/cocina">) {
  return (
    <AppShell title="Temperaturas" heading="¿Con qué temperaturas se controla?" fill>
      <Suspense fallback={null}>
        <PanelTabs current="cocina" />
      </Suspense>
      <Suspense fallback={<Loading kind="sheet" />}>
        <Settings searchParams={searchParams} />
      </Suspense>
    </AppShell>
  );
}

async function Settings({
  searchParams,
}: {
  searchParams: PageProps<"/configuracion/cocina">["searchParams"];
}) {
  const session = await requireMenu("kitchen");
  const [query, places, active] = await Promise.all([
    searchParams,
    getKitchenPlaces(),
    getActiveRestaurantId(session.user_id),
  ]);
  const wanted = uuidOrUndefined(first(query.local)) ?? active;
  const place = places.find((p) => p.id === wanted) ?? (places.length === 1 ? places[0] : null);
  if (places.length === 0)
    return (
      <EmptyState title="Todavía no ves la cocina de ningún local">
        Pedile acceso a quien administra tu local.
      </EmptyState>
    );
  if (!place) return <PlacePrompt title="Las temperaturas son de cada local." places={places} />;
  const thresholds = await getThresholds(place.id);
  return (
    <>
      <p className="text-sm text-ink-muted">
        {place.name} · valores a validar por un bromatólogo
        {place.canEdit ? (
          <>
            {" · "}
            <Link
              href={`/configuracion/locales/${place.id}`}
              className="hidden font-medium text-primary underline-offset-4 hover:underline desk:inline"
            >
              Partidas, turnos y tablets: en la ficha del local
            </Link>
          </>
        ) : (
          " · solo lectura"
        )}
      </p>
      <ThresholdsEditor restaurantId={place.id} thresholds={thresholds} canEdit={place.canEdit} />
    </>
  );
}
