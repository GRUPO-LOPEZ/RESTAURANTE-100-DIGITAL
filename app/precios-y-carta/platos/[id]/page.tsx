import Link from "next/link";
import { Suspense, cache } from "react";

import { ActionForm } from "@/components/action-form";
import { ActionModal } from "@/components/action-modal";
import { AppShell, Loading } from "@/components/app-shell";
import { BackLink } from "@/components/back-link";
import {
  ItemSheetBar,
  ItemSheetProvider,
  MenuTextFields,
  TagEditor,
} from "@/components/menu/item-sheet";
import { PickPlace } from "@/components/menu/pick-place";
import { Badge } from "@/components/ui/badge";
import { buttonVariants } from "@/components/ui/button";
import { FormInput, FormTextarea } from "@/components/ui/form";
import { Metric } from "@/components/ui/metric";
import { Notice } from "@/components/ui/notice";
import { ShortList } from "@/components/ui/short-list";
import { EmptyState } from "@/components/ui/states";
import { Tile } from "@/components/ui/tile";
import {
  proposeLocalPriceAction,
  reconfirmMappingAction,
  retireItemAction,
} from "@/app/precios-y-carta/actions";
import { getMySession, requireMenu } from "@/lib/auth/session";
import { resolveMenuPlace } from "@/lib/costs";
import { first } from "@/lib/data";
import { thresholdState } from "@/lib/metrics";
import {
  ITEM_STATUS_BADGE,
  ITEM_STATUS_LABELS,
  ROW_STATE,
  SETTINGS_WHERE,
  money,
  percent,
  rowState,
  signedPercent,
  type MenuTag,
} from "@/lib/menu";
import { MissingValue } from "@/components/costs/missing-value";
import { Tooltip, TooltipProvider } from "@/components/ui/tooltip";
import { getItemChannels, getItemHistory, getItemMargins, getItemSheet } from "@/lib/menu-data";
import { getItemPosProducts } from "@/lib/sales-data";
import { getItemSales } from "@/lib/matrix-data";
import { ItemSalesBlock } from "@/components/menu/item-sales";

// Ficha del plato (Fase 4, ADR-0075), tipo B sin scroll del boceto aprobado: una línea de encabezado, 4 indicadores
// y 6 tarjetas en 3 columnas que se editan donde se ven (nombre de fantasía, descripción y etiquetas, guardados juntos
// con la barra de abajo). El precio no se edita acá: se propone (la excepción del local o volver al de la marca) y lo
// aprueba Dirección General. En el celular, de consulta.
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
type Props = PageProps<"/precios-y-carta/platos/[id]">;

const load = cache(async (id: string, local: string | undefined) => {
  await requireMenu("menu");
  if (!UUID.test(id)) return null;
  const session = await getMySession();
  const { places, place } = await resolveMenuPlace(session.user_id ?? undefined, local);
  if (!place) return { places, place: null, sheet: null, row: null } as const;
  const [sheet, rows] = await Promise.all([getItemSheet(id, place.id), getItemMargins(place.id)]);
  return { places, place, sheet, row: rows.find((r) => r.menu_item_id === id) ?? null } as const;
});

async function loadFrom({ params, searchParams }: Props) {
  const [{ id }, raw] = await Promise.all([params, searchParams]);
  return { id, raw, data: await load(id, first(raw.local)) };
}

export default function PlatoPage(props: Props) {
  return (
    <AppShell
      title="Plato"
      fill
      heading={
        <Suspense fallback="Plato">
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
  const { data } = await loadFrom(props);
  return data?.sheet?.display_name ?? "Plato";
}

async function Back({ searchParams }: Props) {
  const raw = await searchParams;
  const volver = first(raw.volver);
  const href =
    volver && /^\/precios-y-carta\/platos(\?|$)/.test(volver) ? volver : "/precios-y-carta/platos";
  return (
    <BackLink href={href} label="Volver a Platos">
      Platos
    </BackLink>
  );
}

// código · rubro · receta y versión · porción, y el estado con palabra.
async function Meta(props: Props) {
  const { data } = await loadFrom(props);
  const s = data?.sheet;
  if (!s) return null;
  const parts = [
    s.code,
    s.recipe?.category_name,
    s.recipe ? `receta${s.recipe.version_number ? ` v${s.recipe.version_number}` : ""}` : null,
    s.recipe?.portion_grams
      ? `porción ${Math.round(s.recipe.portion_grams * s.portion_factor)} g`
      : null,
  ].filter(Boolean);
  // Además del estado del plato, cómo está en la carta (como en el boceto: «Fuera de política»), salvo que esté al día.
  const state = data?.row ? rowState(data.row, s.can_see_margins) : null;
  return (
    <>
      <span className="text-sm text-ink-muted tabular-nums">{parts.join(" · ")}</span>
      <Badge status={ITEM_STATUS_BADGE[s.status]}>{ITEM_STATUS_LABELS[s.status]}</Badge>
      {state && ["out_of_policy", "drift", "no_price"].includes(state) ? (
        <Badge status={ROW_STATE[state].status}>{ROW_STATE[state].label}</Badge>
      ) : null}
    </>
  );
}

// Acciones a la derecha, en fila: ver la receta y dar de baja (con motivo).
async function Actions(props: Props) {
  const { data } = await loadFrom(props);
  const s = data?.sheet;
  if (!s) return null;
  return (
    <div className="hidden flex-wrap items-center gap-2 desk:flex">
      {s.recipe ? (
        <Link href={`/recetas/${s.recipe.id}`} className={buttonVariants({ variant: "outline" })}>
          Ver la receta
        </Link>
      ) : null}
      {s.can_edit && s.status !== "retired" ? (
        <ActionModal
          label="Dar de baja"
          title={`Dar de baja «${s.display_name}»`}
          description="Sale de la carta de todos los locales. No se borra: queda su historia y se puede volver a dar de alta."
          icon="none"
        >
          <ActionForm action={retireItemAction} submitLabel="Dar de baja" variant="destructive">
            <input type="hidden" name="id" value={s.id} />
            <FormTextarea
              id="plato-baja-motivo"
              name="reason"
              label="Motivo"
              required
              maxLength={500}
            />
          </ActionForm>
        </ActionModal>
      ) : null}
    </div>
  );
}

async function Sheet(props: Props) {
  const { id, raw, data } = await loadFrom(props);
  if (!data)
    return (
      <EmptyState title="No encontramos el plato">Volvé a Platos y elegilo de la lista.</EmptyState>
    );
  if (!data.place)
    return (
      <PickPlace
        places={data.places}
        path={`/precios-y-carta/platos/${id}`}
        question="¿En qué local querés ver el plato?"
      />
    );
  const s = data.sheet;
  if (!s)
    return (
      <EmptyState title="Este plato no está en la carta de este local">
        Elegí otro local arriba o volvé a Platos.
      </EmptyState>
    );
  const r = data.row;
  const place = data.place;
  const [channels, history, pos, sales] = await Promise.all([
    getItemChannels(s.id, place.id),
    getItemHistory(s.id, place.id),
    getItemPosProducts(s.id, place.id),
    getItemSales(s.id, place.id),
  ]);
  const m = s.can_see_margins;
  // El semáforo único contra cada parámetro (regla 2 de Soy, ADR-0082 y ADR-0083): ninguna comparación a mano.
  const driftState = thresholdState({
    value: r?.drift_rate ?? null,
    limit: r?.max_drift_rate ?? null,
    direction: "max",
    warnAt: r?.warn_drift_rate,
  });
  const marginState = thresholdState({
    value: r?.net_margin ?? null,
    limit: r?.min_margin_amount ?? null,
    direction: "min",
    warnAt: r?.warn_margin_amount,
  });
  const foodCostState = thresholdState({
    value: r?.food_cost_rate ?? null,
    limit: r?.max_food_cost_rate ?? null,
    direction: "max",
    warnAt: r?.warn_food_cost_rate,
  });
  const band = (warn: number | null | undefined, fmt: (n: number) => string) =>
    warn === null || warn === undefined ? "" : ` · atención desde ${fmt(warn)}`;
  const pendingHere = s.pending.filter(
    (p) => p.restaurant_id === null || p.restaurant_id === place.id,
  );
  const localPending = s.pending.some((p) => p.restaurant_id === place.id);

  return (
    <TooltipProvider>
      <ItemSheetProvider
        itemId={s.id}
        editable={s.can_edit}
        initial={{
          displayName: s.display_name,
          description: s.menu_description ?? "",
          tags: s.tags.map((t) => t.tag as MenuTag),
        }}
      >
        <div className="flex flex-col gap-4 desk:min-h-0 desk:flex-[1_1_0px]">
          {first(raw.aviso) === "creado" ? (
            <Notice status="ok">
              El plato quedó en la carta «En prueba». Si cargaste un precio, ya está en aprobación
              de Dirección General.
            </Notice>
          ) : null}
          <div className="grid gap-3 sm:grid-cols-2 desk:grid-cols-4 desk:gap-4">
            <Metric
              compact
              label="Precio neto (salón)"
              value={
                r?.net_value === null || r?.net_value === undefined ? null : money(r.net_value)
              }
              emptyLabel="Sin precio"
              missingReason={
                r?.list_value === null ? "Sin precio de carta" : (r?.missing[0] ?? undefined)
              }
              status="info"
              statusLabel={
                r?.price_level === "restaurant" ? "Precio del local" : "Precio de la marca"
              }
              comparison={
                r?.list_value !== null && r?.list_value !== undefined
                  ? `Carta ${money(r.list_value)} con IVA ${percent(r.vat_rate)}`
                  : undefined
              }
            />
            <Metric
              compact
              label="Costo por porción"
              value={
                m && r?.cost_value !== null && r?.cost_value !== undefined
                  ? money(r.cost_value)
                  : null
              }
              emptyLabel={m ? "Sin costo" : "No ves costos"}
              missingReason={
                m
                  ? r?.missing.find((x) => x.startsWith("Costo") || x.startsWith("Sin costo"))
                  : "No ves costos con tu rol"
              }
              status={
                driftState.status === "bad"
                  ? "bad"
                  : r?.reliability === "stale" || driftState.status === "warn"
                    ? "warn"
                    : "ok"
              }
              statusLabel={
                driftState.status === "bad"
                  ? "Perdió margen"
                  : r?.reliability === "stale"
                    ? "Desactualizado"
                    : driftState.status === "warn"
                      ? "Cerca del límite"
                      : "Al día"
              }
              policy={
                m && r?.max_drift_rate !== null && r?.max_drift_rate !== undefined
                  ? {
                      text: `Suba máxima del costo ${percent(r.max_drift_rate)}${band(r.warn_drift_rate, percent)}`,
                      where: SETTINGS_WHERE,
                    }
                  : undefined
              }
              comparison={
                r?.drift_rate !== null && r?.drift_rate !== undefined
                  ? `${signedPercent(r.drift_rate)} desde que se fijó el precio`
                  : undefined
              }
            />
            <Metric
              compact
              label="Contribución neta (salón)"
              value={
                m && r?.net_margin !== null && r?.net_margin !== undefined
                  ? money(r.net_margin)
                  : null
              }
              emptyLabel={m ? "Sin contribución" : "No ves márgenes"}
              missingReason={m ? r?.missing[0] : "No ves márgenes con tu rol"}
              status={marginState.status}
              statusLabel={marginState.label}
              policy={
                m
                  ? {
                      text:
                        r?.min_margin_amount !== null && r?.min_margin_amount !== undefined
                          ? `Mínima ${money(r.min_margin_amount)}${band(r.warn_margin_amount, money)}`
                          : "Sin contribución mínima cargada",
                      where: SETTINGS_WHERE,
                    }
                  : undefined
              }
              comparison={
                r?.min_margin_amount ? `Mínima del rubro ${money(r.min_margin_amount)}` : undefined
              }
            />
            <Metric
              compact
              label="Food cost"
              value={
                m && r?.food_cost_rate !== null && r?.food_cost_rate !== undefined
                  ? percent(r.food_cost_rate)
                  : null
              }
              emptyLabel={m ? "Sin food cost" : "No ves márgenes"}
              missingReason={m ? r?.missing[0] : "No ves márgenes con tu rol"}
              status={foodCostState.status}
              statusLabel={foodCostState.label}
              policy={
                m
                  ? {
                      text:
                        r?.max_food_cost_rate !== null && r?.max_food_cost_rate !== undefined
                          ? `Máximo ${percent(r.max_food_cost_rate)}${band(r.warn_food_cost_rate, percent)}`
                          : "Sin máximo cargado",
                      where: SETTINGS_WHERE,
                    }
                  : undefined
              }
              comparison={
                r?.max_food_cost_rate
                  ? `Máximo ${percent(r.max_food_cost_rate)}${r.target_food_cost_rate ? ` · objetivo ${percent(r.target_food_cost_rate)}` : ""}`
                  : undefined
              }
            />
          </div>

          <div className="grid gap-4 desk:min-h-0 desk:flex-[1_1_0px] desk:grid-cols-[5fr_4fr_4fr] desk:grid-rows-[minmax(0,1fr)_minmax(0,1fr)]">
            <Tile
              title="Precio por canal"
              aside={<span className="text-xs text-ink-muted">sin IVA</span>}
              scroll
            >
              <table className="w-full border-collapse text-sm">
                <caption className="sr-only">Precio y contribución por canal</caption>
                <thead>
                  <tr className="border-b border-line text-ink-muted">
                    <th scope="col" className="py-1 text-left font-medium">
                      Canal
                    </th>
                    <th scope="col" className="py-1 text-right font-medium">
                      Carta
                    </th>
                    <th scope="col" className="py-1 text-right font-medium">
                      Neto
                    </th>
                    {m ? (
                      <>
                        <th scope="col" className="py-1 text-right font-medium">
                          Variables
                        </th>
                        <th scope="col" className="py-1 text-right font-medium">
                          <Tooltip content="Contribución gastronómica: precio neto menos el costo del plato.">
                            <span
                              tabIndex={0}
                              className="underline decoration-dotted underline-offset-4"
                            >
                              MC1
                            </span>
                          </Tooltip>
                        </th>
                        <th scope="col" className="py-1 text-right font-medium">
                          <Tooltip content="Contribución neta: además resta IIBB, comisiones y packaging. Es la que decide.">
                            <span
                              tabIndex={0}
                              className="underline decoration-dotted underline-offset-4"
                            >
                              MC2
                            </span>
                          </Tooltip>
                        </th>
                      </>
                    ) : null}
                  </tr>
                </thead>
                <tbody>
                  {channels.map((c) => (
                    <tr key={c.channel_id} className="border-b border-line last:border-0">
                      <th scope="row" className="py-1 text-left font-normal">
                        {c.channel_name}
                        {c.channel_fallback ? (
                          <span className="block text-xs text-ink-muted">usa el de salón</span>
                        ) : null}
                      </th>
                      <td className="py-1 text-right tabular-nums">{money(c.list_value)}</td>
                      <td className="py-1 text-right tabular-nums">{money(c.net_value)}</td>
                      {m ? (
                        <>
                          <td className="py-1 text-right tabular-nums">
                            {money(c.variable_costs)}
                          </td>
                          <td className="py-1 text-right tabular-nums">{money(c.gross_margin)}</td>
                          <td className="py-1 text-right tabular-nums">
                            {c.net_margin === null ? (
                              <MissingValue why={c.missing.join(" · ") || "Falta el dato"} />
                            ) : (
                              money(c.net_margin)
                            )}
                          </td>
                        </>
                      ) : null}
                    </tr>
                  ))}
                </tbody>
              </table>
              {m ? (
                <p className="mt-2 text-xs text-ink-muted">
                  Variables = IIBB + medio de pago + comisión del canal + packaging. MC2 decide; el
                  food cost controla.
                </p>
              ) : null}
            </Tile>

            <Tile
              title="En la carta"
              aside={s.can_edit ? <Badge status="info">Se edita acá</Badge> : undefined}
              scroll
            >
              <MenuTextFields />
            </Tile>

            <Tile title="Lo que viene de la receta" scroll>
              <div className="flex flex-col gap-2 text-sm">
                {s.allergens === null ? (
                  <p className="text-ink-muted">
                    Alérgenos sin verificar: no ves la receta con tu rol.
                  </p>
                ) : s.allergens.length === 0 ? (
                  <p className="text-ink-muted">Sin alérgenos declarados en la receta.</p>
                ) : (
                  <ul className="flex flex-wrap gap-1.5" aria-label="Alérgenos">
                    {s.allergens.map((a) => (
                      <li key={a.name}>
                        <Badge status={a.status === "contains" ? "warn" : "none"}>
                          {a.status === "contains"
                            ? a.name
                            : `Puede contener ${a.name.toLowerCase()}`}
                        </Badge>
                      </li>
                    ))}
                  </ul>
                )}
                <p>
                  {s.gluten_free === null
                    ? s.gluten_marked
                      ? "Sin TACC: la receta no tiene el gluten verificado."
                      : "Sin TACC: falta marcar en el catálogo cuál alérgeno es el gluten."
                    : s.gluten_free
                      ? "Es sin TACC (gluten verificado como libre)."
                      : "No es sin TACC."}
                </p>
                <p>
                  {s.photo_path
                    ? "Foto: la principal de la receta."
                    : "Sin foto de producto final en la receta."}
                </p>
                <p className="text-xs text-ink-muted">No se cargan acá: se cambian en la receta.</p>
              </div>
            </Tile>

            <Tile title="Historia del precio" scroll>
              <ShortList
                label="Precios de carta"
                items={[
                  ...pendingHere.map((p) => ({ kind: "pending" as const, p })),
                  ...history.map((h) => ({ kind: "price" as const, h })),
                ]}
                limit={4}
                itemKey={(x) => (x.kind === "pending" ? x.p.request_id : x.h.sale_price_id)}
                empty={<p className="text-sm text-ink-muted">Todavía no tiene precio.</p>}
                renderItem={(x) =>
                  x.kind === "pending" ? (
                    <span className="flex flex-wrap items-center justify-between gap-2 text-sm">
                      <span>
                        {x.p.follow_brand ? "Volver al precio de la marca" : money(x.p.list_value)}
                        <span className="text-ink-muted">{` · propuso ${x.p.requested_by_name ?? "—"}`}</span>
                      </span>
                      <Badge status="review">En revisión</Badge>
                    </span>
                  ) : (
                    <span className="flex flex-wrap items-center justify-between gap-2 text-sm">
                      <span className="tabular-nums">
                        {`Desde ${new Date(`${x.h.valid_from}T12:00:00`).toLocaleDateString("es-AR")} · `}
                        {x.h.follows_brand ? "vuelve a la marca" : money(x.h.list_value)}
                        <span className="text-ink-muted">
                          {` · ${x.h.price_level === "restaurant" ? "del local" : "de la marca"} · ${x.h.channel_name}`}
                        </span>
                      </span>
                      <span className="text-xs text-ink-muted">
                        {m && x.h.cost_at_set !== null
                          ? `costo al fijar ${money(x.h.cost_at_set)} · `
                          : ""}
                        {x.h.approved_by_name ? `aprobó ${x.h.approved_by_name}` : "carga inicial"}
                      </span>
                    </span>
                  )
                }
                more={
                  <ActionModal
                    label={`Ver los ${pendingHere.length + history.length}`}
                    title={`Historia del precio de «${s.display_name}»`}
                    variant="link"
                    icon="none"
                    side
                  >
                    <ul className="flex flex-col gap-2 text-sm">
                      {/* Las propuestas pendientes también: «Ver los N» cuenta lo que muestra el panel. */}
                      {pendingHere.map((x) => (
                        <li key={x.request_id} className="border-b border-line pb-2">
                          <span className="tabular-nums">
                            {x.follow_brand ? "Volver al precio de la marca" : money(x.list_value)}
                          </span>{" "}
                          <Badge status="review">En revisión</Badge>
                          <span className="block text-ink-muted">{`Propuso ${x.requested_by_name ?? "—"}`}</span>
                        </li>
                      ))}
                      {history.map((h) => (
                        <li key={h.sale_price_id} className="border-b border-line pb-2">
                          <span className="tabular-nums">
                            {`Desde ${new Date(`${h.valid_from}T12:00:00`).toLocaleDateString("es-AR")}: `}
                            {h.follows_brand ? "vuelve al precio de la marca" : money(h.list_value)}
                          </span>
                          <span className="block text-ink-muted">
                            {`${h.price_level === "restaurant" ? "Del local" : "De la marca"} · ${h.channel_name}${
                              h.proposed_by_name ? ` · propuso ${h.proposed_by_name}` : ""
                            }${h.approved_by_name ? ` · aprobó ${h.approved_by_name}` : ""}${h.reason ? ` · «${h.reason}»` : ""}`}
                          </span>
                        </li>
                      ))}
                    </ul>
                  </ActionModal>
                }
              />
            </Tile>

            <Tile title="Cómo se vende" scroll>
              <div className="flex flex-col gap-2 text-sm">
                {pos === null ? null : pos.products.length === 0 ? (
                  <p className="flex flex-wrap items-center gap-2 text-ink">
                    <span>En TapTapChef:</span>
                    <Badge status="warn">Sin mapear</Badge>
                    <Link
                      href={`/precios-y-carta/platos?local=${place.id}&estado=sin-mapear`}
                      className="inline-flex min-h-touch items-center text-primary underline-offset-4 hover:underline desk:min-h-8"
                    >
                      Mapear en Platos
                    </Link>
                  </p>
                ) : (
                  <ul className="flex flex-col gap-1">
                    {pos.products.map((p) => (
                      <li
                        key={p.pos_product_id}
                        className="flex flex-wrap items-center gap-2 text-ink"
                      >
                        <span>{`En TapTapChef: «${p.name}»`}</span>
                        {p.renamed ? (
                          <>
                            <Badge status="warn">Cambió el nombre</Badge>
                            <span className="text-ink-muted">{`antes «${p.confirmed_name}»`}</span>
                            {pos.can_map ? (
                              <ActionModal
                                label="Sigue siendo este plato"
                                title={`¿«${p.name}» sigue siendo «${s.display_name}»?`}
                                description="En TapTapChef cambiaron el nombre. Si sigue siendo este plato, confirmalo; si no, mapealo a otro desde Platos."
                                icon="none"
                                size="sm"
                              >
                                <ActionForm action={reconfirmMappingAction} submitLabel="Confirmar">
                                  <input type="hidden" name="restaurantId" value={place.id} />
                                  <input type="hidden" name="productId" value={p.pos_product_id} />
                                  <input type="hidden" name="itemId" value={s.id} />
                                  <FormTextarea
                                    id={`plato-mapeo-${p.pos_product_id}`}
                                    name="reason"
                                    label="Motivo"
                                    required
                                    maxLength={500}
                                  />
                                </ActionForm>
                              </ActionModal>
                            ) : null}
                          </>
                        ) : (
                          <Badge status="ok">Mapeado</Badge>
                        )}
                      </li>
                    ))}
                  </ul>
                )}
                {sales ? (
                  <ItemSalesBlock
                    sales={sales}
                    local={place.id}
                    category={data.row?.category_id ?? null}
                  />
                ) : null}
              </div>
            </Tile>

            <Tile title="Etiquetas y precio del local" scroll>
              <div className="flex flex-col gap-3">
                <TagEditor />
                <div className="flex flex-col gap-1 border-t border-line pt-2 text-sm">
                  <span className="font-medium text-ink">{`Precio en ${place.name}`}</span>
                  {s.local_exception !== null ? (
                    <span>{`Precio propio de este local: ${money(s.local_exception)}.`}</span>
                  ) : (
                    <span>Usa el precio de la marca.</span>
                  )}
                  {localPending ? (
                    <Badge status="review">Hay un cambio en revisión</Badge>
                  ) : s.can_propose_local || s.can_propose_brand ? (
                    <LocalPriceAction
                      itemId={s.id}
                      restaurantId={place.id}
                      name={s.display_name}
                      hasException={s.local_exception !== null}
                    />
                  ) : null}
                </div>
              </div>
            </Tile>
          </div>
          <ItemSheetBar />
        </div>
      </ItemSheetProvider>
    </TooltipProvider>
  );
}

// «Poner un precio para este local» o «Volver al precio de la marca»: una propuesta corta a Dirección General.
function LocalPriceAction({
  itemId,
  restaurantId,
  name,
  hasException,
}: {
  itemId: string;
  restaurantId: string;
  name: string;
  hasException: boolean;
}) {
  return (
    <span className="flex flex-wrap gap-x-3">
      <ActionModal
        label={hasException ? "Cambiar el precio del local" : "Poner un precio para este local"}
        title={`Precio propio de «${name}» en este local`}
        description="Va a aprobación de Dirección General. Mientras tanto vale el de ahora."
        variant="link"
        icon="none"
      >
        <ActionForm action={proposeLocalPriceAction} submitLabel="Enviar a aprobación">
          <input type="hidden" name="itemId" value={itemId} />
          <input type="hidden" name="restaurantId" value={restaurantId} />
          <FormInput
            id="plato-local-precio"
            name="listValue"
            label="Precio de carta con IVA"
            inputMode="decimal"
            required
          />
          <FormTextarea
            id="plato-local-motivo"
            name="reason"
            label="Motivo"
            required
            maxLength={500}
          />
        </ActionForm>
      </ActionModal>
      {hasException ? (
        <ActionModal
          label="Volver al precio de la marca"
          title={`«${name}» vuelve al precio de la marca`}
          description="Desde que lo apruebe Dirección General, el local cobra el precio de la marca y le llegan sus cambios."
          variant="link"
          icon="none"
        >
          <ActionForm action={proposeLocalPriceAction} submitLabel="Enviar a aprobación">
            <input type="hidden" name="itemId" value={itemId} />
            <input type="hidden" name="restaurantId" value={restaurantId} />
            <input type="hidden" name="followBrand" value="true" />
            <FormTextarea
              id="plato-marca-motivo"
              name="reason"
              label="Motivo"
              required
              maxLength={500}
            />
          </ActionForm>
        </ActionModal>
      ) : null}
    </span>
  );
}
