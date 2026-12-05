import { Tabs } from "@/components/ui/tabs";
import { getMenus } from "@/lib/auth/session";
import { ALERT_TABS, inTab } from "@/lib/menu";
import { getAlerts } from "@/lib/menu-data";
import { menuPlaceOf } from "@/lib/menu-place";

// Las pestañas de Precios y Carta (decisión 1 de Soy: una sola entrada en el menú, con pestañas adentro). Van en la
// ruta, así «← Volver», los enlaces y el selector de local funcionan como en el resto. Las que todavía no tienen
// contenido (Simulador, Decisiones) no se muestran (ADR-0075). Inicio y Alarmas llegan con el Prompt 3
// (ADR-0076); Alarmas y Configuración, solo a quien ve márgenes. Alarmas lleva cuántas hay abiertas en el local.
// Ventas (ADR-0077), a quien ve las ventas. Cartas (ADR-0078), a quien ve la carta.
export async function MenuTabs({
  current,
  local,
}: {
  current: "inicio" | "platos" | "cartas" | "matriz" | "alarmas" | "configuracion" | "ventas";
  // El ?local= de la dirección (sin él, el del selector de arriba).
  local?: string;
}) {
  const menus = await getMenus();
  const { place } = await menuPlaceOf(local);
  const openAlerts =
    menus.menuMargins && place
      ? (await getAlerts(place.id)).filter((a) => inTab(a.status, ALERT_TABS[0])).length
      : undefined;
  const items = [
    { href: "/precios-y-carta", label: "Inicio", current: current === "inicio" },
    { href: "/precios-y-carta/platos", label: "Platos", current: current === "platos" },
    { href: "/precios-y-carta/cartas", label: "Cartas", current: current === "cartas" },
    ...(menus.menuMargins && menus.sales
      ? [{ href: "/precios-y-carta/matriz", label: "Matriz", current: current === "matriz" }]
      : []),
    ...(menus.menuMargins
      ? [
          {
            href: "/precios-y-carta/alarmas",
            label: "Alarmas",
            current: current === "alarmas",
            count: openAlerts,
            countLabel: "abiertas",
          },
          {
            href: "/precios-y-carta/configuracion",
            label: "Configuración",
            current: current === "configuracion",
          },
        ]
      : []),
    ...(menus.sales
      ? [{ href: "/precios-y-carta/ventas", label: "Ventas", current: current === "ventas" }]
      : []),
  ];
  return <Tabs label="Secciones de Precios y Carta" items={items} />;
}
