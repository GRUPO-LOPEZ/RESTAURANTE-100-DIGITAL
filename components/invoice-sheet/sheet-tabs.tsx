"use client";

import * as React from "react";

import { Button } from "@/components/ui/button";

// Pocas opciones, botones visibles (ADR-0039): las líneas, los controles y lo demás de la factura comparten la tarjeta.
// Las tres quedan montadas (lo escrito en las líneas no se pierde al cambiar); la que no se ve, oculta.
export function SheetTabs({
  tabs,
}: {
  tabs: { key: string; label: string; badge?: string; content: React.ReactNode }[];
}) {
  const [active, setActive] = React.useState(tabs[0]?.key ?? "");
  return (
    <div className="flex min-h-0 flex-1 flex-col gap-2">
      <div role="group" aria-label="Qué mirar de la factura" className="flex flex-wrap gap-2">
        {tabs.map((t) => (
          <Button
            key={t.key}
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
      </div>
      {tabs.map((t) => (
        <div key={t.key} className={active === t.key ? "flex min-h-0 flex-col gap-2" : "hidden"}>
          {t.content}
        </div>
      ))}
    </div>
  );
}
