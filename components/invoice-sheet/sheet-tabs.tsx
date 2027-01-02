"use client";

import * as React from "react";
import { Maximize2, Minimize2 } from "lucide-react";

import { Button } from "@/components/ui/button";

// Pocas opciones, botones visibles (ADR-0039): las líneas, los controles y lo demás de la factura comparten la tarjeta.
// Las tres quedan montadas (lo escrito en las líneas no se pierde al cambiar); la que no se ve, oculta.
export function SheetTabs({
  tabs,
}: {
  tabs: { key: string; label: string; badge?: string; content: React.ReactNode }[];
}) {
  const [active, setActive] = React.useState(tabs[0]?.key ?? "");
  // En la computadora, la tarjeta puede ocupar toda la columna (la ficha mira data-expanded).
  const [expanded, setExpanded] = React.useState(false);
  return (
    <div className="flex shrink-0 grow flex-col gap-2" data-expanded={expanded}>
      <div role="group" aria-label="Qué mirar de la factura" className="flex flex-wrap gap-2">
        {tabs.map((t) => (
          <Button
            key={t.key}
            data-tab={t.key}
            type="button"
            size="sm"
            variant={active === t.key ? "default" : "outline"}
            aria-pressed={active === t.key}
            onClick={() => setActive(t.key)}
          >
            {t.label}
            {t.badge ? <span className="tabular-nums"> · {t.badge}</span> : null}
          </Button>
        ))}
        <Button
          type="button"
          size="sm"
          variant="ghost"
          data-shrink
          className="ml-auto hidden desk:inline-flex"
          aria-pressed={expanded}
          onClick={() => setExpanded((e) => !e)}
        >
          {expanded ? (
            <Minimize2 aria-hidden="true" className="size-4" />
          ) : (
            <Maximize2 aria-hidden="true" className="size-4" />
          )}
          {expanded ? "Achicar" : "Agrandar"}
        </Button>
      </div>
      {tabs.map((t) => (
        <div key={t.key} className={active === t.key ? "flex min-h-0 flex-col gap-2" : "hidden"}>
          {t.content}
        </div>
      ))}
    </div>
  );
}
