import Link from "next/link";
import { Check } from "lucide-react";

import { cn } from "@/lib/utils";

const count = new Intl.NumberFormat("es-AR");

// Pocas opciones a la vista (edición directa, ADR-0039), como enlaces: Platos | Preparaciones, con su cantidad.
export function SegmentedLinks({
  label,
  unit,
  items,
}: {
  label: string;
  // Lo que se cuenta, para el lector de pantalla («Platos, 12 recetas»).
  unit: string;
  items: { href: string; label: string; count: number; current: boolean }[];
}) {
  return (
    <nav aria-label={label}>
      <ul className="flex flex-wrap gap-2">
        {items.map((t) => (
          <li key={t.href}>
            <Link
              href={t.href}
              scroll={false}
              aria-current={t.current ? "page" : undefined}
              className={cn(
                "inline-flex min-h-touch items-center gap-2 rounded-sm border px-3 text-base focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary desk:min-h-control",
                t.current
                  ? "border-primary bg-nav-active font-medium text-nav-active-ink"
                  : "border-line bg-surface text-ink hover:border-primary",
              )}
            >
              {t.current ? <Check aria-hidden="true" className="size-4" /> : null}
              {t.label}
              <span className="rounded-sm bg-none px-1 text-xs text-none-ink tabular-nums">
                <span className="sr-only">, </span>
                {count.format(t.count)}
                <span className="sr-only"> {unit}</span>
              </span>
            </Link>
          </li>
        ))}
      </ul>
    </nav>
  );
}
