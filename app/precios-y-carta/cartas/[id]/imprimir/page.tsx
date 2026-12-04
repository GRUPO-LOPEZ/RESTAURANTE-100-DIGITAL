import { notFound } from "next/navigation";
import { Suspense, cache } from "react";

import { AppShell, Loading } from "@/components/app-shell";
import { BackLink } from "@/components/back-link";
import { PrintButton } from "@/components/print-button";
import { PaperPages } from "@/components/recipe-cards/paper-pages";
import { Notice } from "@/components/ui/notice";
import { EmptyState } from "@/components/ui/states";
import { requireMenu } from "@/lib/auth/session";
import { UUID, first } from "@/lib/data";
import { bySection, printAllergenText, printFooter, printPrice } from "@/lib/menus";
import { getMenuPrint, getMenuSheet } from "@/lib/menus-data";

// La carta para imprimir (mejora 5, ADR-0078): por sección, el nombre de fantasía, la descripción, el precio con IVA,
// los alérgenos y el sin TACC. Al pie de cada hoja, la versión y quién la aprobó (criterio 14). Sale con «Imprimir /
// Guardar como PDF» del navegador (decisión 4). Un borrador se imprime marcado «BORRADOR: no publicar». Nunca costos.
type Props = PageProps<"/precios-y-carta/cartas/[id]/imprimir">;

const load = cache(async (id: string, version: string | undefined) => {
  await requireMenu("menu");
  if (!UUID.test(id)) notFound();
  // Sin ?version=, la que muestra la ficha (la abierta o la publicada).
  const versionId = version && UUID.test(version) ? version : (await getMenuSheet(id))?.version.id;
  if (!versionId) return null;
  const print = await getMenuPrint(versionId);
  return print && print.menu_id === id ? print : null;
});

async function loadFrom({ params, searchParams }: Props) {
  const [{ id }, raw] = await Promise.all([params, searchParams]);
  return { id, print: await load(id, first(raw.version)) };
}

export default function ImprimirCartaPage(props: Props) {
  return (
    <AppShell
      title="Carta para imprimir"
      heading={
        <Suspense fallback="Carta para imprimir">
          <Name {...props} />
        </Suspense>
      }
      back={
        <Suspense fallback={null}>
          <Back {...props} />
        </Suspense>
      }
      actions={<PrintButton label="Imprimir / Guardar como PDF" />}
    >
      <Suspense fallback={<Loading />}>
        <Paper {...props} />
      </Suspense>
    </AppShell>
  );
}

async function Name(props: Props) {
  return (await loadFrom(props)).print?.name ?? "Carta para imprimir";
}

async function Back({ params, searchParams }: Props) {
  const [{ id }, raw] = await Promise.all([params, searchParams]);
  const version = first(raw.version);
  const href = `/precios-y-carta/cartas/${id}${version && UUID.test(version) ? `?version=${version}` : ""}`;
  return (
    <BackLink href={href} label="Volver a la carta">
      Carta
    </BackLink>
  );
}

async function Paper(props: Props) {
  const { print: p } = await loadFrom(props);
  if (!p)
    return (
      <EmptyState title="No encontramos esa versión de la carta">
        Volvé a la carta y elegí la versión.
      </EmptyState>
    );
  const draft = p.status !== "published" && p.status !== "archived";
  const footer = printFooter(p);
  const unverified = p.lines.filter((l) => l.allergens === null).length;
  const unpriced = p.lines.filter((l) => l.list_value === null).length;
  const printed = new Date().toLocaleDateString("es-AR", {
    timeZone: "America/Argentina/Buenos_Aires",
  });
  return (
    <div className="flex flex-col gap-4">
      {draft ? (
        <Notice status="warn" className="print:hidden">
          Es una versión sin aprobar: se imprime marcada como borrador.
        </Notice>
      ) : p.status === "archived" ? (
        <Notice status="info" className="print:hidden">
          Es una versión archivada: ya no es la que vale.
        </Notice>
      ) : null}
      {unverified > 0 || unpriced > 0 || !p.gluten_marked ? (
        <Notice status="warn" className="print:hidden">
          {[
            unverified > 0
              ? `${unverified === 1 ? "1 plato tiene" : `${unverified} platos tienen`} los alérgenos sin verificar: en el papel dice «Consultá los alérgenos con el personal».`
              : null,
            unpriced > 0
              ? `${unpriced === 1 ? "1 plato no tiene" : `${unpriced} platos no tienen`} precio: en el papel dice «Consultar».`
              : null,
            p.gluten_marked
              ? null
              : "El grupo todavía no marcó cuál alérgeno es el gluten: no sale «Sin TACC» en ningún plato.",
          ]
            .filter(Boolean)
            .join(" ")}
        </Notice>
      ) : null}
      <PaperPages
        className="mx-auto flex w-full max-w-3xl flex-col gap-6 rounded-md border border-line bg-surface p-8 print:max-w-none print:border-0 print:p-0"
        header={
          <span className="flex justify-between gap-4 text-sm">
            <span className="font-semibold">{p.name}</span>
            <span>{footer}</span>
          </span>
        }
      >
        <header className="flex flex-col items-center gap-1 text-center">
          {draft ? (
            <p className="rounded-sm border-2 border-dashed border-ink px-3 py-1 text-base font-semibold text-ink">
              BORRADOR: no publicar
            </p>
          ) : null}
          <h2 className="text-2xl font-semibold text-ink">{p.brand_name ?? p.name}</h2>
          <p className="text-sm text-ink-muted">
            {[p.name, p.restaurant_name, p.channel_name, p.period_name].filter(Boolean).join(" · ")}
          </p>
        </header>
        {bySection(p.lines).map(([section, lines]) => (
          <section
            key={section}
            aria-label={section}
            className="flex flex-col gap-3 print:break-inside-avoid-page"
          >
            <h3 className="border-b border-ink pb-1 text-xl font-semibold text-ink">{section}</h3>
            <ul className="flex flex-col gap-3">
              {lines.map((l, i) => (
                <li
                  key={`${section}-${i}`}
                  className="flex flex-col gap-0.5 print:break-inside-avoid"
                >
                  <span className="flex items-baseline justify-between gap-4">
                    <span className="text-base font-semibold text-ink">{l.display_name}</span>
                    <span className="text-base font-semibold text-ink tabular-nums">
                      {printPrice(l.list_value)}
                    </span>
                  </span>
                  {l.description ? <span className="text-sm text-ink">{l.description}</span> : null}
                  <span className="text-xs text-ink-muted">
                    {printAllergenText(l.allergens)}
                    {l.gluten_free ? " · Sin TACC" : ""}
                  </span>
                </li>
              ))}
            </ul>
          </section>
        ))}
        <footer className="flex flex-col gap-0.5 border-t border-line pt-2 text-xs text-ink-muted">
          <span>Precios finales con IVA incluido.</span>
          <span className="tabular-nums">{`${footer} · Impreso el ${printed}`}</span>
        </footer>
      </PaperPages>
    </div>
  );
}
