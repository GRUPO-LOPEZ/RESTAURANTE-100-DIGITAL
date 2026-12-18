import { cn } from "@/lib/utils";

// Esqueletos de carga (Prompt 2 de las mejoras del sistema): mientras llegan los datos, la pantalla ya muestra su
// forma. La barra lateral y la de arriba no se tocan: las dibuja AppShell, que ya está armado de antemano.
// Solo tokens; el pulso es suave y se apaga con «reducir movimiento».

export type SkeletonKind = "panel" | "sheet" | "list" | "table" | "form";

export function Skeleton({ className }: { className?: string }) {
  return (
    <div
      aria-hidden="true"
      className={cn("animate-pulse rounded-sm bg-line/50 motion-reduce:animate-none", className)}
    />
  );
}

// Una tarjeta vacía con un título y unos renglones.
function CardSkeleton({ rows = 4, className }: { rows?: number; className?: string }) {
  return (
    <div
      className={cn(
        "flex min-h-0 flex-col gap-3 overflow-hidden rounded-md border border-line bg-surface p-4",
        className,
      )}
    >
      <Skeleton className="h-5 w-40" />
      {Array.from({ length: rows }, (_, i) => (
        <Skeleton key={i} className="h-4 w-full" />
      ))}
    </div>
  );
}

// Los 4 indicadores de arriba (en el celular, de a uno).
function MetricsSkeleton({ compact = false }: { compact?: boolean }) {
  return (
    <div className="grid grid-cols-1 gap-4 desk:grid-cols-4">
      {Array.from({ length: 4 }, (_, i) => (
        <div key={i} className="flex flex-col gap-2 rounded-md border border-line bg-surface p-4">
          <Skeleton className="h-4 w-28" />
          <Skeleton className={compact ? "h-6 w-20" : "h-8 w-24"} />
        </div>
      ))}
    </div>
  );
}

// A. Panel: 4 indicadores y 2 tarjetas.
function PanelSkeleton() {
  return (
    <>
      <MetricsSkeleton />
      <div className="grid min-h-0 grid-cols-1 gap-4 desk:flex-[1_1_0px] desk:grid-cols-2 desk:grid-rows-[minmax(0,1fr)]">
        <CardSkeleton rows={5} />
        <CardSkeleton rows={5} />
      </div>
    </>
  );
}

// B. Ficha: 4 indicadores compactos, 3 tarjetas en columnas y la barra de abajo.
function SheetSkeleton() {
  return (
    <>
      <MetricsSkeleton compact />
      <div className="grid min-h-0 grid-cols-1 gap-4 desk:flex-[1_1_0px] desk:grid-cols-3 desk:grid-rows-[minmax(0,1fr)]">
        <CardSkeleton rows={5} />
        <CardSkeleton rows={5} />
        <CardSkeleton rows={5} />
      </div>
      <Skeleton className="hidden h-12 w-full desk:block" />
    </>
  );
}

// C. Listado: el panel izquierdo de 250 px (si la pantalla lo tiene) y la tabla.
function ListSkeleton({ groups = true }: { groups?: boolean }) {
  return (
    <div className="flex min-h-0 gap-4 desk:flex-[1_1_0px]">
      {groups ? (
        <div className="hidden w-group-panel shrink-0 flex-col gap-3 rounded-md border border-line bg-surface p-4 desk:flex">
          {Array.from({ length: 6 }, (_, i) => (
            <Skeleton key={i} className="h-5 w-full" />
          ))}
        </div>
      ) : null}
      <div className="flex min-w-0 flex-1 flex-col gap-3 overflow-hidden rounded-md border border-line bg-surface p-4">
        <Skeleton className="h-9 w-full desk:w-80" />
        {Array.from({ length: 8 }, (_, i) => (
          <Skeleton key={i} className="h-6 w-full" />
        ))}
      </div>
    </div>
  );
}

// C sin agrupación: la tabla sola, para los listados que no tienen panel izquierdo.
function TableSkeleton() {
  return <ListSkeleton groups={false} />;
}

// Formulario corto (altas, Mi cuenta): una tarjeta con sus campos, del ancho de un formulario.
function FormSkeleton() {
  return (
    <div className="flex w-full max-w-3xl flex-col gap-4 rounded-md border border-line bg-surface p-4">
      {Array.from({ length: 4 }, (_, i) => (
        <div key={i} className="flex flex-col gap-2">
          <Skeleton className="h-4 w-32" />
          <Skeleton className="h-control w-full" />
        </div>
      ))}
      <Skeleton className="h-control w-40 self-end" />
    </div>
  );
}

const SHAPES = {
  panel: PanelSkeleton,
  sheet: SheetSkeleton,
  list: ListSkeleton,
  table: TableSkeleton,
  form: FormSkeleton,
} as const;

// El contenedor accesible: anuncia «Cargando…» una vez y marca el área como ocupada.
export function PageSkeleton({
  kind,
  label = "Cargando…",
}: {
  kind: SkeletonKind;
  label?: string;
}) {
  const Shape = SHAPES[kind];
  return (
    <div
      role="status"
      aria-busy="true"
      data-skeleton={kind}
      className="relative flex min-h-0 flex-col gap-4 desk:flex-[1_1_0px]"
    >
      <span className="sr-only">{label}</span>
      <Shape />
    </div>
  );
}
