import * as React from "react";
import Link from "next/link";
import { X } from "lucide-react";

import { ScrollFocus } from "@/components/ui/scroll-focus";
import { cn } from "@/lib/utils";

// Vista previa al costado (regla 3 de Soy): al tocar una fila se abre a la derecha de la tabla, de 360 px, con
// lo necesario para decidir y sus botones. La tabla sigue a la vista, sin perder filtros ni página: la fila abierta va
// en la dirección (?ver=), y «Cerrar» vuelve a la misma lista. Lo que no entra se desplaza adentro. En el celular va
// arriba de la lista, a todo el ancho.
export function PreviewPane({
  title,
  meta,
  status,
  closeHref,
  footer,
  className,
  children,
}: {
  title: string;
  // Debajo del título: proveedor, fecha, importe.
  meta?: React.ReactNode;
  // El estado con su palabra (un Badge).
  status?: React.ReactNode;
  closeHref: string;
  // Los botones, fijos abajo.
  footer?: React.ReactNode;
  className?: string;
  children: React.ReactNode;
}) {
  return (
    <aside
      aria-label={`Vista previa: ${title}`}
      className={cn(
        "flex flex-col rounded-md border border-line bg-surface desk:min-h-0 desk:w-[360px] desk:shrink-0",
        className,
      )}
    >
      <header className="flex items-start justify-between gap-2 border-b border-line p-4">
        <div className="flex min-w-0 flex-col gap-1">
          <div className="flex flex-wrap items-center gap-2">
            <h2 className="text-base font-semibold [overflow-wrap:anywhere] text-ink">{title}</h2>
            {status}
          </div>
          {meta ? <div className="text-sm text-ink-muted">{meta}</div> : null}
        </div>
        <Link
          href={closeHref}
          scroll={false}
          className="inline-flex min-h-touch shrink-0 items-center gap-1 rounded-sm px-2 text-sm text-primary underline-offset-4 hover:underline desk:min-h-8"
        >
          <X aria-hidden="true" className="size-4" />
          Cerrar
        </Link>
      </header>
      <div className="relative flex flex-col gap-4 p-4 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary desk:min-h-0 desk:flex-[1_1_0px] desk:overflow-y-auto">
        {/* Mientras se desplaza adentro, entra en el orden de Tab para recorrerla con el teclado. */}
        <ScrollFocus />
        {children}
      </div>
      {footer ? (
        <footer className="flex flex-wrap gap-2 border-t border-line p-4">{footer}</footer>
      ) : null}
    </aside>
  );
}
