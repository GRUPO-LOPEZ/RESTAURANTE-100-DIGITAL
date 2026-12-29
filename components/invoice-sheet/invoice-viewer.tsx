"use client";

import * as React from "react";
import { RotateCw, ZoomIn, ZoomOut } from "lucide-react";

import { Button } from "@/components/ui/button";

// La factura escaneada, grande, con zoom y girar (boceto de Soy, regla 3). Una foto firmada vence en 10 minutos: no pasa
// por el optimizador de imágenes. Un PDF se ve ahí mismo en la computadora, con el visor del
// navegador (zoom incluido); en el celular, que no lo dibuja adentro de la página, se abre en otra pestaña.
const ZOOMS = [75, 100, 150, 200] as const;

export function InvoiceViewer({
  url,
  pdf,
  alt,
}: {
  url: string | null;
  pdf: boolean;
  alt: string;
}) {
  const [zoom, setZoom] = React.useState(1);
  const [turns, setTurns] = React.useState(0);
  const [broken, setBroken] = React.useState(false);

  if (!url || broken)
    return (
      <p className="text-sm text-ink-muted">
        {url ? "No pudimos abrir la foto." : "Sin foto de la factura."}
      </p>
    );
  if (pdf)
    return (
      <div className="flex min-h-0 flex-1 flex-col gap-2">
        <a
          href={url}
          target="_blank"
          rel="noreferrer"
          className="inline-flex min-h-touch items-center text-sm text-primary underline-offset-4 hover:underline desk:min-h-0"
        >
          Ver la factura (PDF)
          <span className="sr-only"> (se abre en otra pestaña)</span>
        </a>
        <iframe
          src={url}
          title={alt}
          className="hidden min-h-0 w-full flex-1 rounded-sm border border-line bg-app desk:block"
        />
      </div>
    );

  const step = (dir: 1 | -1) => {
    const i = ZOOMS.findIndex((z) => z / 100 === zoom);
    const next = ZOOMS[Math.min(ZOOMS.length - 1, Math.max(0, i + dir))];
    if (next) setZoom(next / 100);
  };
  return (
    <div className="flex min-h-0 flex-1 flex-col gap-2">
      <div className="flex items-center gap-2">
        <Button
          type="button"
          variant="outline"
          size="sm"
          aria-label="Achicar"
          disabled={zoom <= ZOOMS[0] / 100}
          onClick={() => step(-1)}
        >
          <ZoomOut aria-hidden="true" className="size-4" />
        </Button>
        <span className="min-w-12 text-center text-sm text-ink tabular-nums" role="status">
          {Math.round(zoom * 100)} %
        </span>
        <Button
          type="button"
          variant="outline"
          size="sm"
          aria-label="Agrandar"
          disabled={zoom >= ZOOMS[ZOOMS.length - 1]! / 100}
          onClick={() => step(1)}
        >
          <ZoomIn aria-hidden="true" className="size-4" />
        </Button>
        <Button
          type="button"
          variant="outline"
          size="sm"
          onClick={() => setTurns((t) => (t + 1) % 4)}
        >
          <RotateCw aria-hidden="true" className="size-4" />
          Girar
        </Button>
      </div>
      <div
        className="relative min-h-64 flex-1 overflow-auto rounded-sm border border-line bg-app desk:min-h-0"
        tabIndex={0}
        role="region"
        aria-label="Imagen de la factura"
      >
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img
          src={url}
          alt={alt}
          onError={() => setBroken(true)}
          style={{
            width: `${zoom * 100}%`,
            transform: `rotate(${turns * 90}deg)`,
            transformOrigin: "center",
          }}
          className="mx-auto block max-w-none object-contain"
        />
      </div>
    </div>
  );
}
