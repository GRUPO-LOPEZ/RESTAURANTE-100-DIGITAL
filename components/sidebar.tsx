"use client";

import { useState } from "react";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { ChevronDown, LogOut, PanelLeftClose, PanelLeftOpen, UserRound } from "lucide-react";

import { signOut } from "@/app/ingresar/actions";
import { NavIconGlyph } from "@/components/nav-icon";
import {
  SIDEBAR_COOKIE,
  collapsedIconSize,
  currentGroup,
  isCurrent,
  navFits,
  type NavGroup,
} from "@/lib/nav";
import { cn } from "@/lib/utils";

// Barra lateral fija (ADR-0036), desde 800 px: 240 px expandida o 68 px solo con íconos. Logo arriba;
// grupos plegables (antes que scroll); usuario, Mi cuenta y Salir abajo. El activo va marcado. Si el menú no entra
// abierto en 843 de alto (ADR-0057), los grupos arrancan cerrados salvo el de la pantalla actual.
export function Sidebar({
  groups,
  collapsedInitial,
  person,
}: {
  groups: NavGroup[];
  collapsedInitial: boolean;
  person: string;
}) {
  const pathname = usePathname();
  const [collapsed, setCollapsed] = useState(collapsedInitial);
  const fits = navFits(groups);
  // Contraída, si los íconos de 36 px no entran, van de 32 y después de 28 (decisiones de Joaco del 2026-11-18;
  // mínimo WCAG: 24).
  const iconSize = collapsed ? collapsedIconSize(groups) : 36;
  const current = currentGroup(groups, pathname);
  // Lo que la persona abrió o cerró a mano en esta pantalla. Cada pantalla arma su barra (AppShell va en cada página):
  // en la siguiente vuelve a lo básico, con el grupo de esa pantalla abierto.
  const [manual, setManual] = useState<Record<string, boolean>>({});
  const isOpen = (label: string) => manual[label] ?? (fits || label === current);
  const toggle = () => {
    const next = !collapsed;
    setCollapsed(next);
    document.cookie = `${SIDEBAR_COOKIE}=${next ? "collapsed" : "expanded"}; path=/; max-age=31536000; samesite=lax${location.protocol === "https:" ? "; secure" : ""}`;
  };
  const item = (current: boolean) =>
    cn(
      "flex items-center gap-3 rounded-sm px-3 text-sm",
      iconSize === 28 ? "min-h-7" : iconSize === 32 ? "min-h-8" : "min-h-control-sm",
      current
        ? "bg-nav-active font-medium text-nav-active-ink"
        : "text-nav-ink hover:bg-nav-ink/10",
      collapsed && "justify-center px-0",
    );

  return (
    <aside
      data-sidebar={collapsed ? "collapsed" : "expanded"}
      className={cn(
        // El foco usa el color claro: el azul principal no llega a 3:1 sobre la barra oscura (WCAG 1.4.11).
        "fixed inset-y-0 left-0 z-30 hidden flex-col bg-nav text-nav-ink desk:flex print:hidden [&_*:focus-visible]:outline-nav-active",
        collapsed ? "w-sidebar-collapsed" : "w-sidebar",
      )}
    >
      <div
        className={cn(
          "flex h-topbar shrink-0 items-center gap-2 px-4",
          collapsed && "justify-center px-0",
        )}
      >
        <Link
          href="/"
          className="flex min-h-control items-center gap-2 rounded-sm font-semibold text-nav-active"
        >
          <span
            aria-hidden="true"
            className="flex size-8 items-center justify-center rounded-sm bg-nav-active text-sm text-nav-active-ink"
          >
            LF
          </span>
          <span className={collapsed ? "sr-only" : "text-base"}>Grupo LF</span>
        </Link>
      </div>
      <nav aria-label="Menú principal" className="flex min-h-0 flex-1 flex-col gap-1 px-3 pb-3">
        {/* Contraída, sin espacio entre íconos (36 px cada uno, o 32 o 28 si no entran) y con una línea entre grupos: los 20
            accesos del superadmin entran en 843 de alto (ADR-0057). p-1: el contorno del foco (2 px, a 2 px) no queda
            recortado por el scroll. */}
        <div
          className={cn(
            "flex min-h-0 flex-1 flex-col overflow-y-auto p-1",
            collapsed ? "gap-0" : "gap-1",
          )}
        >
          {groups.map((g) =>
            collapsed ? (
              <ul key={g.label} className="flex flex-col border-t border-nav-ink/15 first:border-0">
                {g.items.map((i) => (
                  <li key={i.href}>
                    <Link
                      href={i.href}
                      aria-current={isCurrent(pathname, i.href) ? "page" : undefined}
                      aria-label={
                        i.noticesUnknown
                          ? `${i.label} (no se pudieron leer los avisos)`
                          : i.count
                            ? `${i.label} (${i.count} avisos sin leer)`
                            : i.label
                      }
                      title={i.label}
                      className={cn(item(isCurrent(pathname, i.href)), "relative")}
                    >
                      <NavIconGlyph icon={i.icon} />
                      {i.count ? (
                        <span
                          aria-hidden="true"
                          className="absolute top-1 right-2 size-2 rounded-full bg-warn"
                        />
                      ) : null}
                    </Link>
                  </li>
                ))}
              </ul>
            ) : (
              <details
                key={g.label}
                open={isOpen(g.label)}
                onToggle={(e) => {
                  const open = e.currentTarget.open;
                  if (open !== isOpen(g.label)) setManual((m) => ({ ...m, [g.label]: open }));
                }}
                className="group/navgroup"
              >
                {/* Título de grupo de 28 px (decisión de Joaco, 2026-11-17, ADR-0056): con Recepción e Inventario, el
                    menú del Controller entra sin scroll en 900 de alto. Nunca menos de 24 px (WCAG 2.5.8). */}
                <summary className="flex min-h-7 cursor-pointer list-none items-center gap-2 rounded-sm px-3 text-xs font-medium tracking-wide text-nav-ink/80 uppercase hover:text-nav-active [&::-webkit-details-marker]:hidden">
                  <span className="flex-1">{g.label}</span>
                  {/* Cerrado, el grupo no esconde sus avisos: el número va en el título. */}
                  {!isOpen(g.label) && unreadOf(g) > 0 ? (
                    <span className="rounded-sm bg-warn px-1.5 text-xs font-medium tracking-normal text-warn-ink normal-case tabular-nums">
                      {unreadOf(g)}
                      <span className="sr-only"> avisos sin leer</span>
                    </span>
                  ) : !isOpen(g.label) && g.items.some((i) => i.noticesUnknown) ? (
                    <span
                      className="rounded-sm bg-none px-1.5 text-xs font-medium text-none-ink"
                      title="No se pudieron leer los avisos"
                    >
                      —<span className="sr-only"> (no se pudieron leer los avisos)</span>
                    </span>
                  ) : null}
                  <ChevronDown
                    aria-hidden="true"
                    className="size-4 transition-transform group-open/navgroup:rotate-180"
                  />
                </summary>
                <ul className="flex flex-col gap-1">
                  {g.items.map((i) => (
                    <li key={i.href}>
                      <Link
                        href={i.href}
                        aria-current={isCurrent(pathname, i.href) ? "page" : undefined}
                        className={item(isCurrent(pathname, i.href))}
                      >
                        <NavIconGlyph icon={i.icon} />
                        <span className="flex-1">{i.label}</span>
                        {i.count ? (
                          <span className="rounded-sm bg-warn px-1.5 text-xs font-medium text-warn-ink tabular-nums">
                            {i.count}
                            <span className="sr-only"> avisos sin leer</span>
                          </span>
                        ) : i.noticesUnknown ? (
                          <span
                            className="rounded-sm bg-none px-1.5 text-xs font-medium text-none-ink"
                            title="No se pudieron leer los avisos"
                          >
                            —<span className="sr-only"> (no se pudieron leer los avisos)</span>
                          </span>
                        ) : null}
                      </Link>
                    </li>
                  ))}
                </ul>
              </details>
            ),
          )}
        </div>
        <div className="flex flex-col gap-1 border-t border-nav-ink/15 pt-3">
          {collapsed ? null : (
            <p className="truncate px-3 text-xs text-nav-ink/80" title={person}>
              {person}
            </p>
          )}
          <Link
            href="/mi-cuenta"
            aria-current={isCurrent(pathname, "/mi-cuenta") ? "page" : undefined}
            aria-label={collapsed ? "Mi cuenta" : undefined}
            title={collapsed ? "Mi cuenta" : undefined}
            className={item(isCurrent(pathname, "/mi-cuenta"))}
          >
            <UserRound aria-hidden="true" className="size-5 shrink-0" />
            {collapsed ? null : "Mi cuenta"}
          </Link>
          <form action={signOut}>
            <button
              type="submit"
              aria-label={`Salir (${person})`}
              title={collapsed ? "Salir" : undefined}
              className={cn(item(false), "w-full")}
            >
              <LogOut aria-hidden="true" className="size-5 shrink-0" />
              {collapsed ? null : "Salir"}
            </button>
          </form>
          <button
            type="button"
            onClick={toggle}
            aria-label={collapsed ? "Expandir el menú" : "Contraer el menú"}
            title={collapsed ? "Expandir el menú" : "Contraer el menú"}
            className={cn(item(false), "w-full")}
          >
            {collapsed ? (
              <PanelLeftOpen aria-hidden="true" className="size-5 shrink-0" />
            ) : (
              <PanelLeftClose aria-hidden="true" className="size-5 shrink-0" />
            )}
            {collapsed ? null : "Contraer"}
          </button>
        </div>
      </nav>
    </aside>
  );
}

// Los avisos sin leer de un grupo (la suma de sus accesos).
function unreadOf(group: NavGroup): number {
  return group.items.reduce((n, i) => n + (i.count ?? 0), 0);
}
