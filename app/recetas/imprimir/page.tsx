import { Suspense } from "react";

import { AppShell, Loading } from "@/components/app-shell";
import { BackLink } from "@/components/back-link";
import { PrintButton } from "@/components/print-button";
import { PaperPages } from "@/components/recipe-cards/paper-pages";
import {
  CompleteCard,
  PaperHeader,
  PhotoCard,
  ServiceCard,
  StepsCard,
} from "@/components/recipe-cards/cards";
import { Notice } from "@/components/ui/notice";
import { EmptyState } from "@/components/ui/kpi";
import { requireMenu } from "@/lib/auth/session";
import { first } from "@/lib/data";
import { PRINT_MANY_LIMIT, parsePrintIds, printCard, printMode } from "@/lib/print-many";
import { RECIPE_CARDS } from "@/lib/recipe-cards";
import { getKitchenCard, getPublishedPhotos, type PhotoSet } from "@/lib/recipes";
import { cn } from "@/lib/utils";

// Varias recetas para imprimir juntas (M8 de la revisión de Soy): la misma ficha de cada una, una después de la otra,
// cada una con su encabezado (nombre, versión y quién la aprobó). Sin ningún valor económico: la base no los manda.
type Props = PageProps<"/recetas/imprimir">;

// Solo se vuelve a la lista de recetas (con sus filtros), nunca a otra dirección.
function backHref(value: string | undefined): string {
  return value && /^\/recetas(\?[^#]*)?$/.test(value) ? value : "/recetas";
}

export default function ImprimirRecetasPage({ searchParams }: Props) {
  return (
    <AppShell
      title="Imprimir varias recetas"
      back={
        <Suspense fallback={null}>
          <Back searchParams={searchParams} />
        </Suspense>
      }
    >
      <Suspense fallback={<Loading kind="sheet" />}>
        <Sheets searchParams={searchParams} />
      </Suspense>
    </AppShell>
  );
}

async function Back({ searchParams }: { searchParams: Props["searchParams"] }) {
  const back = backHref(first((await searchParams).volver));
  return (
    <BackLink href={back} label="Volver a recetas">
      Recetas
    </BackLink>
  );
}

async function Sheets({ searchParams }: { searchParams: Props["searchParams"] }) {
  await requireMenu("recipes");
  const raw = await searchParams;
  const { ids, dropped } = parsePrintIds(raw.ids);
  const view = printCard(first(raw.ver));
  const mode = printMode(first(raw.modo));
  const current = RECIPE_CARDS.find((c) => c.key === view) ?? RECIPE_CARDS[0];
  const number = RECIPE_CARDS.indexOf(current);
  const withPhotos = view === "completa" || view === "foto";

  const loaded = await Promise.all(
    ids.map(async (id) => {
      const [card, photos] = await Promise.all([
        getKitchenCard(id),
        withPhotos
          ? getPublishedPhotos(id)
          : Promise.resolve<PhotoSet>({ photos: [], failed: false }),
      ]);
      return card ? { id, card, photos } : null;
    }),
  );
  const sheets = loaded.filter((s) => s !== null);
  const skipped = ids.length - sheets.length;

  if (sheets.length === 0) {
    return (
      <EmptyState title="No hay recetas para imprimir.">
        Las elegidas no tienen una versión vigente para tu cocina. Volvé a Recetas y elegí otras.
      </EmptyState>
    );
  }

  return (
    <>
      <div className="flex flex-wrap items-center justify-between gap-2 print:hidden">
        <p className="text-sm text-ink tabular-nums">
          {sheets.length === 1 ? "1 receta" : `${sheets.length} recetas`} · Ficha {number + 1},{" "}
          {current.label} · {mode === "juntas" ? "juntas" : "una por hoja"}
        </p>
        <PrintButton
          label={sheets.length === 1 ? "Imprimir 1 ficha" : `Imprimir ${sheets.length} fichas`}
        />
      </div>
      {skipped > 0 || dropped > 0 ? (
        <Notice status="warn" className="print:hidden">
          {[
            skipped === 1
              ? "1 receta no tiene versión vigente para tu cocina y no se imprime."
              : skipped > 1
                ? `${skipped} recetas no tienen versión vigente para tu cocina y no se imprimen.`
                : null,
            dropped > 0 ? `Se imprimen hasta ${PRINT_MANY_LIMIT} recetas por vez.` : null,
          ]
            .filter(Boolean)
            .join(" ")}
        </Notice>
      ) : null}
      <div className="flex flex-col gap-8">
        {sheets.map(({ id, card, photos }, i) => (
          <section
            key={id}
            aria-label={`Ficha de ${card.name}`}
            className={cn(
              "flex flex-col gap-4 rounded-md border border-line bg-surface p-4 print:rounded-none print:border-0 print:p-0",
              mode === "hoja" && i > 0 && "print:break-before-page",
              mode === "juntas" && "print:break-inside-avoid",
            )}
          >
            <PaperPages
              className="flex flex-col gap-4"
              header={
                <PaperHeader
                  card={card}
                  label={`Ficha técnica ${number + 1} · ${current.label}, ${current.purpose}`}
                />
              }
            >
              {/* En la pantalla, el nombre de cada receta (en el papel lo pone el encabezado). */}
              <h2 className="text-xl font-semibold text-ink print:hidden">{card.name}</h2>
              {view === "completa" ? <CompleteCard card={card} photos={photos} /> : null}
              {view === "servicio" ? <ServiceCard card={card} /> : null}
              {view === "foto" ? <PhotoCard photos={photos} /> : null}
              {view === "procedimiento" ? <StepsCard card={card} /> : null}
            </PaperPages>
          </section>
        ))}
      </div>
    </>
  );
}
