import { Suspense } from "react";

import { ActionForm } from "@/components/action-form";
import { ActionModal } from "@/components/action-modal";
import { AppShell, Loading } from "@/components/app-shell";
import { MenuTabs } from "@/components/menu/menu-tabs";
import { PickPlace } from "@/components/menu/pick-place";
import { SettingsEditor } from "@/components/menu/settings-editor";
import { Badge } from "@/components/ui/badge";
import { FormInput } from "@/components/ui/form";
import { Notice } from "@/components/ui/notice";
import { EmptyState } from "@/components/ui/states";
import { createChannelAction } from "@/app/precios-y-carta/actions";
import { requireMenu } from "@/lib/auth/session";
import { first } from "@/lib/data";
import { getMenuGroupId, getMenuSettings } from "@/lib/menu-data";
import { menuPlaceOf } from "@/lib/menu-place";

// Precios y Carta, pestaña Configuración (Fase 4, ADR-0075): ¿con qué reglas se mide cada plato? Políticas por rubro,
// redondeo, platos emblema y canales del local. Las casillas amarillas las completa Soy (mejora 6). Edita quien tiene
// menu.manage_policies; lee quien ve márgenes.
const PATH = "/precios-y-carta/configuracion";

export default function ConfiguracionPage({
  searchParams,
}: PageProps<"/precios-y-carta/configuracion">) {
  return (
    <AppShell
      title="Configuración"
      heading="¿Con qué reglas se mide cada plato?"
      fill
      meta={<Badge status="warn">Las casillas amarillas las completa Soy</Badge>}
      actions={
        <Suspense fallback={null}>
          <Actions />
        </Suspense>
      }
    >
      <Suspense fallback={null}>
        <SettingsTabs searchParams={searchParams} />
      </Suspense>
      <Suspense fallback={<Loading />}>
        <Settings searchParams={searchParams} />
      </Suspense>
    </AppShell>
  );
}

async function SettingsTabs({
  searchParams,
}: {
  searchParams: PageProps<"/precios-y-carta/configuracion">["searchParams"];
}) {
  const raw = await searchParams;
  return <MenuTabs current="configuracion" local={first(raw.local)} />;
}

// «+ Agregar canal» (criterio 9: los canales salen de una lista del catálogo, con «+ Agregar»).
async function Actions() {
  const groupId = await getMenuGroupId();
  if (!groupId) return null;
  const settings = await getMenuSettings(groupId);
  if (!settings?.can_edit) return null;
  return (
    <ActionModal
      label="Agregar canal"
      title="Canal de venta nuevo"
      description="Por ejemplo, Take away, Delivery propio o Rappi. Después, en cada local, se marca si lo usa y sus costos."
    >
      <ActionForm action={createChannelAction} submitLabel="Agregar canal">
        <input type="hidden" name="groupId" value={groupId} />
        <FormInput id="canal-nombre" name="name" label="Nombre del canal" required maxLength={60} />
      </ActionForm>
    </ActionModal>
  );
}

async function Settings({
  searchParams,
}: {
  searchParams: PageProps<"/precios-y-carta/configuracion">["searchParams"];
}) {
  await requireMenu("menuMargins");
  const raw = await searchParams;
  const groupId = await getMenuGroupId();
  if (!groupId)
    return (
      <EmptyState title="No ves la configuración de la carta">
        Pedile acceso a Dirección.
      </EmptyState>
    );
  const { places, place } = await menuPlaceOf(first(raw.local));
  const settings = await getMenuSettings(groupId, place?.id);
  if (!settings)
    return (
      <EmptyState title="No ves la configuración de la carta">
        Pedile acceso a Dirección.
      </EmptyState>
    );
  // En el celular, de consulta (ADR-0036): la configuración se carga en la computadora.
  return (
    <>
      <Notice status="info" className="desk:hidden">
        La configuración se carga en la computadora.
      </Notice>
      <div className="hidden desk:contents">
        <SettingsEditor
          settings={settings}
          restaurantId={place?.id ?? null}
          placeName={place?.name ?? null}
          pickPlace={
            place ? undefined : (
              <PickPlace places={places} path={PATH} question="¿De qué local son los canales?" />
            )
          }
        />
      </div>
    </>
  );
}
