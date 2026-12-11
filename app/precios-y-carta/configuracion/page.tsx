import { Suspense } from "react";

import { ActionForm } from "@/components/action-form";
import { ActionModal } from "@/components/action-modal";
import { AppShell, Loading } from "@/components/app-shell";
import { MenuTabs } from "@/components/menu/menu-tabs";
import { PickPlace } from "@/components/menu/pick-place";
import { SettingsEditor } from "@/components/menu/settings-editor";
import { Badge } from "@/components/ui/badge";
import { FormInput, FormTextarea } from "@/components/ui/form";
import { Notice } from "@/components/ui/notice";
import { EmptyState } from "@/components/ui/states";
import {
  addServicePeriodAction,
  createChannelAction,
  setServicePeriodActiveAction,
} from "@/app/precios-y-carta/actions";
import { ShortList } from "@/components/ui/short-list";
import { Tile } from "@/components/ui/tile";
import { canEditServicePeriods, getServicePeriods } from "@/lib/menus-data";
import { requireMenu } from "@/lib/auth/session";
import { first } from "@/lib/data";
import { getMenuGroupId, getMenuSettings } from "@/lib/menu-data";
import { menuPlaceOf } from "@/lib/menu-place";

// Precios y Carta, pestaña Configuración (Fase 4, ADR-0075): ¿con qué reglas se mide cada plato? Políticas por rubro,
// redondeo, platos emblema, canales del local y horarios de carta (ADR-0078). Las casillas amarillas las completa Soy (mejora 6). Edita quien tiene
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
      <Suspense fallback={<Loading kind="sheet" />}>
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
  const [settings, periods, canEditPeriods] = await Promise.all([
    getMenuSettings(groupId, place?.id),
    getServicePeriods(groupId),
    canEditServicePeriods(groupId),
  ]);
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
          periods={<PeriodsTile groupId={groupId} periods={periods} canEdit={canEditPeriods} />}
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

// Horarios de carta (ADR-0078, criterio 9): la lista del catálogo de la que sale el horario de cada carta, con
// «+ Agregar». Uno dado de baja no se ofrece para cartas nuevas; las que ya lo usan siguen igual.
function PeriodsTile({
  groupId,
  periods,
  canEdit,
}: {
  groupId: string;
  periods: { id: string; name: string; is_active: boolean }[];
  canEdit: boolean;
}) {
  return (
    <Tile
      title="Horarios de carta"
      aside={
        canEdit ? (
          <ActionModal
            label="Agregar"
            accessibleName="Agregar un horario de carta"
            title="Horario de carta nuevo"
            description="Se guarda en el momento, con su motivo: no cuenta en «Guardar cambios»."
            variant="link"
          >
            <ActionForm action={addServicePeriodAction} submitLabel="Agregar horario">
              <input type="hidden" name="groupId" value={groupId} />
              <FormInput id="horario-nombre" name="name" label="Nombre" required maxLength={60} />
              <FormTextarea
                id="horario-motivo"
                name="reason"
                label="Motivo"
                required
                maxLength={500}
              />
            </ActionForm>
          </ActionModal>
        ) : undefined
      }
      scroll
    >
      <ShortList
        label="Horarios de carta"
        items={periods}
        limit={periods.length}
        itemKey={(p) => p.id}
        empty={<p className="text-sm text-ink-muted">Sin horarios: agregá el primero.</p>}
        renderItem={(p) => (
          <span className="flex min-h-control-sm flex-wrap items-center justify-between gap-2 text-sm">
            <span className={p.is_active ? "text-ink" : "text-ink-muted"}>{p.name}</span>
            <span className="flex items-center gap-2">
              <Badge status={p.is_active ? "ok" : "none"}>
                {p.is_active ? "Activo" : "Dado de baja"}
              </Badge>
              {canEdit ? (
                <ActionModal
                  label={p.is_active ? "Dar de baja" : "Activar"}
                  accessibleName={`${p.is_active ? "Dar de baja" : "Activar"} el horario ${p.name}`}
                  title={`${p.is_active ? "Dar de baja" : "Activar"} «${p.name}»`}
                  description={
                    p.is_active
                      ? "No se ofrece para cartas nuevas. Las cartas que ya lo usan siguen igual."
                      : "Vuelve a ofrecerse para cartas nuevas."
                  }
                  variant="link"
                  icon="none"
                  size="sm"
                >
                  <ActionForm
                    action={setServicePeriodActiveAction}
                    submitLabel={p.is_active ? "Dar de baja" : "Activar"}
                  >
                    <input type="hidden" name="groupId" value={groupId} />
                    <input type="hidden" name="id" value={p.id} />
                    <input type="hidden" name="active" value={p.is_active ? "false" : "true"} />
                    <FormTextarea
                      id={`horario-${p.id}-motivo`}
                      name="reason"
                      label="Motivo"
                      required
                      maxLength={500}
                    />
                  </ActionForm>
                </ActionModal>
              ) : null}
            </span>
          </span>
        )}
      />
    </Tile>
  );
}
