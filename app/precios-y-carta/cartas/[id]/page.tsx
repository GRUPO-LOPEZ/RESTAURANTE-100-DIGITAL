import Link from "next/link";
import { Printer } from "lucide-react";
import { Suspense, cache } from "react";

import { ActionForm } from "@/components/action-form";
import { ActionModal } from "@/components/action-modal";
import { AppShell, Loading } from "@/components/app-shell";
import { BackLink } from "@/components/back-link";
import {
  MenuLinesEditor,
  MenuSheetBar,
  MenuSheetProvider,
  SubmitGate,
} from "@/components/menu/menu-sheet";
import { Badge } from "@/components/ui/badge";
import { buttonVariants } from "@/components/ui/button";
import { FormTextarea } from "@/components/ui/form";
import { Metric } from "@/components/ui/metric";
import { Notice } from "@/components/ui/notice";
import { ShortList } from "@/components/ui/short-list";
import { EmptyState } from "@/components/ui/states";
import { Tile } from "@/components/ui/tile";
import { TooltipProvider } from "@/components/ui/tooltip";
import { newMenuVersionAction, submitMenuAction } from "@/app/precios-y-carta/actions";
import { requireMenu } from "@/lib/auth/session";
import { UUID, first, formatDate } from "@/lib/data";
import { money, percent } from "@/lib/menu";
import { menuPlaceOf } from "@/lib/menu-place";
import { VERSION_STATUS, allergenText, diffSummary, graceText, menuScope } from "@/lib/menus";
import { getMenuSheet, type MenuSheet } from "@/lib/menus-data";

// Ficha de una carta (Prompt 7, ADR-0078), tipo B sin scroll (ADR-0046): una línea de encabezado con las acciones de
// la versión, 4 indicadores y tarjetas en columnas. El borrador se edita donde se ve (la planilla de platos) y se guarda
// con la barra de abajo; se manda a aprobar a Dirección General, que la publica al aprobarla. La publicada no se toca:
// se arma una versión nueva. El impacto es sin mix de ventas (decisión 4). En el celular, de consulta.
type Props = PageProps<"/precios-y-carta/cartas/[id]">;
const PATH = "/precios-y-carta/cartas";

const load = cache(async (id: string, version: string | undefined, local: string | undefined) => {
  await requireMenu("menu");
  if (!UUID.test(id)) return null;
  const { place } = await menuPlaceOf(local);
  return getMenuSheet(id, version && UUID.test(version) ? version : undefined, place?.id);
});

async function loadFrom({ params, searchParams }: Props) {
  const [{ id }, raw] = await Promise.all([params, searchParams]);
  return { id, raw, sheet: await load(id, first(raw.version), first(raw.local)) };
}

export default function CartaPage(props: Props) {
  return (
    <AppShell
      title="Carta"
      fill
      heading={
        <Suspense fallback="Carta">
          <Name {...props} />
        </Suspense>
      }
      back={
        <Suspense fallback={null}>
          <Back {...props} />
        </Suspense>
      }
      meta={
        <Suspense fallback={null}>
          <Meta {...props} />
        </Suspense>
      }
      actions={
        <Suspense fallback={null}>
          <Actions {...props} />
        </Suspense>
      }
    >
      <Suspense fallback={<Loading kind="sheet" />}>
        <Sheet {...props} />
      </Suspense>
    </AppShell>
  );
}

async function Name(props: Props) {
  return (await loadFrom(props)).sheet?.menu.name ?? "Carta";
}

async function Back({ searchParams }: Props) {
  const raw = await searchParams;
  const volver = first(raw.volver);
  const href = volver && /^\/precios-y-carta\/cartas(\?|$)/.test(volver) ? volver : PATH;
  return (
    <BackLink href={href} label="Volver a Cartas">
      Cartas
    </BackLink>
  );
}

// código · dónde vale · canal · horario, y la versión con su estado en palabras.
async function Meta(props: Props) {
  const { sheet: s } = await loadFrom(props);
  if (!s) return null;
  const st = VERSION_STATUS[s.version.status];
  return (
    <>
      <span className="text-sm text-ink-muted tabular-nums">
        {[s.menu.code, menuScope(s.menu), s.menu.channel_name, s.menu.period_name].join(" · ")}
      </span>
      <Badge status={st.tone}>{`Versión ${s.version.number}: ${st.label}`}</Badge>
    </>
  );
}

// Las acciones de la versión, a la derecha y en fila: imprimir, mandar a aprobar o armar una versión nueva.
async function Actions(props: Props) {
  const { sheet: s } = await loadFrom(props);
  if (!s) return null;
  return (
    <div className="flex flex-wrap items-center gap-2">
      <Link
        href={`${PATH}/${s.menu.id}/imprimir?version=${s.version.id}`}
        className={buttonVariants({ variant: "outline" })}
      >
        <Printer aria-hidden="true" />
        Imprimir
      </Link>
      {s.can_new_version ? (
        <span className="hidden desk:contents">
          <ActionModal
            label="Versión nueva"
            title={`Versión nueva de «${s.menu.name}»`}
            description="Un borrador con los platos de la publicada, con los precios y alérgenos de hoy. La publicada sigue valiendo hasta que Dirección General apruebe la nueva."
            icon="none"
          >
            <ActionForm action={newMenuVersionAction} submitLabel="Armar la versión nueva">
              <input type="hidden" name="menuId" value={s.menu.id} />
              <input type="hidden" name="targetId" value={s.menu.id} />
              <FormTextarea
                id="carta-version-motivo"
                name="reason"
                label="Motivo"
                required
                maxLength={500}
              />
            </ActionForm>
          </ActionModal>
        </span>
      ) : null}
      {s.can_edit ? (
        <SubmitGate>
          <ActionModal
            label="Mandar a aprobar"
            title={`Mandar a aprobar la versión ${s.version.number}`}
            description="La aprueba Dirección General (nunca quien la manda) y queda publicada en el mismo acto. Mientras espera no se puede cambiar."
            variant="default"
            icon="none"
          >
            <ActionForm action={submitMenuAction} submitLabel="Mandar a aprobar">
              <input type="hidden" name="menuId" value={s.menu.id} />
              <input type="hidden" name="targetId" value={s.version.id} />
              <p className="text-sm text-ink">{diffSummary(s.diff)}</p>
              <FormTextarea
                id="carta-envio-motivo"
                name="reason"
                label="Motivo"
                required
                maxLength={500}
              />
            </ActionForm>
          </ActionModal>
        </SubmitGate>
      ) : null}
    </div>
  );
}

function versionHref(s: MenuSheet, versionId: string) {
  return `${PATH}/${s.menu.id}?version=${versionId}`;
}

async function Sheet(props: Props) {
  const { sheet: s } = await loadFrom(props);
  if (!s)
    return (
      <EmptyState title="No encontramos la carta">
        Puede ser de un local que no ves. Volvé a Cartas y elegila de la lista.
      </EmptyState>
    );
  const impact = s.impact;
  const pub = impact && s.version.status !== "published" && s.version.status !== "archived";
  // El costo es confiable si todos los platos lo tienen (regla verificable); si no, «Parcial».
  const costStatus = !impact
    ? { status: "none" as const, statusLabel: "Sin datos" }
    : impact.reliable === impact.items
      ? { status: "ok" as const, statusLabel: "Al día" }
      : { status: "warn" as const, statusLabel: "Parcial" };
  const reliability =
    impact && impact.items > 0 ? `${impact.reliable} de ${impact.items} con costo confiable` : null;
  const noDate = s.trial.filter((t) => t.days_left === null).length;
  const overdue = s.trial.filter((t) => t.days_left !== null && t.days_left <= 0).length;
  const changes = [
    ...s.diff.added.map((x) => ({
      key: `a${x.menu_item_id}`,
      kind: "Entra",
      text: x.display_name,
      value: money(x.list_value),
    })),
    ...s.diff.removed.map((x) => ({
      key: `r${x.menu_item_id}`,
      kind: "Sale",
      text: x.display_name,
      value: money(x.list_value),
    })),
    ...s.diff.changed.map((x) => ({
      key: `c${x.menu_item_id}`,
      kind: "Cambia",
      text:
        x.before_name && x.before_name !== x.display_name
          ? `${x.before_name} → ${x.display_name}`
          : x.display_name,
      value:
        x.before_value !== x.after_value
          ? `${money(x.before_value)} → ${money(x.after_value)}`
          : x.description_changed
            ? "Descripción"
            : "",
    })),
  ];
  const changeTone = { Entra: "ok", Sale: "none", Cambia: "info" } as const;

  return (
    <TooltipProvider>
      <MenuSheetProvider
        menuId={s.menu.id}
        versionId={s.version.id}
        editable={s.can_edit}
        lines={s.lines}
      >
        <div className="flex flex-col gap-4 desk:min-h-0 desk:flex-[1_1_0px]">
          {s.new_prices && s.version.status === "published" ? (
            <Notice status="warn">
              <span className="font-medium">Hay precios nuevos: </span>
              algún plato tiene hoy otro precio que el de esta carta.{" "}
              {s.can_new_version ? "Armá una versión nueva." : "Hay que armar una versión nueva."}
            </Notice>
          ) : null}
          {s.version.status === "in_review" ? (
            <Notice status="info">
              {`La mandó ${s.version.submitted_by_name ?? "alguien"}${s.version.submitted_at ? ` el ${formatDate(s.version.submitted_at)}` : ""}: espera la aprobación de Dirección General.`}
            </Notice>
          ) : null}
          <div className="grid gap-3 sm:grid-cols-2 desk:grid-cols-4 desk:gap-4">
            <Metric
              compact
              label="Platos"
              value={s.lines.length}
              total={s.lines.length}
              emptyLabel="Sin platos"
              status={
                s.version.status === "published"
                  ? "ok"
                  : s.version.status === "in_review"
                    ? "info"
                    : "none"
              }
              statusLabel={VERSION_STATUS[s.version.status].label}
              comparison={diffSummary(s.diff)}
            />
            <Metric
              compact
              label="Contribución promedio"
              value={impact?.avg_net_margin == null ? null : money(impact.avg_net_margin)}
              missingReason={
                s.impact_reason ??
                (impact?.avg_food_cost_rate != null
                  ? "Faltan IIBB y comisiones del canal en el local: se cargan en Configuración."
                  : "Sin platos con costo y precio")
              }
              emptyLabel="Sin platos"
              total={impact ? impact.items : undefined}
              {...costStatus}
              comparison={[
                "Sin mix de ventas",
                pub && impact.published_avg_net_margin !== null
                  ? `publicada: ${money(impact.published_avg_net_margin)}`
                  : null,
                reliability,
              ]
                .filter(Boolean)
                .join(" · ")}
            />
            <Metric
              compact
              label="Food cost promedio"
              value={impact?.avg_food_cost_rate == null ? null : percent(impact.avg_food_cost_rate)}
              missingReason={s.impact_reason ?? "Sin platos con costo y precio"}
              emptyLabel="Sin platos"
              total={impact ? impact.items : undefined}
              {...costStatus}
              comparison={[
                "Sin mix de ventas",
                pub && impact.published_avg_food_cost_rate !== null
                  ? `publicada: ${percent(impact.published_avg_food_cost_rate)}`
                  : `en ${impact?.restaurant_name ?? "el local"}`,
              ].join(" · ")}
            />
            <Metric
              compact
              label="Platos en prueba"
              value={s.trial.length}
              status={noDate > 0 || overdue > 0 ? "warn" : "ok"}
              statusLabel={noDate > 0 ? "Sin fecha" : overdue > 0 ? "Atención" : "Al día"}
              emptyLabel="Sin platos"
              total={s.lines.length}
              comparison={
                noDate > 0
                  ? `${noDate} sin fecha de alta`
                  : overdue > 0
                    ? `${overdue} con la gracia vencida`
                    : `de ${s.lines.length} platos`
              }
            />
          </div>

          <div className="grid gap-4 desk:min-h-0 desk:flex-[1_1_0px] desk:grid-cols-[7fr_3fr_3fr] desk:grid-rows-[minmax(0,1fr)_minmax(0,1fr)]">
            <Tile
              title="Platos"
              aside={
                s.can_edit ? (
                  <Badge status="info">Se edita acá</Badge>
                ) : s.version.status === "published" || s.version.status === "archived" ? (
                  <span className="text-xs text-ink-muted">congelados al publicar</span>
                ) : (
                  <span className="text-xs text-ink-muted">precios de hoy</span>
                )
              }
              scroll
              className="desk:row-span-2"
            >
              <div className="hidden desk:block">
                <MenuLinesEditor lines={s.lines} candidates={s.candidates} sections={s.sections} />
              </div>
              <ul
                className="flex flex-col divide-y divide-line desk:hidden"
                aria-label="Platos de la carta"
              >
                {s.lines.map((l) => (
                  <li
                    key={l.menu_item_id}
                    className="flex min-h-touch flex-col justify-center py-2 text-sm"
                  >
                    <span className="flex justify-between gap-2">
                      <span className="font-medium text-ink">{l.display_name}</span>
                      <span className="tabular-nums">{money(l.list_value)}</span>
                    </span>
                    <span className="text-ink-muted">{`${l.section} · ${allergenText(l.allergens)}`}</span>
                  </li>
                ))}
              </ul>
            </Tile>

            <Tile
              title="Qué cambia"
              className="desk:row-span-2"
              aside={
                s.diff.against_version !== null ? (
                  <span className="text-xs text-ink-muted">{`contra la versión ${s.diff.against_version}`}</span>
                ) : undefined
              }
              scroll
            >
              <ShortList
                label="Cambios contra la versión anterior"
                items={changes}
                limit={5}
                itemKey={(x) => x.key}
                empty={<p className="text-sm text-ink-muted">{diffSummary(s.diff)}</p>}
                renderItem={(x) => (
                  <span className="flex flex-wrap items-center justify-between gap-2 py-1 text-sm">
                    <span className="flex items-center gap-2">
                      <Badge status={changeTone[x.kind as keyof typeof changeTone]}>{x.kind}</Badge>
                      {x.text}
                    </span>
                    <span className="text-ink-muted tabular-nums">{x.value}</span>
                  </span>
                )}
                more={
                  <ActionModal
                    label={`Ver los ${changes.length}`}
                    title="Qué cambia"
                    description={diffSummary(s.diff)}
                    variant="link"
                    icon="none"
                    side
                  >
                    <ul className="flex flex-col gap-2 text-sm">
                      {changes.map((x) => (
                        <li
                          key={x.key}
                          className="flex justify-between gap-2 border-b border-line pb-2"
                        >
                          <span>{`${x.kind}: ${x.text}`}</span>
                          <span className="tabular-nums">{x.value}</span>
                        </li>
                      ))}
                    </ul>
                  </ActionModal>
                }
              />
            </Tile>

            <Tile
              title="Platos en prueba"
              aside={<span className="text-xs text-ink-muted">sin ventas todavía</span>}
              scroll
            >
              <ShortList
                label="Platos en prueba"
                items={s.trial}
                limit={4}
                itemKey={(t) => t.menu_item_id}
                empty={
                  <p className="text-sm text-ink-muted">
                    Ningún plato de esta carta está en prueba.
                  </p>
                }
                renderItem={(t) => (
                  <span className="flex flex-col py-1 text-sm">
                    <span className="flex justify-between gap-2">
                      <span className="font-medium text-ink">{t.display_name}</span>
                      <Badge
                        status={t.days_left === null ? "none" : t.days_left <= 0 ? "warn" : "info"}
                      >
                        {graceText(t.days_left)}
                      </Badge>
                    </span>
                    <span className="text-ink-muted">
                      {`${t.listed_on ? `Alta ${formatDate(t.listed_on)} · ` : ""}gracia de ${t.grace_days} días`}
                    </span>
                  </span>
                )}
                more={
                  <ActionModal
                    label={`Ver los ${s.trial.length}`}
                    title="Platos en prueba"
                    variant="link"
                    icon="none"
                    side
                  >
                    <ul className="flex flex-col gap-2 text-sm">
                      {s.trial.map((t) => (
                        <li key={t.menu_item_id} className="border-b border-line pb-2">
                          {`${t.display_name}: ${graceText(t.days_left)} (gracia de ${t.grace_days} días)`}
                        </li>
                      ))}
                    </ul>
                  </ActionModal>
                }
              />
              <p className="mt-2 text-xs text-ink-muted">
                Con las ventas de TapTapChef se va a ver cuánto vendió cada uno en la prueba.
              </p>
            </Tile>

            <Tile title="Versiones" scroll>
              <ShortList
                label="Versiones de la carta"
                items={s.versions}
                limit={4}
                itemKey={(v) => v.id}
                empty={<p className="text-sm text-ink-muted">Sin versiones.</p>}
                renderItem={(v) => (
                  <span className="flex flex-wrap items-center justify-between gap-2 py-1 text-sm">
                    {v.id === s.version.id ? (
                      <span className="font-medium">{`Versión ${v.number} (la que ves)`}</span>
                    ) : (
                      <Link
                        href={versionHref(s, v.id)}
                        className="inline-flex min-h-touch items-center text-primary underline-offset-4 hover:underline desk:min-h-8"
                      >
                        {`Versión ${v.number}`}
                      </Link>
                    )}
                    <Badge status={VERSION_STATUS[v.status].tone}>
                      {VERSION_STATUS[v.status].label}
                    </Badge>
                  </span>
                )}
                more={
                  <ActionModal
                    label={`Ver las ${s.versions.length}`}
                    title="Versiones de la carta"
                    variant="link"
                    icon="none"
                    side
                  >
                    <ul className="flex flex-col gap-2 text-sm">
                      {s.versions.map((v) => (
                        <li key={v.id} className="border-b border-line pb-2">
                          <Link
                            href={versionHref(s, v.id)}
                            className="text-primary underline-offset-4 hover:underline"
                          >
                            {`Versión ${v.number}: ${VERSION_STATUS[v.status].label}`}
                          </Link>
                          <span className="block text-ink-muted">
                            {[
                              v.published_at
                                ? `Publicada el ${formatDate(v.published_at)} por ${v.published_by_name ?? "—"}`
                                : null,
                              v.archived_at ? `archivada el ${formatDate(v.archived_at)}` : null,
                              v.reason ? `«${v.reason}»` : null,
                            ]
                              .filter(Boolean)
                              .join(" · ")}
                          </span>
                        </li>
                      ))}
                    </ul>
                  </ActionModal>
                }
              />
            </Tile>
          </div>
          <MenuSheetBar />
        </div>
      </MenuSheetProvider>
    </TooltipProvider>
  );
}
