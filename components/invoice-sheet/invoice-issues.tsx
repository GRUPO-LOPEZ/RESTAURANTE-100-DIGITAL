"use client";

import * as React from "react";
import Link from "next/link";

import { Badge } from "@/components/ui/badge";
import { SidePanel } from "@/components/ui/dialog";
import { issuesSummary, type InvoiceIssue, type InvoiceIssueTarget } from "@/lib/invoice-issues";
import { cn } from "@/lib/utils";

const linkClass =
  "inline-flex min-h-touch w-fit items-center text-sm font-medium text-primary underline underline-offset-4 desk:min-h-8";

// El aviso con lo que hay que corregir y el panel con cada punto y cómo se arregla (como en la receta, ADR-0097).
export function InvoiceIssues({ issues }: { issues: InvoiceIssue[] }) {
  const [open, setOpen] = React.useState(false);
  const trigger = React.useRef<HTMLButtonElement>(null);
  if (issues.length === 0) return null;
  const blocked = issues.some((i) => i.severity === "error");
  // Solo la inicial en minúscula: las siglas (CAE, IA) quedan.
  const titles = issues
    .slice(0, 2)
    .map((i) => i.title.charAt(0).toLocaleLowerCase("es-AR") + i.title.slice(1))
    .join(", ");

  // Con el panel ya cerrado: a la tarjeta pedida. Para los renglones, en su pestaña.
  function goTo(to: InvoiceIssueTarget) {
    setOpen(false);
    window.setTimeout(() => {
      if (to === "lineas") document.querySelector<HTMLButtonElement>("[data-tab=lineas]")?.click();
      else document.querySelector<HTMLButtonElement>("[data-shrink][aria-pressed=true]")?.click();
      window.setTimeout(() => {
        const tile = document.getElementById(to);
        tile?.scrollIntoView({ block: "nearest" });
        tile?.focus();
      }, 50);
    }, 50);
  }

  return (
    <>
      {/* En el renglón del título: no le saca alto a los renglones (1715 × 843). */}
      <button
        ref={trigger}
        type="button"
        onClick={() => setOpen(true)}
        title={`${titles}${issues.length > 2 ? " y más" : ""}`}
        className={cn(
          "inline-flex min-h-touch items-center gap-2 rounded-sm px-3 text-sm font-medium desk:min-h-8",
          "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary",
          blocked ? "bg-bad text-bad-ink" : "bg-warn text-warn-ink",
        )}
      >
        {issuesSummary(issues)}
        <span className="underline underline-offset-4">Ver cuáles</span>
      </button>
      <span role="status" aria-label="Qué hay que corregir" className="sr-only">
        {issuesSummary(issues)}: {titles}
        {issues.length > 2 ? " y más" : ""}.
      </span>
      <SidePanel
        open={open}
        onOpenChange={(next) => {
          setOpen(next);
          // Cerrado con la X o Escape: el foco vuelve a «Ver cuáles».
          if (!next) window.setTimeout(() => trigger.current?.focus(), 50);
        }}
        title="Qué hay que corregir"
        description="Los errores hay que corregirlos. Lo demás conviene mirarlo, y puede pedir la firma de otra persona."
      >
        {(["error", "warn"] as const).map((severity) => {
          const list = issues.filter((i) => i.severity === severity);
          if (list.length === 0) return null;
          const label = severity === "error" ? "Errores" : "Para revisar";
          return (
            <section key={severity} aria-label={label}>
              <h3 className="mb-1 flex items-center gap-2 text-base font-semibold text-ink">
                <Badge status={severity === "error" ? "bad" : "warn"}>{label}</Badge>
                {list.length}
              </h3>
              <ul className="grid gap-x-6 desk:grid-cols-2">
                {list.map((i) => (
                  <li key={i.id} className="flex flex-col gap-1 border-b border-line py-2">
                    <span className="text-base font-medium text-ink">{i.title}</span>
                    <span className="text-sm text-ink-muted">{i.detail}</span>
                    {i.items.length > 0 ? (
                      <ul className="flex flex-col text-sm text-ink">
                        {i.items.map((item, n) => (
                          <li key={`${item}-${n}`}>· {item}</li>
                        ))}
                      </ul>
                    ) : null}
                    <span className="text-sm text-ink">
                      <span className="font-medium">Cómo se corrige:</span> {i.how}
                    </span>
                    <span className="flex flex-wrap gap-x-4">
                      {i.target ? (
                        <button
                          type="button"
                          onClick={() => goTo(i.target!.to)}
                          className={linkClass}
                        >
                          {i.target.label} →
                        </button>
                      ) : null}
                      {i.link ? (
                        <Link href={i.link.href} className={linkClass}>
                          {i.link.label} →
                        </Link>
                      ) : null}
                    </span>
                  </li>
                ))}
              </ul>
            </section>
          );
        })}
      </SidePanel>
    </>
  );
}
